import SwiftUI
import Foundation

/// Hero-first skin catalogue inspired by the NIX Vault presentation.
/// All package actions are download-only: no game import or apply operation.
struct REINHeroSkinBrowserView: View {
    let scriptOffset: Int

    @State private var heroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var selectedHero: REINJuanchoHeroCatalog.Hero?
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var selectedTier = "All"
    @State private var isLoading = false
    @State private var isDownloading = false
    @State private var status = "Loading hero catalogue…"
    @AppStorage("rein.skinBrowser.zipAssetIndex.v1") private var savedZIPAssetIndex = "{}"
    @State private var inspectedAssetFiles: [String: [String]] = [:]

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let roles = ["All", "Assassin", "Marksman", "Mage", "Fighter", "Tank", "Support"]
    private let tiers = ["All", "Default", "Basic", "Elite", "Special", "Epic", "Starlight", "Collector", "Legend", "Season", "Zodiac", "Mythic", "Other"]

    private var visibleHeroes: [REINJuanchoHeroCatalog.Hero] {
        heroes.filter { hero in
            let roleMatches = selectedRole == "All"
                || hero.role.localizedCaseInsensitiveContains(selectedRole)
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let queryMatches = query.isEmpty || hero.name.localizedCaseInsensitiveContains(query)
            return roleMatches && queryMatches
        }
    }

    private var visibleSkins: [REINJuanchoHeroCatalog.Skin] {
        guard let hero = selectedHero else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return hero.skins.filter { skin in
            let tierMatches = selectedTier == "All" || skin.type.localizedCaseInsensitiveCompare(selectedTier) == .orderedSame
            let queryMatches = query.isEmpty
                || skin.name.localizedCaseInsensitiveContains(query)
                || (skin.catalogKey?.localizedCaseInsensitiveContains(query) ?? false)
                || (skin.sourceSkinID?.localizedCaseInsensitiveContains(query) ?? false)
            return tierMatches && queryMatches
        }
        .sorted {
            let left = tiers.firstIndex(of: $0.type) ?? tiers.count
            let right = tiers.firstIndex(of: $1.type) ?? tiers.count
            if left != right { return left < right }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedHero == nil ? "HEROES" : selectedHero!.name.uppercased())
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(.white)
                    Text(selectedHero == nil
                         ? "\(heroes.count) heroes • choose one to view available skins"
                         : "\(selectedHero!.skins.count) skin records • download only")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(accent)
                }
                Spacer()
                if selectedHero != nil {
                    Button {
                        selectedHero = nil
                        selectedTier = "All"
                        searchText = ""
                    } label: {
                        Label("ALL HEROES", systemImage: "chevron.left")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    load()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(panel)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.white.opacity(0.7))
                TextField(selectedHero == nil ? "Search heroes" : "Search skins", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(Color.black.opacity(0.35))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 1))

