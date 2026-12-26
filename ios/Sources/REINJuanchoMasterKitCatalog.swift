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
            fromSkinTier: String? = nil,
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
                fromSkinTier: clean(fromSkinTier),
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
                let baseImageURL = validImage(clean(group["base_image"])).flatMap(URL.init(string:))
                let verifiedBaseSkinID = REINOfficialSkinIDCatalog.baseIDFromImageURL(
                    baseImageURL,
                    heroName: hero ?? ""
                )
                let sourceTagValues = group["skin_tags"] as? [String] ?? []
                let normalizedSourceTags = sourceTagValues.map {
                    $0.lowercased().filter { $0.isLetter || $0.isNumber }
                }
                let taggedSourceTier = normalizedSourceTags.first { $0.contains("elite") } != nil ? "Elite"
                    : normalizedSourceTags.first { $0.contains("legend") } != nil ? "Legend"
                    : normalizedSourceTags.first { $0.contains("epic") } != nil ? "Epic"
                    : normalizedSourceTags.first { $0.contains("collector") } != nil ? "Collector"
                    : normalizedSourceTags.first { $0.contains("starlight") } != nil ? "Starlight"
                    : normalizedSourceTags.first { $0.contains("special") } != nil ? "Special"
                    : normalizedSourceTags.first { $0.contains("zodiac") } != nil ? "Zodiac"
                    : normalizedSourceTags.first { $0.contains("season") } != nil ? "Season"
                    : nil
                // The bundled Aamon MasterKit row omits skin_tags for Noble Crest.
                // Its Elite tier is independently verified and is not inferred from its name.
                let curatedSourceTier = hero?.localizedCaseInsensitiveCompare("Aamon") == .orderedSame
                    && baseSkin?.localizedCaseInsensitiveCompare("Noble Crest") == .orderedSame
                    ? "Elite" : nil
                let sourceTier = clean(group["base_tier"])
                    ?? clean(group["rarity"])
                    ?? taggedSourceTier
                    ?? curatedSourceTier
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
                        catalogSkinID: verifiedBaseSkinID,
                        fromSkinTier: sourceTier,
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

        return result
    }
}
