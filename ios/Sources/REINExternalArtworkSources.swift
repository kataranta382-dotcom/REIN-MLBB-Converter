import Foundation

/// Stable identity key for exact hero + skin artwork matching.
enum REINExternalArtworkSources {
    static func matchKey(_ hero: String, _ skin: String) -> String {
        normalize(hero) + "|" + normalize(skin)
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }
}
