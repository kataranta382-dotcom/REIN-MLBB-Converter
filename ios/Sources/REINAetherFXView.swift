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

            let heroName = field(["heroName", "hero_name", "hero"], inherited: hero, fallback: "Unknown hero")
            let heroID = field(["heroId", "hero_id"], inherited: hero)
            let heroSlug = field(["heroSlug", "hero_slug", "slug"], inherited: hero, fallback: heroName)
            let skinID = field(["id", "skin_id"], fallback: "—")
            let skinName = field(["name", "skinName", "skin_name", "rawName"], fallback: "Unnamed skin")
            let modelStem = field(["replaceModelStem", "skinModelStem", "defModelStem", "codename"])
            let portraitStem = field(["replacePortraitStem", "portraitStem", "defPortraitStem"])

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

            if let selectedEntry {
                selectedSkinCard(selectedEntry)
            }

            Text("ID separation: AetherFX defSid / replaceSid are not REIN Skin ID Slot values. No automatic substitution or offset guessing is performed.")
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
            detailRow("Hero", entry.heroName + (entry.heroID == "—" ? "" : "  •  " + entry.heroID))
            detailRow("Skin", entry.skinName + "  •  Catalog ID " + entry.catalogSkinID)
            detailRow("Short ID", entry.shortID)
            detailRow("Tier / Tag", [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / ").isEmpty ? "—" : [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / "))
            detailRow("AetherFX defSid", entry.defSID)
            detailRow("AetherFX replaceSid", entry.replaceSID)
            detailRow("Effective target", entry.effectiveTargetSID)
            detailRow("Model stem", entry.modelStem)
            detailRow("Portrait stem", entry.portraitStem)
            detailRow("Custom scale", entry.customScale)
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
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let imported: [AetherFXCatalogEntry]
                if url.pathExtension.lowercased() == "zip" {
                    guard let archive = Archive(url: url, accessMode: .read) else {
                        throw NSError(domain: "REINAetherFXImport", code: 10,
                                      userInfo: [NSLocalizedDescriptionKey: "Hindi mabuksan ang AetherFX ZIP archive."])
                    }
                    let jsonEntries = archive.filter {
                        $0.type == .file && $0.path.lowercased().hasSuffix(".json")
                    }
                    guard !jsonEntries.isEmpty else {
                        throw NSError(domain: "REINAetherFXImport", code: 11,
                                      userInfo: [NSLocalizedDescriptionKey: "Valid ang ZIP, pero walang JSON catalog/manifest. Hindi pa puwedeng hulaan ang Hero/Skin IDs mula sa binary assets."])
                    }
                    guard jsonEntries.count <= 100 else {
                        throw NSError(domain: "REINAetherFXImport", code: 12,
                                      userInfo: [NSLocalizedDescriptionKey: "Sobra ang JSON entries sa ZIP; tinanggihan para sa safety."])
                    }
                    var valid: [(path: String, entries: [AetherFXCatalogEntry])] = []
                    for item in jsonEntries {
                        guard item.uncompressedSize <= 8 * 1024 * 1024 else { continue }
                        let components = item.path.split(separator: "/", omittingEmptySubsequences: false)
                        guard !components.contains(".."), !item.path.hasPrefix("/") else { continue }
                        var payload = Data()
                        try archive.extract(item) { chunk in
                            payload.append(chunk)
                        }
                        if let parsed = try? AetherFXCatalogEntry.parse(payload) {
                            valid.append((item.path, parsed))
                        }
                    }
                    guard !valid.isEmpty else {
                        throw NSError(domain: "REINAetherFXImport", code: 13,
                                      userInfo: [NSLocalizedDescriptionKey: "Walang valid AetherFX skin manifest sa ZIP. Kailangan ng supported heroes[].skins[] / skins[] JSON metadata."])
                    }
                    if valid.count > 1 {
                        let preferred = valid.filter {
                            let name = $0.path.lowercased()
                            return name.contains("aether") || name.contains("catalog") || name.contains("manifest") || name.contains("skin")
                        }
                        guard preferred.count == 1 else {
                            throw NSError(domain: "REINAetherFXImport", code: 14,
                                          userInfo: [NSLocalizedDescriptionKey: "Maraming JSON file ang mukhang catalog. Hindi ligtas pumili nang hulaan; ayusin ang ZIP para may iisang AetherFX manifest."])
                        }
                        imported = preferred[0].entries
                    } else {
                        imported = valid[0].entries
                    }
                } else {
                    let data = try Data(contentsOf: url)
                    imported = try AetherFXCatalogEntry.parse(data)
                }
                entries = imported
                catalogName = url.lastPathComponent
                selectedEntryID = imported.first?.id
                searchText = ""
            } catch {
                importError = error.localizedDescription
            }
        }
    }
}
