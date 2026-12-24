import SwiftUI
import Foundation

private struct NIXCustomizationEntry: Identifiable {
    let id: String
    let title: String
    let detail: String
    let status: String
    let bundledPath: String?
    var downloadURL: String? = nil
    var imageURL: String? = nil
}

struct REINNIXCustomizationView: View {
    var effectsOnly: Bool = false
    @State private var selectedCategory = "Preparation"
    @State private var searchText = ""
    @State private var entries: [String: [NIXCustomizationEntry]] = [:]
    @State private var counts: [String: Int] = [:]
    @State private var statusMessage: String?
    @State private var loadError: String?

    private var categories: [String] {
        return [
            "Battle Emotes", "Recall", "Respawn", "Elimination", "Notification",
            "Trail", "Flying Vehicles", "Graffiti", "Radiant Kits", "Sacred Statues",
            "Preparation", "Loading Intro", "Background Sounds",
            "Templates & Restore", "Other Bundled"
        ]
    }
    private let red = Color(red: 0.66, green: 0.33, blue: 0.97)
    private let panel = Color(red: 0.075, green: 0.060, blue: 0.095)

    private var visibleEntries: [NIXCustomizationEntry] {
        let rows = entries[selectedCategory] ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return rows }
        return rows.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.detail.localizedCaseInsensitiveContains(query) ||
            $0.status.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(effectsOnly ? "NIX VAULT • EFFECTS & PREPARATION" : "NIX VAULT • CUSTOMIZATION")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
            Text("Browse every available catalog entry. Items without artwork remain visible as text; source-backed files have a Download action.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
            summary
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                            searchText = ""
                        } label: {
                            Text("\(category.uppercased())  \(counts[category] ?? entries[category]?.count ?? 0)")
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedCategory == category ? .white : .white.opacity(0.68))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(selectedCategory == category ? red : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search this category", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(11)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if let loadError {
                messageCard(loadError, warning: true)
            } else {
                HStack {
                    Text(selectedCategory.uppercased())
                        .font(.system(size: 11, weight: .black))
                        .tracking(0.7)
                        .foregroundColor(red)
                    Spacer()
                    Text("\(visibleEntries.count) / \(counts[selectedCategory] ?? entries[selectedCategory]?.count ?? 0)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.58))
                }
                if visibleEntries.isEmpty {
                    messageCard("No records found in this category.", warning: false)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleEntries) { entry in
                            entryCard(entry)
                        }
                    }
                }
            }
            if let statusMessage {
                messageCard(statusMessage, warning: false)
            }
        }
        .onAppear {
            if !effectsOnly && selectedCategory == "Preparation" { selectedCategory = "Battle Emotes" }
            loadResources()
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NIX CUSTOMIZATION & PREPARATION")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
            Text("Original bundled catalogs, local ZIP templates, restoration packages and resource manifests.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                summaryCount("RADIANT RECORDS", counts["Radiant Kits"] ?? 0)
                summaryCount("GRAFFITI RECORDS", counts["Graffiti"] ?? 0)
                summaryCount("VEHICLE TARGETS", counts["Flying Vehicles"] ?? 0)
                summaryCount("PREPARATION", counts["Preparation"] ?? 0)
                summaryCount("BACKGROUND PACKS", counts["Backgrounds"] ?? 0)
                summaryCount("LOBBY SOUNDS", counts["Background Sounds"] ?? 0)
                summaryCount("BUNDLED ZIP FILES", counts["ZIP Archives"] ?? 0)
                summaryCount("ALL BUNDLED FILES", counts["Bundled Files"] ?? 0)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func summaryCount(_ title: String, _ count: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(count.formatted())
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Text(title)
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var cardAccent: Color {
        Color(red: 0.58, green: 0.34, blue: 0.96)
    }

    private func entryCard(_ entry: NIXCustomizationEntry) -> some View {
        HStack(alignment: .center, spacing: 9) {
            if let raw = entry.imageURL, let url = URL(string: raw), url.scheme == "https" {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !entry.detail.isEmpty {
                    Text(entry.detail)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(entry.status)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(entry.bundledPath == nil && entry.downloadURL == nil ? .orange : .green)
            }
            Spacer(minLength: 3)
            if entry.bundledPath != nil {
                Button {
                    saveBundledAsset(entry)
                } label: {
                    downloadLabel
                }
                .buttonStyle(.plain)
            } else if entry.downloadURL != nil {
                Button {
                    downloadExternal(entry)
                } label: {
                    downloadLabel
                }
                .buttonStyle(.plain)
            } else {
                Text("UNAVAILABLE")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.orange)
            }
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var downloadLabel: some View {
        Text("DOWNLOAD")
            .font(.system(size: 8, weight: .black))
            .foregroundColor(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .background(cardAccent)
            .clipShape(Capsule())
    }

    private func messageCard(_ message: String, warning: Bool) -> some View {
        Text(message)
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(warning ? .orange : .white.opacity(0.68))
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func resourceURL(_ relativePath: String) -> URL? {
        let base = Bundle.main.resourceURL
        let candidates = [
            base?.appendingPathComponent("NIXVault/NIXVaultData/\(relativePath)"),
            base?.appendingPathComponent("NIXVaultData/\(relativePath)")
        ].compactMap { $0 }
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func jsonObject(_ relativePath: String) throws -> Any {
        guard let url = resourceURL(relativePath) else {
            throw NSError(domain: "REINNIXCustomization", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing bundled resource: \(relativePath)"])
        }
        return try JSONSerialization.jsonObject(with: Data(contentsOf: url), options: [.fragmentsAllowed])
    }

    private func objectRows(_ value: Any?) -> [[String: Any]] {
        value as? [[String: Any]] ?? []
    }

    private func string(_ value: Any?) -> String {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return ""
    }

    private func catalogRows(_ name: String) -> [[String: Any]] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return []
        }
        if let rows = value as? [[String: Any]] { return rows }
        if let object = value as? [String: Any] {
            return (object["items"] as? [[String: Any]])
                ?? (object["data"] as? [[String: Any]])
                ?? []
        }
        return []
    }

    private func normalizedGitHubDownloadURL(_ raw: String) -> URL? {
        guard var components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased() else {
            return nil
        }
        let path = components.path.split(separator: "/").map(String.init)
        switch host {
        case "github.com":
            guard path.count >= 5 else { return nil }
            let ownerRepository = Array(path.prefix(2))
            switch path[2] {
            case "blob", "raw":
                let remainder = Array(path.dropFirst(3))
                guard !remainder.isEmpty else { return nil }
                components.host = "raw.githubusercontent.com"
                components.path = "/" + (ownerRepository + remainder).joined(separator: "/")
                components.query = nil
            case "releases":
                guard path.count >= 6, path[3] == "download" else { return nil }
            case "archive":
                guard path.count >= 5 else { return nil }
            default:
                return nil
            }
        case "raw.githubusercontent.com":
            guard path.count >= 4 else { return nil }
        case "codeload.github.com":
            guard path.count >= 3 else { return nil }
        case "release-assets.githubusercontent.com", "objects.githubusercontent.com":
            break
        default:
            return nil
        }
        return components.url
    }

    private func trustedDownloadURL(_ candidates: [String]) -> String? {
        for candidate in candidates {
            if let url = normalizedGitHubDownloadURL(candidate) {
                return url.absoluteString
            }
        }
        return nil
    }

    private func makeCatalogEntry(_ row: [String: Any], category: String, fallbackID: String = "") -> NIXCustomizationEntry {
        let name = string(row["name"])
        let id = string(row["id"]).isEmpty ? fallbackID : string(row["id"])
        let image = ["image", "image_url", "imageUrl", "thumbnail", "icon", "preview"]
            .map { string(row[$0]) }.first { URL(string: $0)?.scheme?.lowercased() == "https" } ?? ""
        let download = trustedDownloadURL([
            "download_url", "downloadURL", "direct_download_url", "directDownloadUrl",
            "zip_url", "zipUrl", "archive_url", "script", "script_endpoint", "download", "url"
        ].map { string(row[$0]) })
        let sourceID = id.isEmpty ? "No catalog ID" : "Catalog ID: \(id)"
        let description = string(row["description"])
        let categoryDetail = string(row["category"])
        let detail = [sourceID, categoryDetail, description].filter { !$0.isEmpty }.joined(separator: " • ")
        return NIXCustomizationEntry(
            id: "\(category)-\(id.isEmpty ? name : id)",
            title: name.isEmpty ? (id.isEmpty ? "Unnamed \(category) item" : id) : name,
            detail: detail,
            status: download == nil ? "CATALOG ENTRY • NO VERIFIED DOWNLOAD LINK" : "DOWNLOAD SOURCE LINKED",
            bundledPath: nil,
            downloadURL: download,
            imageURL: image.isEmpty ? nil : image
        )
    }

    private func bundledEntry(id: String, title: String, detail: String, path: String) -> NIXCustomizationEntry {
        let available = resourceURL(path) != nil
        return NIXCustomizationEntry(
            id: id, title: title, detail: detail,
            status: available ? "BUNDLED FILE • READY TO DOWNLOAD" : "FILE NOT INCLUDED IN SOURCE",
            bundledPath: available ? path : nil
        )
    }

    private func loadResources() {
        do {
            let radiant = try jsonObject("flutter_assets/assets/data/radiant_kit.json") as? [String: Any] ?? [:]
            let graffiti = try jsonObject("flutter_assets/assets/data/graffiti.json") as? [String: Any] ?? [:]
            let vehicle = try jsonObject("flutter_assets/assets/data/flying_vehicle.json") as? [String: Any] ?? [:]
            let preparation = try jsonObject("flutter_assets/assets/data/mlbb/preparation_en_US.json")
            let loadingScreens = try jsonObject("flutter_assets/assets/data/loading_intro.json")
            let sounds = try jsonObject("flutter_assets/assets/data/custom_bg_sounds.json") as? [String: Any] ?? [:]
            let manifest = try jsonObject("../nix_vault_manifest.json") as? [String: Any] ?? [:]

            let prepRows = objectRows(preparation) + objectRows((preparation as? [String: Any])?["data"]) + objectRows((preparation as? [String: Any])?["items"])
            let communityPrep = catalogRows("missnapokita_hero_preparations")
            let emoteRows = catalogRows("battle_emotes")
            var recallRows: [[String: Any]] = []
            if let recallURL = Bundle.main.url(forResource: "battle_recalls", withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: "battle_recalls", withExtension: "json"),
               let data = try? Data(contentsOf: recallURL),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                for parent in root["replaceables"] as? [[String: Any]] ?? [] {
                    let parentName = string(parent["name"])
                    let parentID = string(parent["id"])
                    for replacement in parent["replacements"] as? [[String: Any]] ?? [] {
                        var row = replacement
                        if string(row["image"]).isEmpty { row["image"] = parent["image"] }
                        if string(row["script"]).isEmpty { row["script"] = parent["script"] }
                        row["name"] = string(row["name"]).isEmpty ? parentName : "\(parentName) → \(string(row["name"]))"
                        row["id"] = string(row["id"]).isEmpty ? "\(parentID)-\(string(row["name"]))" : string(row["id"])
                        recallRows.append(row)
                    }
                }
            }

            let allPreparationRows = prepRows + communityPrep
            func rowsTagged(_ keyword: String) -> [[String: Any]] {
                allPreparationRows.filter { row in
                    let searchableKeys = [
                        "tag", "category", "type", "name", "id", "description",
                        "effect_type", "resource_type", "slot", "sub_category"
                    ]
                    let searchableText = searchableKeys.map { string(row[$0]) }.joined(separator: " ").lowercased()
                    return searchableText.contains(keyword.lowercased())
                }
            }
            let emotePrep = rowsTagged("emote")
            let recallPrep = rowsTagged("recall")
            let eliminationPrep = rowsTagged("elimination")
            let notificationPrep = rowsTagged("notification")
            let trailPrep = rowsTagged("trail")

            func uniqueEntries(_ rows: [[String: Any]], category: String) -> [NIXCustomizationEntry] {
                var seen = Set<String>()
                return rows.enumerated().compactMap { index, row in
                    let entry = makeCatalogEntry(row, category: category, fallbackID: "\(category.lowercased().replacingOccurrences(of: " ", with: "-"))-\(index + 1)")
                    let key = entry.title.lowercased() + "|" + (entry.imageURL ?? "") + "|" + (entry.downloadURL ?? "")
                    guard seen.insert(key).inserted else { return nil }
                    return entry
                }
            }

            entries["Battle Emotes"] = uniqueEntries(emoteRows + emotePrep, category: "Battle Emotes")
            entries["Recall"] = uniqueEntries(recallRows + recallPrep, category: "Recall")
            entries["Elimination"] = uniqueEntries(eliminationPrep, category: "Elimination")
            entries["Notification"] = uniqueEntries(notificationPrep, category: "Notification")
            entries["Trail"] = uniqueEntries(trailPrep, category: "Trail")

            let radiantRows = objectRows(radiant["data"])
            let radiantUnavailable = Set(objectRows(radiant["unavailable"]).map { string($0["name"]) })
            let radiantCatalog = catalogRows("radiantkits")
            let radiantNIXEntries = radiantRows.map { row in
                let name = string(row["name"])
                let full = (row["full_effects"] as? Bool) ?? (string(row["backup_status"]) == "full" && name != "StarLight")
                let matchingCatalog = radiantCatalog.first {
                    string($0["name"]).trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
                }
                let download = matchingCatalog.flatMap { catalogRow in
                    trustedDownloadURL(["script", "download_url", "download", "url"].map { string(catalogRow[$0]) })
                }
                let state = radiantUnavailable.contains(name)
                    ? "UNAVAILABLE IN SOURCE INVENTORY"
                    : (download != nil ? "DOWNLOAD SOURCE LINKED" : (full ? "FULL EFFECT METADATA • NO VERIFIED ZIP" : "PARTIAL / UI-ONLY SOURCE"))
                return NIXCustomizationEntry(
                    id: string(row["id"]), title: name,
                    detail: string(row["description"]), status: state,
                    bundledPath: nil, downloadURL: download,
                    imageURL: string(row["image"]).isEmpty ? nil : string(row["image"])
                )
            }
            let radiantCatalogEntries = uniqueEntries(radiantCatalog, category: "Radiant Kits")
            let radiantCatalogNames = Set(radiantCatalogEntries.map { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            entries["Radiant Kits"] = radiantCatalogEntries + radiantNIXEntries.filter {
                !radiantCatalogNames.contains($0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
            }

            let graffitiRows = objectRows(graffiti["data"])
            let unavailableGraffiti = Set(objectRows(graffiti["unavailable"]).map { string($0["id"]) })
            entries["Graffiti"] = graffitiRows.map { row in
                let id = string(row["id"])
                let unavailable = unavailableGraffiti.contains(id)
                let catalogEntry = makeCatalogEntry(row, category: "Graffiti", fallbackID: id)
                let state = unavailable ? "MISSING EFFECT RESOURCE" : (catalogEntry.downloadURL == nil ? "CATALOG ENTRY • NO VERIFIED ZIP" : "DOWNLOAD SOURCE LINKED")
                return NIXCustomizationEntry(
                    id: id, title: string(row["name"]),
                    detail: "Graffiti catalog ID: \(id)",
                    status: state, bundledPath: nil,
                    downloadURL: catalogEntry.downloadURL,
                    imageURL: catalogEntry.imageURL
                )
            }

            let vehicleData = objectRows(vehicle["data"])
            let targets = vehicleData.first?["targets"] as? [[String: Any]] ?? []
            let vehicleSlots = ["sand-cloud": "301234", "flying-moon": "301275", "astral-jellyfish": "301287"]
            entries["Flying Vehicles"] = targets.map { row in
                let id = string(row["id"])
                let slot = vehicleSlots[id] ?? ""
                let candidatePath = slot.isEmpty ? nil : "flyingvehicle/\(slot).zip"
                let local = candidatePath.flatMap { resourceURL($0) == nil ? nil : $0 }
                return NIXCustomizationEntry(
                    id: id, title: string(row["name"]),
                    detail: "Catalog ID: \(id) • \(string(row["description"]))",
                    status: local == nil ? "NO VERIFIED LOCAL ZIP" : "BUNDLED ZIP • READY TO DOWNLOAD",
                    bundledPath: local,
                    imageURL: string(row["image"]).isEmpty ? nil : string(row["image"])
                )
            }

            // Search both the original NIX Preparation catalog and the community additions.
            entries["Respawn"] = uniqueEntries(rowsTagged("respawn"), category: "Respawn")
            entries["Sacred Statues"] = uniqueEntries(rowsTagged("statue"), category: "Sacred Statues")

            entries["Preparation"] = uniqueEntries(allPreparationRows, category: "Preparation")
            let loadingRows = objectRows(loadingScreens) + objectRows((loadingScreens as? [String: Any])?["data"]) + objectRows((loadingScreens as? [String: Any])?["items"])
            entries["Backgrounds"] = loadingRows.map { row in
                let id = string(row["id"])
                let name = string(row["name"])
                let url = trustedDownloadURL([
                    "script", "download", "download_url", "downloadURL", "direct_download_url", "url", "zip_url"
                ].map { string(row[$0]) })
                return NIXCustomizationEntry(
                    id: "loading-\(id)",
                    title: name.isEmpty ? "Loading Intro \(id)" : name,
                    detail: "Loading screen • \(string(row["category"])) • Downloads \(string(row["download_count"]))",
                    status: url == nil ? "CATALOG ENTRY • NO VERIFIED DOWNLOAD LINK" : "DOWNLOAD SOURCE LINKED",
                    bundledPath: nil,
                    downloadURL: url,
                    imageURL: ["image", "image_url", "imageUrl", "thumbnail", "icon", "preview"].map { string(row[$0]) }.first { URL(string: $0)?.scheme?.lowercased() == "https" }
                )
            }

            entries["Loading Intro"] = entries["Backgrounds"]
            let soundRows = objectRows(sounds["data"])
            entries["Background Sounds"] = soundRows.map { row in
                let title = string(row["title"])
                let download = trustedDownloadURL([
                    "script", "download", "download_url", "direct_download_url", "url", "zip_url"
                ].map { string(row[$0]) })
                let image = ["image", "image_url", "thumbnail"].map { string(row[$0]) }.first { URL(string: $0)?.scheme?.lowercased() == "https" }
                return NIXCustomizationEntry(
                    id: string(row["id"]).isEmpty ? title : string(row["id"]),
                    title: title.isEmpty ? "Untitled lobby sound" : title,
                    detail: string(row["artist"]),
                    status: download == nil ? "CATALOG ENTRY • NO VERIFIED DOWNLOAD LINK" : "DOWNLOAD SOURCE LINKED",
                    bundledPath: nil, downloadURL: download, imageURL: image
                )
            }

            entries["Templates & Restore"] = [
                bundledEntry(id: "bounce", title: "Bounce Emote Template", detail: "Original bundled emote template ZIP", path: "flutter_assets/assets/data/emote_templates/bounce.zip"),
                bundledEntry(id: "soft-pop", title: "Soft Pop Emote Template", detail: "Original bundled emote template ZIP", path: "flutter_assets/assets/data/emote_templates/soft-pop.zip"),
                bundledEntry(id: "quick-pop", title: "Quick Pop Emote Template", detail: "Original bundled emote template ZIP", path: "flutter_assets/assets/data/emote_templates/quick-pop.zip"),
                bundledEntry(id: "float", title: "Float Emote Template", detail: "Original bundled emote template ZIP", path: "flutter_assets/assets/data/emote_templates/float.zip"),
                bundledEntry(id: "restore-normal", title: "Restore Normal", detail: "Restoration protection package", path: "flutter_assets/assets/data/restoration_protection/restore_normal.zip"),
                bundledEntry(id: "enable-protection", title: "Enable Protection", detail: "Restoration protection package", path: "flutter_assets/assets/data/restoration_protection/enable_protection.zip"),
                bundledEntry(id: "maincity-bgm", title: "Main City BGM", detail: "Bundled BNK audio bank; copied unchanged", path: "flutter_assets/assets/data/bgm_templates/bgm_maincity.2021.bnk")
            ]

            let manifestFiles = objectRows(manifest["files"])
            let otherArchives = manifestFiles.filter {
                let source = string($0["source"])
                return source.lowercased().hasSuffix(".zip") &&
                    (source.hasPrefix("assets/restoration/") || source.hasPrefix("com/nixhub/guide/"))
            }
            entries["Other Bundled"] = otherArchives.map { row in
                let source = string(row["source"])
                let name = URL(fileURLWithPath: source).lastPathComponent
                let size = string(row["size"])
                let folder = source.hasPrefix("assets/restoration/") ? "restoration" : "guide"
                let kind = folder == "restoration" ? "NIX restoration / priming archive" : "NIX guide / visual / recovery archive"
                return bundledEntry(
                    id: source, title: name,
                    detail: "\(kind) • \(size) bytes",
                    path: "\(folder)/\(name)"
                )
            }

            counts["Battle Emotes"] = entries["Battle Emotes"]?.count ?? 0
            counts["Recall"] = entries["Recall"]?.count ?? 0
            counts["Respawn"] = entries["Respawn"]?.count ?? 0
            counts["Elimination"] = entries["Elimination"]?.count ?? 0
            counts["Notification"] = entries["Notification"]?.count ?? 0
            counts["Trail"] = entries["Trail"]?.count ?? 0
            counts["Sacred Statues"] = entries["Sacred Statues"]?.count ?? 0
            counts["Radiant Kits"] = entries["Radiant Kits"]?.count ?? 0
            counts["Graffiti"] = graffitiRows.count
            counts["Flying Vehicles"] = targets.count
            counts["Preparation"] = entries["Preparation"]?.count ?? 0
            counts["Loading Intro"] = loadingRows.count
            counts["Backgrounds"] = loadingRows.count
            counts["Background Sounds"] = soundRows.count
            counts["ZIP Archives"] = (manifest["zip_archive_count"] as? Int) ?? 0
            counts["Bundled Files"] = (manifest["file_count"] as? Int) ?? 0
            counts["Templates & Restore"] = entries["Templates & Restore"]?.count ?? 0
            counts["Other Bundled"] = otherArchives.count
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func downloadExternal(_ entry: NIXCustomizationEntry) {
        guard let raw = entry.downloadURL,
              let url = normalizedGitHubDownloadURL(raw) else {
            statusMessage = "Blocked invalid or unsupported GitHub ZIP link for \(entry.title)."
            return
        }
        statusMessage = "Downloading \(entry.title)…"
        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
            let trustedHosts: Set<String> = [
                "github.com", "raw.githubusercontent.com",
                "release-assets.githubusercontent.com",
                "objects.githubusercontent.com", "codeload.github.com"
            ]
            let http = response as? HTTPURLResponse
            guard error == nil,
                  let http,
                  (200...299).contains(http.statusCode),
                  let finalURL = http.url,
                  finalURL.scheme?.lowercased() == "https",
                  trustedHosts.contains(finalURL.host?.lowercased() ?? ""),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    statusMessage = "Download failed: \(error?.localizedDescription ?? "invalid GitHub response")."
                }
                return
            }
            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0, size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINNIXCustomization", code: 2, userInfo: [NSLocalizedDescriptionKey: "ZIP is empty or exceeds the 1 GB safety limit."])
                }
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINNIXCustomization", code: 3, userInfo: [NSLocalizedDescriptionKey: "GitHub response is not a ZIP archive."])
                }
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads/NIXVault", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                var destination = folder.appendingPathComponent(url.lastPathComponent)
                if FileManager.default.fileExists(atPath: destination.path) {
                    destination = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(url.lastPathComponent)")
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                DispatchQueue.main.async {
                    statusMessage = "Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
                }
            } catch {
                DispatchQueue.main.async {
                    statusMessage = "Download failed: \(error.localizedDescription)"
                }
            }
        }.resume()
    }

    private func saveBundledAsset(_ entry: NIXCustomizationEntry) {
        guard let relative = entry.bundledPath, let source = resourceURL(relative) else {
            statusMessage = "Bundled file is missing: \(entry.title)"
            return
        }
        do {
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("REINDownloads/NIXVault", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var destination = folder.appendingPathComponent(source.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                let suffix = String(UUID().uuidString.prefix(8))
                destination = folder.appendingPathComponent("\(suffix)_\(source.lastPathComponent)")
            }
            try FileManager.default.copyItem(at: source, to: destination)
            statusMessage = "Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }
}
