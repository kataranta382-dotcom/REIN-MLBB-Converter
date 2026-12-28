import Foundation

/// Package metadata is served by REIN's authenticated catalog endpoint.
/// No upstream archive URLs are compiled into the app binary.
enum REINSkinCatalogData {
    struct Entry: Identifiable, Decodable {
        let id: String
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: String
        let imageURL: String?
    }

    static let entries: [Entry] = {
        guard let data = REINProtectedCatalogStore.shared.data(named: "rein_skin_catalog_static") else {
            return []
        }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }()
}
