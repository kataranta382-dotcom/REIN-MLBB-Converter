import SwiftUI

/// Juancho-inspired 3-column compact hero index. Skin detail requests are deferred per hero.
struct REINHeroBrowserView: View {
    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINLiveSkinCatalog.Hero?

    private let accent = Color(red: 0.96, green: 0.76, blue: 0.29)
    private let panel = Color(red: 0.045, green: 0.105, blue: 0.22)
    private let roles = ["All", "Fighter", "Mage", "Tank", "Support", "Marksman", "Assassin"]

    private var filteredHeroes: [REINLiveSkinCatalog.Hero] {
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
                    Text(isLoading ? "UPDATING HERO INDEX…" : "SELECT A HERO TO VIEW SKIN PACKAGES")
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
            .background(Color(red: 0.035, green: 0.055, blue: 0.085))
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
                    Text("Loading live heroes…")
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
                    Text("Could not load the live hero list")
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
                    Text("LIVE HERO DATA")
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
            REINHeroDetailSheet(hero: hero)
        }
    }

    @ViewBuilder
    private func heroPortrait(_ hero: REINLiveSkinCatalog.Hero) -> some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.25), panel],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let url = hero.portraitURL {
                AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill().frame(width: 96, height: 96)
                    case .empty:
                        ProgressView().tint(accent)
                    case .failure:
                        fallbackHeroPortrait(hero)
                    @unknown default:
                        fallbackHeroPortrait(hero)
                    }
                }
            } else {
                fallbackHeroPortrait(hero)
            }
        }
        .frame(width: 96, height: 96)
        .clipped()
    }

    @ViewBuilder
    private func fallbackHeroPortrait(_ hero: REINLiveSkinCatalog.Hero) -> some View {
        if let skinArtwork = hero.skins.compactMap(\.imageURL).first {
            AsyncImage(url: skinArtwork) { phase in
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
                let loaded = try await REINLiveSkinCatalog.fetchHeroes()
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


/// Per-hero package browser. Cards display the true source-slot → target-skin pair.
private struct REINHeroDetailSheet: View {
    let hero: REINLiveSkinCatalog.Hero
    @Environment(\.dismiss) private var dismiss
    @State private var downloadingPackageID: String?
    @State private var downloadError: String?
    @State private var skins: [REINLiveSkinCatalog.Skin] = []
    @State private var sortedSkins: [REINLiveSkinCatalog.Skin] = []
    @State private var packageSnapshot: [PackageCandidate] = []
    @State private var packageCountsBySlot: [String: Int] = [:]
    @State private var verifiedSkinIDsByName: [String: String] = [:]
    @State private var skinArtworkByName: [String: URL] = [:]
    @State private var skinArtworkByType: [String: URL] = [:]
    @State private var displayedPackageLimit = 40
    @State private var isLoadingSkins = true
    @State private var skinLoadError: String?
    @State private var selectedSlot = "All"
    @State private var lastDownloadedPackageID: String?
    @State private var downloadStatus: String?

    private let accent = Color(red: 0.96, green: 0.76, blue: 0.29)
    private let panel = Color(red: 0.045, green: 0.105, blue: 0.22)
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
        let url: URL
        let imageURL: URL?
        let fileName: String
        let isDirect: Bool

        var pairLabel: String {
            guard let fromSkin, !fromSkin.isEmpty else { return "UNSPECIFIED → \(skin)" }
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
        if let fromSkin {
            let value = fromSkin.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                return (value, skin.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }

        for raw in [skin, fileName] {
            let readable = raw.removingPercentEncoding ?? raw
            let spaced = readable
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .replacingOccurrences(of: ".zip", with: "", options: .caseInsensitive)
            guard let range = spaced.range(of: " to ", options: .caseInsensitive) else { continue }
            var sourceSlot = String(spaced[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let targetSkin = String(spaced[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            let heroTokens = normalizedName(heroName).split(whereSeparator: { $0.isWhitespace })
            let sourceTokens = normalizedName(sourceSlot).split(whereSeparator: { $0.isWhitespace })
            if !heroTokens.isEmpty,
               sourceTokens.count > heroTokens.count,
               Array(sourceTokens.prefix(heroTokens.count)).elementsEqual(heroTokens) {
                let originalTokens = sourceSlot.split(whereSeparator: { $0.isWhitespace })
                sourceSlot = originalTokens.dropFirst(heroTokens.count).joined(separator: " ")
            }
            if !sourceSlot.isEmpty && !targetSkin.isEmpty {
                return (sourceSlot, targetSkin)
            }
        }
        return (nil, skin.trimmingCharacters(in: .whitespacesAndNewlines))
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

        for entry in REINSkinCatalogData.entries where normalizedName(entry.hero) == wantedHero {
            guard let url = URL(string: entry.url),
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            let fileName = decodedFileName(url)
            let pair = pairMetadata(fromSkin: entry.fromSkin, skin: entry.skin, fileName: fileName, heroName: hero.name)
            result.append(PackageCandidate(
                id: entry.id,
                fromSkin: pair.fromSkin,
                skin: pair.skin,
                source: entry.source,
                url: url,
                imageURL: entry.imageURL.flatMap { URL(string: $0) },
                fileName: fileName,
                isDirect: url.pathExtension.lowercased() == "zip"
            ))
        }

        for entry in REINCommunityPackageCatalog.entries
        where ["Custom Skins", "Vulcan Skins"].contains(entry.category)
            && normalizedName(entry.hero) == wantedHero {
            guard let url = URL(string: entry.url),
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            let fileName = decodedFileName(url)
            let pair = pairMetadata(fromSkin: nil, skin: entry.skin, fileName: fileName, heroName: hero.name)
            result.append(PackageCandidate(
                id: entry.id,
                fromSkin: pair.fromSkin,
                skin: pair.skin,
                source: entry.source,
                url: url,
                imageURL: entry.imageURL.flatMap { URL(string: $0) },
                fileName: fileName,
                isDirect: url.pathExtension.lowercased() == "zip"
            ))
        }

        for entry in REINMissnapokitaCatalog.entries
        where ["Skins", "Skin Upgrades", "Anime Skins", "Custom Skins", "Vulcan Skins"].contains(entry.category)
            && normalizedName(entry.hero) == wantedHero {
            guard let url = entry.url,
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            let fileName = decodedFileName(url)
            let pair = pairMetadata(fromSkin: entry.fromSkin, skin: entry.skin, fileName: fileName, heroName: hero.name)
            result.append(PackageCandidate(
                id: entry.id.uuidString,
                fromSkin: pair.fromSkin,
                skin: pair.skin,
                source: entry.source,
                url: url,
                imageURL: entry.imageURL,
                fileName: fileName,
                isDirect: url.pathExtension.lowercased() == "zip"
            ))
        }

        for entry in REINMissnapokitaRepositoryCatalog.entries
        where ["Skins", "Skin Upgrades", "Anime Skins", "Custom Skins", "Vulcan Skins"].contains(entry.category)
            && normalizedName(entry.hero) == wantedHero {
            guard let url = entry.url,
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            let fileName = decodedFileName(url)
            let pair = pairMetadata(fromSkin: entry.fromSkin, skin: entry.skin, fileName: fileName, heroName: hero.name)
            result.append(PackageCandidate(
                id: entry.id.uuidString,
                fromSkin: pair.fromSkin,
                skin: pair.skin,
                source: entry.source,
                url: url,
                imageURL: entry.imageURL,
                fileName: fileName,
                isDirect: url.pathExtension.lowercased() == "zip"
            ))
        }

        var seen = Set<String>()
        return result
            .filter { seen.insert($0.url.absoluteString.lowercased()).inserted }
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

    /// Display-only reference; it never populates Converter or SSkinScale.
    /// A rarity label such as Basic/Epic cannot identify one unique game Skin ID.
    private func referenceSkinID(for package: PackageCandidate) -> String? {
        guard let fromSkin = package.fromSkin,
              !fromSkin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let wanted = normalizedName(fromSkin)
        return verifiedSkinIDsByName[wanted]
    }

    private func artworkURL(for package: PackageCandidate) -> URL? {
        // For replacement packages the image must depict the TARGET skin.
        // Several source ZIP indexes attach a base/source thumbnail to every
        // upgrade row, so never let that image override the exact live target art.
        if let targetArtwork = skinArtworkByName[normalizedName(package.skin)] {
            return targetArtwork
        }
        if let targetTierArtwork = skinArtworkByType[normalizedName(package.skin)] {
            return targetTierArtwork
        }

        // A source-provided thumbnail is the next-best option for custom skins
        // that do not exist in the official live skin catalogue.
        if let imageURL = package.imageURL,
           imageURL.scheme?.lowercased() == "https",
           imageURL.host != nil {
            return imageURL
        }

        // Never display the original-slot image as if it were the replacement.
        return hero.portraitURL
    }

    private func downloadPackage(_ package: PackageCandidate) {
        guard downloadingPackageID == nil else { return }
        guard package.isDirect, package.url.pathExtension.lowercased() == "zip" else {
            downloadError = "This entry is a download page, not a direct ZIP. Open it to get the package first."
            return
        }

        downloadingPackageID = package.id
        downloadError = nil
        downloadStatus = nil
        URLSession.shared.downloadTask(with: package.url) { temporaryURL, response, error in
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
                finish("Download failed: the server did not return a valid package.")
                return
            }

            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let packageSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard packageSize > 0, packageSize <= 512 * 1024 * 1024 else {
                    throw NSError(domain: "REINDownload", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded ZIP is empty or exceeds the 512 MiB import safety limit."
                    ])
                }

                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINDownload", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "The link did not return a ZIP archive."
                    ])
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

                let safeName = package.fileName
                    .replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: ":", with: "-")
                let baseName = safeName.lowercased().hasSuffix(".zip") ? safeName : "\(safeName).zip"
                let baseDestination = folder.appendingPathComponent(baseName)
                var destination = baseDestination
                if FileManager.default.fileExists(atPath: destination.path) {
                    let stem = baseDestination.deletingPathExtension().lastPathComponent
                    var suffix = 2
                    repeat {
                        destination = folder.appendingPathComponent("\(stem)-\(suffix).zip")
                        suffix += 1
                    } while FileManager.default.fileExists(atPath: destination.path)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                guard FileManager.default.fileExists(atPath: destination.path),
                      (try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 0 else {
                    throw NSError(domain: "REINDownload", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded package could not be saved locally."
                    ])
                }

                DispatchQueue.main.async {
                    downloadingPackageID = nil
                    lastDownloadedPackageID = package.id
                    downloadStatus = "Saved ZIP only: Documents/REINDownloads/\(destination.lastPathComponent). No import or conversion was started."
                }
            } catch {
                finish("Could not save package: \(error.localizedDescription)")
            }
        }.resume()
    }

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [accent.opacity(0.4), Color.black.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let bannerURL = hero.portraitURL {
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
        let referenceID = referenceSkinID(for: package)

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

                Text("SOURCE: \(package.source)")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
                    .lineLimit(2)

                Text("REFERENCE SKIN ID: \(referenceID ?? "MANUAL ENTRY REQUIRED")")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(referenceID == nil ? .orange : .green)
                    .lineLimit(2)

                Label(
                    downloadingPackageID == package.id ? "DOWNLOADING…" :
                        (lastDownloadedPackageID == package.id ? "DOWNLOADED • DOWNLOAD AGAIN" : "DOWNLOAD ZIP"),
                    systemImage: lastDownloadedPackageID == package.id ? "checkmark.circle.fill" : "arrow.down.circle.fill"
                )
                .font(.system(size: 9, weight: .black))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .background(accent)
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
        .disabled(downloadingPackageID != nil)
    }

    var body: some View {
        let filtered = filteredPackages
        let displayedPackages = Array(filtered.prefix(displayedPackageLimit))
        let skinRows = sortedSkins
        return NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    heroBanner

                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(skins.count) OFFICIAL SKINS  •  \(skins.compactMap { $0.sourceSkinID }.count) ID RECORDS")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                        Text("\(packageEntries.count) AVAILABLE ZIP PACKAGES  •  \(filtered.count) SHOWN")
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
                            Text("OFFICIAL SKIN ID REFERENCE • DISPLAY ONLY")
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
            let loaded = try await REINLiveSkinCatalog.fetchSkinDetails(for: hero)
            skins = loaded
            sortedSkins = loaded.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }

            var idsByName: [String: Set<String>] = [:]
            var artworkByName: [String: URL] = [:]
            var artworkByType: [String: URL] = [:]
            for skin in loaded {
                let key = normalizedName(skin.name)
                if let id = skin.sourceSkinID {
                    idsByName[key, default: []].insert(id)
                }
                if let image = skin.imageURL {
                    artworkByName[key] = image
                    let typeKey = normalizedName(skin.type)
                    if !typeKey.isEmpty, artworkByType[typeKey] == nil {
                        artworkByType[typeKey] = image
                    }
                }
            }
            verifiedSkinIDsByName = idsByName.compactMapValues { ids in
                ids.count == 1 ? ids.first : nil
            }
            skinArtworkByName = artworkByName
            skinArtworkByType = artworkByType

            if loaded.isEmpty { skinLoadError = "No verified numeric Skin ID slots were returned for this hero." }
        } catch {
            skinLoadError = error.localizedDescription
        }
        isLoadingSkins = false
    }
}
