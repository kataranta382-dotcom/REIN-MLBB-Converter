import Foundation

/// Exact hero + skin artwork indexes from the bundled Juancho/MasterKit catalogues
/// and the companion community catalogues.
enum REINExternalArtworkSources {
    static func matchKey(_ hero: String, _ skin: String) -> String {
        canonicalHeroKey(hero) + "|" + normalize(skin)
    }

    /// Resolve an exact skin first, then a tier (e.g. Collector) for this hero.
    /// Tier fallback is important for package names such as "Basic to Collector".
    static func skinArtwork(hero: String, skin: String) -> URL? {
        let heroKey = canonicalHeroKey(hero)
        let requested = normalize(skin)
        guard !heroKey.isEmpty, !requested.isEmpty else { return nil }

        if let exact = indexedSkinArtwork[heroKey + "|" + requested] {
            return exact
        }

        if let tier = tierName(in: requested),
           let image = indexedTierArtwork[heroKey + "|" + tier] {
            return image
        }
        return nil
    }

    private static let indexedSkinArtwork: [String: URL] = {
        var pairs: [(String, URL)] = []

        func add(_ hero: String, _ skin: String, _ rawImage: String?) {
            guard let rawImage, let url = validImage(rawImage) else { return }
            pairs.append((matchKey(hero, skin), url))
        }

        for item in REINJuanchoMasterKitCatalog.entries {
            add(item.hero, item.skin, item.imageURL?.absoluteString)
        }
        for item in REINMissnapokitaCatalog.entries {
            add(item.hero, item.skin, item.imageURL?.absoluteString)
        }
        for item in REINMissnapokitaHeroCatalog.entries {
            add(item.hero, item.skin, item.imageURL?.absoluteString)
        }
        for item in REINMissnapokitaRepositoryCatalog.entries {
            add(item.hero, item.skin, item.imageURL?.absoluteString)
        }

        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }()

    /// Official skin records carry tier tags; their image URLs are the same
    /// target portraits used by the MasterKit catalogue.
    private static let indexedTierArtwork: [String: URL] = {
        guard let file = Bundle.main.url(forResource: "skins", withExtension: "json", subdirectory: "Catalog"),
              let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let heroes = root["heroes"] as? [[String: Any]] else { return [:] }

        var pairs: [(String, URL)] = []
        let tierTokens = ["basic", "elite", "special", "epic", "starlight", "collector", "legend"]

        for hero in heroes {
            guard let heroName = hero["name"] as? String else { continue }
            let heroKey = canonicalHeroKey(heroName)
            for skin in hero["skins"] as? [[String: Any]] ?? [] {
                guard let rawImage = skin["image"] as? String,
                      let image = validImage(rawImage) else { continue }
                let tags = (skin["tags"] as? [[String: Any]] ?? []).compactMap {
                    ($0["id"] as? String ?? $0["name"] as? String).map(normalize)
                }
                for tier in tierTokens where tags.contains(tier) {
                    pairs.append((heroKey + "|" + tier, image))
                }
            }
        }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }()

    private static func validImage(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private static func tierName(in normalized: String) -> String? {
        // Match whole normalized token sequences, not incidental substrings.
        let tiers = ["collector", "starlight", "special", "legend", "epic", "elite", "basic"]
        return tiers.first { normalized == $0 || normalized.hasSuffix($0) || normalized.contains($0 + "to") }
    }

    private static func canonicalHeroKey(_ value: String) -> String {
        let key = normalize(value)
        let aliases = [
            "moscov": "moskov",
            "mosov": "moskov",
            "guin": "guinevere",
            "lans": "lancelot"
        ]
        return aliases[key] ?? key
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }
}
