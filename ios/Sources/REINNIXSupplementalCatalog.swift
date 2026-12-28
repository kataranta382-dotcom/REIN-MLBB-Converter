import Foundation

enum REINNIXSupplementalCatalog {
    private static let subdirectory = "NIXVault/NIXVaultData/flutter_assets/data/mlbb"

    static func heroCount(named resourceName: String) throws -> Int {
        guard let data = REINProtectedCatalogStore.shared.data(
            named: resourceName,
            subdirectory: subdirectory
        ) else {
            throw NSError(domain: "REINNIXSupplementalCatalog", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Missing protected NIX resource: \(resourceName).json"])
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let heroes = root["heroes"] as? [String: Any],
              heroes.count == 134 else {
            throw NSError(domain: "REINNIXSupplementalCatalog", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Invalid NIX hero data in \(resourceName).json"])
        }
        return heroes.count
    }
}
