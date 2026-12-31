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

struct REINNutCrackerView: View {
    @State private var catalog = REINNutCrackerCatalog.load()
    @State private var searchText = ""
    @State private var selectedHero = ""
    @State private var downloadingURL: String?
    @State private var downloadedFiles: [String: String] = [:]
    @State private var displayedEntryLimit = 60
    @State private var status = ""
    @State private var downloadError: String?

    private let accent = Color(red: 0.62, green: 0.39, blue: 0.98)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var normalizedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var visibleHeroes: [REINNutCrackerCatalog.Hero] {
        guard !normalizedSearch.isEmpty else { return catalog.heroes }
        return catalog.heroes.filter {
            $0.name.localizedCaseInsensitiveContains(normalizedSearch)
        }
    }

    private var selectedHeroRecord: REINNutCrackerCatalog.Hero? {
        catalog.heroes.first { $0.name == selectedHero }
    }

    private var visibleEntries: [REINNutCrackerCatalog.Entry] {
        catalog.entries.filter { entry in
            let heroMatch = selectedHero.isEmpty || entry.hero == selectedHero
            let searchMatch = normalizedSearch.isEmpty
                || entry.hero.localizedCaseInsensitiveContains(normalizedSearch)
                || entry.fromSkin.localizedCaseInsensitiveContains(normalizedSearch)
                || entry.replacementSkin.localizedCaseInsensitiveContains(normalizedSearch)
                || entry.fileName.localizedCaseInsensitiveContains(normalizedSearch)
            return heroMatch && searchMatch
        }
    }

    private var displayedEntries: [REINNutCrackerCatalog.Entry] {
        Array(visibleEntries.prefix(displayedEntryLimit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            searchField
            heroPicker

            HStack {
                Text(selectedHero.isEmpty ? "ALL HERO PACKAGES" : selectedHero.uppercased())
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(visibleEntries.count) PACKAGES")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.58))
            }

            if selectedHeroRecord?.packageCount == 0 {
                emptyHeroState
            } else if visibleEntries.isEmpty {
                Text("Walang package na tumugma sa search.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.62))
                    .frame(maxWidth: .infinity)
                    .padding(24)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(displayedEntries) { entry in
                        packageCard(entry)
                    }
                }
                if displayedEntries.count < visibleEntries.count {
                    Button {
                        displayedEntryLimit = min(displayedEntryLimit + 60, visibleEntries.count)
                    } label: {
                        Text("LOAD MORE • SHOWING \(displayedEntries.count) OF \(visibleEntries.count)")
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

            Text("Source: Mr-Nutcracker/ntx. The list includes 134 hero names. Heroes without a ZIP in that source are shown as unavailable; no download links are fabricated.")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.48))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.035, blue: 0.15), Color(red: 0.018, green: 0.022, blue: 0.028)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(accent.opacity(0.28), lineWidth: 1))
        .onChange(of: searchText) { _ in
            displayedEntryLimit = 60
        }
        .onChange(of: selectedHero) { _ in
            displayedEntryLimit = 60
        }
        .onAppear {
            if catalog.heroes.isEmpty {
                status = "NutCracker catalog could not be loaded from the app bundle."
                downloadError = "Missing catalog"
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
                Text("\(catalog.heroCount) HEROES • \(catalog.packageCount) ZIP PACKAGES")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
            }
            Spacer(minLength: 0)
            Text("HERO NAMES")
                .font(.system(size: 8, weight: .black))
                .foregroundColor(.white.opacity(0.72))
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .background(panel)
                .clipShape(Capsule())
        }
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(accent)
            TextField("Search hero or skin name…", text: $searchText)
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

    private var heroPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SELECT HERO")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Button(selectedHero.isEmpty ? "FILTER BY HERO" : "SHOW ALL") {
                    selectedHero = ""
                    searchText = ""
                }
                .font(.system(size: 8, weight: .black))
                .foregroundColor(accent)
                .buttonStyle(.plain)
            }
            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                spacing: 7
            ) {
                ForEach(visibleHeroes) { hero in
                    Button {
                        selectedHero = hero.name
                        searchText = ""
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(hero.packageCount > 0 ? accent : Color.orange.opacity(0.75))
                                .frame(width: 6, height: 6)
                            Text(hero.name)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(selectedHero == hero.name ? .white : .white.opacity(0.78))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 9)
                        .background(selectedHero == hero.name ? accent.opacity(0.26) : panel)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(selectedHero == hero.name ? accent.opacity(0.8) : Color.white.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("Purple dot = may ZIP packages • Orange dot = no package in the NutCracker source")
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.48))
        }
    }

    private var emptyHeroState: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("NO NUTCRACKER ZIP AVAILABLE", systemImage: "archivebox")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(.orange)
            Text("Kasama ang hero na ito sa 134-name roster, pero walang matching ZIP folder sa upstream NutCracker source sa oras ng catalog build. Hindi ako naglagay ng pekeng download link.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.66))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func packageCard(_ entry: REINNutCrackerCatalog.Entry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            artwork(entry.imageURL)
                .frame(width: 62, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.hero.uppercased())
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
                Text("\(entry.fromSkin)  →  \(entry.replacementSkin)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(entry.baseSlot) • \(entry.fileName)")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if entry.unfinished == true {
                    Text("UNFINISHED SOURCE PACKAGE")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.orange)
                }

                if let localPath = downloadedFiles[entry.id] {
                    Text("SAVED: \(URL(fileURLWithPath: localPath).lastPathComponent)")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.green)
                        .lineLimit(1)
                } else {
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
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.06), lineWidth: 1))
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
