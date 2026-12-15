import Foundation

/// Loads the seven upstream JSON catalogues without flattening away their
/// nested hero, replacement, and map-variant relationships.
enum REINExternalCatalogData {
    struct Entry: Identifiable {
        let id: UUID
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: URL?
        let imageURL: URL?
        let category: String
    }

    static let entries: [Entry] = load()

    private static func load() -> [Entry] {
        var result: [Entry] = []
        var seenLinks = Set<String>()

        func append(
            id: String?,
            hero: String?,
            fromSkin: String? = nil,
            skin: String?,
            category: String,
            source: String,
            image: String?,
            links: [(String, String)],
            enabled: Bool = true
        ) {
            let heroName = clean(hero).isEmpty ? category : clean(hero)
            let skinName = clean(skin).isEmpty ? "Unnamed item" : clean(skin)
            let imageURL = REINExternalCatalogData.validURL(image)
            let validLinks: [(String, URL)] = enabled
                ? links.compactMap { pair in
                    guard let url = REINExternalCatalogData.validDownloadURL(pair.1) else { return nil }
                    return (pair.0, url)
                }
                : []

            if validLinks.isEmpty {
                let key = "\(category)|\(heroName)|\(skinName)|no-link"
                guard seenLinks.insert(key).inserted else { return }
                result.append(Entry(
                    id: UUID(uuidString: REINExternalCatalogData.clean(id)) ?? UUID(),
                    hero: heroName,
                    fromSkin: fromSkin,
                    skin: skinName,
                    source: source + (enabled ? "" : " • disabled upstream"),
                    url: nil,
                    imageURL: imageURL,
                    category: category
                ))
                return
            }

            for (label, url) in validLinks {
                let key = "\(category)|\(heroName)|\(skinName)|\(url.absoluteString)"
                guard seenLinks.insert(key).inserted else { continue }
                result.append(Entry(
                    id: UUID(),
                    hero: heroName,
                    fromSkin: fromSkin,
                    skin: label.isEmpty ? skinName : "\(skinName) • \(label)",
                    source: source,
                    url: url,
                    imageURL: imageURL,
                    category: category
                ))
            }
        }

        func loadObject(_ name: String) -> [String: Any]? {
            let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: name, withExtension: "json")
            guard let url, let data = try? Data(contentsOf: url),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return object
        }

        func dictionary(_ value: Any?) -> [String: Any] {
            value as? [String: Any] ?? [:]
        }

        func string(_ value: Any?) -> String? {
            guard let value = value as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        func isEnabled(_ value: Any?) -> Bool {
            (value as? Bool) ?? true
        }

        func links(_ item: [String: Any]) -> [(String, String)] {
            var values: [(String, String)] = []
            if let primary = string(item["script"]), REINExternalCatalogData.validDownloadURL(primary) != nil {
                values.append(("", primary))
            }
            if let backup = string(item["backup_script"]), REINExternalCatalogData.validDownloadURL(backup) != nil {
                values.append(("Backup", backup))
            }
            return values
        }

        if let root = loadObject("skins") {
            for heroValue in root["heroes"] as? [[String: Any]] ?? [] {
                let hero = string(heroValue["name"]) ?? string(heroValue["id"]) ?? "Unknown hero"
                for skin in heroValue["skins"] as? [[String: Any]] ?? [] {
                    append(
                        id: string(skin["id"]),
                        hero: hero,
                        skin: string(skin["skin_name"]) ?? string(skin["name"]),
                        category: "Skins",
                        source: "SHA-D0068991 • skins.json",
                        image: string(skin["image"]),
                        links: links(skin),
                        enabled: isEnabled(skin["enabled"]) && isEnabled(heroValue["enabled"])
                    )
                }
            }
        }

        if let root = loadObject("skin_upgrades") {
            for group in root["skin_upgrades"] as? [[String: Any]] ?? [] {
                let hero = string(group["hero"]) ?? "Unknown hero"
                let base = string(group["base_name"])
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    var targetLinks = links(target)
                    if targetLinks.isEmpty, let backup = string(group["backup_script"]) {
                        targetLinks.append(("Group backup", backup))
                    }
                    append(
                        id: string(target["id"]),
                        hero: hero,
                        fromSkin: base,
                        skin: string(target["name"]),
                        category: "Skin Upgrades",
                        source: "SHA-D0068991 • skin_upgrades.json",
                        image: string(target["image"]) ?? string(group["base_image"]),
                        links: targetLinks,
                        enabled: isEnabled(target["enabled"]) && isEnabled(group["enabled"])
                    )
                }
            }
        }

