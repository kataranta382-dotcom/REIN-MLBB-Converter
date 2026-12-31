import Foundation

/// Loads the public MasterKit skin catalogue as metadata and remote package references.
/// The source JSON is bundled with the app; game files and artwork remain remote.
enum REINJuanchoMasterKitCatalog {
    static let entries: [REINCommunityPackageCatalog.Entry] = load()

    private static func load() -> [REINCommunityPackageCatalog.Entry] {
        var result: [REINCommunityPackageCatalog.Entry] = []
        var seen = Set<String>()

        func clean(_ value: Any?) -> String? {
            guard let raw = value as? String else { return nil }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }

        func enabled(_ value: Any?) -> Bool {
            (value as? Bool) ?? true
        }

        func object(_ name: String) -> Any? {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Catalog")
                    ?? Bundle.main.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONSerialization.jsonObject(with: data)
        }

        // Some Juancho/MasterKit categories are captured inside the bundled
        // source snapshot instead of being separate JSON resources.
        func masterKitSource(_ sourceName: String) -> Any? {
            guard let root = object("missnapokita_masterkit") as? [String: Any],
                  let sources = root["sources"] as? [String: Any],
                  let record = sources[sourceName] as? [String: Any] else { return nil }
            return record["data"]
        }

        func validZIP(_ raw: String?) -> String? {
            guard let raw,
                  let parts = URLComponents(string: raw),
                  parts.scheme?.lowercased() == "https",
                  let host = parts.host, !host.isEmpty,
                  URL(fileURLWithPath: parts.path).pathExtension.lowercased() == "zip" else { return nil }
            return parts.url?.absoluteString
        }

        func validLink(_ raw: String?) -> String? {
            guard let raw,
                  let parts = URLComponents(string: raw),
                  parts.scheme?.lowercased() == "https",
                  let host = parts.host, !host.isEmpty else { return nil }
            return parts.url?.absoluteString
        }

        func validImage(_ raw: String?) -> String? {
            guard let raw,
                  let parts = URLComponents(string: raw),
                  parts.scheme?.lowercased() == "https",
                  let host = parts.host, !host.isEmpty else { return nil }
            return parts.url?.absoluteString
        }

        func append(
            hero: String?,
            skin: String?,
            category: String,
            source: String,
            image: String?,
            download: String?,
            fromSkin: String? = nil,
            catalogSkinID: String? = nil,
            isEnabled: Bool
        ) {
            guard isEnabled, let hero = clean(hero), let skin = clean(skin) else { return }
            // Retain the artwork/name card even when a source URL is missing,
            // retired, or not a direct ZIP. Such entries remain non-downloadable.
            let safeDownload = validZIP(download) ?? ""
            let key = [
                category,
                hero.lowercased(),
                clean(fromSkin)?.lowercased() ?? "",
                skin.lowercased(),
                safeDownload.lowercased()
            ].joined(separator: "|")
            guard seen.insert(key).inserted else { return }

            // Store a UUID once while the static catalogue is loaded. Re-generating
            // IDs in the SwiftUI body would continually reset LazyVGrid image tasks.
            result.append(.init(
                id: UUID().uuidString,
                category: category,
                hero: hero,
                skin: skin,
                source: source,
                url: safeDownload,
                imageURL: validImage(image),
                fromSkin: clean(fromSkin),
                catalogSkinID: clean(catalogSkinID),
                linkURL: validLink(download)
            ))
        }

        // Full hero/skin package list (131 heroes, approximately 900 skin records).
        // Include every entry with a valid direct ZIP, even where upstream marks it
        // hidden, so the app's catalogue is not silently limited to featured items.
        if let root = (object("skins") ?? masterKitSource("masterkiter/skins.json")) as? [String: Any],
           let heroes = root["heroes"] as? [[String: Any]] {
            for hero in heroes {
                let heroName = clean(hero["name"]) ?? clean(hero["id"])
                for skin in hero["skins"] as? [[String: Any]] ?? [] {
                    append(
                        hero: heroName,
                        skin: clean(skin["skin_name"]) ?? clean(skin["name"]) ?? clean(skin["id"]),
                        category: "Skins",
                        source: "missnapokita/masterkiter • skins.json",
                        image: clean(skin["image"]),
                        download: clean(skin["script"]),
                        isEnabled: true
                    )
                }
            }
        }

        // Every skin-upgrade target remains its own card with the original base
        // skin, target name, artwork, and direct ZIP link kept together.
        if let root = (object("skin_upgrades") ?? masterKitSource("masterkiter/skin_upgrades.json")) as? [String: Any],
           let groups = root["skin_upgrades"] as? [[String: Any]] {
            for group in groups {
                let hero = clean(group["hero"])
                let baseSkin = clean(group["base_name"])
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    let targetType = clean(target["type"])?.lowercased()
                    append(
                        hero: hero,
                        skin: clean(target["name"]) ?? clean(target["id"]),
                        category: targetType == "backup" ? "Backup Slots" : "Skin Upgrades",
                        source: "missnapokita/masterkiter • skin_upgrades.json",
                        image: clean(target["image"]) ?? clean(group["base_image"]),
                        download: clean(target["script"]),
                        fromSkin: baseSkin,
                        isEnabled: true
                    )
                }
            }
        }

