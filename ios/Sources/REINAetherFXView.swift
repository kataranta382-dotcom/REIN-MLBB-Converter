import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

private struct AetherFXCatalogEntry: Identifiable {
    let id: String
    let heroName: String
    let heroID: String
    let heroSlug: String
    let skinName: String
    let catalogSkinID: String
    let shortID: String
    let tier: String
    let tag: String
    let skinTag: String
    let replaceTag: String
    let defSID: String
    let replaceSID: String
    let modelStem: String
    let portraitStem: String
    let downloadURL: String
    let portraitURL: String
    let landscapeURL: String
    let customScale: String
    let secondFormEnabled: Bool
    let radiantKitEnabled: Bool
    let dynamicPortraitEnabled: Bool

    var effectiveTargetSID: String {
        if Self.isPositiveID(replaceSID) { return replaceSID }
        if Self.isPositiveID(defSID) { return defSID }
        return "Not linked"
    }

    var hasBinaryIDs: Bool {
        Self.isPositiveID(defSID) && Self.isPositiveID(effectiveTargetSID)
    }

    static func isPositiveID(_ value: String) -> Bool {
        guard let number = Int(value), number > 0 else { return false }
        return true
    }

    static func parse(_ data: Data) throws -> [AetherFXCatalogEntry] {
        let root = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        var result: [AetherFXCatalogEntry] = []

        func append(_ row: [String: Any], hero: [String: Any]?, index: Int) {
            func field(_ keys: [String], inherited: [String: Any]? = nil, fallback: String = "—") -> String {
                for key in keys {
                    if let value = row[key], !(value is NSNull) {
                        let text = String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { return text }
                    }
                    if let value = inherited?[key], !(value is NSNull) {
                        let text = String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { return text }
                    }
                }
                return fallback
            }

            func flag(_ keys: [String]) -> Bool {
                for key in keys {
                    let value = row[key]
                    if let bool = value as? Bool { return bool }
                    if let number = value as? NSNumber { return number.intValue != 0 }
                    if let text = value as? String {
                        let normalized = text.lowercased()
                        if ["true", "1", "yes"].contains(normalized) { return true }
                    }
                }
                return false
            }

            let heroName = field(
                ["heroName", "hero_name", "hero"],
                inherited: hero,
                fallback: (hero?["name"] as? String) ?? "Unknown hero"
            )
            let heroID = field(["heroId", "hero_id"], inherited: hero)
            let heroSlug = field(
                ["heroSlug", "hero_slug", "slug"],
                inherited: hero,
                fallback: (hero?["id"] as? String) ?? heroName
            )
            let skinID = field(["id", "skin_id"], fallback: "—")
            let skinName = field(["name", "skinName", "skin_name", "rawName"], fallback: "Unnamed skin")
            let modelStem = field(["replaceModelStem", "skinModelStem", "defModelStem", "codename"])
            let portraitStem = field(["replacePortraitStem", "portraitStem", "defPortraitStem"])
            let downloadURL = field(["downloadUrl", "download_url", "script", "sourceUrl", "source_url", "zipUrl", "zip_url"], fallback: "")
            let portraitURL = field(["portraitUrl", "portrait_url", "iconUrl", "icon_url", "image", "icon"], fallback: "")
            let landscapeURL = field(["landscapeUrl", "landscape_url", "bannerUrl", "banner_url"], fallback: "")

            result.append(AetherFXCatalogEntry(
                id: "\(heroSlug.lowercased())-\(skinID)-\(index)",
                heroName: heroName,
                heroID: heroID,
                heroSlug: heroSlug,
                skinName: skinName,
                catalogSkinID: skinID,
                shortID: field(["shortId", "wiki_skin_id", "defShortId"]),
                tier: field(["tier"]),
                tag: field(["tag"]),
                skinTag: field(["skinTag", "skin_tag"]),
                replaceTag: field(["replaceTag", "replace_tag"]),
                defSID: field(["defSid", "def_sid"], fallback: "Not set"),
                replaceSID: field(["replaceSid", "replace_sid"], fallback: "Not set"),
                modelStem: modelStem,
                portraitStem: portraitStem,
                downloadURL: downloadURL,
                portraitURL: portraitURL,
                landscapeURL: landscapeURL,
                customScale: field(["customScale", "custom_scale"], fallback: "1.0"),
                secondFormEnabled: flag(["secondFormEnabled", "second_form_enabled"]),
                radiantKitEnabled: flag(["radiantKitEnabled", "radiant_kit_enabled"]),
                dynamicPortraitEnabled: flag(["dynamicPortraitEnabled", "dynamic_portrait_enabled"])
            ))
        }

        if let dictionary = root as? [String: Any],
           let heroes = dictionary["heroes"] as? [[String: Any]] {
            var index = 0
            for hero in heroes {
                let rows = hero["skins"] as? [[String: Any]] ?? []
                for row in rows {
                    append(row, hero: hero, index: index)
                    index += 1
                }
            }
        } else {
            var rows = root as? [[String: Any]]
            if rows == nil, let dictionary = root as? [String: Any] {
                rows = dictionary["skins"] as? [[String: Any]]
                    ?? dictionary["data"] as? [[String: Any]]
                    ?? dictionary["catalog"] as? [[String: Any]]
                if rows == nil, let nested = dictionary["data"] as? [String: Any] {
                    rows = nested["skins"] as? [[String: Any]]
                }
                if rows == nil, let nested = dictionary["catalog"] as? [String: Any] {
                    rows = nested["skins"] as? [[String: Any]]
                }
            }
            for (index, row) in (rows ?? []).enumerated() {
                append(row, hero: nil, index: index)
            }
        }

        guard !result.isEmpty else {
            throw NSError(
                domain: "REINAetherFXCatalog",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Walang skin entries sa JSON. Expected a heroes[].skins[], skins[], data[], or catalog[] list."]
            )
        }
        return result
    }
}

