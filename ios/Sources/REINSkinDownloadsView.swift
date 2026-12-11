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
    @State private var liveCatalogStatus = "Loading seven bundled JSON catalogues and MLBBDex data…"
    @State private var previewImageURL = ""
    @State private var downloadingIDs: Set<String> = []
    @State private var downloadStatus: String?
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var showingAddForm = false
    @State private var heroName = ""
    @State private var skinName = ""
    @State private var downloadURL = ""
    @State private var version = ""
    @State private var formError: String?

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

    private var catalogEntries: [SkinDownload] {
        let jsonEntries = REINExternalCatalogData.entries.map { item in
            SkinDownload(
                id: item.id,
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: item.url,
                imageURL: item.imageURL,
                fromSkin: item.fromSkin,
                source: item.source,
                category: item.category
            )
        }
        let missnapokitaHeroEntries = REINMissnapokitaHeroCatalog.entries.map { item in
            SkinDownload(
                id: item.id,
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: item.url,
                imageURL: item.imageURL,
                fromSkin: item.fromSkin,
                source: item.source,
                category: item.category,
                tier: item.tier,
                series: item.series,
                catalogUpdatedAt: item.catalogUpdatedAt
            )
        }
        let missnapokitaEntries = REINMissnapokitaCatalog.entries.map { item in
            SkinDownload(
                id: item.id,
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: item.url,
                imageURL: item.imageURL,
                fromSkin: item.fromSkin,
                source: item.source,
                category: item.category,
                tier: item.tier,
                series: item.series,
                catalogUpdatedAt: item.catalogUpdatedAt
            )
        }
        let repositoryEntries = REINMissnapokitaRepositoryCatalog.entries.map { item in
            SkinDownload(
                id: item.id,
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: item.url,
                imageURL: item.imageURL,
                fromSkin: nil,
                source: item.source,
                category: item.category,
                tier: item.tier,
                series: item.series,
                catalogUpdatedAt: item.catalogUpdatedAt
            )
        }
        let communityEntries = REINCommunityPackageCatalog.entries.filter { !$0.source.hasPrefix("missnapokita/") }.compactMap { item -> SkinDownload? in
            guard let url = URL(string: item.url), url.scheme?.lowercased() == "https", url.host != nil else { return nil }
            return SkinDownload(
                id: UUID(uuidString: item.id) ?? UUID(),
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: url,
                imageURL: item.imageURL.flatMap { URL(string: $0) },
                fromSkin: nil,
                source: item.source,
                category: item.category
            )
        }
        let allPackages = jsonEntries + missnapokitaHeroEntries + missnapokitaEntries + repositoryEntries + communityEntries + entries
        let packageCards = allPackages.map { package -> SkinDownload in
            let canUseSkinArtwork = package.category == nil || package.category == "Skins" || package.category == "Skin Upgrades"
            let live = canUseSkinArtwork ? liveEntries.first {
                skinKey($0.hero, nil, $0.skin) == skinKey(package.hero, nil, package.skin)
            } : nil
            return SkinDownload(
                id: package.id,
                hero: package.hero,
                skin: package.skin,
                version: package.version,
                url: package.url,
                imageURL: package.imageURL ?? live?.imageURL,
                fromSkin: package.fromSkin,
                source: package.source,
                category: package.category,
                tier: package.tier,
                series: package.series,
                catalogUpdatedAt: package.catalogUpdatedAt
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
                source: live.source,
                category: "Skins"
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
        let categoryFiltered = selectedCategory == "All" ? heroFiltered : heroFiltered.filter { ($0.category ?? "Skins") == selectedCategory }
        guard !query.isEmpty else { return categoryFiltered }
        return categoryFiltered.filter {
            $0.hero.localizedCaseInsensitiveContains(query)
                || $0.skin.localizedCaseInsensitiveContains(query)
                || ($0.fromSkin?.localizedCaseInsensitiveContains(query) ?? false)
                || $0.version.localizedCaseInsensitiveContains(query)
                || ($0.tier?.localizedCaseInsensitiveContains(query) ?? false)
                || ($0.series?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("SKIN CATALOG", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(accent)
                    Spacer()
                    Text("\(filteredEntries.count) ITEMS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.7))
                }
                Text(selectedHero.map { hero in "Showing packages for \(hero). Clear the hero filter to browse the full catalog." } ?? "June–December 2026 source updates only. Badges identify Basic–Legend rarity and skin series such as NeoBeast.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["All", "Skins", "Anime Skins", "Skin Upgrades", "Custom Skins", "Vulcan Skins", "Recalls", "Emotes", "Most Popular", "Unreleased", "Trails", "Battle Effects", "Elimination", "Exclusive Skins", "Radiant Kits", "Maps"], id: \.self) { category in
                        Button { selectedCategory = category } label: {
                            Text(category.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedCategory == category ? .white : .gray)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 9)
                                .background(selectedCategory == category ? accent.opacity(0.75) : panel)
                                .cornerRadius(9)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero or skin", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .padding(12)
            .background(panel)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))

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
                    .background(LinearGradient(colors: [accent, Color(red: 0.38, green: 0.12, blue: 0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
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
                    Text(catalogEntries.isEmpty ? "YOUR GALLERY IS EMPTY" : "NO MATCHING SKINS")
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

    private func packageArtwork(_ category: String?) -> some View {
        let kind = category ?? "Skins"
        let symbol: String
        switch kind {
        case "Recalls": symbol = "arrow.uturn.backward.circle.fill"
        case "Emotes": symbol = "face.smiling"
        case "Most Popular": symbol = "star.fill"
        case "Unreleased": symbol = "clock.fill"
        case "Skin Upgrades": symbol = "arrow.up.circle.fill"
        case "Trails": symbol = "wind"
        case "Maps": symbol = "map.fill"
        case "Vulcan Skins": symbol = "flame.fill"
        case "Radiant Kits": symbol = "sparkles"
        case "Custom Skins": symbol = "sparkles"
        default: symbol = "person.crop.square"
        }
        return VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 38, weight: .medium))
            Text(kind.uppercased())
                .font(.system(size: 9, weight: .black))
                .multilineTextAlignment(.center)
        }
        .foregroundColor(.white.opacity(0.78))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [accent.opacity(0.32), Color.black.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    private func classificationBadge(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 8, weight: .black))
            .foregroundColor(.white.opacity(0.94))
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(accent.opacity(0.26))
            .overlay(Capsule().stroke(accent.opacity(0.45), lineWidth: 0.6))
            .clipShape(Capsule())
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
                                packageArtwork(item.category)
                            }
                        }
                    } else {
                        packageArtwork(item.category)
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
                if item.tier != nil || item.series != nil {
                    HStack(spacing: 4) {
                        if let tier = item.tier { classificationBadge(tier) }
                        if let series = item.series { classificationBadge(series) }
                    }
                }
                if let catalogUpdatedAt = item.catalogUpdatedAt {
                    Text("SOURCE UPDATED \(catalogUpdatedAt)")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray.opacity(0.9))
                        .lineLimit(1)
                }
                Text(item.version)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }
            Button {
                guard let url = item.url else { return }
                if url.host?.lowercased() == "sfile.co" {
                    UIApplication.shared.open(url)
                } else {
                    download(url, title: "\(item.hero) - \(item.skin)", id: item.id.uuidString)
                }
            } label: {
                Label(
                    downloadingIDs.contains(item.id.uuidString)
                        ? "DOWNLOADING"
                        : (item.url == nil ? "PACKAGE NOT AVAILABLE" : (item.url?.host?.lowercased() == "sfile.co" ? "OPEN PACKAGE DOWNLOAD PAGE" : "DOWNLOAD & AUTO CONVERT")),
                    systemImage: item.url == nil ? "info.circle" : "arrow.down.to.line"
                )
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(LinearGradient(colors: [accent, Color(red: 0.38, green: 0.12, blue: 0.78)], startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .disabled(!downloadingIDs.isEmpty || item.url == nil)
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
                    liveCatalogStatus = "Seven JSON catalogues: \(REINExternalCatalogData.entries.count) package records • MLBBDex: \(heroes.count) heroes / \(mapped.count) skins."
                }
            } catch {
                await MainActor.run {
                    liveCatalogStatus = "Bundled JSON catalogues loaded (\(REINExternalCatalogData.entries.count) records). MLBBDex unavailable: \(error.localizedDescription)."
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
        var category: String? = nil
        var tier: String? = nil
        var series: String? = nil
        var catalogUpdatedAt: String? = nil
    }
}


/// Two-input skin replacement workflow. It validates the selected package types
/// and hands the replacement package to the existing REIN conversion pipeline.
struct REINSkinToSkinView: View {
    let onConvert: (URL, String) -> Void

    @State private var originalURL: URL?
    @State private var replacementURL: URL?
    @State private var choosingOriginal = false
    @State private var choosingReplacement = false
    @State private var message = "Select the original skin and the replacement skin package."
    @State private var isReady = false

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Label("SKIN-TO-SKIN CONVERTER", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(accent)
                Text("Choose the source skin and the replacement package. REIN will pass the replacement into its conversion and .3105 export flow.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            HStack(spacing: 8) {
                skinSlot(title: "ORIGINAL SKIN", subtitle: "Source / base package", file: originalURL, action: { choosingOriginal = true })
                Image(systemName: "arrow.right")
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(accent)
                skinSlot(title: "REPLACEMENT SKIN", subtitle: "New skin package", file: replacementURL, action: { choosingReplacement = true })
            }

            VStack(alignment: .leading, spacing: 7) {
                Label(isReady ? "BOTH PACKAGES SELECTED" : "WAITING FOR PACKAGES",
                      systemImage: isReady ? "checkmark.circle.fill" : "info.circle")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(isReady ? .green : .gray)
                Text(message)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .background(Color.black.opacity(0.28))
            .cornerRadius(10)

            Button {
                guard let replacementURL else { return }
                onConvert(replacementURL, replacementURL.deletingPathExtension().lastPathComponent)
            } label: {
                Label("CONVERT REPLACEMENT SKIN", systemImage: "bolt.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(15)
                    .background(LinearGradient(colors: [accent, Color(red: 0.38, green: 0.12, blue: 0.78)], startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(11)
            }
            .buttonStyle(.plain)
            .disabled(!isReady)

            Text("Note: selecting both packages does not guarantee that their internal Unity asset paths are compatible. The converter validates and exports the replacement package; it does not claim an automatic in-game asset remap.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .fileImporter(isPresented: $choosingOriginal, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            handlePick(result, isOriginal: true)
        }
        .fileImporter(isPresented: $choosingReplacement, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            handlePick(result, isOriginal: false)
        }
    }

    private func skinSlot(title: String, subtitle: String, file: URL?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    LinearGradient(colors: [accent.opacity(0.24), Color.black.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: file == nil ? "person.crop.square" : "doc.zipper")
                        .font(.system(size: 31, weight: .medium))
                        .foregroundColor(accent)
                }
                .frame(height: 94)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                Text(title)
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                    .lineLimit(1)
                Text(file?.lastPathComponent ?? subtitle)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(height: 30, alignment: .topLeading)
                Label(file == nil ? "SELECT FILE" : "CHANGE FILE", systemImage: "plus")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
            }
            .padding(9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.25))
            .cornerRadius(11)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func handlePick(_ result: Result<[URL], Error>, isOriginal: Bool) {
        do {
            guard let picked = try result.get().first else { return }
            let ext = picked.pathExtension.lowercased()
            guard ext == "zip" || ext == "unity3d" else {
                message = "Unsupported file. Choose a .zip or .unity3d package."
                isReady = false
                return
            }
            let access = picked.startAccessingSecurityScopedResource()
            defer { if access { picked.stopAccessingSecurityScopedResource() } }
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("SkinToSkin", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(picked.lastPathComponent)")
            try FileManager.default.copyItem(at: picked, to: destination)
            if isOriginal { originalURL = destination } else { replacementURL = destination }
            isReady = originalURL != nil && replacementURL != nil
            message = isReady
                ? "Both packages are selected. Review compatibility before applying the converted replacement."
                : "Package selected. Choose the other skin package to continue."
        } catch {
            message = "Could not import package: \(error.localizedDescription)"
            isReady = false
        }
    }
}
