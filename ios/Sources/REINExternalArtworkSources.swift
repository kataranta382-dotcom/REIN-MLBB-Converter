import Foundation

/// Stable identity key for exact hero + skin artwork matching.
enum REINExternalArtworkSources {
    static func matchKey(_ hero: String, _ skin: String) -> String {
        canonicalHeroKey(hero) + "|" + normalize(skin)
    }

    /// Finds exact artwork from the bundled hero/master/repository catalogues.
    /// Live MLBBDex artwork remains higher priority in the views.
    static func skinArtwork(hero: String, skin: String) -> URL? {
        indexedSkinArtwork[matchKey(hero, skin)]
    }

    private static let indexedSkinArtwork: [String: URL] = {
        let master = REINMissnapokitaCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (matchKey(item.hero, item.skin), image)
        }
        let hero = REINMissnapokitaHeroCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (matchKey(item.hero, item.skin), image)
        }
        let repository = REINMissnapokitaRepositoryCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (matchKey(item.hero, item.skin), image)
        }
        return Dictionary(master + hero + repository, uniquingKeysWith: { first, _ in first })
    }()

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
