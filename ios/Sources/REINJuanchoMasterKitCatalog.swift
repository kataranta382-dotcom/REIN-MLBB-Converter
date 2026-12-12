import Foundation

/// Loads the public MasterKit custom/meme/suggested catalogues as metadata.
/// Catalog IDs are labels from the source JSON; they are not MLBB numeric Skin ID Slots.
enum REINJuanchoMasterKitCatalog {
    static let entries: [REINCommunityPackageCatalog.Entry] = load()

    private static func load() -> [REINCommunityPackageCatalog.Entry] {
        var result: [REINCommunityPackageCatalog.Entry] = []
        var seen = Set<String>()
        var nextID = 0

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

        func validZIP(_ raw: String?) -> String? {
            guard let raw,
                  let parts = URLComponents(string: raw),
                  parts.scheme?.lowercased() == "https",
                  let host = parts.host, !host.isEmpty,
                  URL(fileURLWithPath: parts.path).pathExtension.lowercased() == "zip" else { return nil }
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
            isEnabled: Bool
        ) {
            guard isEnabled, let hero = clean(hero), let skin = clean(skin),
                  let download = validZIP(download) else { return }
            let key = [category, hero.lowercased(), skin.lowercased(), download.lowercased()].joined(separator: "|")
            guard seen.insert(key).inserted else { return }
            nextID += 1
            result.append(.init(
                id: "masterkit-\(nextID)",
                category: category,
                hero: hero,
                skin: skin,
                source: source,
                url: download,
                imageURL: validImage(image)
            ))
        }

        if let groups = object("juancho_masterkit_custom") as? [[String: Any]] {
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

        if let groups = object("juancho_masterkit_meme") as? [[String: Any]] {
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

        if let popular = object("most_popular") as? [String: Any],
           let items = popular["items"] as? [[String: Any]] {
            for item in items {
                append(
                    hero: clean(item["hero"]),
                    skin: clean(item["name"]) ?? clean(item["skin_name"]),
                    category: "Suggested Skins",
                    source: "missnapokita/masterkit • most_popular.json",
                    image: clean(item["image"]),
                    download: clean(item["script"]),
                    isEnabled: enabled(item["enabled"])
                )
            }
        }

        if let items = object("juancho_masterkit_suggested") as? [[String: Any]] {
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

        return result
    }
}
