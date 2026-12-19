import SwiftUI
import Foundation

/// Hero-first, download-only browser backed by the bundled Juancho skin index.
/// Numeric Skin IDs are shown only when the catalogue provides a numeric ID.
/// Downloads are saved locally only; selecting a skin never auto-imports it.
struct REINHeroSkinBrowserView: View {
    let scriptOffset: Int

    @State private var heroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var selectedHero: REINJuanchoHeroCatalog.Hero?
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var isDownloading = false
    @State private var status = "Loading hero catalogue…"
    @AppStorage("rein.skinBrowser.zipAssetIndex.v1") private var savedZIPAssetIndex = "{}"
    @State private var inspectedAssetFiles: [String: [String]] = [:]

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var visibleHeroes: [REINJuanchoHeroCatalog.Hero] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return heroes }
        return heroes.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("HERO CATALOG", systemImage: "person.3.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text(selectedHero.map { "\($0.skins.count) SKINS" } ?? "\(heroes.count) HEROES")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.65))
            }

            TextField("Search hero or skin", text: $searchText)
                .font(.system(size: 13))
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .foregroundColor(.white)

            if let hero = selectedHero {
                Button {
                    selectedHero = nil
                    searchText = ""
                } label: {
                    Label("ALL HEROES", systemImage: "chevron.left")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)
                }
                .buttonStyle(.plain)

                HStack(spacing: 12) {
                    heroArtwork(hero)
                        .frame(width: 70, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hero.name.uppercased())
                            .font(.system(size: 16, weight: .black))
                            .foregroundColor(.white)
                        Text("\(hero.skins.count) SKINS • \(hero.role.uppercased())")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(accent)
                    }
                    Spacer()
                }
                LazyVStack(spacing: 8) {
                    ForEach(visibleSkins(for: hero)) { skin in
                        skinRow(skin, hero: hero)
                    }
                }
            } else if isLoading {
                ProgressView().tint(accent).frame(maxWidth: .infinity).padding(30)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(visibleHeroes) { hero in
                        Button {
                            selectedHero = hero
                            searchText = ""
                        } label: {
                            VStack(spacing: 6) {
                                heroArtwork(hero)
                                    .frame(height: 105)
                                    .frame(maxWidth: .infinity)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                Text(hero.name)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text("\(hero.skins.count) SKINS")
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(accent)
                            }
                            .padding(7)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(status)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(status.localizedCaseInsensitiveContains("failed") ? .orange : .gray)
        }
        .onAppear {
            restoreZIPAssetIndex()
            load()
        }
    }

    private func visibleSkins(for hero: REINJuanchoHeroCatalog.Hero) -> [REINJuanchoHeroCatalog.Skin] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return hero.skins }
        return hero.skins.filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || ($0.catalogKey?.localizedCaseInsensitiveContains(query) ?? false)
                || ($0.sourceSkinID?.localizedCaseInsensitiveContains(query) ?? false)
        }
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

    private func zipAssetLabel(for skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) -> String {
        let key = packageKey(for: skin, hero: hero)
        let names = skin.assetNames.isEmpty ? inspectedAssetFiles[key] : skin.assetNames
        if let names, !names.isEmpty {
            let shown = names.prefix(2).joined(separator: " • ")
            let suffix = names.count > 2 ? " • +\(names.count - 2) more" : ""
            return "ASSET FILE • \(shown)\(suffix)"
        }
        if skin.zipScanStatus == "no_add_entries" || inspectedAssetFiles[key] != nil {
            return "ASSET FILE • NO *_ADD MEMBER FOUND"
        }
        if skin.zipScanStatus != nil { return "ASSET FILE • ZIP INDEX UNAVAILABLE" }
        return "ASSET FILE • ZIP NOT INSPECTED"
    }

    @ViewBuilder
    private func heroArtwork(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        if let url = hero.portraitURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                } else {
                    placeholder(hero.name)
                }
            }
        } else {
            placeholder(hero.name)
        }
    }

    private func placeholder(_ name: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: "person.crop.square")
                .font(.system(size: 25))
            Text(name.uppercased())
                .font(.system(size: 7, weight: .black))
                .lineLimit(1)
        }
        .foregroundColor(.white.opacity(0.65))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.35))
    }

    private func skinRow(_ skin: REINJuanchoHeroCatalog.Skin, hero: REINJuanchoHeroCatalog.Hero) -> some View {
        HStack(spacing: 10) {
            Group {
                if let url = skin.imageURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else {
                            placeholder(skin.name)
                        }
                    }
                } else {
                    placeholder(skin.name)
                }
            }
            .frame(width: 64, height: 64)
            .background(Color.black.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(skin.name)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text("ZIP FILE  •  \(skin.downloadURL?.lastPathComponent.removingPercentEncoding ?? "NO DIRECT ZIP")")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
                    .lineLimit(1)
                Text("CATALOG KEY  •  \(skin.catalogKey ?? "UNAVAILABLE")")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.58))
                    .lineLimit(1)
                Text(zipAssetLabel(for: skin, hero: hero))
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(inspectedAssetFiles[packageKey(for: skin, hero: hero)] == nil ? .orange : .white.opacity(0.8))
                    .lineLimit(2)
                Text("SKIN ID  •  \(skin.sourceSkinID ?? "UNVERIFIED")")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(skin.sourceSkinID == nil ? .orange : .white.opacity(0.75))
                if let sourceID = skin.sourceSkinID,
                   let mapped = REINScriptSkinID.resolve(sourceID: sourceID, offset: scriptOffset) {
                    Text("SSkinScale +\(scriptOffset)  →  \(mapped)")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(accent)
                }
            }
            Spacer(minLength: 0)
            Button {
                download(skin, hero: hero)
            } label: {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 23))
                    .foregroundColor(accent)
            }
            .buttonStyle(.plain)
            .disabled(skin.downloadURL == nil || isDownloading)
        }
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func load() {
        guard heroes.isEmpty, !isLoading else { return }
        isLoading = true
        Task {
            do {
                let result = try await REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()
                await MainActor.run {
                    heroes = result
                    isLoading = false
                    status = "\(result.count) heroes loaded • Skin IDs shown only when numeric and verified."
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
        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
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

                // Read only the ZIP central directory. This reveals real .add
                // member names without extracting or modifying game assets.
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
                        status = "ZIP saved. No *_add member names were found in its central directory."
                    } else {
                        status = "ZIP inspected: \(assetNames.count) *_add asset(s) • \(assetNames.prefix(3).joined(separator: ", "))"
                    }
                }
            } catch {
                DispatchQueue.main.async { status = "Download failed: \(error.localizedDescription)" }
            }
        }.resume()
    }
}