        // Custom and meme packages, including every target variant in each group.
        if let groups = (object("juancho_masterkit_custom")
            ?? masterKitSource("masterkiter/custom.json")) as? [[String: Any]] {
            for group in groups where enabled(group["enabled"]) {
                let hero = clean(group["hero_name"]) ?? clean(group["name"])
                append(
                    hero: hero,
                    skin: clean(group["skin_name"]) ?? "Backup",
                    category: "Backup Slots",
                    source: "missnapokita/masterkiter • custom.json",
                    image: clean(group["image"]),
                    download: clean(group["script"]),
                    isEnabled: enabled(group["enabled"])
                )
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    append(
                        hero: clean(target["hero_name"]) ?? hero,
                        skin: clean(target["skin_name"]) ?? clean(target["name"]),
                        category: "Custom Skins",
                        source: "missnapokita/masterkiter • custom.json",
                        image: clean(target["image"]),
                        download: clean(target["script"]),
                        isEnabled: enabled(target["enabled"]) && enabled(group["enabled"])
                    )
                }
            }
        }

        if let groups = (object("juancho_masterkit_meme")
            ?? masterKitSource("masterkiter/meme.json")) as? [[String: Any]] {
            for group in groups where enabled(group["enabled"]) {
                let hero = clean(group["hero_name"]) ?? clean(group["name"])
                append(
                    hero: hero,
                    skin: clean(group["skin_name"]) ?? "Backup",
                    category: "Meme Skins",
                    source: "missnapokita/masterkiter • meme.json",
                    image: clean(group["image"]),
                    download: clean(group["script"]),
                    isEnabled: enabled(group["enabled"])
                )
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    append(
                        hero: clean(target["hero_name"]) ?? clean(target["name"]) ?? hero,
                        skin: clean(target["skin_name"]),
                        category: "Meme Skins",
                        source: "missnapokita/masterkiter • meme.json",
                        image: clean(target["image"]),
                        download: clean(target["script"]),
                        isEnabled: enabled(target["enabled"]) && enabled(group["enabled"])
                    )
                }
            }
        }

        if let items = (object("juancho_masterkit_suggested")
            ?? masterKitSource("masterkiter/suggested.json")) as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["hero_name"]) ?? clean(item["hero_id"]),
                    skin: clean(item["skin_name"]),
                    category: "Suggested Skins",
                    source: "missnapokita/masterkiter • suggested.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: enabled(item["enabled"])
                )
            }
        }

        if let items = masterKitSource("masterkiter/radiantkits.json") as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["upgradable_skin"]) ?? "Radiant Kits",
                    skin: clean(item["name"]),
                    category: "Radiant Kits",
                    source: "missnapokita/masterkiter • radiantkits.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: true
                )
            }
        }

        // Tin0521's independently indexed ZIP archive is a separate catalogue source.
        // Preserve its source filename, base slot, direct ZIP URL and any exact artwork.
        if let root = object("tin0521_packages") as? [String: Any],
           let packages = root["entries"] as? [[String: Any]] {
            func normalizedKey(_ value: String) -> String {
                value.lowercased().filter { $0.isLetter || $0.isNumber }
            }
            func matchedMasterKitImage(hero: String, skin: String) -> String? {
                let heroKey = normalizedKey(hero)
                let skinKey = normalizedKey(skin)
                return result.first {
                    normalizedKey($0.hero) == heroKey
                        && normalizedKey($0.skin) == skinKey
                        && $0.imageURL != nil
                }?.imageURL
            }
            for item in packages {
                let hero = clean(item["hero"])
                let skin = clean(item["skin"])
                let exactImage = clean(item["imageURL"])
                let matchedImage: String? = {
                    guard let hero, let skin else { return nil }
                    return matchedMasterKitImage(hero: hero, skin: skin)
                }()
                append(
                    hero: hero,
                    skin: skin,
                    category: "Tin0521 Skins",
                    source: clean(item["source"]) ?? "tin0521/\(clean(item["repo"]) ?? "unknown")",
                    image: exactImage ?? matchedImage,
                    download: clean(item["url"]),
                    fromSkin: clean(item["fromSkin"]),
                    catalogSkinID: clean(item["catalogSkinID"]),
                    isEnabled: true
                )
            }
        }

        // The 2026 Missnapokita custom feed is intentionally merged into the
        // existing Custom Skins category. Invalid/non-ZIP links stay visible but
        // are never promoted to downloadable ZIP actions.
        if let items = object("missnapokita_hero_skins1") as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["name"]) ?? clean(item["hero_name"]),
                    skin: clean(item["skin_name"]),
                    category: "Custom Skins",
                    source: "missnapokita • hero_skins1.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: true
                )
            }
        }

        // Keep all published unreleased previews in a separate filter so users
        // can distinguish them from standard released replacement packages.
        if let root = object("unreleased") as? [String: Any],
           let items = root["items"] as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["hero"]),
                    skin: clean(item["name"]),
                    category: "Unreleased",
                    source: "Mr-Nutcracker/ntx • unreleased.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: enabled(item["enabled"])
                )
            }
        }

        if let items = object("missnapokita_hero_suggested") as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["hero_name"]) ?? clean(item["hero_id"]),
                    skin: clean(item["skin_name"]),
                    category: "Suggested Skins",
                    source: "missnapokita • hero_suggested.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: true
                )
            }
        }

        // Older custom feeds are retained as independent catalog sources; the
        // existing normalized key prevents exact ZIP duplicates from reappearing.
        for sourceName in ["missnapokita_hero_customSkins", "missnapokita_hero_customSkins_merged"] {
            if let items = object(sourceName) as? [[String: Any]] {
                for item in items {
                    append(
                        hero: clean(item["hero_name"]) ?? clean(item["name"]),
                        skin: clean(item["skin_name"]) ?? clean(item["name"]),
                        category: "Custom Skins",
                        source: "missnapokita • \(sourceName).json",
                        image: clean(item["image"]) ?? clean(item["image_url"]),
                        download: clean(item["script"]),
                        isEnabled: true
                    )
                }
            }
        }

        return result
    }
}
