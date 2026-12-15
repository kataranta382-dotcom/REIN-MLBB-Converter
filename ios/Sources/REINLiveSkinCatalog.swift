import Foundation

/// Read-only hero/skin metadata sourced from MLBBDex's public JSON API.
/// Skin IDs here are source-game IDs, never REIN Skin ID Slots or package links.
enum REINLiveSkinCatalog {
    private static let baseURL = URL(string: "https://mlbbdex.com")!
    private static let batchSize = 8

    struct Hero: Identifiable, Sendable {
        let id: Int
        let name: String
        let portraitURL: URL?
        let role: String
        let lane: String
        let skins: [Skin]
    }

    struct Skin: Identifiable, Sendable {
        /// Stable local integer used by SwiftUI lists and download state.
        let id: Int
        /// Exact numeric ID from the upstream game-data record; not a REIN slot ID.
        let sourceSkinID: String?
        let name: String
        /// Legacy display value, normally the source rarity/tier.
        let type: String
        let tier: String
        /// Upstream label, kept separate from rarity/tier.
        let skinTag: String
        let tags: [REINExternalCatalogData.SkinTag]
        let releaseDate: String?
        let availability: String?
        let isReleased: Bool?
        let imageURL: URL?
        let landscapeURL: URL?
        let downloadURL: URL?
        let fromSkin: String?
    }

    private struct HeroStub: Sendable {
        let slug: String
        let name: String
        let roles: String
        let lanes: String
        let id: Int
    }

    /// Loads every listed hero, then each hero's complete skin gallery.
    /// Requests are made in small batches to avoid overwhelming the public API.
    static func fetchHeroes() async throws -> [Hero] {
        let index = try await getJSON(path: "/api/v1/heroes")
        guard let rows = index["data"] as? [[String: Any]], !rows.isEmpty else {
            throw CatalogError.invalidHeroIndex
        }

        let stubs: [HeroStub] = rows.enumerated().compactMap { index, row in
            guard let slug = row["slug"] as? String,
                  let name = row["name"] as? String else { return nil }
            let roles = (row["roles"] as? [String] ?? []).joined(separator: " / ")
            let lanes = (row["lanes"] as? [String] ?? []).joined(separator: " / ")
            return HeroStub(slug: slug, name: name, roles: roles, lanes: lanes, id: index + 1)
        }

        var heroes: [Hero] = []
        for start in stride(from: 0, to: stubs.count, by: batchSize) {
            let batch = Array(stubs[start..<min(start + batchSize, stubs.count)])
            let loaded = try await withThrowingTaskGroup(of: (Int, Hero?).self) { group in
                for (offset, stub) in batch.enumerated() {
                    group.addTask {
                        do {
                            return (offset, try await fetchHero(stub))
                        } catch {
                            return (offset, nil as Hero?)
                        }
                    }
                }
                var values: [(Int, Hero?)] = []
                for try await value in group { values.append(value) }
                return values.sorted { $0.0 < $1.0 }.compactMap { $0.1 }
            }
            heroes.append(contentsOf: loaded)
        }
        guard !heroes.isEmpty else { throw CatalogError.invalidHeroDetails }
        return heroes
    }

    private static func fetchHero(_ stub: HeroStub) async throws -> Hero {
        let detail = try await getJSON(path: "/api/v1/heroes/\(stub.slug)")
        guard let record = detail["data"] as? [String: Any] else {
            throw CatalogError.invalidHeroDetail(stub.name)
        }

        let images = record["images"] as? [String: Any] ?? [:]
        let skinPortraits = images["skins"] as? [String: Any] ?? [:]
        let illustrations = record["illustrations"] as? [String: Any] ?? [:]
        let portrait = imageURL(images["portrait"] as? String)
            ?? imageURL(images["icon"] as? String)

        let rawSkins = record["skins"] as? [[String: Any]] ?? []
        let skins: [Skin] = rawSkins.enumerated().compactMap { index, raw in
            guard let name = raw["name"] as? String else { return nil }
            let rawID = raw["id"]
            let idText = rawID.map { String(describing: $0) } ?? ""
            let parsedID = Int(idText)
            let localID = (parsedID != nil && parsedID! > 0) ? parsedID! : index + 1
            let sourceSkinID = (parsedID != nil && parsedID! > 0) ? idText : nil
            let portraitPath = skinPortraits[idText] as? String
                ?? skinPortraits[String(localID)] as? String
            let illustrationPath = illustrations[name] as? String
            let skinPortraitURL = imageURL(portraitPath)
            let landscapeURL = imageURL(illustrationPath)
            let rarity = (raw["rarity"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let label = (raw["label"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let bundledTags = REINExternalCatalogData.skinTags(for: stub.name, skin: name)
            let effectiveTag = bundledTags.first?.name ?? label
            let displayTier = rarity.isEmpty ? (effectiveTag.isEmpty ? "Skin" : effectiveTag) : rarity
            return Skin(
                id: localID,
                sourceSkinID: sourceSkinID,
                name: name,
                type: displayTier,
                tier: rarity,
                skinTag: effectiveTag,
                tags: bundledTags,
                releaseDate: raw["release"] as? String,
                availability: raw["availability"] as? String,
                isReleased: raw["released"] as? Bool,
                imageURL: skinPortraitURL ?? landscapeURL,
                landscapeURL: landscapeURL,
                downloadURL: nil,
                fromSkin: nil
            )
        }

        return Hero(
            id: stub.id,
            name: record["name"] as? String ?? stub.name,
            portraitURL: portrait,
            role: stub.roles.isEmpty ? "Other" : stub.roles,
            lane: stub.lanes,
            skins: skins
        )
    }

    private static func getJSON(path: String) async throws -> [String: Any] {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw CatalogError.invalidURL
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CatalogError.invalidResponse
        }
        return root
    }

    private static func imageURL(_ path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        if let url = URL(string: path), url.scheme?.lowercased() == "https", url.host != nil {
            return url
        }
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL,
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }

    private enum CatalogError: LocalizedError {
        case invalidURL
        case invalidResponse
        case invalidHeroIndex
        case invalidHeroDetails
        case invalidHeroDetail(String)

        var errorDescription: String? {
            switch self {
            case .invalidURL:
                return "The MLBBDex API URL is invalid."
            case .invalidResponse:
                return "MLBBDex returned an unreadable JSON response."
            case .invalidHeroIndex:
                return "MLBBDex returned an empty or invalid hero list."
            case .invalidHeroDetails:
                return "MLBBDex did not return any readable hero details."
            case .invalidHeroDetail(let hero):
                return "MLBBDex returned invalid skin data for \(hero)."
            }
        }
    }
}
