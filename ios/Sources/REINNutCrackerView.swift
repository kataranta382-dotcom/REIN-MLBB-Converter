import Foundation
import SwiftUI

private struct REINNutCrackerCatalog: Decodable {
    struct Hero: Decodable, Identifiable {
        let name: String
        let packageCount: Int
        let imageURL: String?
        var id: String { name }

        enum CodingKeys: String, CodingKey {
            case name
            case packageCount = "package_count"
            case imageURL = "image_url"
        }
    }

    struct Entry: Decodable, Identifiable {
        let hero: String
        let fromSkin: String
        let replacementSkin: String
        let baseSlot: String
        let fileName: String
        let url: String
        let imageURL: String?
        let source: String?
        let unfinished: Bool?
        var id: String { url }

        enum CodingKeys: String, CodingKey {
            case hero
            case fromSkin = "from_skin"
            case replacementSkin = "replacement_skin"
            case baseSlot = "base_slot"
            case fileName = "file_name"
            case url
            case imageURL = "image_url"
            case source
            case unfinished
        }
    }

    let schemaVersion: Int
    let heroCount: Int
    let packageCount: Int
    let heroes: [Hero]
    let entries: [Entry]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case heroCount = "hero_count"
        case packageCount = "package_count"
        case heroes
        case entries
    }

    static func load() -> REINNutCrackerCatalog {
        guard
            let url = Bundle.main.url(
                forResource: "nutcracker_catalog",
                withExtension: "json",
                subdirectory: "Catalog"
            ) ?? Bundle.main.url(forResource: "nutcracker_catalog", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalog = try? JSONDecoder().decode(REINNutCrackerCatalog.self, from: data)
        else {
            return REINNutCrackerCatalog(
                schemaVersion: 1,
                heroCount: 0,
                packageCount: 0,
                heroes: [],
                entries: []
            )
        }
        return catalog
    }
}

private struct REINNutCrackerSkinCard: Identifiable {
    let hero: String
    let replacementSkin: String
    let fromSkin: String
    let imageURL: String?
    let entries: [REINNutCrackerCatalog.Entry]

    var id: String { "\(hero)|\(replacementSkin)" }
}

struct REINNutCrackerView: View {
    @State private var catalog = REINNutCrackerCatalog.load()
    @State private var searchText = ""
    @State private var selectedCard: REINNutCrackerSkinCard?
    @State private var downloadingURL: String?
    @State private var downloadedFiles: [String: String] = [:]
    @State private var displayedCardLimit = 60
    @State private var status = ""
    @State private var downloadError: String?

    private let accent = Color(red: 0.62, green: 0.39, blue: 0.98)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let gridColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var normalizedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var visibleCards: [REINNutCrackerSkinCard] {
        let query = normalizedSearch
        let matchingEntries = catalog.entries.filter { entry in
            query.isEmpty
                || entry.hero.localizedCaseInsensitiveContains(query)
                || entry.fromSkin.localizedCaseInsensitiveContains(query)
                || entry.replacementSkin.localizedCaseInsensitiveContains(query)
                || entry.baseSlot.localizedCaseInsensitiveContains(query)
                || entry.fileName.localizedCaseInsensitiveContains(query)
        }

        let grouped = Dictionary(grouping: matchingEntries) {
            "\($0.hero)\u{1F}\($0.replacementSkin)"
        }

        return grouped.values.compactMap { entries in
            guard let first = entries.first else { return nil }
            return REINNutCrackerSkinCard(
                hero: first.hero,
                replacementSkin: first.replacementSkin,
                fromSkin: first.fromSkin,
                imageURL: first.imageURL,
                entries: entries.sorted {
                    $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending
                }
            )
        }.sorted {
            let heroOrder = $0.hero.localizedStandardCompare($1.hero)
            if heroOrder == .orderedSame {
                return $0.replacementSkin.localizedStandardCompare($1.replacementSkin) == .orderedAscending
            }
            return heroOrder == .orderedAscending
        }
    }