        if let root = loadObject("battle_recalls") {
            for group in root["replaceables"] as? [[String: Any]] ?? [] {
                let base = string(group["name"]) ?? "Battle Recall"
                for replacement in group["replacements"] as? [[String: Any]] ?? [] {
                    append(
                        id: string(replacement["id"]),
                        hero: base,
                        fromSkin: base,
                        skin: string(replacement["name"]),
                        category: "Recalls",
                        source: "SHA-D0068991 • battle_recalls.json",
                        image: string(replacement["image"]) ?? string(group["image"]),
                        links: links(replacement),
                        enabled: isEnabled(replacement["enabled"]) && isEnabled(group["enabled"])
                    )
                }
            }
        }

        let simpleCatalogues: [(String, String, String)] = [
            ("battle_emotes", "Emotes", "SHA-D0068991 • battle_emotes.json"),
            ("most_popular", "Most Popular", "SHA-D0068991 • most_popular.json"),
            ("unreleased", "Unreleased", "SHA-D0068991 • unreleased.json")
        ]
        for (file, category, source) in simpleCatalogues {
            guard let root = loadObject(file) else { continue }
            for item in root["items"] as? [[String: Any]] ?? [] {
                append(
                    id: string(item["id"]),
                    hero: string(item["hero"]) ?? category,
                    skin: string(item["name"]),
                    category: category,
                    source: source,
                    image: string(item["image"]),
                    links: links(item),
                    enabled: isEnabled(item["enabled"])
                )
            }
        }

        if let root = loadObject("maps") {
            for item in root["items"] as? [[String: Any]] ?? [] {
                let name = string(item["name"]) ?? "Map"
                let image = string(item["image"]) ?? (item["images"] as? [String])?.compactMap { validURL($0) }.first?.absoluteString
                let enabled = isEnabled(item["enabled"])
                var mapLinks: [(String, String)] = []
                for (variant, raw) in dictionary(item["variants"]) {
                    if let url = string(raw), REINExternalCatalogData.validDownloadURL(url) != nil { mapLinks.append((variant.capitalized, url)) }
                }
                for (variant, raw) in dictionary(item["backup_variants"]) {
                    if let url = string(raw) { mapLinks.append(("Backup \(variant.capitalized)", url)) }
                }
                if mapLinks.isEmpty, let script = string(item["script"]), REINExternalCatalogData.validDownloadURL(script) != nil {
                    mapLinks.append(("", script))
                }
                append(
                    id: string(item["id"]),
                    hero: "Maps",
                    skin: name,
                    category: "Maps",
                    source: "SHA-D0068991 • maps.json",
                    image: image,
                    links: mapLinks,
                    enabled: enabled
                )
            }
        }

