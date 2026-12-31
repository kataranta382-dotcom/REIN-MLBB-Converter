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
    var originalGroupID: String? = nil
    var originalGroupTitle: String? = nil
    var originalGroupImageURL: String? = nil
}

private struct NIXCustomizationGroup: Identifiable {
    let id: String
    let title: String
    let imageURL: String?
    let entries: [NIXCustomizationEntry]
}

struct REINNIXCustomizationView: View {
    var effectsOnly: Bool = false
    @State private var selectedCategory = "Preparation"
    @State private var searchText = ""
    @State private var entries: [String: [NIXCustomizationEntry]] = [:]
    @State private var counts: [String: Int] = [:]
    @State private var selectedEffectGroup: NIXCustomizationGroup?
    @State private var statusMessage: String?
    @State private var loadError: String?
    @State private var showCompletionAlert = false
    @State private var completionAlertTitle = "Download Complete"
    @State private var completionAlertMessage = ""

    // Show real catalog artwork when an item provides a verified image URL.
    private var categories: [String] {
        if effectsOnly { return ["Recall", "Battle Emotes", "Elimination", "Graffiti", "Notification", "Trail", "Respawn", "Battle Effects", "Borders", "Preparation", "Loading Intro"] }
        return [
        "Battle Emotes", "Recall", "Respawn", "Elimination", "Notification",
        "Trail", "Flying Vehicles", "Graffiti", "Radiant Kits", "Sacred Statues",
        "Preparation", "Loading Intro", "Backgrounds", "Background Sounds",
        "Templates & Restore", "Other Bundled"
        ]
    }
    private let red = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var visibleEntries: [NIXCustomizationEntry] {
        let rows = entries[selectedCategory] ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return rows }
        return rows.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.detail.localizedCaseInsensitiveContains(query) ||
            $0.status.localizedCaseInsensitiveContains(query) ||
            ($0.originalGroupTitle?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private var visibleGroups: [NIXCustomizationGroup] {
        var order: [String] = []
        var buckets: [String: [NIXCustomizationEntry]] = [:]
        for entry in visibleEntries {
            let key = entry.originalGroupID ?? entry.id
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(entry)
        }
        return order.compactMap { key in
            guard let grouped = buckets[key], let first = grouped.first else { return nil }
            let image = grouped.compactMap { $0.originalGroupImageURL ?? $0.imageURL }.first
            return NIXCustomizationGroup(
                id: key,
                title: first.originalGroupTitle ?? first.title,
                imageURL: image,
                entries: grouped
            )
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(effectsOnly ? "BATTLE EFFECTS" : "NIX ASSETS")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
            Text("Select a category to browse its catalog. Download is available only for linked packages.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                            searchText = ""
                        } label: {
                            Text(category.uppercased())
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
                    Text("\(visibleGroups.count) GROUPS • \(visibleEntries.count) OPTIONS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.58))
                }
                if visibleEntries.isEmpty {
                    messageCard("No records found in this category.", warning: false)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleGroups) { group in
                            groupCard(group)
                        }
                    }
                }
            }
            if let statusMessage {
                messageCard(statusMessage, warning: false)
            }
        }
        .onAppear {
            if selectedCategory == "Preparation" { selectedCategory = effectsOnly ? "Recall" : "Battle Emotes" }
            loadResources()
        }
        .alert(completionAlertTitle, isPresented: $showCompletionAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(completionAlertMessage)
        }
        .sheet(item: $selectedEffectGroup) { group in
            NavigationView {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ORIGINAL ITEM")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(red)
                        Text(group.title)
                            .font(.system(size: 18, weight: .black))
                            .foregroundColor(.white)
                        Text("\(group.entries.count) replacement / package option(s)")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.62))
                        LazyVStack(spacing: 8) {
                            ForEach(group.entries) { entry in
                                entryCard(entry)
                            }
                        }
                    }
                    .padding(13)
                }
                .background(Color(red: 0.012, green: 0.015, blue: 0.022))
                .navigationTitle(group.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") { selectedEffectGroup = nil }
                    }
                }
            }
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

    private func groupCard(_ group: NIXCustomizationGroup) -> some View {
        Button {
            selectedEffectGroup = group
        } label: {
            HStack(spacing: 10) {
                Group {
                    if let raw = group.imageURL, let url = URL(string: raw), url.scheme?.lowercased() == "https" {
                        AsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                ZStack {
                                    Color.white.opacity(0.07)
                                    Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                                }
                            }
                        }
                    } else {
                        ZStack {
                            Color.white.opacity(0.07)
                            Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                        }
                    }
                }
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 5) {
                    Text(group.title)
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text("\(group.entries.count) OPTION(S)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(red)
                    Text("\(group.entries.filter { $0.downloadURL != nil || $0.bundledPath != nil }.count) DOWNLOADABLE")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.58))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(red)
            }
            .padding(10)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func entryCard(_ entry: NIXCustomizationEntry) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Group {
                if let raw = entry.imageURL, let url = URL(string: raw), url.scheme == "https" {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            ZStack {
                                Color.white.opacity(0.07)
                                Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                            }
                        }
                    }
                } else {
                    ZStack {
                        Color.white.opacity(0.07)
                        Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                    }
                }
            }
            .frame(width: 76, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !entry.detail.isEmpty {
                    Text(entry.detail)
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.58))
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
                    Text("SAVE")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(red)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else if entry.downloadURL != nil {
                Button {
                    downloadExternal(entry)
                } label: {
                    Text("DOWNLOAD")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(red)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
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

    private func effectOriginalName(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [" → ", " -> ", " - ", " to "] {
            guard let range = value.range(of: separator, options: .caseInsensitive) else { continue }
            let original = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !original.isEmpty { return original }
        }
        return value
    }

    private func effectGroupKey(category: String, original: String) -> String {
        let normalized = original.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
        return "\(category.lowercased())|\(normalized)"
    }

    private func mergedUniqueEntries(_ lists: [[NIXCustomizationEntry]]) -> [NIXCustomizationEntry] {
        var seen = Set<String>()
        return lists.flatMap { $0 }.filter { entry in
            let key = (entry.downloadURL?.lowercased() ?? entry.id.lowercased())
            return seen.insert(key).inserted
        }
    }

    private func makeCatalogEntry(_ row: [String: Any], category: String, fallbackID: String = "") -> NIXCustomizationEntry {
        let name = string(row["name"])
        let id = string(row["id"]).isEmpty ? fallbackID : string(row["id"])
        let image = ["image", "image_url", "imageUrl", "thumbnail", "icon", "preview"].map { string(row[$0]) }.first { !$0.isEmpty } ?? ""
        let script = ["script", "download", "download_url", "url"].map { string(row[$0]) }.first { !$0.isEmpty } ?? ""
        let originalName = [
            "_reinOriginalGroupTitle", "original_name", "source_name", "parent_name", "base_name", "fromSkin"
        ].map { string(row[$0]) }.first { !$0.isEmpty } ?? effectOriginalName(name)
        let explicitGroupID = [
            "_reinOriginalGroupID", "original_id", "source_id", "parent_id", "base_id"
        ].map { string(row[$0]) }.first { !$0.isEmpty }
        let originalImage = [
            "_reinOriginalGroupImageURL", "original_image", "source_image", "parent_image", "base_image"
        ].map { string(row[$0]) }.first { !$0.isEmpty } ?? image
        let groupID = explicitGroupID ?? effectGroupKey(category: category, original: originalName)
        let sourceID = id.isEmpty ? "No catalog ID" : "Catalog ID: \(id)"
        let detail = [sourceID, string(row["description"])].filter { !$0.isEmpty }.joined(separator: " • ")
        return NIXCustomizationEntry(
            id: "\(category)-\(id.isEmpty ? name : id)",
            title: name.isEmpty ? "Unnamed \(category) item" : name,
            detail: detail,
            status: script.isEmpty ? "PREVIEW ONLY • NO DOWNLOAD LINK" : "PACKAGE LINK AVAILABLE",
            bundledPath: nil,
            downloadURL: script.isEmpty ? nil : script,
            imageURL: image.isEmpty ? nil : image,
            originalGroupID: groupID,
            originalGroupTitle: originalName.isEmpty ? (name.isEmpty ? "Unnamed \(category) item" : name) : originalName,
            originalGroupImageURL: originalImage.isEmpty ? nil : originalImage
        )
    }

    private func loadResources() {
        do {
            let radiant = try jsonObject("flutter_assets/data/radiant_kit.json") as? [String: Any] ?? [:]
            let graffiti = try jsonObject("flutter_assets/data/graffiti.json") as? [String: Any] ?? [:]
            let vehicle = try jsonObject("flutter_assets/data/flying_vehicle.json") as? [String: Any] ?? [:]
            let preparation = try jsonObject("flutter_assets/data/mlbb/preparation_en_US.json")
            let loadingScreens = try jsonObject("flutter_assets/data/loading_intro.json")
            let sounds = try jsonObject("flutter_assets/data/custom_bg_sounds.json") as? [String: Any] ?? [:]
            let manifest = try jsonObject("../nix_vault_manifest.json") as? [String: Any] ?? [:]

            let prepRows = objectRows(preparation) + objectRows((preparation as? [String: Any])?["data"]) + objectRows((preparation as? [String: Any])?["items"])
            let communityPrep = catalogRows("missnapokita_hero_preparations")
            let emoteRows = catalogRows("battle_emotes").filter {
                ($0["enabled"] as? Bool) ?? true
            }
            var recallRows: [[String: Any]] = []
            if let recallURL = Bundle.main.url(forResource: "battle_recalls", withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: "battle_recalls", withExtension: "json"),
               let data = try? Data(contentsOf: recallURL),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                for parent in root["replaceables"] as? [[String: Any]] ?? []
                    where (parent["enabled"] as? Bool) ?? true {
                    let parentID = string(parent["id"])
                    let parentName = string(parent["name"]).isEmpty ? "Recall \(parentID)" : string(parent["name"])
                    let parentImage = string(parent["image"])
                    for replacement in parent["replacements"] as? [[String: Any]] ?? []
                        where (replacement["enabled"] as? Bool) ?? true {
                        var row = replacement
                        if string(row["image"]).isEmpty { row["image"] = parent["image"] }
                        if string(row["script"]).isEmpty { row["script"] = parent["script"] }
                        let replacementName = string(row["name"])
                        row["name"] = replacementName.isEmpty ? parentName : replacementName
                        row["id"] = string(row["id"]).isEmpty ? "\(parentID)-\(replacementName.isEmpty ? "option" : replacementName)" : string(row["id"])
                        row["_reinOriginalGroupID"] = effectGroupKey(category: "Recall", original: parentName)
                        row["_reinOriginalGroupTitle"] = parentName
                        row["_reinOriginalGroupImageURL"] = parentImage
                        recallRows.append(row)
                    }
                }
            }
            let emotePrep = communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("emote") }
            let recallPrep = communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("recall") }
            let eliminationPrep = communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("elimination") }
            let notificationPrep = communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("notification") }
            let trailPrep = communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("trail") }

            func uniqueEntries(_ rows: [[String: Any]], category: String) -> [NIXCustomizationEntry] {
                var seen = Set<String>()
                return rows.enumerated().compactMap { index, row in
                    let entry = makeCatalogEntry(row, category: category, fallbackID: "\(category.lowercased().replacingOccurrences(of: " ", with: "-"))-\(index + 1)")
                    let key = entry.downloadURL?.lowercased() ?? entry.id.lowercased()
                    guard seen.insert(key).inserted else { return nil }
                    return entry
                }
            }

            var repositoryEffects: [String: [NIXCustomizationEntry]] = [:]
            let repositoryCategoryMap: [String: String] = [
                "Recalls": "Recall",
                "Emotes": "Battle Emotes",
                "Elimination": "Elimination",
                "Trails": "Trail",
                "Battle Effects": "Battle Effects",
                "Borders": "Borders",
                "Graffiti": "Graffiti",
                "Notification": "Notification",
                "Respawn": "Respawn"
            ]
            for item in REINMissnapokitaRepositoryCatalog.entries {
                guard let category = repositoryCategoryMap[item.category] else { continue }
                let sourceName = item.fromSkin?.trimmingCharacters(in: .whitespacesAndNewlines)
                let originalName = (sourceName?.isEmpty == false ? sourceName! : effectOriginalName(item.skin))
                let entry = NIXCustomizationEntry(
                    id: "repository-\(item.id.uuidString)",
                    title: item.skin,
                    detail: item.source,
                    status: item.url == nil ? "PREVIEW ONLY • NO DOWNLOAD LINK" : "PACKAGE LINK AVAILABLE",
                    bundledPath: nil,
                    downloadURL: item.url?.absoluteString,
                    imageURL: item.imageURL?.absoluteString,
                    originalGroupID: effectGroupKey(category: category, original: originalName),
                    originalGroupTitle: originalName,
                    originalGroupImageURL: item.imageURL?.absoluteString
                )
                repositoryEffects[category, default: []].append(entry)
            }

            entries["Battle Emotes"] = mergedUniqueEntries([
                uniqueEntries(emoteRows + emotePrep, category: "Battle Emotes"),
                repositoryEffects["Battle Emotes"] ?? []
            ])
            entries["Recall"] = mergedUniqueEntries([
                uniqueEntries(recallRows + recallPrep, category: "Recall"),
                repositoryEffects["Recall"] ?? []
            ])
            entries["Elimination"] = mergedUniqueEntries([
                uniqueEntries(eliminationPrep, category: "Elimination"),
                repositoryEffects["Elimination"] ?? []
            ])
            entries["Notification"] = uniqueEntries(notificationPrep, category: "Notification")
            entries["Trail"] = mergedUniqueEntries([
                uniqueEntries(trailPrep, category: "Trail"),
                repositoryEffects["Trail"] ?? []
            ])
            entries["Battle Effects"] = repositoryEffects["Battle Effects"] ?? []
            entries["Borders"] = repositoryEffects["Borders"] ?? []

            let radiantRows = objectRows(radiant["data"])
            let radiantUnavailable = Set(objectRows(radiant["unavailable"]).map { string($0["name"]) })
            let radiantCatalog = catalogRows("radiantkits")
            let radiantNIXEntries = radiantRows.map { row in
                let name = string(row["name"])
                let full = (row["full_effects"] as? Bool) ?? (string(row["backup_status"]) == "full" && name != "StarLight")
                let state = radiantUnavailable.contains(name) ? "UNAVAILABLE IN SOURCE INVENTORY" : (full ? "FULL EFFECT METADATA • SCRIPT ZIP EXTERNAL" : "PARTIAL / UI-ONLY SOURCE")
                return NIXCustomizationEntry(id: string(row["id"]), title: name, detail: string(row["description"]), status: state, bundledPath: nil, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }
            entries["Radiant Kits"] = uniqueEntries(radiantCatalog, category: "Radiant Kits") + radiantNIXEntries

            let graffitiRows = objectRows(graffiti["data"])
            let unavailableGraffiti = Set(objectRows(graffiti["unavailable"]).map { string($0["id"]) })
            entries["Graffiti"] = graffitiRows.map { row in
                let id = string(row["id"])
                let unavailable = unavailableGraffiti.contains(id)
                let linked = makeCatalogEntry(row, category: "Graffiti", fallbackID: id)
                return NIXCustomizationEntry(
                    id: id,
                    title: string(row["name"]),
                    detail: "Graffiti catalog ID: \(id)",
                    status: unavailable ? "MISSING EFFECT RESOURCE" : (linked.downloadURL == nil ? "PREVIEW ONLY • NO DOWNLOAD LINK" : "PACKAGE LINK AVAILABLE"),
                    bundledPath: nil,
                    downloadURL: unavailable ? nil : linked.downloadURL,
                    imageURL: linked.imageURL,
                    originalGroupID: linked.originalGroupID,
                    originalGroupTitle: linked.originalGroupTitle,
                    originalGroupImageURL: linked.originalGroupImageURL
                )
            }
            entries["Graffiti"] = mergedUniqueEntries([
                entries["Graffiti"] ?? [],
                repositoryEffects["Graffiti"] ?? []
            ])

            let vehicleData = objectRows(vehicle["data"])
            let targets = vehicleData.first?["targets"] as? [[String: Any]] ?? []
            let vehicleSlots = ["sand-cloud": "301234", "flying-moon": "301275", "astral-jellyfish": "301287"]
            entries["Flying Vehicles"] = targets.map { row in
                let id = string(row["id"])
                let slot = vehicleSlots[id] ?? ""
                let local = slot.isEmpty ? nil : "flyingvehicle/\(slot).zip"
                return NIXCustomizationEntry(id: id, title: string(row["name"]), detail: "Catalog ID: \(id) • \(string(row["description"]))", status: local == nil ? "PACKAGE NOT BUNDLED" : "MODEL, PLATFORM EFFECTS AND UI ZIP BUNDLED", bundledPath: local, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }

            // These categories remain visible even when the current source catalog has no verified records.
            entries["Respawn"] = uniqueEntries(communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("respawn") }, category: "Respawn")
            entries["Sacred Statues"] = uniqueEntries(communityPrep.filter { string($0["tag"]).localizedCaseInsensitiveContains("statue") }, category: "Sacred Statues")

            entries["Preparation"] = uniqueEntries(prepRows + communityPrep, category: "Preparation")
            let loadingRows = objectRows(loadingScreens) + objectRows((loadingScreens as? [String: Any])?["data"]) + objectRows((loadingScreens as? [String: Any])?["items"])
            entries["Backgrounds"] = loadingRows.map { row in
                let id = string(row["id"])
                let name = string(row["name"])
                let url = ["script", "download", "download_url", "url"].map { string(row[$0]) }.first { !$0.isEmpty } ?? ""
                let linked = makeCatalogEntry(row, category: "Loading Intro", fallbackID: id)
                return NIXCustomizationEntry(
                    id: "loading-\(id)",
                    title: name,
                    detail: "Loading screen • \(string(row["category"])) • Downloads \(string(row["download_count"]))",
                    status: "DIRECT GITHUB ZIP • CHECKED WHEN DOWNLOADING",
                    bundledPath: nil,
                    downloadURL: url.isEmpty ? nil : url,
                    imageURL: ["image", "image_url", "imageUrl", "thumbnail", "icon", "preview"].map { string(row[$0]) }.first { !$0.isEmpty },
                    originalGroupID: linked.originalGroupID,
                    originalGroupTitle: linked.originalGroupTitle,
                    originalGroupImageURL: linked.originalGroupImageURL
                )
            }

            entries["Loading Intro"] = entries["Backgrounds"]
            let soundRows = objectRows(sounds["data"])
            entries["Background Sounds"] = soundRows.map { row in
                let title = string(row["title"])
                return NIXCustomizationEntry(id: title, title: title, detail: string(row["artist"]), status: "CATALOG ENTRY — SOUND ZIP IS EXTERNAL, NOT IN APK", bundledPath: nil)
            }

            entries["Templates & Restore"] = [
                NIXCustomizationEntry(id: "bounce", title: "Bounce Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/bounce.zip"),
                NIXCustomizationEntry(id: "soft-pop", title: "Soft Pop Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/soft-pop.zip"),
                NIXCustomizationEntry(id: "quick-pop", title: "Quick Pop Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/quick-pop.zip"),
                NIXCustomizationEntry(id: "float", title: "Float Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/float.zip"),
                NIXCustomizationEntry(id: "restore-normal", title: "Restore Normal", detail: "Restoration protection package", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/restoration_protection/restore_normal.zip"),
                NIXCustomizationEntry(id: "enable-protection", title: "Enable Protection", detail: "Restoration protection package", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/restoration_protection/enable_protection.zip"),
                NIXCustomizationEntry(id: "maincity-bgm", title: "Main City BGM", detail: "Bundled BNK audio bank; copied unchanged", status: "BUNDLED BNK", bundledPath: "flutter_assets/data/bgm_templates/bgm_maincity.2021.bnk")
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
                return NIXCustomizationEntry(id: source, title: name, detail: "\(kind) • \(size) bytes", status: "BUNDLED ZIP", bundledPath: "\(folder)/\(name)")
            }

            counts["Battle Emotes"] = entries["Battle Emotes"]?.count ?? 0
            counts["Recall"] = entries["Recall"]?.count ?? 0
            counts["Respawn"] = entries["Respawn"]?.count ?? 0
            counts["Elimination"] = entries["Elimination"]?.count ?? 0
            counts["Notification"] = entries["Notification"]?.count ?? 0
            counts["Trail"] = entries["Trail"]?.count ?? 0
            counts["Battle Effects"] = entries["Battle Effects"]?.count ?? 0
            counts["Borders"] = entries["Borders"]?.count ?? 0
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
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              ["github.com", "raw.githubusercontent.com", "codeload.github.com"].contains(url.host?.lowercased() ?? "") else {
            statusMessage = "Blocked invalid external ZIP link for \(entry.title)."
            return
        }
        statusMessage = "Downloading \(entry.title)…"
        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
            let trustedHosts: Set<String> = [
                "github.com", "raw.githubusercontent.com", "release-assets.githubusercontent.com",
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
                // Validate ZIP central-directory metadata and safe paths before saving.
                let preflight = try REINSkinZIPPreflight.inspect(at: temporaryURL)
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads/NIXVault", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                var destination = folder.appendingPathComponent(url.lastPathComponent)
                if FileManager.default.fileExists(atPath: destination.path) {
                    destination = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(url.lastPathComponent)")
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                DispatchQueue.main.async {
                    statusMessage = "Saved after ZIP structure check (\(preflight.fileCount) files) to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
                    completionAlertTitle = "Download Complete"
                    completionAlertMessage = "ZIP structure checked (\(preflight.fileCount) files). Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
                    showCompletionAlert = true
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
            completionAlertTitle = "Saved Successfully"
            completionAlertMessage = "Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
            showCompletionAlert = true
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }
}