            if selectedHero == nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(roles, id: \.self) { role in
                            filterChip(role, selected: selectedRole == role) { selectedRole = role }
                        }
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(tiers, id: \.self) { tier in
                            filterChip(tier, selected: selectedTier == tier) { selectedTier = tier }
                        }
                    }
                }
            }

            if isLoading && heroes.isEmpty {
                ProgressView().tint(accent).frame(maxWidth: .infinity).padding(28)
            } else if let hero = selectedHero {
                heroBanner(hero)
                HStack {
                    Text("\(visibleSkins.count) SKINS SHOWN")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.68))
                    Spacer()
                    Text("NO AUTO-IMPORT")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(accent)
                }
                LazyVStack(spacing: 12) {
                    ForEach(visibleSkins) { skin in
                        skinCard(skin, hero: hero)
                    }
                }
            } else if isLoading {
                ProgressView().tint(accent).frame(maxWidth: .infinity).padding(28)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(visibleHeroes) { hero in
                        Button {
                            selectedHero = hero
                            selectedTier = "All"
                            searchText = ""
                        } label: {
                            heroCard(hero)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(status)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(status.localizedCaseInsensitiveContains("failed") ? .orange : .gray)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            restoreZIPAssetIndex()
            load()
        }
    }

    private func filterChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(selected ? .white : .white.opacity(0.72))
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(selected ? accent : panel)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(accent.opacity(selected ? 0 : 0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func heroCard(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        ZStack(alignment: .bottomLeading) {
            heroArtwork(hero)
                .frame(height: 185)
                .frame(maxWidth: .infinity)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 6) {
                Text(hero.role.uppercased())
                    .font(.system(size: 8, weight: .black))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.65))
                    .clipShape(Capsule())
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hero.name)
                            .font(.system(size: 20, weight: .black))
                            .foregroundColor(.white)
                        Text("\(hero.skins.count) available skin records")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                    }
                    Spacer()
                    Label("VIEW SKINS", systemImage: "rectangle.stack")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
            }
            .padding(14)
        }
        .frame(height: 185)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func heroBanner(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        ZStack(alignment: .bottomLeading) {
            heroArtwork(hero)
                .frame(height: 165)
                .frame(maxWidth: .infinity)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(hero.name)
                    .font(.system(size: 21, weight: .black))
                    .foregroundColor(.white)
                Text("\(hero.role.uppercased()) • \(hero.skins.count) SKINS")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
            }
            .padding(14)
        }
        .frame(height: 165)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    @ViewBuilder
    private func heroArtwork(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        if let url = hero.portraitURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    placeholder(hero.name)
                }
            }
        } else {
            placeholder(hero.name)
        }
    }

    private func skinCard(_ skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                if let url = skin.imageURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            placeholder(skin.name)
                        }
                    }
                } else {
                    placeholder(skin.name)
                }
                Text(skin.type.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.black.opacity(0.72))
                    .clipShape(Capsule())
                    .padding(12)
            }
            .frame(height: 190)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 7) {
                Text(skin.name)
                    .font(.system(size: 16, weight: .black))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(hero.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))

                Text("ZIP FILE • \(skin.downloadURL?.lastPathComponent.removingPercentEncoding ?? "NO DIRECT ZIP")")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
                    .lineLimit(2)
                Text("CATALOG KEY • \(skin.catalogKey ?? "UNAVAILABLE")")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
                    .lineLimit(1)
                Text(assetLabel(for: skin, hero: hero))
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(4)
                Text("SKIN ID • \(skin.sourceSkinID ?? "UNVERIFIED — ENTER MANUALLY IN HERO SIZE")")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(skin.sourceSkinID == nil ? .orange : .green)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    download(skin, hero: hero)
                } label: {
                    Label(isDownloading ? "DOWNLOADING…" : "DOWNLOAD ZIP", systemImage: "arrow.down.circle.fill")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(skin.downloadURL == nil || isDownloading ? Color.gray.opacity(0.35) : accent)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(skin.downloadURL == nil || isDownloading)
            }
            .padding(12)
            .background(panel)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func packageKey(for skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) -> String {
        "\(hero.slug.lowercased())|\(skin.catalogKey ?? skin.name)"
    }

    private func restoreZIPAssetIndex() {
        guard let data = savedZIPAssetIndex.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) else { return }
        inspectedAssetFiles = decoded
    }

    private func persistZIPAssetIndex() {
        guard let data = try? JSONEncoder().encode(inspectedAssetFiles),
              let encoded = String(data: data, encoding: .utf8) else { return }
        savedZIPAssetIndex = encoded
    }

    private func filteredHFolderAssets(_ names: [String]) -> [String] {
        names.filter { rawPath in
            let path = rawPath.replacingOccurrences(of: "\\", with: "/")
            let parts = path.split(separator: "/").map { $0.lowercased() }
            guard let art = parts.firstIndex(of: "art"),
                  art + 2 < parts.count,
                  parts[art + 1] == "android",
                  parts[art + 2] == "h" else { return false }
            let basename = URL(fileURLWithPath: path).lastPathComponent.lowercased()
            let ext = URL(fileURLWithPath: basename).pathExtension
            guard ext.isEmpty || ext == "add" else { return false }
            let stem = ext.isEmpty ? basename : String(basename.dropLast(ext.count + 1))
            guard stem.hasPrefix("hero_"), stem.contains("_skin") else { return false }
            let tokens = stem.split(separator: "_")
            return !tokens.contains("high") && !tokens.contains("low")
        }
        .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private func assetLabel(for skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) -> String {
        let key = packageKey(for: skin, hero: hero)
        let cached = inspectedAssetFiles[key].flatMap { $0.isEmpty ? nil : $0 } ?? skin.assetNames
        let names = filteredHFolderAssets(cached)
        guard !names.isEmpty else {
            if skin.zipScanStatus == "no_add_entries" { return "H ASSET • NO BASE SKIN FILE FOUND" }
            if skin.zipScanStatus != nil { return "H ASSET • ZIP INDEX UNAVAILABLE" }
            return "H ASSET • INSPECT ZIP ON DOWNLOAD"
        }
        let shown = names.prefix(4).joined(separator: "\n")
        let suffix = names.count > 4 ? "\n+ \(names.count - 4) more" : ""
        return "ASSET FILE • \(shown)\(suffix)"
    }

    private func placeholder(_ name: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: "photo")
                .font(.system(size: 30))
            Text(name.uppercased())
                .font(.system(size: 8, weight: .black))
                .lineLimit(1)
        }
        .foregroundColor(.white.opacity(0.65))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [accent.opacity(0.18), Color.black.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    private func load() {
        guard heroes.isEmpty, !isLoading else { return }
        isLoading = true
        Task {
            do {
                let result = try await REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()
                await MainActor.run {
                    heroes = result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    isLoading = false
                    status = "\(result.count) heroes loaded • \(result.reduce(0) { $0 + $1.skins.count }) skin records • tier labels from source metadata."
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    status = "Catalogue failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func download(_ skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) {
        guard !isDownloading, let url = skin.downloadURL, url.scheme?.lowercased() == "https" else { return }
        isDownloading = true
        status = "Downloading \(hero.name) • \(skin.name)…"
        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: url)
        } catch {
            isDownloading = false
            status = "Download blocked: \(error.localizedDescription)"
            return
        }
        URLSession.shared.downloadTask(with: downloadRequest) { temporaryURL, response, error in
            defer { DispatchQueue.main.async { isDownloading = false } }
            guard error == nil, let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode), let temporaryURL else {
                DispatchQueue.main.async { status = "Download failed: \(error?.localizedDescription ?? "invalid response")" }
                return
            }
            do {
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = try handle.read(upToCount: 4) ?? Data()
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINSkinBrowser", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The server response is not a ZIP archive."
                    ])
                }

                // Inspect the central directory only. Original ZIP entries are untouched.
                let assetNames = (try? REINZIPAssetIndex.addAssetNames(at: temporaryURL)) ?? []
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let originalName = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
                let safeHero = hero.slug.replacingOccurrences(of: "/", with: "-")
                let safeName = (originalName.isEmpty ? "\(safeHero)-\(skin.catalogKey ?? "skin").zip" : originalName)
                    .replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: ":", with: "-")
                var destination = folder.appendingPathComponent(safeName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    let stem = destination.deletingPathExtension().lastPathComponent
                    destination = folder.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(8)).zip")
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                let key = packageKey(for: skin, hero: hero)
                DispatchQueue.main.async {
                    inspectedAssetFiles[key] = assetNames
                    persistZIPAssetIndex()
                    if assetNames.isEmpty {
                        status = "ZIP saved. No base hero skin assets were found in Art/android/h."
                    } else {
                        status = "ZIP saved and H-folder inspected: \(assetNames.count) base skin asset(s). No auto-import was performed."
                    }
                }
            } catch {
                DispatchQueue.main.async { status = "Download failed: \(error.localizedDescription)" }
            }
        }.resume()
    }
}