        return result
    }

    struct SkinTag: Identifiable, Sendable {
        let id: String
        let name: String
        let file: String
        let iconURL: URL?
    }

    /// Exact hero + skin match from the bundled skin catalogue. Only the
    /// catalogue's first classification tag is surfaced; hero/role index tags
    /// are not mistaken for skin rarity or skin type.
    static func skinTags(for hero: String, skin: String) -> [SkinTag] {
        let key = "\(normalizedTagKey(hero))|\(normalizedTagKey(skin))"
        return bundledSkinTagIndex[key] ?? []
    }

    private static func normalizedTagKey(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private static let bundledSkinTagIndex: [String: [SkinTag]] = loadBundledSkinTagIndex()

    private static func loadBundledSkinTagIndex() -> [String: [SkinTag]] {
        let resource = Bundle.main.url(forResource: "skins", withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: "skins", withExtension: "json")
        guard let resource,
              let data = try? Data(contentsOf: resource),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let heroes = root["heroes"] as? [[String: Any]] else { return [:] }

        var result: [String: [SkinTag]] = [:]
        for hero in heroes {
            guard let heroName = hero["name"] as? String else { continue }
            for skin in hero["skins"] as? [[String: Any]] ?? [] {
                guard let skinName = (skin["skin_name"] as? String) ?? (skin["name"] as? String),
                      !skinName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
                let rawTags = skin["tags"] as? [[String: Any]] ?? []
                guard let first = rawTags.first else { continue }
                guard let name = first["name"] as? String,
                      !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
                let rawFile = first["file"] as? String ?? ""
                let rawIcon = first["icon"] as? String ?? ""
                let iconURL = validURL(rawIcon)
                let tag = SkinTag(
                    id: (first["id"] as? String) ?? name,
                    name: name,
                    file: rawFile,
                    iconURL: iconURL
                )
                let key = "\(normalizedTagKey(heroName))|\(normalizedTagKey(skinName))"
                result[key] = [tag]
            }
        }
        return result
    }

    /// Best available badge artwork for a live skin tag, sourced from the
    /// bundled package-catalogue tag metadata. Missing icons stay missing.
    static func skinTagIconURL(for tag: String) -> URL? {
        let key = tag.trimmingCharacters(in: .whitespacesAndNewlines).folding(
            options: [.caseInsensitive, .diacriticInsensitive], locale: .current
        )
        return skinTagIconIndex[key]
    }

    private static let skinTagIconIndex: [String: URL] = loadSkinTagIconIndex()

    private static func loadSkinTagIconIndex() -> [String: URL] {
        let resource = Bundle.main.url(forResource: "skins", withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: "skins", withExtension: "json")
        guard let resource,
              let data = try? Data(contentsOf: resource),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let heroes = root["heroes"] as? [[String: Any]] else {
            return [:]
        }

        var index: [String: URL] = [:]
        for hero in heroes {
            for skin in hero["skins"] as? [[String: Any]] ?? [] {
                for tag in skin["tags"] as? [[String: Any]] ?? [] {
                    guard let name = tag["name"] as? String,
                          let rawIcon = tag["icon"] as? String,
                          let components = URLComponents(string: rawIcon),
                          components.scheme?.lowercased() == "https",
                          let host = components.host, !host.isEmpty,
                          let url = components.url else { continue }
                    let key = name.trimmingCharacters(in: .whitespacesAndNewlines).folding(
                        options: [.caseInsensitive, .diacriticInsensitive], locale: .current
                    )
                    if !key.isEmpty, index[key] == nil {
                        index[key] = url
                    }
                }
            }
        }
        return index
    }

    private static func clean(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }


    private static func validDownloadURL(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty else { return nil }

        // GitHub /blob/ URLs return HTML. Convert direct archive paths to raw content.
        if host.lowercased() == "github.com" {
            let parts = components.path.split(separator: "/").map(String.init)
            if parts.count >= 5, parts[2] == "blob" {
                components.host = "raw.githubusercontent.com"
                components.path = "/" + ([parts[0], parts[1]] + Array(parts.dropFirst(3))).joined(separator: "/")
            }
        }

        let ext = URL(fileURLWithPath: components.path).pathExtension.lowercased()
        guard ext == "zip" || ext == "unity3d" else { return nil }
        return components.url
    }

    private static func validURL(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              let url = components.url else { return nil }
        return url
    }
}
