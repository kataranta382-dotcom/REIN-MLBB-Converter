import SwiftUI

/// MLBBDex-backed hero browser using the current public hero records:
/// portrait, role, lane and complete skin count come from one data source.
struct REINHeroBrowserView: View {
    let onSelectSkin: (URL, String, String?, Int) -> Void
    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINLiveSkinCatalog.Hero?
    @State private var downloadedPackageURL: URL?
    @State private var downloadedPackageTitle = ""

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)
    private let roles = ["All", "Tank", "Fighter", "Assassin", "Mage", "Marksman", "Support", "Other"]

    private var filteredHeroes: [REINLiveSkinCatalog.Hero] {
        heroes.filter { hero in
            let roleTokens = hero.role.split(whereSeparator: { $0.isWhitespace || $0 == "/" })
            let roleMatch = selectedRole == "All" || roleTokens.contains { String($0).localizedCaseInsensitiveCompare(selectedRole) == .orderedSame }
            let queryMatch = searchText.isEmpty
                || hero.name.localizedCaseInsensitiveContains(searchText)
            return roleMatch && queryMatch
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HEROES", systemImage: "person.3.fill")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(filteredHeroes.count) / \(heroes.count)")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.72))
            }

            Text("Choose a hero and tap a direct ZIP package to download and import it into Converter. The verified source Skin ID is passed to SSkinScale.")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            if let downloadedPackageURL {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("PACKAGE IMPORTED")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                        Text(downloadedPackageTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                    }
                    Spacer()
                    Label("IMPORTED", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.green)
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search heroes", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 11))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(roles, id: \.self) { role in
                        Button { selectedRole = role } label: {
                            Text(role.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedRole == role ? .white : .gray)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(selectedRole == role ? accent : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if isLoading && heroes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().tint(accent)
                    Text("Loading live heroes…")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(28)
            } else if let loadError, heroes.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("Could not load the live hero list")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text(loadError)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                    Button("RETRY") { loadHeroes() }
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(accent)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            } else if filteredHeroes.isEmpty {
                Text("No heroes match your search.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredHeroes) { hero in
                        Button { selectedHero = hero } label: {
                            HStack(spacing: 12) {
                                heroPortrait(hero)
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hero.name)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(accent)
                                        .lineLimit(1)
                                    Text("\(hero.skins.count) SKINS")
                                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.gray)
                                }

                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.gray)
                            }
                            .padding(10)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !heroes.isEmpty {
                HStack {
                    Text("LIVE HERO DATA")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.gray)
                    Spacer()
                    Button {
                        loadHeroes()
                    } label: {
                        Label("REFRESH", systemImage: "arrow.clockwise")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading)
                }
            }
        }
        .onAppear {
            if heroes.isEmpty { loadHeroes() }
        }
        .sheet(item: $selectedHero) { hero in
            REINHeroDetailSheet(hero: hero) { url, title, skinID, offset in
                downloadedPackageURL = url
                downloadedPackageTitle = title
                onSelectSkin(url, title, skinID, offset)
            }
        }
    }

    @ViewBuilder
    private func heroPortrait(_ hero: REINLiveSkinCatalog.Hero) -> some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.35), Color.black.opacity(0.9)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let url = hero.portraitURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.crop.square")
                            .font(.system(size: 25))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            } else {
                Image(systemName: "person.crop.square")
                    .font(.system(size: 25))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .clipped()
    }

    private func loadHeroes() {
        guard !isLoading else { return }
        isLoading = true
        loadError = nil
        Task {
            do {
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
    let onSelectSkin: (URL, String, String?, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var downloadingPackageID: String?
    @State private var downloadError: String?
    @State private var skins: [REINLiveSkinCatalog.Skin] = []
    @State private var isLoadingSkins = true
    @State private var skinLoadError: String?
    @State private var selectedSlot = "All"
    @State private var selectedScriptOffset = 1000

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)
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

    private var packageEntries: [PackageCandidate] {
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

    private var filteredPackages: [PackageCandidate] {
        guard selectedSlot != "All" else { return packageEntries }
        return packageEntries.filter { slotCategory($0.fromSkin) == selectedSlot }
    }

    private func verifiedSlotID(for package: PackageCandidate) -> String? {
        func uniqueSourceID(_ values: [String?]) -> String? {
            let ids = Array(Set(values.compactMap { value -> String? in
                guard let value else { return nil }
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }))
            return ids.count == 1 ? ids[0] : nil
        }

        guard let fromSkin = package.fromSkin,
              !fromSkin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            // If the package identifies only its hero, accept a source ID only
            // when the live hero catalogue exposes exactly one distinct ID.
            // Never guess Default or select an arbitrary Basic/Elite/Epic slot.
            return uniqueSourceID(skins.map { $0.sourceSkinID })
        }

        let wanted = normalizedName(fromSkin)
        let exactMatches = skins.filter {
            normalizedName($0.name) == wanted && $0.sourceSkinID != nil
        }
        if let exactID = uniqueSourceID(exactMatches.map { $0.sourceSkinID }) {
            return exactID
        }

        let categoryMatches = skins.filter {
            slotCategory($0.type) == slotCategory(fromSkin) && $0.sourceSkinID != nil
        }
        return uniqueSourceID(categoryMatches.map { $0.sourceSkinID })
    }

    private func artworkURL(for package: PackageCandidate) -> URL? {
        if let imageURL = package.imageURL { return imageURL }
        let wanted = normalizedName(package.skin)
        if let exact = skins.first(where: { normalizedName($0.name) == wanted }),
           let imageURL = exact.imageURL {
            return imageURL
        }
        // Never substitute the hero portrait for a different skin's artwork.
        return nil
    }

    private func downloadPackage(_ package: PackageCandidate) {
        guard downloadingPackageID == nil else { return }
        guard package.isDirect, package.url.pathExtension.lowercased() == "zip" else {
            downloadError = "This entry is a download page, not a direct ZIP. Open it to get the package first."
            return
        }

        downloadingPackageID = package.id
        downloadError = nil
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

                let title = "\(hero.name) • \(package.pairLabel)"
                let sourceSlotID = verifiedSlotID(for: package)
                let scriptOffset = selectedScriptOffset
                DispatchQueue.main.async {
                    downloadingPackageID = nil
                    dismiss()
                    // Let the detail sheet finish dismissing before the parent
                    // switches tabs and starts the Python converter.
                    DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(350)) {
                        onSelectSkin(destination, title, sourceSlotID, scriptOffset)
                    }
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
        Button { selectedSlot = slot } label: {
            Text(slot.uppercased())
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
        let baseID = verifiedSlotID(for: package)
        let offsetSummary = baseID.flatMap { rawID -> String? in
            guard let value = Int(rawID), value > 0, value <= Int.max - 2000 else { return nil }
            return "+1000: \(value + 1000) • +2000: \(value + 2000)"
        }
        return Button {
            downloadPackage(package)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    LinearGradient(colors: [accent.opacity(0.22), Color.black.opacity(0.88)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else {
                                Image(systemName: "photo").font(.system(size: 25)).foregroundColor(.gray)
                            }
                        }
                    } else {
                        Image(systemName: "photo").font(.system(size: 25)).foregroundColor(.gray)
                    }
                }
                .frame(height: 145)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Text(package.pairLabel)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(height: 32, alignment: .topLeading)

                Text("SKIN SLOT: \(package.fromSkin ?? "UNSPECIFIED")")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(accent)
                    .lineLimit(1)

                Text(package.fileName)
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(2)
                    .frame(height: 25, alignment: .topLeading)

                Text("SOURCE: \(package.source)")
                    .font(.system(size: 7, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
                    .lineLimit(1)

                Text(baseID.map { "ID SLOT: \($0)" } ?? "ID SLOT: AUTO-DETECT ON IMPORT")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(baseID == nil ? .orange : .green)
                    .lineLimit(1)

                Text(offsetSummary.map { "SCRIPT IDs  \($0)" } ?? "SCRIPT IDs: DETECT AFTER IMPORT")
                    .font(.system(size: 7, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(2)

                Label(
                    downloadingPackageID == package.id
                        ? "DOWNLOADING…"
                        : "DOWNLOAD & IMPORT",
                    systemImage: "arrow.down.circle.fill"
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
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(downloadingPackageID != nil)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    heroBanner

                    HStack {
                        Label("\(filteredPackages.count) DOWNLOADABLE ITEMS", systemImage: "square.grid.2x2.fill")
                        Spacer()
                        Text("LIVE HERO DATA")
                    }
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.gray)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("SKIN SLOT")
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
                        Text("SCRIPT ID OFFSET")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                        Picker("Script ID Offset", selection: $selectedScriptOffset) {
                            Text("+1000").tag(1000)
                            Text("+2000").tag(2000)
                        }
                        .pickerStyle(.segmented)
                        .tint(accent)
                        .disabled(downloadingPackageID != nil)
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

                    if let downloadError {
                        Text(downloadError)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.red)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }

                    if filteredPackages.isEmpty {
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
                            ForEach(filteredPackages) { package in
                                packageCard(package)
                            }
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
        .task { await loadSkinDetails() }
    }

    @MainActor
    private func loadSkinDetails() async {
        guard skins.isEmpty else { return }
        isLoadingSkins = true
        skinLoadError = nil
        do {
            let loaded = try await REINLiveSkinCatalog.fetchSkinDetails(for: hero)
            skins = loaded
            if loaded.isEmpty { skinLoadError = "No verified numeric Skin ID slots were returned for this hero." }
        } catch {
            skinLoadError = error.localizedDescription
        }
        isLoadingSkins = false
    }
}
