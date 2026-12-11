import Foundation

/// Direct ZIP and image pairs discovered in the public Missnapokita repository trees.
enum REINMissnapokitaRepositoryCatalog {
    struct Entry: Identifiable {
        let id: UUID
        let hero: String
        let skin: String
        let fromSkin: String?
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
        guard let file = Bundle.main.url(forResource: "missnapokita_repository_packages", withExtension: "json", subdirectory: "Catalog"),
              let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["entries"] as? [[String: Any]] else { return [] }

        func string(_ value: Any?) -> String? {
            guard let raw = value as? String else { return nil }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        func url(_ raw: String?, archive: Bool) -> URL? {
            guard let raw, let value = URL(string: raw), value.scheme?.lowercased() == "https", value.host != nil else { return nil }
            if archive {
                let ext = URL(fileURLWithPath: value.path).pathExtension.lowercased()
                guard ext == "zip" || ext == "unity3d" else { return nil }
            }
            return value
        }
        func key(_ value: String) -> String {
            value.lowercased().filter { $0.isLetter || $0.isNumber }
        }

        func matchedImageURL(_ archiveRaw: String?, _ matches: Any?) -> URL? {
            guard let archiveRaw,
                  let matched = (matches as? [String])?.first,
                  let archive = URLComponents(string: archiveRaw),
                  archive.host?.lowercased() == "raw.githubusercontent.com" else { return nil }
            let parts = archive.path.split(separator: "/").map(String.init)
            guard parts.count >= 4 else { return nil }
            var image = URLComponents()
            image.scheme = "https"
            image.host = "raw.githubusercontent.com"
            image.path = "/\(parts[0])/\(parts[1])/\(parts[2])/\(matched)"
            return image.url
        }

        let heroArtwork = REINMissnapokitaHeroCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(item.hero) + "|" + key(item.skin), image)
        }
        let masterArtwork = REINMissnapokitaCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(item.hero) + "|" + key(item.skin), image)
        }
        let imageLookup = Dictionary(heroArtwork + masterArtwork, uniquingKeysWith: { first, _ in first })
        return rows.compactMap { row in
            guard let hero = string(row["hero"]),
                  let skin = string(row["skin"]),
                  let source = string(row["source"]),
                  let rawDownload = string(row["url"]),
                  let catalogDate = REINMissnapokitaMetadata.recentDate(
                    for: rawDownload,
                    explicit: string(row["sourceUpdatedAt"])
                  ),
                  let download = url(rawDownload, archive: true) else { return nil }
            let category = string(row["category"]) ?? "Custom Skins"
            let image = url(string(row["imageURL"]), archive: false)
                ?? matchedImageURL(rawDownload, row["matchedImages"])
                ?? imageLookup[key(hero) + "|" + key(skin)]
            let fromSkin = string(row["fromSkin"])
            let tags = row["tags"] as? [String] ?? []
            let labels = REINMissnapokitaMetadata.classification(
                tags: tags,
                skinName: skin,
                category: category
            )
            return Entry(
                id: UUID(),
                hero: hero.capitalized,
                skin: skin.capitalized,
                fromSkin: fromSkin,
                source: source,
                url: download,
                imageURL: image,
                category: category,
                tier: labels.tier,
                series: labels.series,
                catalogUpdatedAt: catalogDate
            )
        }
    }
}
