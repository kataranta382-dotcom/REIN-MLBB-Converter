import SwiftUI
import ZIPFoundation

private struct REINUpgradeTarget: Decodable, Identifiable {
    let id: String
    let name: String
    let image: String?
    let script: String?
    let type: String?
    let enabled: Bool?
    let skin_tags: [String]?
}

private struct REINUpgradeBase: Decodable, Identifiable {
    let id: String
    let hero: String
    let base_name: String
    let base_image: String?
    let backup_script: String?
    let enabled: Bool?
    let targets: [REINUpgradeTarget]
    let skin_tags: [String]?

    var displayImage: URL? { Self.safeURL(base_image) }

    static func safeURL(_ raw: String?) -> URL? {
        guard let raw, let parts = URLComponents(string: raw),
              parts.scheme?.lowercased() == "https",
              parts.host != nil else { return nil }
        return parts.url
    }
}

private struct REINUpgradeCatalogFile: Decodable {
    let version: Int?
    let type: String?
    let skin_upgrades: [REINUpgradeBase]
}

private struct REINBackupSkinTag: Decodable {
    let id: String?
    let name: String?
}

private struct REINBackupSkin: Decodable {
    let skin_name: String?
    let script: String?
    let tags: [REINBackupSkinTag]?
}

private struct REINBackupHero: Decodable {
    let name: String
    let skins: [REINBackupSkin]?
}

private struct REINSkinCatalogFile: Decodable {
    let heroes: [REINBackupHero]
}

struct REINUpgradeSkinsView: View {
    private struct HeroGroup: Identifiable {
        let hero: String
        let items: [REINUpgradeBase]
        var id: String { hero }
    }

    let onReplacementReady: (URL, URL, String, String) -> Void

    @State private var searchText = ""
    @State private var selectedBase: REINUpgradeBase?
    @State private var isDownloading = false
    @State private var downloadingID: String?
    @State private var downloadedName: String?
    @State private var statusMessage = ""
    @State private var errorMessage: String?

