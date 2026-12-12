import Foundation

/// Artwork lookup limited to the bundled Juancho/MasterKit skin catalogue.
enum REINExternalArtworkSources {
    static func skinArtwork(hero: String, skin: String) -> URL? {
        let heroKey = normalize(hero)
        let skinKey = normalize(skin)
        guard !heroKey.isEmpty, !skinKey.isEmpty else { return nil }

        if let exact = REINJuanchoMasterKitCatalog.entries.first(where: {
            normalize($0.hero) == heroKey && normalize($0.skin) == skinKey
        }), let image = validImage(exact.imageURL) {
            return image
        }

        guard let tier = tierName(in: skinKey) else { return nil }
        let candidates = REINJuanchoMasterKitCatalog.entries.compactMap { item -> URL? in
            guard normalize(item.hero) == heroKey,
                  tierName(in: normalize(item.skin)) == tier else { return nil }
            return validImage(item.imageURL)
        }
        let unique = Dictionary(grouping: candidates, by: \.absoluteString)
        guard unique.count == 1 else { return nil }
        return candidates.first
    }

    private static func validImage(_ raw: String?) -> URL? {
        guard let raw,
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func tierName(in normalized: String) -> String? {
        let tiers = ["collector", "starlight", "special", "legend", "epic", "elite", "basic", "zodiac", "season"]
        return tiers.first {
            normalized == $0 || normalized.hasSuffix($0) || normalized.contains($0 + "to")
        }
    }
}
