import Foundation

/// Loads the full 16-file missnapokita/hero.json catalogue set.
enum REINMissnapokitaHeroCatalog {
    struct Entry: Identifiable {
        let id: UUID
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: URL?
        let imageURL: URL?
        let category: String
        let tier: String?
        let series: String?
        let catalogUpdatedAt: String?
    }

    static let entries: [Entry] = load()

    private static func load() -> [Entry] {
        let files = [
            "anime", "animeSkins", "custom", "customSkins", "customSkins_merged",
            "heroes1", "maps", "old", "oldSkins", "preparations", "recent",
            "skins_sa_upgrade", "skins1", "suggested", "swap", "swapSkins",
            "upgradable_skins"
        ]
        func clean(_ value: Any?) -> String? {
            guard let raw = value as? String else { return nil }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        func valid(_ raw: String?, archiveOnly: Bool) -> URL? {
            guard let raw,
                  var components = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  components.scheme?.lowercased() == "https",
                  let host = components.host, !host.isEmpty else { return nil }
            if host.lowercased() == "github.com" {
                let parts = components.path.split(separator: "/").map(String.init)
                if parts.count >= 5, parts[2] == "blob" {
                    components.host = "raw.githubusercontent.com"
                    components.path = "/" + ([parts[0], parts[1]] + Array(parts.dropFirst(3))).joined(separator: "/")
                }
            }
            guard let url = components.url else { return nil }
            if archiveOnly {
                let ext = URL(fileURLWithPath: url.path).pathExtension.lowercased()
                guard ext == "zip" || ext == "unity3d" else { return nil }
            }
            return url
        }
        func category(for file: String, item: [String: Any]) -> String {
            if file == "preparations" {
                switch (clean(item["tag"]) ?? "").lowercased() {
                case "recall", "recalls": return "Recalls"
                case "emote", "emotes": return "Emotes"
                case "trail", "trails": return "Trails"
                case "elimination": return "Elimination"
                case "map", "maps": return "Maps"
                default: return "Battle Effects"
                }
            }
            if file == "maps" { return "Maps" }
            if file == "skins_sa_upgrade" || file == "upgradable_skins" { return "Skin Upgrades" }
            if file == "custom" || file == "customSkins" || file == "customSkins_merged" { return "Custom Skins" }
            if file == "anime" || file == "animeSkins" { return "Anime Skins" }
            return "Skins"
        }

        var result: [Entry] = []
        var seen = Set<String>()
        for file in files {
            guard let url = Bundle.main.url(forResource: "missnapokita_hero_\(file)", withExtension: "json", subdirectory: "Catalog"),
                  let data = try? Data(contentsOf: url),
                  let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }

            for item in rows {
                let kind = category(for: file, item: item)
                let base = clean(item["upgradable_skin"])
                let hero = clean(item["hero_name"]) ?? clean(item["hero"]) ?? (file == "skins_sa_upgrade" ? kind : (file == "preparations" ? clean(item["tag"]) : clean(item["name"]))) ?? kind
                let skin: String
                if file == "skins_sa_upgrade" {
                    skin = clean(item["name"]) ?? "Upgrade"
                } else if file == "upgradable_skins" {
                    skin = base ?? clean(item["skin_name"]) ?? "Upgrade"
                } else if file == "maps" {
                    skin = clean(item["name"]) ?? "Map"
                } else {
                    skin = clean(item["skin_name"]) ?? clean(item["name"]) ?? "Backup"
                }
                let image = clean(item["image"]) ?? clean(item["image_url"])
                let link = clean(item["script"]) ?? clean(item["download"]) ?? clean(item["url"])
                let itemEnabled = (item["enabled"] as? Bool) ?? true
                let packageURL = itemEnabled ? valid(link, archiveOnly: true) : nil
                let imageURL = valid(image, archiveOnly: false)
                guard let catalogDate = REINMissnapokitaMetadata.recentDate(for: link)
                    ?? REINMissnapokitaMetadata.dateFromAsset(image) else { continue }
                let tags = [clean(item["tag"]), clean(item["rarity"]), clean(item["type"])].compactMap { $0 }
                let labels = REINMissnapokitaMetadata.classification(
                    tags: tags,
                    skinName: skin,
                    category: kind
                )
                let source = "missnapokita/hero.json • \(file).json"
                let key = [kind, hero.lowercased(), (base ?? "").lowercased(), skin.lowercased(), packageURL?.absoluteString ?? "no-link"].joined(separator: "|")
                guard seen.insert(key).inserted else { continue }
                result.append(Entry(
                    id: UUID(),
                    hero: hero,
                    fromSkin: (file == "skins_sa_upgrade" ? base : nil),
                    skin: skin,
                    source: source + (itemEnabled ? "" : " • disabled upstream"),
                    url: packageURL,
                    imageURL: imageURL,
                    category: kind,
                    tier: labels.tier,
                    series: labels.series,
                    catalogUpdatedAt: catalogDate
                ))
            }
        }
        return result
    }
}