    private let red = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private static let catalogEntries: [REINUpgradeBase] = {
        guard let url = Bundle.main.url(forResource: "skin_upgrades", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(REINUpgradeCatalogFile.self, from: data),
              catalog.type == "skin_upgrades" else { return [] }
        return catalog.skin_upgrades.filter { $0.enabled != false }.map { base in
            // Some source exports repeat a target ID when a newer package URL
            // replaces an older one. Keep the first card position and latest
            // metadata so SwiftUI receives stable, unique ForEach identities.
            var orderedIDs: [String] = []
            var latestByID: [String: REINUpgradeTarget] = [:]
            for target in base.targets {
                if latestByID[target.id] == nil {
                    orderedIDs.append(target.id)
                }
                latestByID[target.id] = target
            }
            let targets = orderedIDs.compactMap { latestByID[$0] }
            return REINUpgradeBase(
                id: base.id,
                hero: base.hero,
                base_name: base.base_name,
                base_image: base.base_image,
                backup_script: base.backup_script,
                enabled: base.enabled,
                targets: targets,
                skin_tags: base.skin_tags
            )
        }
    }()

    /// Fallback backup ZIPs are read from skins.json, matching BeastHub's
    /// own backup lookup when a skin_upgrades entry has no usable backup_script.
    private static let backupScriptsByHero: [String: String] = {
        guard let url = Bundle.main.url(forResource: "skins", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(REINSkinCatalogFile.self, from: data) else { return [:] }

        var result: [String: String] = [:]
        for hero in catalog.heroes {
            guard let candidates = hero.skins else { continue }
            let backup = candidates.first { skin in
                let isBackupName = skin.skin_name?.trimmingCharacters(in: .whitespacesAndNewlines)
                    .localizedCaseInsensitiveCompare("Backup") == .orderedSame
                let isBackupTag = (skin.tags ?? []).contains { tag in
                    [tag.id, tag.name].compactMap { $0 }.contains {
                        Self.normalize($0) == "backup"
                    }
                }
                return isBackupName || isBackupTag
            }
            guard let script = backup?.script, Self.packageURL(script) != nil else { continue }
            result[Self.normalize(hero.name)] = script
        }
        return result
    }()

    private static func normalize(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func basePackageURL(for base: REINUpgradeBase) -> URL? {
        packageURL(base.backup_script) ?? packageURL(backupScriptsByHero[normalize(base.hero)])
    }

    private static func isUpgradeTarget(_ target: REINUpgradeTarget) -> Bool {
        target.enabled != false && target.type != "backup"
    }

    private var bases: [REINUpgradeBase] {
        Self.catalogEntries.filter { base in
            base.enabled != false && base.targets.contains { Self.isUpgradeTarget($0) }
        }
    }

    private var filteredGroups: [HeroGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = bases.filter {
            query.isEmpty || $0.hero.localizedCaseInsensitiveContains(query)
                || $0.base_name.localizedCaseInsensitiveContains(query)
                || $0.targets.contains {
                    Self.isUpgradeTarget($0) && $0.name.localizedCaseInsensitiveContains(query)
                }
        }
        let grouped = Dictionary(grouping: filtered, by: \.hero)
        return grouped.keys.sorted().map { HeroGroup(hero: $0, items: grouped[$0] ?? []) }
    }

    private var targetCount: Int {
        bases.reduce(0) { $0 + $1.targets.filter { Self.isUpgradeTarget($0) }.count }
    }
    private var downloadableCount: Int {
        bases.reduce(0) { total, base in
            guard Self.basePackageURL(for: base) != nil else { return total }
            return total + base.targets.filter {
                Self.isUpgradeTarget($0) && Self.packageURL($0.script) != nil
            }.count
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 5) {
                Text("UPGRADE SKINS")
                    .font(.system(size: 25, weight: .black))
                    .foregroundColor(red)
                Text("Pumili ng hero at original skin, pagkatapos pumili ng replacement target.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
            }

            HStack(spacing: 6) {
                stat("\(Set(bases.map { $0.hero }).count)", label: "HEROES")
                stat("\(bases.count)", label: "SOURCE")
                stat("\(targetCount)", label: "TARGETS")
                stat("\(downloadableCount)", label: "ZIP PAIRS")
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero or skin...", text: $searchText)
                    .font(.system(size: 12, weight: .medium))
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            if bases.isEmpty {
                Text("Hindi mabasa ang bundled skin_upgrades.json catalog.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.orange)
                    .padding(14)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if filteredGroups.isEmpty {
                Text("Walang tugmang hero o skin.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                    .padding(.vertical, 20)
            } else {
                LazyVStack(alignment: .leading, spacing: 19) {
                    ForEach(filteredGroups) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 9) {
                                Text(group.hero.uppercased())
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundColor(.white)
                                Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1)
                                Text("\(group.items.count)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(.gray)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 10) {
                                    ForEach(group.items) { base in
                                        Button {
                                            selectedBase = base
                                        } label: {
                                            VStack(alignment: .leading, spacing: 6) {
                                                skinArtwork(base.displayImage, hero: base.hero, skin: base.base_name, dimension: 136)
                                                    .frame(width: 136, height: 174)
                                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                                Text(base.base_name)
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundColor(.white)
                                                    .lineLimit(2)
                                                    .frame(width: 136, alignment: .leading)
                                                Text("\(base.targets.filter { Self.isUpgradeTarget($0) }.count) upgrade options")
                                                    .font(.system(size: 8, weight: .medium))
                                                    .foregroundColor(.gray)
                                                    .frame(width: 136, alignment: .leading)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if let downloadedName {
                VStack(alignment: .leading, spacing: 8) {
                    Label("PACKAGE SAVED", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.green)
                    Text(downloadedName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text("The base backup and selected upgrade package are prepared together. The replacement screen will open with both files selected.")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.65))
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }
        }
        .sheet(item: $selectedBase) { base in
            upgradeSheet(base)
                .preferredColorScheme(.dark)
        }
        .alert("Upgrade Package", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func stat(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(size: 17, weight: .black, design: .rounded)).foregroundColor(.white)
            Text(label).font(.system(size: 7, weight: .black)).foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func skinArtwork(_ url: URL?, hero: String, skin: String, dimension: CGFloat) -> some View {
        let candidates = ([url?.absoluteString].compactMap { $0 }) + NIXArtworkCatalog.shared.candidates(forHero: hero, skin: skin)
        return NIXArtworkThumbnail(
            candidates: candidates,
            title: skin,
            category: "Skin Upgrade",
            dimension: dimension
        )
    }

    private var artworkFallback: some View {
        ZStack {
            LinearGradient(colors: [panel, Color.black], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "person.crop.square").font(.system(size: 35)).foregroundColor(.gray)
        }
    }

    private func upgradeSheet(_ base: REINUpgradeBase) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Capsule().fill(Color.white.opacity(0.35)).frame(width: 42, height: 5).frame(maxWidth: .infinity)
            Text("\(base.hero) UPGRADE SKINS")
                .font(.system(size: 21, weight: .black))
                .foregroundColor(.white)
            HStack(spacing: 10) {
                VStack(spacing: 5) {
                    skinArtwork(base.displayImage, hero: base.hero, skin: base.base_name, dimension: 136).frame(width: 112, height: 145).clipShape(RoundedRectangle(cornerRadius: 9))
                    Text(base.base_name).font(.system(size: 9, weight: .bold)).foregroundColor(.white).lineLimit(2)
                    Text("SOURCE SKIN").font(.system(size: 7, weight: .black)).foregroundColor(.gray)
                }
                Image(systemName: "arrow.right").font(.system(size: 27, weight: .bold)).foregroundColor(red)
                Text("Pumili ng replacement").font(.system(size: 10, weight: .semibold)).foregroundColor(.gray)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(base.targets.filter { Self.isUpgradeTarget($0) }) { target in
                        let baseURL = Self.basePackageURL(for: base)
                        let donorURL = Self.packageURL(target.script)
                        let hasPackagePair = baseURL != nil && donorURL != nil && baseURL != donorURL
                        Button {
                            guard !isDownloading else { return }
                            guard hasPackagePair else {
                                errorMessage = "Hindi kumpleto ang package pair para sa \(target.name). Kailangan ang source backup ZIP at replacement ZIP."
                                return
                            }
                            Task { await download(target, base: base) }
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                skinArtwork(REINUpgradeBase.safeURL(target.image), hero: base.hero, skin: target.name, dimension: 135)
                                    .frame(height: 135)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(alignment: .topTrailing) {
                                        if !hasPackagePair {
                                            Text("PREVIEW")
                                                .font(.system(size: 6, weight: .black))
                                                .padding(4)
                                                .background(Color.black.opacity(0.75))
                                                .clipShape(Capsule())
                                                .padding(4)
                                        }
                                    }
                                Text(target.name)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(2)
                                Text((target.skin_tags ?? []).joined(separator: " • ").uppercased().isEmpty ? (target.type ?? "UPGRADE").uppercased() : (target.skin_tags ?? []).joined(separator: " • ").uppercased())
                                    .font(.system(size: 7, weight: .bold))
                                    .foregroundColor(red)
                                    .lineLimit(1)
                                if downloadingID == target.id {
                                    ProgressView().tint(red)
                                } else {
                                    Label(hasPackagePair ? "PREPARE REPLACEMENT" : "NO ZIP PAIR", systemImage: hasPackagePair ? "arrow.down.circle" : "eye")
                                        .font(.system(size: 7, weight: .black))
                                        .foregroundColor(hasPackagePair ? .white : .gray)
                                }
                            }
                            .padding(7)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(isDownloading || !hasPackagePair)
                        .opacity(hasPackagePair ? 1 : 0.72)
                    }
                }
            }
            if isDownloading {
                Text("Downloading package…").font(.system(size: 10, weight: .semibold)).foregroundColor(.gray)
            }
        }
        .padding(15)
        .background(Color.black.ignoresSafeArea())
    }

    private static func packageURL(_ raw: String?) -> URL? {
        guard let raw, var parts = URLComponents(string: raw),
              parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty else { return nil }
        if host.lowercased() == "github.com" {
            let path = parts.path.split(separator: "/").map(String.init)
            if path.count >= 5, path[2] == "blob" {
                parts.host = "raw.githubusercontent.com"
                parts.path = "/" + ([path[0], path[1]] + Array(path.dropFirst(3))).joined(separator: "/")
            }
        }
        guard let url = parts.url else { return nil }
        let ext = URL(fileURLWithPath: url.path).pathExtension.lowercased()
        return ext == "zip" ? url : nil
    }

    private func downloadArchive(from url: URL, folder: URL, fileName: String) async throws -> URL {
        let (temporaryURL, response) = try await URLSession.shared.download(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "REINUpgradeDownload",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Download server returned HTTP \(http.statusCode)."]
            )
        }

        let values = try temporaryURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize,
              size > 4, size <= 1024 * 1024 * 1024 else {
            throw NSError(
                domain: "REINUpgradeDownload",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Downloaded package is empty, invalid, or larger than the 1 GB safety limit."]
            )
        }

        let handle = try FileHandle(forReadingFrom: temporaryURL)
        defer { try? handle.close() }
        let signature = try handle.read(upToCount: 4) ?? Data()
        guard signature.count >= 4,
              signature[signature.startIndex] == 0x50,
              signature[signature.index(after: signature.startIndex)] == 0x4B else {
            throw NSError(
                domain: "REINUpgradeDownload",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Downloaded file is not a ZIP archive. The server may have returned an HTML error page."]
            )
        }

        let archiveSummary = try REINSkinZIPPreflight.inspect(at: temporaryURL)
        statusMessage = "ZIP signature preflight passed — \(archiveSummary.fileCount) files CRC-checked."

        let destination = folder.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: temporaryURL, to: destination)
        return destination
    }

    @MainActor
    private func download(_ target: REINUpgradeTarget, base: REINUpgradeBase) async {
        guard let baseURL = Self.basePackageURL(for: base),
              let donorURL = Self.packageURL(target.script) else { return }
        guard baseURL != donorURL else {
            errorMessage = "Pareho ang base backup at replacement package link. Hindi ligtas gumawa ng replacement pair."
            return
        }

        isDownloading = true
        downloadingID = target.id
        downloadedName = nil
        statusMessage = "Downloading source backup and \(target.name) replacement package…"
        defer {
            isDownloading = false
            downloadingID = nil
        }

        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REINDownloads", isDirectory: true)
            .appendingPathComponent("UpgradeSkins", isDirectory: true)
        var downloadedBase: URL?
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let safeHero = base.hero.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
            let safeBase = base.base_name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
            let safeTarget = target.name.replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
            let suffix = String(UUID().uuidString.prefix(8))

            statusMessage = "Downloading source backup ZIP…"
            let baseFile = try await downloadArchive(
                from: baseURL,
                folder: folder,
                fileName: "\(safeHero)_\(safeBase)_BASE_\(suffix).zip"
            )
            downloadedBase = baseFile

            statusMessage = "Downloading replacement ZIP…"
            let donorFile = try await downloadArchive(
                from: donorURL,
                folder: folder,
                fileName: "\(safeHero)_\(safeTarget)_DONOR_\(suffix).zip"
            )

            downloadedName = "\(baseFile.lastPathComponent) + \(donorFile.lastPathComponent)"
            statusMessage = "Both ZIPs downloaded and passed the ZIP signature preflight."
            selectedBase = nil
            onReplacementReady(baseFile, donorFile, base.base_name, target.name)
        } catch {
            if let downloadedBase { try? FileManager.default.removeItem(at: downloadedBase) }
            errorMessage = "Hindi makumpleto ang package pair para sa \(target.name): \(error.localizedDescription)"
            statusMessage = "Download/preflight failed. Walang replacement na sinimulan."
        }
    }
}
