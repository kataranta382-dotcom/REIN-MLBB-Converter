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
            add(item.hero, item.skin, item.imageURL)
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

        // Prefer the first exact hero+skin match from the ordered source list.
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }()

    /// Tier fallback uses actual skin-art URLs from the bundled community
    /// catalogues. The legacy skins.json artwork fields are hero portraits, so
    /// they are deliberately excluded from skin previews.
    private static let indexedTierArtwork: [String: URL] = {
        var pairs: [(String, URL)] = []
        let supportedTiers: Set<String> = [
            "basic", "elite", "special", "epic", "starlight", "collector", "legend"
        ]

        func add(_ hero: String, _ skin: String, _ explicitTier: String?, _ rawImage: String?) {
            guard let rawImage, let image = validImage(rawImage) else { return }
            let inferredTier = explicitTier
                ?? REINMissnapokitaMetadata.classification(tags: [], skinName: skin).tier
            guard let tier = inferredTier.map(normalize),
                  supportedTiers.contains(tier) else { return }
            pairs.append((canonicalHeroKey(hero) + "|" + tier, image))
        }

        for item in REINMissnapokitaCatalog.entries {
            add(item.hero, item.skin, item.tier, item.imageURL?.absoluteString)
        }
        for item in REINMissnapokitaRepositoryCatalog.entries {
            add(item.hero, item.skin, item.tier, item.imageURL?.absoluteString)
        }
        for item in REINMissnapokitaHeroCatalog.entries {
            add(item.hero, item.skin, nil, item.imageURL?.absoluteString)
        }
        for item in REINJuanchoMasterKitCatalog.entries {
            add(item.hero, item.skin, nil, item.imageURL)
        }

        // Keep only unambiguous hero+rarity fallbacks. If this hero has
        // multiple different Epic/Collector images, require an exact skin match
        // rather than displaying a random target of the same rarity.
        let grouped = Dictionary(grouping: pairs, by: { $0.0 })
        var uniqueTierArtwork: [String: URL] = [:]
        for (key, candidates) in grouped {
            let distinctURLs = Set(candidates.map { $0.1.absoluteString })
            if distinctURLs.count == 1, let image = candidates.first?.1 {
                uniqueTierArtwork[key] = image
            }
        }
        return uniqueTierArtwork
    }()

    private static func validImage(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty else { return nil }
        let path = url.path.lowercased()
        // A hero portrait or generic default is never valid target-skin artwork.
        guard !path.contains("-portrait."),
              !path.contains("default_image"),
              !path.contains("default-image") else { return nil }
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
