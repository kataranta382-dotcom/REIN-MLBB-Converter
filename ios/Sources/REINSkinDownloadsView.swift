import SwiftUI
import Foundation
import UniformTypeIdentifiers

/// A user-managed catalogue of external skin download links.
/// REIN does not host or redistribute MLBB game assets.
struct REINSkinDownloadsView: View {
    let onDownloaded: (URL, String) -> Void
    var selectedHero: String? = nil

    @AppStorage("rein.skinDownloads.catalog.v1") private var savedCatalog = "[]"
    @State private var entries: [SkinDownload] = []
    @State private var liveEntries: [SkinDownload] = []
    @State private var liveCatalogStatus = "Loading MLBBDex hero and skin data…"
    @State private var previewImageURL = ""
    @State private var downloadingIDs: Set<String> = []
    @State private var downloadStatus: String?
    @State private var searchText = ""
    @State private var selectedCatalogGroup = "All"
    @State private var showingAddForm = false
    @State private var heroName = ""
    @State private var skinName = ""
    @State private var downloadURL = ""
    @State private var version = ""
    @State private var formError: String?

    private let accent = Color(red: 0.92, green: 0.055, blue: 0.095)
    private let panel = Color(red: 0.055, green: 0.045, blue: 0.055)

    private var catalogEntries: [SkinDownload] {
        // Every package URL must remain selectable, including multiple sources or
        // variants that map to the same MLBBDex skin. Use MLBBDex artwork as a
        // preview fallback, but never collapse several package links into one.
        let packageEntries = REINSkinCatalogData.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url) else { return nil }
            let imageURL = item.imageURL.flatMap { URL(string: $0) }
            let catalogKey = (item.id + " " + item.hero + " " + item.skin).lowercased()
            let category: String
            if catalogKey.contains("recall") || catalogKey.contains("firecrown") {
                category = "RECALL"
            } else if catalogKey.contains("emote") {
                category = "EMOTE"
            } else if catalogKey.contains("map") || catalogKey.contains("imperial") || catalogKey.contains("santrum") || catalogKey.contains("dark high") || catalogKey.contains("dark low") || catalogKey.contains("dark ultra") {
                category = "MAP"
            } else if item.id.localizedCaseInsensitiveContains("anime") || item.id.localizedCaseInsensitiveContains("custom") || item.id.localizedCaseInsensitiveContains("chibi") {
                category = "CUSTOM"
            } else if item.fromSkin != nil {
                category = "SLOT"
            } else {
                category = "SKIN"
            }
            return SkinDownload(
                id: UUID(uuidString: item.id) ?? UUID(),
                hero: item.hero,
                skin: item.skin,
                version: category + " • " + item.source,
                url: url,
                imageURL: imageURL,
                fromSkin: item.fromSkin,
                source: item.source
            )
        }
        let communityEntries = REINCommunityCatalogData.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url),
                  url.scheme?.lowercased() == "https",
                  ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { return nil }
            return SkinDownload(
                id: UUID(uuidString: item.id) ?? UUID(),
                hero: item.hero,
                skin: item.skin,
                version: item.category + " • " + item.source,
                url: url,
                imageURL: item.imageURL.flatMap { URL(string: $0) },
                fromSkin: item.fromSkin,
                source: item.source
            )
        }
        let archiveEntries = REINCommunityArchiveData.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url), url.scheme?.lowercased() == "https",
                  ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { return nil }
            return SkinDownload(id: UUID(), hero: item.hero, skin: item.skin,
                                version: item.category + " • " + item.source, url: url,
                                imageURL: item.imageURL.flatMap { URL(string: $0) },
                                fromSkin: item.fromSkin, source: item.source)
        } + REINCommunityArchiveData2.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url), url.scheme?.lowercased() == "https",
                  ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { return nil }
            return SkinDownload(id: UUID(), hero: item.hero, skin: item.skin,
                                version: item.category + " • " + item.source, url: url,
                                imageURL: item.imageURL.flatMap { URL(string: $0) },
                                fromSkin: item.fromSkin, source: item.source)
        } + REINCommunityArchiveData3.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url), url.scheme?.lowercased() == "https",
                  ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { return nil }
            return SkinDownload(id: UUID(), hero: item.hero, skin: item.skin,
                                version: item.category + " • " + item.source, url: url,
                                imageURL: item.imageURL.flatMap { URL(string: $0) },
                                fromSkin: item.fromSkin, source: item.source)
        }
        let githubArchiveEntries = REINGitHubArchiveCatalog.entries.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url),
                  url.scheme?.lowercased() == "https",
                  url.pathExtension.lowercased() == "zip" else { return nil }
            return SkinDownload(
                id: UUID(uuidString: item.id) ?? UUID(),
                hero: item.hero,
                skin: item.skin,
                version: item.category + " • " + item.source,
                url: url,
                imageURL: item.imageURL.flatMap { URL(string: $0) },
                fromSkin: item.fromSkin,
                source: item.source
            )
        }
        let allPackages = packageEntries + communityEntries + archiveEntries + githubArchiveEntries + entries
        let packageCards = allPackages.map { package -> SkinDownload in
            let live = liveEntries.first {
                skinKey($0.hero, nil, $0.skin) == skinKey(package.hero, nil, package.skin)
            }
            return SkinDownload(
                id: package.id,
                hero: package.hero,
                skin: package.skin,
                version: package.version,
                url: package.url,
                imageURL: package.imageURL ?? live?.imageURL,
                fromSkin: package.fromSkin,
                source: package.source
            )
        }
        let liveWithoutPackages = liveEntries.filter { live in
            !allPackages.contains {
                skinKey($0.hero, nil, $0.skin) == skinKey(live.hero, nil, live.skin)
                    && $0.url != nil
            }
        }.map { live in
            SkinDownload(
                id: live.id,
                hero: live.hero,
                skin: live.skin,
                version: live.version,
                url: nil,
                imageURL: live.imageURL,
                fromSkin: live.fromSkin,
                source: live.source
            )
        }
        return liveWithoutPackages + packageCards
    }

    private func skinKey(_ hero: String, _ fromSkin: String?, _ skin: String) -> String {
        hero.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            + "|"
            + (fromSkin ?? "").folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            + "|"
            + skin.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private var filteredEntries: [SkinDownload] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = catalogEntries
        let heroFiltered = selectedHero.map { hero in all.filter { $0.hero.localizedCaseInsensitiveContains(hero) } } ?? all
        let groupFiltered = heroFiltered.filter { item in
            let label = item.version.uppercased()
            switch selectedCatalogGroup {
            case "All Skins": return label.hasPrefix("SKIN •") || (!label.hasPrefix("SLOT •") && !label.hasPrefix("CUSTOM •") && !label.hasPrefix("RECALL •") && !label.hasPrefix("EMOTE •") && !label.hasPrefix("MAP •") && !label.hasPrefix("OTHER •") && item.fromSkin == nil)
            case "Skin Slots": return label.hasPrefix("SLOT •") || (item.fromSkin != nil && !label.hasPrefix("CUSTOM •"))
            case "Custom Skins": return label.hasPrefix("CUSTOM •") || label.contains("CUSTOM") || label.contains("ANIME") || label.contains("CHIBI")
            case "Recalls": return label.hasPrefix("RECALL •")
            case "Emotes": return label.hasPrefix("EMOTE •")
            case "Radiant Kits": return label.hasPrefix("RADIANT •")
            case "Maps": return label.hasPrefix("MAP •")
            case "Other Packages": return label.hasPrefix("OTHER •")
            default: return true
            }
        }
        guard !query.isEmpty else { return groupFiltered }
        return groupFiltered.filter {
            $0.hero.localizedCaseInsensitiveContains(query)
                || $0.skin.localizedCaseInsensitiveContains(query)
                || ($0.fromSkin?.localizedCaseInsensitiveContains(query) ?? false)
                || $0.version.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("COMMUNITY CATALOG", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(accent)
                    Spacer()
                    Text("\(filteredEntries.count) ITEMS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.7))
                }
                Text(selectedHero.map { hero in "Showing packages for \(hero). Clear the hero filter to browse the full catalog." } ?? "Browse skins, source-to-target replacements, custom packages, recalls, emotes and maps.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, skin or package", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .padding(12)
            .background(panel)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(["All", "All Skins", "Skin Slots", "Custom Skins", "Recalls", "Emotes", "Radiant Kits", "Maps", "Other Packages"], id: \.self) { group in
                        Button { selectedCatalogGroup = group } label: {
                            Text(group.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedCatalogGroup == group ? .white : .gray)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(selectedCatalogGroup == group ? accent : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                showingAddForm.toggle()
                formError = nil
            } label: {
                Label(showingAddForm ? "CLOSE ADD SKIN" : "ADD SKIN TO GALLERY",
                      systemImage: showingAddForm ? "xmark" : "plus.circle.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(LinearGradient(colors: [accent, Color(red: 0.48, green: 0.015, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .cornerRadius(11)
            }
            .buttonStyle(.plain)

            if showingAddForm { addForm }

            Text(liveCatalogStatus)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(liveCatalogStatus.localizedCaseInsensitiveContains("failed") ? .orange : .gray)

            if let downloadStatus {
                Text(downloadStatus)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(downloadStatus.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if filteredEntries.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.rectangle.stack")
                        .font(.system(size: 34))
                        .foregroundColor(accent)
                    Text(catalogEntries.isEmpty ? "YOUR GALLERY IS EMPTY" : "NO MATCHING ITEMS")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(.white)
                    Text(entries.isEmpty
                         ? "No catalog packages are available. Add a direct ZIP or Unity bundle link."
                         : "Try another hero or skin name.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(25)
                .background(panel)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(filteredEntries) { item in skinCard(item) }
                }
            }

            Text("Hero names, skin names and artwork come from MLBBDex (Mobile Legends Wiki data, CC BY-SA). Every source package link is listed separately; MLBBDex artwork is used as a preview fallback when an exact skin match is available.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .onAppear {
            loadCatalog()
            loadLiveCatalog()
        }
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Hero name (e.g. Thamuz)", text: $heroName)
                .textInputAutocapitalization(.words)
                .textFieldStyle(catalogField)
            TextField("Skin name", text: $skinName)
                .textInputAutocapitalization(.words)
                .textFieldStyle(catalogField)
            TextField("Version / patch (optional)", text: $version)
                .textFieldStyle(catalogField)
            TextField("Preview image URL (optional)", text: $previewImageURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(catalogField)
            TextField("Direct ZIP / Unity bundle URL (https://…)", text: $downloadURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(catalogField)

            if let formError {
                Text(formError)
                    .font(.system(size: 11))
                    .foregroundColor(.orange)
            }

            Button(action: addEntry) {
                Text("SAVE SKIN LINK")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(13)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
    }

    private var catalogField: some TextFieldStyle {
        RoundedBorderTextFieldStyle()
    }

    private func isDirectArchiveURL(_ url: URL?) -> Bool {
        guard let url,
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host != "sfile.co", host != "www.sfile.co" else { return false }
        let ext = url.pathExtension.lowercased()
        return ext == "zip" || ext == "unity3d"
    }

    private func skinCard(_ item: SkinDownload) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    LinearGradient(colors: [Color(red: 0.16, green: 0.08, blue: 0.27), Color.black.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let imageURL = item.imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else {
                                VStack(spacing: 6) { Image(systemName: "photo").font(.system(size: 25)); Text("SKIN ART NOT LOADED").font(.system(size: 8, weight: .bold)).multilineTextAlignment(.center) }.foregroundColor(.gray)
                            }
                        }
                    } else {
                        VStack(spacing: 6) { Image(systemName: "photo").font(.system(size: 25)); Text("EXACT SKIN ART UNAVAILABLE").font(.system(size: 8, weight: .bold)).multilineTextAlignment(.center) }.foregroundColor(.gray)
                    }
                }
                .frame(height: 154)
                .frame(maxWidth: .infinity)
                .clipped()
                if item.source == nil {
                    Button { removeEntry(item) } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(8)
                            .background(Color.black.opacity(0.65))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(item.hero.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                    .lineLimit(1)
                Text(item.fromSkin.map { "\($0)  →  \(item.skin)" } ?? item.skin)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(height: 34, alignment: .topLeading)
                Text(item.version.components(separatedBy: " • ").first ?? "PACKAGE")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(accent)
                    .lineLimit(1)
                Text(item.version)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }
            Button {
                guard let url = item.url, isDirectArchiveURL(url) else { return }
                download(url, title: "\(item.hero) - \(item.skin)", id: item.id.uuidString)
            } label: {
                Label(
                    downloadingIDs.contains(item.id.uuidString)
                        ? "DOWNLOADING"
                        : (isDirectArchiveURL(item.url) ? "DOWNLOAD & AUTO CONVERT" : "PACKAGE NOT AVAILABLE"),
                    systemImage: isDirectArchiveURL(item.url) ? "arrow.down.to.line" : "info.circle"
                )
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(LinearGradient(colors: [accent, Color(red: 0.48, green: 0.015, blue: 0.045)], startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .disabled(!downloadingIDs.isEmpty || !isDirectArchiveURL(item.url))
        }
        .padding(9)
        .background(panel)
        .cornerRadius(13)
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func loadLiveCatalog() {
        Task {
            do {
                let heroes = try await REINLiveSkinCatalog.fetchHeroes()
                let mapped = heroes.flatMap { hero in
                    hero.skins.map { skin in
                        SkinDownload(
                            id: UUID(),
                            hero: hero.name,
                            skin: skin.name,
                            version: "MLBBDex • \(skin.type)",
                            url: skin.downloadURL,
                            imageURL: skin.imageURL,
                            fromSkin: skin.fromSkin,
                            source: "MLBBDex"
                        )
                    }
                }
                await MainActor.run {
                    liveEntries = mapped
                    liveCatalogStatus = "MLBBDex live data: \(heroes.count) heroes • \(mapped.count) skins • exact artwork linked when available."
                }
            } catch {
                await MainActor.run {
                    liveCatalogStatus = "MLBBDex unavailable: \(error.localizedDescription). Reopen or retry when online."
                }
            }
        }
    }

    private func addEntry() {
        let hero = heroName.trimmingCharacters(in: .whitespacesAndNewlines)
        let skin = skinName.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawURL = downloadURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hero.isEmpty, !skin.isEmpty, let url = URL(string: rawURL),
              url.scheme?.lowercased() == "https", url.host != nil,
              ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else {
            formError = "Enter a hero, skin, and direct HTTPS .zip or .unity3d file URL."
            return
        }
        let imageText = previewImageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageURL: URL?
        if imageText.isEmpty {
            imageURL = nil
        } else if let parsed = URL(string: imageText), parsed.scheme?.lowercased() == "https", parsed.host != nil {
            imageURL = parsed
        } else {
            formError = "Preview image must be a valid HTTPS URL."
            return
        }

        let item = SkinDownload(
            id: UUID(),
            hero: hero,
            skin: skin,
            version: version.trimmingCharacters(in: .whitespacesAndNewlines),
            url: url,
            imageURL: imageURL,
            fromSkin: nil,
            source: nil
        )
        entries.insert(item, at: 0)
        saveCatalog()
        heroName = ""
        skinName = ""
        version = ""
        previewImageURL = ""
        downloadURL = ""
        formError = nil
        showingAddForm = false
    }

    private func loadCatalog() {
        guard let data = savedCatalog.data(using: .utf8) else {
            entries = []
            return
        }
        do {
            entries = try JSONDecoder().decode([SkinDownload].self, from: data)
        } catch {
            entries = []
            downloadStatus = "Saved catalog could not be read. Add the skin links again if needed."
        }
    }

    private func saveCatalog() {
        do {
            let data = try JSONEncoder().encode(entries)
            savedCatalog = String(data: data, encoding: .utf8) ?? "[]"
        } catch {
            downloadStatus = "Could not save the skin catalog: \(error.localizedDescription)"
        }
    }

    private func removeEntry(_ item: SkinDownload) {
        entries.removeAll { $0.id == item.id }
        saveCatalog()
    }

    private func download(_ url: URL, title: String, id: String) {
        guard downloadingIDs.isEmpty else { return }
        downloadingIDs.insert(id)
        downloadStatus = "Downloading \(title)…"

        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
            // URLSession's temporary file is only guaranteed to exist until this
            // completion handler returns. Move it BEFORE dispatching UI work.
            guard error == nil else {
                let message = "Download failed: \(error!.localizedDescription)"
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = message
                }
                return
            }

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download failed: the server returned an invalid response."
                }
                return
            }

            let ext = url.pathExtension.lowercased()
            guard ext == "zip" || ext == "unity3d" else {
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download failed: only .zip and .unity3d packages are supported."
                }
                return
            }

            do {
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder,
                    withIntermediateDirectories: true,
                    attributes: nil
                )

                let proposedName = url.lastPathComponent
                let baseName = proposedName.isEmpty ? "REIN-\(UUID().uuidString).\(ext)" : proposedName
                let destination = folder.appendingPathComponent(baseName, isDirectory: false)

                // Use a unique destination rather than deleting an existing package.
                let finalDestination: URL
                if FileManager.default.fileExists(atPath: destination.path) {
                    let name = destination.deletingPathExtension().lastPathComponent
                    finalDestination = folder.appendingPathComponent(
                        "\(name)-\(UUID().uuidString.prefix(8)).\(ext)",
                        isDirectory: false
                    )
                } else {
                    finalDestination = destination
                }

                // Critical: complete this move while URLSession's temporary file is valid.
                try FileManager.default.moveItem(at: temporaryURL, to: finalDestination)

                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download complete. Opening converter…"
                    onDownloaded(finalDestination, title)
                }
            } catch {
                let message = "Could not save downloaded package: \(error.localizedDescription)"
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = message
                }
            }
        }.resume()
    }

    private struct SkinDownload: Codable, Identifiable, Equatable {
        let id: UUID
        let hero: String
        let skin: String
        let version: String
        let url: URL?
        let imageURL: URL?
        var fromSkin: String? = nil
        var source: String? = nil
    }
}


/// Catalog-driven replacement workflow. Each entry already identifies the source
/// skin and target skin; selecting it downloads the direct ZIP and starts the
/// normal conversion pipeline without asking the user to import two ZIP files.
struct REINSkinToSkinView: View {
    let onConvert: (URL, URL, String) -> Void

    @State private var searchText = ""
    @State private var isDownloading = false
    @State private var baseSkinURL: URL?
    @State private var showingBaseImporter = false
    @State private var status = "Select the original skin ZIP, then choose a replacement package."
    @State private var liveHeroes: [REINLiveSkinCatalog.Hero] = []

    private let accent = Color(red: 0.92, green: 0.055, blue: 0.095)
    private let panel = Color(red: 0.055, green: 0.045, blue: 0.055)

    private func directArchiveURL(_ entry: REINSkinCatalogData.Entry) -> URL? {
        guard let url = URL(string: entry.url),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host != "sfile.co", host != "www.sfile.co",
              url.pathExtension.lowercased() == "zip" else { return nil }
        return url
    }

    private func normalizedArtworkKey(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private func artworkURL(for entry: REINSkinCatalogData.Entry) -> URL? {
        let heroKey = normalizedArtworkKey(entry.hero)
        let skinKey = normalizedArtworkKey(entry.skin)
        let hero = liveHeroes.first { normalizedArtworkKey($0.name) == heroKey }
        let exactSkin = hero?.skins.first { normalizedArtworkKey($0.name) == skinKey }
        return exactSkin?.imageURL ?? hero?.portraitURL
    }

    private var filteredEntries: [REINSkinCatalogData.Entry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return REINSkinCatalogData.entries.filter { entry in
            guard directArchiveURL(entry) != nil else { return false }
            guard !query.isEmpty else { return true }
            return entry.hero.localizedCaseInsensitiveContains(query)
                || (entry.fromSkin?.localizedCaseInsensitiveContains(query) ?? false)
                || entry.skin.localizedCaseInsensitiveContains(query)
                || entry.source.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Label("AUTOMATIC SKIN REPLACEMENT", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(accent)
                Text("Browse all available skin ZIPs. Verified source → target pairs can auto-convert; packages without a confirmed source skin are included as download-only entries.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            Button {
                showingBaseImporter = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "doc.badge.plus")
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(baseSkinURL?.lastPathComponent ?? "SELECT ORIGINAL SKIN ZIP")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text("Required base package for a real skin-to-skin replacement")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundColor(.gray)
                }
                .padding(12)
                .background(Color.black.opacity(0.28))
                .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isDownloading)

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, current skin or target skin", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
            .cornerRadius(10)

            HStack {
                Text("\(filteredEntries.count) SKIN PACKAGES • VERIFIED PAIRS + DOWNLOADS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
                Spacer()
                if isDownloading { ProgressView().tint(accent) }
            }

            Text(status)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(status.localizedCaseInsensitiveContains("failed") ? .orange : .gray)

            if filteredEntries.isEmpty {
                Text("No direct source-to-target ZIP package matches this search.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(24)
                    .background(panel)
                    .cornerRadius(12)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredEntries) { entry in
                        HStack(spacing: 10) {
                            if let artwork = entry.imageURL.flatMap(URL.init(string:)) ?? artworkURL(for: entry) {
                                AsyncImage(url: artwork) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        Image(systemName: "person.crop.square")
                                            .resizable().scaledToFit()
                                            .foregroundColor(accent)
                                    }
                                }
                                .frame(width: 54, height: 64)
                                .clipped()
                                .cornerRadius(8)
                            } else {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(accent.opacity(0.16))
                                    .frame(width: 54, height: 64)
                                    .overlay(Image(systemName: "arrow.left.arrow.right").foregroundColor(accent))
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(entry.hero.uppercased())
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundColor(accent)
                                Text(entry.fromSkin.map { "\($0)  →  \(entry.skin)" } ?? "\(entry.skin) • SOURCE NOT MAPPED")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(2)
                                Text(entry.fromSkin == nil ? "DOWNLOAD ONLY • MANUAL SOURCE MATCH REQUIRED" : "VERIFIED REPLACEMENT • AUTO-CONVERT")
                                    .font(.system(size: 8, weight: .heavy))
                                    .foregroundColor(entry.fromSkin == nil ? .orange : .green)
                                Text(entry.source)
                                    .font(.system(size: 9))
                                    .foregroundColor(.gray)
                            }

                            Spacer(minLength: 4)

                            Button {
                                download(entry)
                            } label: {
                                Label("DOWNLOAD", systemImage: "arrow.down.to.line")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .frame(height: 38)
                                    .background(accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(.plain)
                            .disabled(isDownloading)
                        }
                        .padding(10)
                        .background(panel)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.07), lineWidth: 1))
                    }
                }
            }

            Text("Direct ZIP packages are listed even when the original skin is unknown. Unmapped packages download only; automatic replacement starts only when a source skin is confirmed.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .onAppear {
            Task {
                if let heroes = try? await REINLiveSkinCatalog.fetchHeroes() {
                    await MainActor.run { liveHeroes = heroes }
                }
            }
        }
        .fileImporter(isPresented: $showingBaseImporter, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let selected = urls.first else { return }
                let access = selected.startAccessingSecurityScopedResource()
                defer { if access { selected.stopAccessingSecurityScopedResource() } }
                do {
                    let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                        .appendingPathComponent("REINDownloads", isDirectory: true)
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    let proposed = folder.appendingPathComponent("Base-\(selected.lastPathComponent)")
                    let destination = FileManager.default.fileExists(atPath: proposed.path)
                        ? folder.appendingPathComponent("Base-\(UUID().uuidString).zip")
                        : proposed
                    try FileManager.default.copyItem(at: selected, to: destination)
                    baseSkinURL = destination
                    status = "Original skin ZIP loaded. Choose a verified replacement package."
                } catch {
                    status = "Could not import original ZIP: \(error.localizedDescription)"
                }
            case .failure(let error):
                status = "Original ZIP import failed: \(error.localizedDescription)"
            }
        }
    }

    private func download(_ entry: REINSkinCatalogData.Entry) {
        guard !isDownloading, let remoteURL = directArchiveURL(entry) else { return }
        // Download is always available. A verified source → target entry is
        // automatically applied only when the user has imported its base ZIP.
        // Otherwise keep the downloaded archive in REINDownloads for later use.
        isDownloading = true
        status = "Downloading \(entry.hero): \(entry.fromSkin ?? "Unmapped source") → \(entry.skin)…"

        URLSession.shared.downloadTask(with: remoteURL) { temporaryURL, response, error in
            if let error {
                DispatchQueue.main.async {
                    isDownloading = false
                    status = "Download failed: \(error.localizedDescription)"
                }
                return
            }

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    isDownloading = false
                    status = "Download failed: invalid server response."
                }
                return
            }

            do {
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 2)
                try handle.close()
                guard signature == Data([0x50, 0x4B]) else {
                    throw NSError(
                        domain: "REINSkinReplacement",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "The selected URL did not return a ZIP archive."]
                    )
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let baseName = remoteURL.lastPathComponent.isEmpty
                    ? "REIN-Skin-\(UUID().uuidString).zip"
                    : remoteURL.lastPathComponent
                let proposed = folder.appendingPathComponent(baseName)
                let destination = FileManager.default.fileExists(atPath: proposed.path)
                    ? folder.appendingPathComponent("\(proposed.deletingPathExtension().lastPathComponent)-\(UUID().uuidString.prefix(8)).zip")
                    : proposed
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                let title = "\(entry.hero) - \(entry.fromSkin ?? "Current") to \(entry.skin)"
                DispatchQueue.main.async {
                    isDownloading = false
                    if let baseSkinURL, entry.fromSkin != nil {
                        status = "Both ZIPs ready. Matching Unity bundle paths and starting replacement…"
                        onConvert(baseSkinURL, destination, title)
                    } else {
                        status = "Download complete: \(destination.lastPathComponent) saved in Documents/REINDownloads."
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    isDownloading = false
                    status = "Package validation failed: \(error.localizedDescription)"
                }
            }
        }.resume()
    }
}
