import SwiftUI

private func juanchoHeroKey(_ value: String) -> String {
    value.lowercased().filter { $0.isLetter || $0.isNumber }
}

private func juanchoHeroArtworkURL(for hero: String) -> URL? {
    let wanted = juanchoHeroKey(hero)
    guard !wanted.isEmpty else { return nil }

    let categoryPriority = [
        "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins",
        "Meme Skins", "Suggested Skins", "Radiant Kits"
    ]
    let candidates = REINJuanchoMasterKitCatalog.entries
        .filter { juanchoHeroKey($0.hero) == wanted && $0.imageURL != nil }
        .sorted {
            let left = categoryPriority.firstIndex(of: $0.category) ?? categoryPriority.count
            let right = categoryPriority.firstIndex(of: $1.category) ?? categoryPriority.count
            return left < right
        }
    return candidates.compactMap { entry in
        guard let raw = entry.imageURL,
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }.first
}

/// 3-column hero index and per-hero package browser, loaded from the bundled Juancho catalogue.
struct REINHeroBrowserView: View {
    let onImportSkin: (URL, String, String, Int) -> Void
    @State private var heroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINJuanchoHeroCatalog.Hero?

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let roles = ["All", "Fighter", "Mage", "Tank", "Support", "Marksman", "Assassin"]

