import Foundation

/// Community package metadata is loaded from the authenticated REIN catalog.
/// Upstream ZIP URLs are not compiled into the app binary.
enum REINCommunityPackageCatalog {
    struct Entry: Identifiable, Decodable {
        let id: String
        let category: String
        let hero: String
        let skin: String
        let source: String
        let url: String
        let imageURL: String?
        var fromSkin: String? = nil
        var catalogSkinID: String? = nil
        var fromSkinTier: String? = nil
        var linkURL: String? = nil
    }

    static let entries: [Entry] = {
        guard let data = REINProtectedCatalogStore.shared.data(named: "rein_community_package_catalog") else {
            return []
        }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }()
}
