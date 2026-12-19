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
                Text("\(selectedHero?.skins.count ?? heroes.count) ITEMS")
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
                    ForEach(hero.skins) { skin in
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
        .onAppear(perform: load)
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
                Text("CATALOG KEY  •  \(skin.catalogKey ?? "UNAVAILABLE")")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
                    .lineLimit(1)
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
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let originalName = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
                let safeHero = hero.slug.replacingOccurrences(of: "/", with: "-")
                let safeName = originalName.isEmpty ? "\(safeHero)-\(skin.catalogKey ?? "skin").zip" : originalName
                var destination = folder.appendingPathComponent(safeName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    let stem = destination.deletingPathExtension().lastPathComponent
                    destination = folder.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(8)).zip")
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                DispatchQueue.main.async { status = "Saved to Documents/REINDownloads/\(destination.lastPathComponent)" }
            } catch {
                DispatchQueue.main.async { status = "Download failed: \(error.localizedDescription)" }
            }
        }.resume()
    }
}