    private var filteredHeroes: [REINJuanchoHeroCatalog.Hero] {
        heroes.filter { hero in
            let roleTokens = hero.role.split(whereSeparator: { $0.isWhitespace || $0 == "/" })
            let roleMatch = selectedRole == "All"
                || roleTokens.contains { String($0).localizedCaseInsensitiveCompare(selectedRole) == .orderedSame }
            let queryMatch = searchText.isEmpty || hero.name.localizedCaseInsensitiveContains(searchText)
            return roleMatch && queryMatch
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("All Heroes (\(heroes.count))")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(.white)
                    Text(isLoading ? "LOADING SKIN CATALOGUE…" : "SELECT A HERO TO VIEW SKIN PACKAGES")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(accent.opacity(0.9))
                }
                Spacer()
                Text("\(filteredHeroes.count)")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(Color.black)
                    .frame(width: 42, height: 42)
                    .background(accent)
                    .clipShape(Circle())
                Button {
                    loadHeroes()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(panel)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(accent.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                TextField("Search heroes", text: $searchText)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 15)
            .background(Color(red: 0.045, green: 0.05, blue: 0.06))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(roles, id: \.self) { role in
                        Button { selectedRole = role } label: {
                            Text(role)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(selectedRole == role ? Color.black : accent)
                                .padding(.horizontal, 17)
                                .padding(.vertical, 10)
                                .background(selectedRole == role ? accent : panel)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(accent.opacity(selectedRole == role ? 0 : 0.48), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if isLoading && heroes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().tint(accent)
                    Text("Loading heroes…")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.72))
                }
                .frame(maxWidth: .infinity)
                .padding(28)
            } else if let loadError, heroes.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("Could not load the bundled hero list")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Text(loadError)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                    Button("RETRY") { loadHeroes() }
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.black)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(accent)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(22)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 15))
            } else if filteredHeroes.isEmpty {
                Text("No heroes match your search.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(26)
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 17
                ) {
                    ForEach(filteredHeroes) { hero in
                        Button { selectedHero = hero } label: {
                            VStack(spacing: 7) {
                                heroPortrait(hero)
                                    .frame(width: 96, height: 96)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(accent, lineWidth: 2.2))
                                    .shadow(color: accent.opacity(0.14), radius: 5)
                                Text(hero.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text((hero.role.components(separatedBy: "/").first ?? "HERO").trimmingCharacters(in: .whitespaces).uppercased())
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(accent.opacity(0.88))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !heroes.isEmpty {
                HStack {
                    Text("HERO CATALOG")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.45))
                    Spacer()
                    Text("\(heroes.count) indexed")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(accent)
                }
            }
        }
        .onAppear {
            if heroes.isEmpty { loadHeroes() }
        }
        .sheet(item: $selectedHero) { hero in
            REINHeroDetailSheet(hero: hero, onImportSkin: onImportSkin)
        }
    }

    @ViewBuilder
    private func heroPortrait(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.25), panel],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let juanchoArtwork = juanchoHeroArtworkURL(for: hero.name) {
                AsyncImage(url: juanchoArtwork, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill().frame(width: 96, height: 96)
                    case .empty:
                        ProgressView().tint(accent)
                    case .failure:
                        liveHeroPortrait(hero)
                    @unknown default:
                        liveHeroPortrait(hero)
                    }
                }
            } else {
                liveHeroPortrait(hero)
            }
        }
        .frame(width: 96, height: 96)
        .clipped()
    }

    @ViewBuilder
    private func liveHeroPortrait(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        if let url = hero.portraitURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill().frame(width: 96, height: 96)
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: 27))
                        .foregroundColor(.white.opacity(0.58))
                }
            }
        } else {
            Image(systemName: "person.fill")
                .font(.system(size: 27))
                .foregroundColor(.white.opacity(0.58))
        }
    }

    private func loadHeroes() {
        guard !isLoading else { return }
        isLoading = true
        loadError = nil
        Task {
            do {
                // Load only the compact index here. Skin detail/ID requests are
                // deferred until one hero is selected in REINHeroDetailSheet.
                let loaded = try await REINJuanchoHeroCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    loadError = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}


/// Per-hero Juancho package browser. Cards display the source-slot → target-skin pair.
private struct REINHeroDetailSheet: View {
    let hero: REINJuanchoHeroCatalog.Hero
    let onImportSkin: (URL, String, String, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var downloadingPackageID: String?
    @State private var downloadError: String?
    @State private var skins: [REINJuanchoHeroCatalog.Skin] = []
    @State private var sortedSkins: [REINJuanchoHeroCatalog.Skin] = []
    @State private var packageSnapshot: [PackageCandidate] = []
    @State private var packageCountsBySlot: [String: Int] = [:]
    @State private var skinArtworkByName: [String: URL] = [:]
    @State private var skinArtworkByType: [String: URL] = [:]
    @State private var displayedPackageLimit = 40
    @State private var isLoadingSkins = true
    @State private var skinLoadError: String?
    @State private var selectedSlot = "All"
    @State private var scriptOffset = 1000
    @State private var lastDownloadedPackageID: String?
    @State private var downloadStatus: String?
    @State private var websiteHeroID: String?
    @State private var websiteSkinIDs: [String: String] = [:]
    @State private var websiteIDStatus = "Checking public Hero and Skin ID catalogues…"
    @State private var isRefreshingWebsiteIDs = false

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    private let skinSlots = [
        "All", "Default", "Basic", "Elite", "Special", "Epic",
        "Collector", "Legend", "Starlight", "Season", "Zodiac",
        "Mythic", "Anniversary", "Other"
    ]

    private struct PackageCandidate: Identifiable {
        let id: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: URL?
        let imageURL: URL?
        let sourceURL: URL?
        let fileName: String
        let isDirect: Bool
        let catalogSkinID: String?

        var pairLabel: String {
            guard let fromSkin, !fromSkin.isEmpty else { return skin }
            return "\(fromSkin) → \(skin)"
        }
    }

    private func normalizedName(_ value: String) -> String {
        let aliases = ["moscov": "moskov", "mosov": "moskov", "guin": "guinevere", "lans": "lancelot"]
        return value.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map { aliases[String($0)] ?? String($0) }
            .joined(separator: " ")
    }

    private func decodedFileName(_ url: URL) -> String {
        let raw = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
        return raw.isEmpty ? "SkinPackage.zip" : raw
    }

    private func pairMetadata(
        fromSkin: String?,
        skin: String,
        fileName: String,
        heroName: String
    ) -> (fromSkin: String?, skin: String) {
        let fileURL = URL(fileURLWithPath: fileName)
        if let pair = REINSkinPackageMapping.pair(
            url: fileURL,
            hero: heroName,
            skin: skin,
            explicitFrom: fromSkin
        ) {
            return (pair.from, pair.to)
        }
        return (nil, skin.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func sourceSkinID(for package: PackageCandidate) -> String? {
        guard let sourceSlot = package.fromSkin else { return nil }
        let sourceKey = normalizedName(sourceSlot)
        let exactMatches = skins.filter { normalizedName($0.name) == sourceKey }
        let exactIDs = Set(exactMatches.compactMap(\.sourceSkinID))
        if !exactMatches.isEmpty,
           exactMatches.allSatisfy({ $0.sourceSkinID != nil }),
           exactIDs.count == 1 {
            return exactIDs.first
        }

        let sourceCategory = slotCategory(sourceSlot)
        guard sourceCategory != "Other" else { return nil }
        let categoryMatches = skins.filter { slotCategory($0.type) == sourceCategory }
        let categoryIDs = Set(categoryMatches.compactMap(\.sourceSkinID))
        guard !categoryMatches.isEmpty,
              categoryMatches.allSatisfy({ $0.sourceSkinID != nil }),
              categoryIDs.count == 1 else { return nil }
        return categoryIDs.first
    }

    private func slotCategory(_ raw: String?) -> String {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if value.isEmpty { return "Other" }
        if value == "default" || value == "normal" || value == "nor" || value.hasPrefix("default ") { return "Default" }
        if value.contains("basic") { return "Basic" }
        if value.contains("elite") { return "Elite" }
        if value.contains("special") || value == "spe" { return "Special" }
        if value.contains("epic") { return "Epic" }
        if value.contains("collector") { return "Collector" }
        if value.contains("legend") { return "Legend" }
        if value.contains("starlight") { return "Starlight" }
        if value.contains("season") { return "Season" }
        if value.contains("zodiac") { return "Zodiac" }
        if value.contains("mythic") { return "Mythic" }
        if value.contains("anniversary") { return "Anniversary" }
        return "Other"
    }

    private func buildPackageEntries() -> [PackageCandidate] {
        let wantedHero = normalizedName(hero.name)
        var result: [PackageCandidate] = []

        // Keep every Juancho row for this hero, including image-only records.
        // A missing/retired URL remains visible with its download action disabled.
        let allEntries = REINJuanchoMasterKitCatalog.entries
        let tinEntries = allEntries.filter { $0.source.localizedCaseInsensitiveContains("tin0521/") }

        func key(_ value: String) -> String {
            normalizedName(value).filter { $0.isLetter || $0.isNumber }
        }

        for entry in allEntries
        where (entry.source.localizedCaseInsensitiveContains("missnapokita/masterkiter")
            || entry.source.localizedCaseInsensitiveContains("tin0521/"))
            && normalizedName(entry.hero) == wantedHero {
            let matchedTin: REINCommunityPackageCatalog.Entry? = {
                guard entry.url.isEmpty else { return nil }
                let exact = tinEntries.filter {
                    key($0.hero) == key(entry.hero)
                        && (key($0.skin) == key(entry.skin) || key($0.catalogSkinID ?? "") == key(entry.skin) || key($0.skin) == key(entry.catalogSkinID ?? ""))
                        && (entry.fromSkin == nil || $0.fromSkin == nil || key($0.fromSkin ?? "") == key(entry.fromSkin ?? ""))
                        && !$0.url.isEmpty
                }
                return exact.count == 1 ? exact[0] : nil
            }()
            let resolvedURL = entry.url.isEmpty ? (matchedTin?.url ?? "") : entry.url
            let resolvedLink = entry.linkURL ?? matchedTin?.linkURL ?? (resolvedURL.isEmpty ? nil : resolvedURL)
            let candidateURL = URL(string: resolvedURL)
            let sourceURL = resolvedLink.flatMap(URL.init(string:))
            let directZIP = candidateURL.flatMap { url -> URL? in
                guard url.scheme?.lowercased() == "https",
                      url.host != nil,
                      url.pathExtension.lowercased() == "zip" else { return nil }
                return url
            }
            let fileName = directZIP.map(decodedFileName) ?? "SOURCE LINK PENDING"
            let pair = pairMetadata(
                fromSkin: entry.fromSkin ?? matchedTin?.fromSkin,
                skin: entry.skin,
                fileName: fileName,
                heroName: hero.name
            )
            result.append(PackageCandidate(
                id: entry.id,
                fromSkin: pair.fromSkin,
                skin: entry.skin,
                source: matchedTin?.source ?? entry.source,
                url: directZIP,
                imageURL: (entry.imageURL ?? matchedTin?.imageURL).flatMap(URL.init(string:)),
                sourceURL: sourceURL,
                fileName: fileName,
                isDirect: directZIP != nil,
                catalogSkinID: entry.catalogSkinID ?? matchedTin?.catalogSkinID
            ))
        }

        var seen = Set<String>()
        return result
            .filter {
                let key = [
                    normalizedName(hero.name),
                    normalizedName($0.skin),
                    $0.url?.absoluteString.lowercased() ?? "no-direct-zip"
                ].joined(separator: "|")
                return seen.insert(key).inserted
            }
            .sorted {
                if $0.fromSkin != $1.fromSkin {
                    return ($0.fromSkin ?? "Other").localizedCaseInsensitiveCompare($1.fromSkin ?? "Other") == .orderedAscending
                }
                return $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
            }
    }

    private var packageEntries: [PackageCandidate] { packageSnapshot }

    private var filteredPackages: [PackageCandidate] {
        guard selectedSlot != "All" else { return packageSnapshot }
        return packageSnapshot.filter { slotCategory($0.fromSkin) == selectedSlot }
    }

    private func rebuildPackageSnapshot() {
        let built = buildPackageEntries()
        packageSnapshot = built
        var counts = ["All": built.count]
        for item in built {
            counts[slotCategory(item.fromSkin), default: 0] += 1
        }
        packageCountsBySlot = counts
        displayedPackageLimit = 40
    }

    private func artworkURL(for package: PackageCandidate) -> URL? {
        guard let imageURL = package.imageURL,
              imageURL.scheme?.lowercased() == "https",
              imageURL.host != nil else { return nil }
        return imageURL
    }

    private func downloadPackage(_ package: PackageCandidate) {
        guard downloadingPackageID == nil else { return }
        guard let packageURL = package.url ?? package.sourceURL,
              packageURL.scheme?.lowercased() == "https",
              packageURL.host != nil else {
            downloadError = "No source link is available for this package yet."
            return
        }

        downloadingPackageID = package.id
        downloadError = nil
        downloadStatus = nil
        downloadPackageResource(package, from: packageURL, resolveDownloadPage: true)
    }

    private func finishDownloadedPackage(_ destination: URL, package: PackageCandidate) {
        downloadingPackageID = nil
        lastDownloadedPackageID = package.id

        guard let sourceSlotID = sourceSkinID(for: package),
              let mappedScriptID = REINScriptSkinID.resolve(sourceID: sourceSlotID, offset: scriptOffset) else {
            downloadStatus = "Saved \(destination.lastPathComponent). The source Skin ID Slot is not uniquely verified, so no ID was guessed and auto-import was skipped."
            return
        }

        let importTitle = "\(hero.name) • \(package.pairLabel)"
        downloadStatus = "Verified Slot \(sourceSlotID) → +\(scriptOffset) = \(mappedScriptID). Opening Converter…"
        dismiss()
        onImportSkin(destination, importTitle, sourceSlotID, scriptOffset)
    }

    /// Downloads directly in-app. If the catalogue URL is a web page rather
    /// than a ZIP, inspect its links and automatically follow the first HTTPS
    /// ZIP target; never hand the user off to Safari or another browser.
    private func downloadPackageResource(
        _ package: PackageCandidate,
        from sourceURL: URL,
        resolveDownloadPage: Bool
    ) {
        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: sourceURL)
        } catch {
            downloadingPackageID = nil
            downloadError = "Download blocked: \(error.localizedDescription)"
            return
        }
        URLSession.shared.downloadTask(with: downloadRequest) { temporaryURL, response, error in
            func finish(_ message: String) {
                DispatchQueue.main.async {
                    downloadingPackageID = nil
                    downloadError = message
                }
            }

            guard error == nil else {
                finish("Download failed: \(error!.localizedDescription)")
                return
            }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                finish("Download failed: the source did not return a valid response.")
                return
            }

            do {
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()

                let isZIP = signature.count >= 2
                    && signature[signature.startIndex] == 0x50
                    && signature[signature.index(after: signature.startIndex)] == 0x4B

                if !isZIP {
                    guard resolveDownloadPage else {
                        throw NSError(domain: "REINDownload", code: 2, userInfo: [
                            NSLocalizedDescriptionKey: "The resolved source did not return a ZIP archive."
                        ])
                    }
                    let pageData = try Data(contentsOf: temporaryURL)
                    try? FileManager.default.removeItem(at: temporaryURL)
                    guard let zipURL = Self.firstZIPLink(in: pageData, relativeTo: response?.url ?? sourceURL) else {
                        throw NSError(domain: "REINDownload", code: 4, userInfo: [
                            NSLocalizedDescriptionKey: "The source page did not expose a direct ZIP link."
                        ])
                    }
                    self.downloadPackageResource(
                        package,
                        from: zipURL,
                        resolveDownloadPage: false
                    )
                    return
                }

                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let packageSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard packageSize > 0, packageSize <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINDownload", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded ZIP is empty or exceeds the 1 GiB safety limit."
                    ])
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

                let suggestedName = package.fileName == "SOURCE LINK PENDING"
                    ? "\(hero.name)-\(package.skin).zip"
                    : package.fileName
                let safeName = suggestedName
                    .replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: ":", with: "-")
                let baseName = safeName.lowercased().hasSuffix(".zip") ? safeName : "\(safeName).zip"
                let destination = folder.appendingPathComponent(baseName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    // Replace this package's stable filename with the newly validated ZIP.
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                guard FileManager.default.fileExists(atPath: destination.path),
                      (try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 0 else {
                    throw NSError(domain: "REINDownload", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded package could not be saved locally."
                    ])
                }

                DispatchQueue.main.async {
                    self.finishDownloadedPackage(destination, package: package)
                }
            } catch {
                try? FileManager.default.removeItem(at: temporaryURL)
                finish("Could not save package: \(error.localizedDescription)")
            }
        }.resume()
    }

    private static func firstZIPLink(in pageData: Data, relativeTo baseURL: URL) -> URL? {
        guard let html = String(data: pageData, encoding: .utf8) else { return nil }
        let pattern = #"(?i)href\s*=\s*["']([^"']+?\.zip(?:\?[^"']*)?)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)

        for match in regex.matches(in: html, range: range) {
            guard match.numberOfRanges > 1,
                  let valueRange = Range(match.range(at: 1), in: html) else { continue }
            let raw = String(html[valueRange])
            guard let url = URL(string: raw, relativeTo: baseURL)?.absoluteURL,
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            return url
        }
        return nil
    }

    private var websiteIDCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("PUBLIC GAME ID REFERENCES")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(accent)
                    Text("HERO ID • RONE ARENA")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.gray)
                    Text(websiteHeroID ?? "NOT FOUND")
                        .font(.system(size: 19, weight: .black, design: .monospaced))
                        .foregroundColor(websiteHeroID == nil ? .orange : .cyan)
                }
                Spacer()
                Button {
                    Task { await loadWebsiteIDs(forceRefresh: true) }
                } label: {
                    HStack(spacing: 5) {
                        if isRefreshingWebsiteIDs {
                            ProgressView().tint(.white).scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("SYNC IDS")
                    }
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(accent)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isRefreshingWebsiteIDs)
            }

            HStack {
                Text("MLBBDex exact skin-name matches")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.72))
                Spacer()
                Text("\(websiteSkinIDs.count) / \(skins.count)")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(websiteSkinIDs.isEmpty ? .orange : .cyan)
            }
            Text(websiteIDStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
            Text("Reference IDs only. These website numbers do NOT auto-fill Skin ID Slot or the +1000/+2000 script mapping.")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.orange.opacity(0.95))
                .fixedSize(horizontal: false, vertical: true)
            Text("Sources: Rone Arena API • MLBBDex • Mobile Legends Wiki (CC BY-SA)")
                .font(.system(size: 7, weight: .medium, design: .monospaced))
                .foregroundColor(.gray)
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.25), lineWidth: 1))
    }

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [accent.opacity(0.4), Color.black.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let bannerURL = hero.portraitURL ?? juanchoHeroArtworkURL(for: hero.name) {
                AsyncImage(url: bannerURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.crop.square").font(.system(size: 50)).foregroundColor(.white.opacity(0.7))
                    }
                }
            }
            LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 5) {
                Text(hero.name.uppercased())
                    .font(.system(size: 23, weight: .black))
                    .foregroundColor(.white)
                Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(accent)
            }
            .padding(16)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private func slotFilterButton(_ slot: String) -> some View {
        let count = packageCountsBySlot[slot] ?? 0
        return Button { selectedSlot = slot } label: {
            Text("\(slot.uppercased())  \(count)")
                .font(.system(size: 9, weight: .black))
                .foregroundColor(selectedSlot == slot ? .white : .gray)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(selectedSlot == slot ? accent : panel)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func packageCard(_ package: PackageCandidate) -> some View {
        let imageURL = artworkURL(for: package)
        let sourceSlotID = sourceSkinID(for: package)
        let mappedScriptID = REINScriptSkinID.resolve(sourceID: sourceSlotID, offset: scriptOffset)

        return Button {
            downloadPackage(package)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    LinearGradient(
                        colors: [accent.opacity(0.22), Color.black.opacity(0.88)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if let imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else {
                                Image(systemName: "photo")
                                    .font(.system(size: 25))
                                    .foregroundColor(.gray)
                            }
                        }
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 25))
                            .foregroundColor(.gray)
                    }
                }
                .frame(height: 145)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Text(package.pairLabel)
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                if let catalogSkinID = package.catalogSkinID, !catalogSkinID.isEmpty {
                    Text("TARGET SKIN ID: \(catalogSkinID)")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(accent)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    if let sourceSlotID {
                        Text("SLOT ID \(sourceSlotID)")
                            .foregroundColor(.green)
                        Text(mappedScriptID.map { "+\(scriptOffset) → \($0)" } ?? "SCRIPT ID UNVERIFIED")
                            .foregroundColor(mappedScriptID == nil ? .orange : accent)
                    } else {
                        Text("SLOT ID UNVERIFIED")
                            .foregroundColor(.orange)
                        Text("NO AUTO-IMPORT")
                            .foregroundColor(.orange)
                    }
                }
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

                Text(package.fileName)
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
                    .lineLimit(2)

                Label(
                    downloadingPackageID == package.id ? "DOWNLOADING…" :
                        (lastDownloadedPackageID == package.id ? "DOWNLOAD & IMPORT AGAIN" :
                            (mappedScriptID != nil
                                ? (package.isDirect ? "DOWNLOAD & IMPORT" : (package.sourceURL != nil ? "RESOLVE LINK & IMPORT" : "CHECK SOURCE LINKS"))
                                : (package.isDirect ? "DOWNLOAD ZIP • SLOT ID UNVERIFIED" : (package.sourceURL != nil ? "DOWNLOAD LINK • SLOT ID UNVERIFIED" : "CHECK SOURCE LINKS")))),
                    systemImage: lastDownloadedPackageID == package.id ? "checkmark.circle.fill" :
                        (package.isDirect ? "arrow.down.circle.fill" :
                            (package.sourceURL != nil ? "link" : "magnifyingglass"))
                )
                .font(.system(size: 9, weight: .black))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .background((package.isDirect || package.sourceURL != nil) ? accent : Color.gray.opacity(0.38))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .padding(9)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(
                RoundedRectangle(cornerRadius: 13)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(downloadingPackageID != nil || (!package.isDirect && package.sourceURL == nil))
    }

    var body: some View {
        let filtered = filteredPackages
        let displayedPackages = Array(filtered.prefix(displayedPackageLimit))
        let skinRows = sortedSkins
        return NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    heroBanner
                    websiteIDCard

                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(skins.count) OFFICIAL SKINS  •  \(skins.compactMap { $0.sourceSkinID }.count) ID RECORDS")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                        Text("\(packageEntries.filter { $0.isDirect }.count) DIRECT ZIP LINKS  •  \(packageEntries.count) SKIN PACKAGES")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(accent)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("SOURCE SKIN SLOT FILTER")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(skinSlots, id: \.self) { slot in
                                    slotFilterButton(slot)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("SCRIPT OFFSET MAPPING")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundColor(accent)
                        Picker("Script Offset", selection: $scriptOffset) {
                            Text("+1000").tag(1000)
                            Text("+2000").tag(2000)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .tint(accent)
                        Text("Only a uniquely verified source Skin ID Slot can auto-import. Unverified IDs are never guessed.")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.white.opacity(0.58))
                    }
                    .padding(12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    if isLoadingSkins {
                        HStack(spacing: 10) {
                            ProgressView().tint(accent)
                            Text("Loading verified hero Skin ID slots…")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.gray)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(18)
                    } else if let skinLoadError {
                        Text("Skin ID catalogue unavailable: \(skinLoadError)")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    }

                    if !skins.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("SKIN CATALOGUE • DOWNLOAD ONLY")
                                .font(.system(size: 10, weight: .black))
                                .foregroundColor(accent)
                            LazyVStack(spacing: 8) {
                                ForEach(skinRows) { skin in
                                HStack(spacing: 9) {
                                    if let imageURL = skin.imageURL {
                                        AsyncImage(url: imageURL) { phase in
                                            if let image = phase.image {
                                                image.resizable().scaledToFill()
                                            } else {
                                                Image(systemName: "photo").foregroundColor(.gray)
                                            }
                                        }
                                        .frame(width: 42, height: 42)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                    } else {
                                        Image(systemName: "photo")
                                            .frame(width: 42, height: 42)
                                            .foregroundColor(.gray)
                                            .background(panel)
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(skin.name)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Text(slotCategory(skin.type).uppercased())
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundColor(.gray)
                                        Text("WEBSITE SKIN ID: \(websiteSkinIDs[REINMLBBIDCatalog.nameKey(skin.name)] ?? "NO EXACT MATCH")")
                                            .font(.system(size: 8, weight: .black, design: .monospaced))
                                            .foregroundColor(websiteSkinIDs[REINMLBBIDCatalog.nameKey(skin.name)] == nil ? .orange : .cyan)
                                    }
                                    Spacer()
                                    Text(skin.sourceSkinID ?? "ID UNVERIFIED")
                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                        .foregroundColor(skin.sourceSkinID == nil ? .orange : .green)
                                }
                                .padding(8)
                                .background(panel)
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                                }
                            }
                        }
                    }

                    if let downloadStatus {
                        Text(downloadStatus)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.green)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.green.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }

                    if let downloadError {
                        Text(downloadError)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.red)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }

                    if filtered.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "tray")
                                .font(.system(size: 24))
                                .foregroundColor(.gray)
                            Text(selectedSlot == "All"
                                ? "No indexed ZIP packages for this hero."
                                : "No \(selectedSlot) source-slot packages for this hero.")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(displayedPackages) { package in
                                packageCard(package)
                            }
                        }
                        if displayedPackages.count < filtered.count {
                            Button {
                                displayedPackageLimit = min(displayedPackageLimit + 40, filtered.count)
                            } label: {
                                Text("LOAD MORE  •  SHOWING \\(displayedPackages.count) OF \\(filtered.count)")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundColor(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(red: 0.018, green: 0.012, blue: 0.038).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("CLOSE") { dismiss() }
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            rebuildPackageSnapshot()
            await loadSkinDetails()
            await loadWebsiteIDs()
        }
        .onChange(of: selectedSlot) { _ in
            displayedPackageLimit = 40
        }
    }

    @MainActor
    private func loadSkinDetails() async {
        guard skins.isEmpty else { return }
        isLoadingSkins = true
        skinLoadError = nil
        do {
            let loaded = try await REINJuanchoHeroCatalog.fetchSkinDetails(for: hero)
            skins = loaded
            sortedSkins = loaded.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }

            let heroKey = normalizedName(hero.name)
            var artworkByName: [String: URL] = [:]
            var artworkByTypeCandidates: [String: [URL]] = [:]
            for skin in loaded {
                guard let image = skin.imageURL else { continue }
                let nameKey = heroKey + "|" + normalizedName(skin.name)
                artworkByName[nameKey] = image
                let typeKey = heroKey + "|" + normalizedName(skin.type)
                if !normalizedName(skin.type).isEmpty {
                    artworkByTypeCandidates[typeKey, default: []].append(image)
                }
            }
            // A hero can have several skins of the same rarity. Use a rarity
            // fallback only when exactly one distinct image exists for it.
            var artworkByType: [String: URL] = [:]
            for (key, candidates) in artworkByTypeCandidates {
                let distinctURLs = Set(candidates.map { $0.absoluteString })
                if distinctURLs.count == 1, let image = candidates.first {
                    artworkByType[key] = image
                }
            }
            skinArtworkByName = artworkByName
            skinArtworkByType = artworkByType
            if loaded.isEmpty { skinLoadError = "No skin packages are listed for this hero." }
        } catch {
            skinLoadError = error.localizedDescription
        }
        isLoadingSkins = false
    }

    @MainActor
    private func loadWebsiteIDs(forceRefresh: Bool = false) async {
        guard !isRefreshingWebsiteIDs else { return }
        isRefreshingWebsiteIDs = true
        defer { isRefreshingWebsiteIDs = false }

        do {
            let metadata = try await REINMLBBIDCatalog.fetchMetadata(
                for: hero.slug,
                heroName: hero.name,
                localSkinNames: hero.skins.map(\.name),
                forceRefresh: forceRefresh
            )
            websiteHeroID = metadata.heroID
            websiteSkinIDs = metadata.skinIDs
            let heroStatus = metadata.heroID == nil ? "Hero ID not matched" : "Hero ID matched"
            let skinStatus = "\(metadata.skinIDs.count) exact skin-name matches"
            websiteIDStatus = "\(heroStatus) • \(skinStatus) • daily refresh; last-known cache retained offline"
        } catch {
            websiteIDStatus = "Public lookup unavailable: \(error.localizedDescription). Bundled skin packages remain available."
        }
    }
}
