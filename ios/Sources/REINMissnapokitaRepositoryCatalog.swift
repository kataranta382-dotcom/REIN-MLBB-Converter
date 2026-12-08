import Foundation

/// Loads archive packages indexed from Missnapokita repository trees.
/// Filename parsing is conservative and normalizes common hero abbreviations.
enum REINMissnapokitaRepositoryCatalog {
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

    private static func string(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func key(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static let heroAliases: [String: String] = [
        "alu": "Alucard", "bene": "Benedetta", "dy": "Dyrroth", "dyroth": "Dyrroth",
        "gus": "Gusion", "haya": "Hayabusa", "lance": "Lancelot", "guin": "Guinevere",
        "odeth": "Odette", "oddeth": "Odette", "sele": "Selena", "selana": "Selena",
        "yss": "Yi Sun-Shin", "yz": "Yu Zhong", "paq": "Paquito", "mosov": "Moskov",
        "leo": "Leomord", "js": "Johnson", "suyu": "Suyou", "suyou": "Suyou"
    ]

    private static func canonicalHero(_ raw: String) -> String {
        heroAliases[key(raw)] ?? raw
    }

    private static func archiveURL(_ raw: String?) -> URL? {
        guard let raw, let value = URL(string: raw),
              value.scheme?.lowercased() == "https", value.host != nil else { return nil }
        let ext = URL(fileURLWithPath: value.path).pathExtension.lowercased()
        guard ext == "zip" || ext == "unity3d" else { return nil }
        return value
    }

    private static func imageURL(_ raw: String?) -> URL? {
        guard let raw, let value = URL(string: raw),
              value.scheme?.lowercased() == "https", value.host != nil else { return nil }
        let path = value.path.lowercased()
        if path.contains("-portrait.") || path.contains("default_image") || path.contains("default-image") {
            return nil
        }
        return value
    }

    private static func load() -> [Entry] {
        guard let file = Bundle.main.url(forResource: "missnapokita_repository_packages", withExtension: "json", subdirectory: "Catalog"),
              let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["entries"] as? [[String: Any]] else { return [] }

        let heroArtwork = REINMissnapokitaHeroCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(canonicalHero(item.hero)) + "|" + key(item.skin), image)
        }
        let masterArtwork = REINMissnapokitaCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(canonicalHero(item.hero)) + "|" + key(item.skin), image)
        }
        let imageLookup = Dictionary(heroArtwork + masterArtwork, uniquingKeysWith: { first, _ in first })

        return rows.compactMap { row in
            guard let rawHero = string(row["hero"]),
                  let rawSkin = string(row["skin"]),
                  let source = string(row["source"]),
                  let download = archiveURL(string(row["url"])) else { return nil }

            let hero = canonicalHero(rawHero)
            var skin = rawSkin
            var fromSkin = string(row["fromSkin"])
            if fromSkin == nil,
               let range = skin.range(of: " to ", options: [.caseInsensitive]) {
                let base = String(skin[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let target = String(skin[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !base.isEmpty && !target.isEmpty {
                    fromSkin = base.capitalized
                    skin = target
                }
            }

            let exactImage = imageURL(string(row["imageURL"]))
            let matchedImage = imageLookup[key(hero) + "|" + key(skin)]
            return Entry(
                id: UUID(),
                hero: hero,
                fromSkin: fromSkin,
                skin: skin.capitalized,
                source: source,
                url: download,
                imageURL: exactImage ?? matchedImage,
                category: string(row["category"]) ?? "Custom Skins"
            )
        }
    }
}