    private var displayedCards: [REINNutCrackerSkinCard] {
        Array(visibleCards.prefix(displayedCardLimit))
    }

    private var matchingUnavailableHero: REINNutCrackerCatalog.Hero? {
        guard !normalizedSearch.isEmpty else { return nil }
        return catalog.heroes.first {
            $0.packageCount == 0 && $0.name.localizedCaseInsensitiveContains(normalizedSearch)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            searchField

            HStack {
                Text(normalizedSearch.isEmpty ? "ALL NUTCRACKER SKINS" : "SEARCH RESULTS")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(visibleCards.count) SKINS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.58))
            }

            if catalog.heroes.isEmpty {
                Text("Hindi mabasa ang NutCracker data sa app.")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if visibleCards.isEmpty {
                if let hero = matchingUnavailableHero {
                    emptyHeroState(hero)
                } else {
                    Text("Walang skin o package na tumugma sa search.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.62))
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            } else {
                LazyVGrid(columns: gridColumns, spacing: 10) {
                    ForEach(displayedCards) { card in
                        Button {
                            selectedCard = card
                        } label: {
                            skinCard(card)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if displayedCards.count < visibleCards.count {
                    Button {
                        displayedCardLimit = min(displayedCardLimit + 60, visibleCards.count)
                    } label: {
                        Text("LOAD MORE • \(displayedCards.count) OF \(visibleCards.count)")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(accent.opacity(0.82))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
            }

            if !status.isEmpty {
                Text(status)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(downloadError == nil ? .green : .orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.035, blue: 0.15),
                    Color(red: 0.018, green: 0.022, blue: 0.028)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(accent.opacity(0.28), lineWidth: 1))
        .sheet(item: $selectedCard) { card in
            linksSheet(for: card)
        }
        .onChange(of: searchText) { _ in
            displayedCardLimit = 60
        }
        .onAppear {
            if catalog.heroes.isEmpty {
                status = "Hindi mabasa ang NutCracker data."
                downloadError = "Missing NutCracker data"
            }
        }
    }

    private var header: some View {
        HStack(spacing: 11) {
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 23, weight: .black))
                .foregroundColor(accent)
                .frame(width: 48, height: 48)
                .background(accent.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text("NUTCRACKER")
                    .font(.system(size: 16, weight: .black))
                    .tracking(0.7)
                    .foregroundColor(.white)
                Text("\(catalog.heroCount) HEROES • \(catalog.packageCount) DOWNLOAD LINKS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
            }
            Spacer(minLength: 0)
        }
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(accent)

            TextField("Search hero, skin, or package name…", text: $searchText)
                .font(.system(size: 12))
                .foregroundColor(.white)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.32))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func skinCard(_ card: REINNutCrackerSkinCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            artwork(card.imageURL)
                .frame(height: 132)
                .clipped()

            VStack(alignment: .leading, spacing: 5) {
                Text(card.replacementSkin)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)

                Text(card.hero)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
                    .lineLimit(1)

                Text("\(card.entries.count) DOWNLOAD LINKS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(card.entries.isEmpty ? .red : Color(red: 0.12, green: 0.85, blue: 0.38))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .padding(9)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.055), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 13))
    }

    private func linksSheet(for card: REINNutCrackerSkinCard) -> some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        artwork(card.imageURL)
                            .frame(width: 86, height: 86)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(card.replacementSkin)
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(.white)
                            Text(card.hero.uppercased())
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(accent)
                            Text("\(card.entries.count) VERIFIED SOURCE LINKS")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(.green)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    ForEach(card.entries) { entry in
                        downloadLinkRow(entry)
                    }

                    if !status.isEmpty {
                        Text(status)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(downloadError == nil ? .green : .orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
                .padding(14)
            }
            .background(Color(red: 0.018, green: 0.022, blue: 0.028))
            .navigationTitle("DOWNLOAD LINKS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        selectedCard = nil
                    }
                    .foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func downloadLinkRow(_ entry: REINNutCrackerCatalog.Entry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(entry.baseSlot.uppercased()) • \(entry.fileName)")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text("\(entry.fromSkin)  →  \(entry.replacementSkin)")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.58))
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                if let localPath = downloadedFiles[entry.id] {
                    Label("SAVED", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.green)
                    Spacer()
                    Text(URL(fileURLWithPath: localPath).lastPathComponent)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)
                } else {
                    Spacer()
                    Button {
                        download(entry)
                    } label: {
                        HStack(spacing: 6) {
                            if downloadingURL == entry.id {
                                ProgressView().tint(.white).scaleEffect(0.75)
                            } else {
                                Image(systemName: "arrow.down.circle.fill")
                            }
                            Text(downloadingURL == entry.id ? "DOWNLOADING…" : "DOWNLOAD ZIP")
                                .font(.system(size: 9, weight: .black))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(accent.opacity(0.82))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(downloadingURL != nil)
                }
            }
        }
        .padding(11)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func emptyHeroState(_ hero: REINNutCrackerCatalog.Hero) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("\(hero.name.uppercased()) • NO ZIP AVAILABLE", systemImage: "archivebox")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(.orange)
            Text("Kasama ang hero sa 134-name roster, pero walang matching ZIP package sa upstream NutCracker source. Walang idinagdag na pekeng download link.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.66))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    @ViewBuilder
    private func artwork(_ rawURL: String?) -> some View {
        if let rawURL, let url = URL(string: rawURL) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                case .failure:
                    fallbackArtwork
                case .empty:
                    ZStack { panel; ProgressView().tint(accent) }
                @unknown default:
                    fallbackArtwork
                }
            }
        } else {
            fallbackArtwork
        }
    }

    private var fallbackArtwork: some View {
        ZStack {
            panel
            Image(systemName: "person.crop.square")
                .font(.system(size: 24))
                .foregroundColor(accent.opacity(0.75))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func download(_ entry: REINNutCrackerCatalog.Entry) {
        guard let url = URL(string: entry.url),
              url.scheme?.lowercased() == "https",
              url.user == nil,
              url.password == nil,
              url.pathExtension.lowercased() == "zip" else {
            status = "Invalid package URL; download blocked."
            downloadError = "Invalid URL"
            return
        }

        let host = url.host?.lowercased()
        let isRawGitHubAsset = host == "raw.githubusercontent.com"
        let isNutCrackerReleaseAsset = host == "github.com"
            && url.path.hasPrefix("/Mr-Nutcracker/ntx/releases/download/")
        guard isRawGitHubAsset || isNutCrackerReleaseAsset else {
            status = "Invalid package URL; download blocked."
            downloadError = "Invalid URL"
            return
        }

        downloadingURL = entry.id
        downloadError = nil
        status = "Downloading \(entry.fileName)…"

        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: url)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    throw NSError(
                        domain: "REINNutCracker",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "The download server did not return a valid ZIP."]
                    )
                }

                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = try handle.read(upToCount: 4) ?? Data()
                try handle.close()
                guard signature.count == 4,
                      signature.prefix(2) == Data([0x50, 0x4B]) else {
                    throw NSError(
                        domain: "REINNutCracker",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "The server response is not a ZIP archive."]
                    )
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let destinationFolder = documents
                    .appendingPathComponent("NutCracker", isDirectory: true)
                    .appendingPathComponent(entry.hero, isDirectory: true)
                try FileManager.default.createDirectory(
                    at: destinationFolder,
                    withIntermediateDirectories: true
                )

                let safeFileName = URL(fileURLWithPath: entry.fileName).lastPathComponent
                let destination = destinationFolder.appendingPathComponent(safeFileName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                await MainActor.run {
                    downloadedFiles[entry.id] = destination.path
                    downloadingURL = nil
                    status = "Saved to Documents/NutCracker/\(entry.hero)/\(safeFileName)"
                    downloadError = nil
                }
            } catch {
                await MainActor.run {
                    downloadingURL = nil
                    status = "Download failed: \(error.localizedDescription)"
                    downloadError = error.localizedDescription
                }
            }
        }
    }
}