/// AetherFX catalog workspace. Binary conversion is deliberately not exposed
/// until the matching Unity GameTable and O1Il adapters are implemented and fixture-verified.
struct REINAetherFXView: View {
    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    @State private var showCatalogImporter = false
    @State private var catalogName = "No catalog loaded"
    @State private var entries: [AetherFXCatalogEntry] = []
    @State private var searchText = ""
    @State private var selectedEntryID: String?
    @State private var importError: String?
    @State private var sourceHeroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var sourceSearchText = ""
    @State private var sourceStatus = "Loading community ZIP sources…"
    @State private var isLoadingSources = false
    @State private var downloadingSourceKey: String?
    @State private var idScanSummary: String?
    @State private var idScanIsVerified = false
    @State private var isScanningArchive = false

    private var filteredEntries: [AetherFXCatalogEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return entries }
        return entries.filter {
            [$0.heroName, $0.skinName, $0.tier, $0.tag, $0.skinTag, $0.replaceTag]
                .joined(separator: " ")
                .lowercased()
                .contains(query)
        }
    }

    private var selectedEntry: AetherFXCatalogEntry? {
        entries.first { $0.id == selectedEntryID }
    }

    private var filteredSourceHeroes: [REINJuanchoHeroCatalog.Hero] {
        let query = sourceSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sourceHeroes }
        return sourceHeroes.filter { hero in
            hero.name.localizedCaseInsensitiveContains(query)
                || hero.skins.contains { $0.name.localizedCaseInsensitiveContains(query) }
        }
    }

    private var sourceSkinCount: Int {
        sourceHeroes.reduce(0) { $0 + $1.skins.count }
    }

    private var sourceZIPCount: Int {
        sourceHeroes.reduce(0) { count, hero in
            count + hero.skins.filter { $0.downloadURL != nil }.count
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            header

            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                VStack(alignment: .leading, spacing: 3) {
                    Text("BINARY CONVERSION LOCKED")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                    Text("Catalog reading is available. GameTable / O1Il asset rewriting is not yet verified, so this tab will not create a false successful conversion.")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color.orange.opacity(0.08))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.25), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Button {
                showCatalogImporter = true
            } label: {
                Label("IMPORT AETHERFX ZIP / CATALOG", systemImage: "doc.badge.plus")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(13)
                    .background(accent.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)

            HStack {
                Text(catalogName)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                Spacer()
                Text("\(entries.count) SKINS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
            }

            TextField("Search hero, skin, tier or tag", text: $searchText)
                .font(.system(size: 12))
                .foregroundColor(.white)
                .padding(11)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            if entries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("No AetherFX catalog loaded")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text("Import your AetherFX 2.1 JSON manifest to browse its heroes, skins, tiers, tags and ID metadata.")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    Text("CATALOG ENTRIES")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                    ForEach(filteredEntries) { entry in
                        Button {
                            selectedEntryID = entry.id
                        } label: {
                            HStack(spacing: 9) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.heroName + "  •  " + entry.skinName)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                    Text([entry.tier, entry.skinTag, entry.tag].filter { $0 != "—" }.joined(separator: "  /  "))
                                        .font(.system(size: 8, weight: .medium))
                                        .foregroundColor(.gray)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(entry.hasBinaryIDs ? "ID LINKED" : "METADATA")
                                    .font(.system(size: 7, weight: .black))
                                    .foregroundColor(entry.hasBinaryIDs ? .green : .orange)
                                Image(systemName: selectedEntryID == entry.id ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(accent)
                            }
                            .padding(10)
                            .background(selectedEntryID == entry.id ? accent.opacity(0.16) : Color.black.opacity(0.24))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let idScanSummary {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: idScanIsVerified ? "checkmark.seal.fill" : "info.circle.fill")
                        .foregroundColor(idScanIsVerified ? .green : .orange)
                    Text(idScanSummary)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .background(Color.black.opacity(0.24))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if let selectedEntry {
                selectedSkinCard(selectedEntry)
            }

            sourceCatalogSection

            Text("ID separation: AetherFX defSid / replaceSid are distinct from REIN Skin ID Slot values. Community catalogue keys are not treated as in-game IDs. No offset guessing is performed.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .fileImporter(
            isPresented: $showCatalogImporter,
            allowedContentTypes: [.zip, .json],
            allowsMultipleSelection: false,
            onCompletion: importCatalog
        )
        .onAppear {
            loadSourceCatalog()
        }
        .alert(
            "AetherFX Catalog Error",
            isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "Unknown catalog error.")
        }
    }

    private var sourceCatalogSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("COMMUNITY ZIP SOURCES")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text("\(sourceHeroes.count) heroes  •  \(sourceSkinCount) skins  •  \(sourceZIPCount) ZIP links")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                if isLoadingSources {
                    ProgressView().tint(accent)
                }
            }

            TextField("Search hero or skin source", text: $sourceSearchText)
                .font(.system(size: 11))
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            Text(sourceStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)

            if filteredSourceHeroes.isEmpty && !isLoadingSources {
                Text("No matching source entries.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .padding(.vertical, 10)
            } else {
                ForEach(filteredSourceHeroes) { hero in
                    DisclosureGroup {
                        ForEach(hero.skins) { skin in
                            sourceSkinRow(skin, hero: hero)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(hero.name)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text("\(hero.skins.count) SKINS")
                                .font(.system(size: 8, weight: .black, design: .monospaced))
                                .foregroundColor(.gray)
                        }
                        .padding(10)
                        .background(Color.black.opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .tint(accent)
                }
            }
        }
        .padding(12)
        .background(panel.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func sourceSkinRow(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero
    ) -> some View {
        HStack(spacing: 8) {
            if let imageURL = skin.imageURL {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.black.opacity(0.25)
                    }
                }
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(skin.name)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text("\(skin.type)  •  \(skin.catalogKey ?? "source key unavailable")")
                    .font(.system(size: 7, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                if let gameID = skin.sourceSkinID {
                    Text("Numeric source ID: \(gameID) — not independently verified")
                        .font(.system(size: 7))
                        .foregroundColor(.orange)
                } else {
                    Text("Game Skin ID: scan ZIP to detect")
                        .font(.system(size: 7))
                        .foregroundColor(.gray)
                }
            }
            Spacer(minLength: 3)
            if let url = skin.downloadURL {
                Button {
                    downloadCommunitySkin(skin, hero: hero, source: url)
                } label: {
                    if downloadingSourceKey == "\(hero.slug)|\(skin.catalogKey ?? skin.name)" {
                        ProgressView().tint(.white)
                            .frame(width: 58, height: 30)
                    } else {
                        Text("DOWNLOAD")
                            .font(.system(size: 7, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 9)
                            .background(accent.opacity(0.28))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
                .buttonStyle(.plain)
                .disabled(downloadingSourceKey != nil)
            } else {
                Text("NO ZIP")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(.gray)
            }
        }
        .padding(.vertical, 6)
    }

    private func loadSourceCatalog() {
        guard !isLoadingSources, sourceHeroes.isEmpty else { return }
        isLoadingSources = true
        sourceStatus = "Reading bundled community catalogue…"
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()
                sourceHeroes = loaded
                sourceStatus = "Bundled source snapshot loaded. IDs are verified only after explicit metadata is scanned."
            } catch {
                sourceStatus = "Could not load bundled ZIP catalogue: \(error.localizedDescription)"
            }
            isLoadingSources = false
        }
    }

    private func downloadCommunitySkin(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero,
        source: URL
    ) {
        let key = "\(hero.slug)|\(skin.catalogKey ?? skin.name)"
        guard downloadingSourceKey == nil else { return }
        downloadingSourceKey = key
        sourceStatus = "Downloading \(hero.name) / \(skin.name)…"
        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: source)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    throw NSError(domain: "REINAetherFXSource", code: http.statusCode,
                                  userInfo: [NSLocalizedDescriptionKey: "Source returned HTTP \(http.statusCode)."])
                }
                let downloadedBytes = (try FileManager.default.attributesOfItem(atPath: temporaryURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard downloadedBytes > 0, downloadedBytes <= 1_073_741_824 else {
                    throw NSError(domain: "REINAetherFXSource", code: 20,
                                  userInfo: [NSLocalizedDescriptionKey: "ZIP download is empty or exceeds the 1 GB safety limit."])
                }
                guard Archive(url: temporaryURL, accessMode: .read) != nil else {
                    throw NSError(domain: "REINAetherFXSource", code: 21,
                                  userInfo: [NSLocalizedDescriptionKey: "The downloaded source is not a readable ZIP archive."])
                }
                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("AetherFXDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let safeHero = hero.slug.replacingOccurrences(of: #"[^A-Za-z0-9_-]"#, with: "_", options: .regularExpression)
                let safeSkin = (skin.catalogKey ?? skin.name).replacingOccurrences(of: #"[^A-Za-z0-9_-]"#, with: "_", options: .regularExpression)
                let destination = root.appendingPathComponent("\(safeHero)_\(safeSkin).zip")
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                downloadingSourceKey = nil
                sourceStatus = "Downloaded \(destination.lastPathComponent). Scanning explicit Hero ID and Skin ID metadata…"
                scanArchive(destination, contextTitle: "\(hero.name) - \(skin.name)")
            } catch {
                downloadingSourceKey = nil
                sourceStatus = "Download failed: \(error.localizedDescription)"
            }
        }
    }

    private func scanArchive(_ archive: URL, contextTitle: String) {
        isScanningArchive = true
        idScanSummary = "Scanning \(archive.lastPathComponent) for explicit game Hero ID / Skin ID metadata…"
        idScanIsVerified = false
        PythonConverter.shared.scanAetherFXArchive(in: archive) { result in
            isScanningArchive = false
            switch result {
            case .success(let detection):
                let hero = detection.heroID ?? "not found"
                let gameSkin = detection.skinID ?? "not found"
                let defSID = detection.defSID ?? "not found"
                let replaceSID = detection.replaceSID ?? "not found"
                idScanIsVerified = detection.heroID != nil || detection.skinID != nil
                idScanSummary = "Game IDs — Hero: \(hero), Skin: \(gameSkin). AetherFX mapping — defSid: \(defSID), replaceSid: \(replaceSID). Source: \(detection.detectionSource). Scanned \(detection.metadataFilesScanned) metadata files; found \(detection.unityBundlesFound) Unity bundles (binary bundles not parsed). Context: \(contextTitle)."
                sourceStatus = "Metadata scan finished for \(archive.lastPathComponent). Binary rewrite is still separately gated."
            case .failure(let error):
                idScanIsVerified = false
                idScanSummary = "No unambiguous IDs detected: \(error.localizedDescription)"
                sourceStatus = "ZIP is imported, but IDs need verified metadata or manual review."
            }
        }
    }

    private func localArchiveCopy(_ source: URL) throws -> URL {
        let size = (try FileManager.default.attributesOfItem(atPath: source.path)[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0, size <= 1_073_741_824 else {
            throw NSError(domain: "REINAetherFXImport", code: 22,
                          userInfo: [NSLocalizedDescriptionKey: "ZIP must be non-empty and no larger than 1 GB."])
        }
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AetherFXImports", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let safeName = source.lastPathComponent.replacingOccurrences(
            of: #"[^A-Za-z0-9._-]"#, with: "_", options: .regularExpression
        )
        let destination = root.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(safeName)")
        try FileManager.default.copyItem(at: source, to: destination)
        return destination
    }

    private func validHTTPSURL(_ raw: String) -> URL? {
        guard let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              components.host?.isEmpty == false else { return nil }
        return components.url
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("AETHERFX SKIN SYSTEM", systemImage: "sparkles")
                .font(.system(size: 14, weight: .black))
                .foregroundColor(.white)
            Text("Dedicated catalog and integration workspace")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
        }
    }

    private func selectedSkinCard(_ entry: AetherFXCatalogEntry) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("SELECTED SKIN DETAILS")
                .font(.system(size: 9, weight: .black))
                .foregroundColor(accent)
            if let imageURL = validHTTPSURL(entry.landscapeURL.isEmpty ? entry.portraitURL : entry.landscapeURL) {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        ZStack {
                            Color.black.opacity(0.25)
                            Image(systemName: "person.crop.square").foregroundColor(.gray)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 138)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            detailRow("Hero", entry.heroName)
            detailRow("Hero ID", entry.heroID)
            detailRow("Skin", entry.skinName)
            detailRow("AetherFX catalog ID", entry.catalogSkinID)
            detailRow("Short ID", entry.shortID)
            detailRow("Tier / Tag", [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / ").isEmpty ? "—" : [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / "))
            detailRow("AetherFX defSid", entry.defSID)
            detailRow("AetherFX replaceSid", entry.replaceSID)
            detailRow("Effective target", entry.effectiveTargetSID)
            detailRow("Model stem", entry.modelStem)
            detailRow("Portrait stem", entry.portraitStem)
            detailRow("Custom scale", entry.customScale)
            if let source = validHTTPSURL(entry.downloadURL) {
                Link(destination: source) {
                    Label("OPEN SKIN ZIP SOURCE", systemImage: "arrow.down.circle")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(11)
                        .background(accent.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
            }
            detailRow("Second form", entry.secondFormEnabled ? "Enabled" : "Disabled")
            detailRow("Radiant Kit", entry.radiantKitEnabled ? "Enabled" : "Disabled")
            detailRow("Dynamic portrait", entry.dynamicPortraitEnabled ? "Enabled" : "Disabled")
            Text(entry.hasBinaryIDs
                 ? "Both AetherFX binary IDs are present, but the binary engine still requires game-version fixture verification."
                 : "Missing defSid or replacement SID. This entry is metadata-only and cannot be used to infer a replacement mapping.")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.27))
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.gray)
            Spacer(minLength: 6)
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private func importCatalog(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription
        case .success(let urls):
            guard let selectedURL = urls.first else { return }
            let access = selectedURL.startAccessingSecurityScopedResource()
            defer {
                if access { selectedURL.stopAccessingSecurityScopedResource() }
            }
            do {
                if selectedURL.pathExtension.lowercased() == "zip" {
                    let localURL = try localArchiveCopy(selectedURL)
                    var imported: [AetherFXCatalogEntry] = []
                    if let archive = Archive(url: localURL, accessMode: .read) {
                        let jsonEntries = archive.filter {
                            $0.type == .file && $0.path.lowercased().hasSuffix(".json")
                        }
                        if jsonEntries.count <= 100 {
                            var valid: [(path: String, entries: [AetherFXCatalogEntry])] = []
                            for item in jsonEntries {
                                if item.uncompressedSize > 8 * 1024 * 1024 { continue }
                                let components = item.path.split(separator: "/", omittingEmptySubsequences: false)
                                guard !components.contains(".."), !item.path.hasPrefix("/") else { continue }
                                var payload = Data()
                                try archive.extract(item) { chunk in payload.append(chunk) }
                                if let parsed = try? AetherFXCatalogEntry.parse(payload) {
                                    valid.append((item.path, parsed))
                                }
                            }
                            if valid.count == 1 {
                                imported = valid[0].entries
                            } else if valid.count > 1 {
                                let preferred = valid.filter {
                                    let name = $0.path.lowercased()
                                    return name.contains("aether") || name.contains("catalog")
                                        || name.contains("manifest") || name.contains("skin")
                                }
                                guard preferred.count == 1 else {
                                    throw NSError(domain: "REINAetherFXImport", code: 14,
                                                  userInfo: [NSLocalizedDescriptionKey: "Maraming JSON file ang mukhang skin catalog. Hindi ligtas pumili nang hulaan."])
                                }
                                imported = preferred[0].entries
                            }
                        } else {
                            throw NSError(domain: "REINAetherFXImport", code: 12,
                                          userInfo: [NSLocalizedDescriptionKey: "Sobra ang JSON entries sa ZIP; tinanggihan para sa safety."])
                        }
                    } else {
                        throw NSError(domain: "REINAetherFXImport", code: 10,
                                      userInfo: [NSLocalizedDescriptionKey: "Hindi mabuksan ang ZIP archive."])
                    }
                    entries = imported
                    catalogName = selectedURL.lastPathComponent
                    selectedEntryID = imported.first?.id
                    searchText = ""
                    if imported.isEmpty {
                        sourceStatus = "ZIP imported. Walang embedded AetherFX JSON manifest; running metadata-only ID scan."
                    } else {
                        sourceStatus = "Imported \(imported.count) catalog entries from ZIP. Running ID scan."
                    }
                    idScanSummary = nil
                    scanArchive(localURL, contextTitle: selectedURL.deletingPathExtension().lastPathComponent)
                } else {
                    let data = try Data(contentsOf: selectedURL)
                    let imported = try AetherFXCatalogEntry.parse(data)
                    entries = imported
                    catalogName = selectedURL.lastPathComponent
                    selectedEntryID = imported.first?.id
                    searchText = ""
                    sourceStatus = "Imported JSON manifest. IDs are shown as supplied by its metadata."
                }
            } catch {
                importError = error.localizedDescription
            }
        }
    }
}
