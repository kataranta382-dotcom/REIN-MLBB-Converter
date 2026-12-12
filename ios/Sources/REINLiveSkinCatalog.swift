import Foundation

/// Read-only hero and skin catalogue sourced from MLBBDex's public JSON API.
/// MLBBDex supplies identities and artwork only; it does not host conversion packages.
enum REINLiveSkinCatalog {
    private static let baseURL = URL(string: "https://mlbbdex.com")!
    private static let batchSize = 8

    struct Hero: Identifiable, Sendable {
        let id: Int
        let slug: String
        let name: String
        let portraitURL: URL?
        let role: String
        let lane: String
        let skins: [Skin]
    }

    struct Skin: Identifiable, Sendable {
        let id: Int
        /// Numeric game Skin ID supplied by the source API; nil when absent/unverified.
        let sourceSkinID: String?
        let name: String
        let type: String
        let imageURL: URL?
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

    /// Load only the compact hero index when the Skin Browser opens.
    /// Skin detail requests are deferred until the user opens one hero.
    static func fetchHeroes() async throws -> [Hero] {
        let index = try await getJSON(path: "/api/v1/heroes")
        guard let rows = index["data"] as? [[String: Any]], !rows.isEmpty else {
            throw CatalogError.invalidHeroIndex
        }
        let heroes: [Hero] = rows.enumerated().compactMap { index, row in
            guard let slug = row["slug"] as? String,
                  let name = row["name"] as? String else { return nil }
            let roles = (row["roles"] as? [String] ?? []).joined(separator: " / ")
            let lanes = (row["lanes"] as? [String] ?? []).joined(separator: " / ")
            let images = row["images"] as? [String: Any] ?? [:]
            let portrait = imageURL(images["portrait"] as? String)
                ?? imageURL(images["icon"] as? String)
            return Hero(
                id: index + 1, slug: slug, name: name, portraitURL: portrait,
                role: roles.isEmpty ? "Other" : roles, lane: lanes, skins: []
            )
        }
        guard !heroes.isEmpty else { throw CatalogError.invalidHeroIndex }
        return heroes
    }

    /// Fetch skin details and exact skin artwork for the complete hero index.
    /// Requests are bounded to avoid opening all detail connections at once.
    static func fetchAllHeroSkinDetails() async throws -> [Hero] {
        let index = try await fetchHeroes()
        var resolved: [Hero] = []

        for offset in stride(from: 0, to: index.count, by: batchSize) {
            let end = min(offset + batchSize, index.count)
            let batch = Array(index[offset..<end])
            let details = await withTaskGroup(of: Hero?.self, returning: [Hero].self) { group in
                for hero in batch {
                    group.addTask {
                        guard let skins = try? await fetchSkinDetails(for: hero) else { return nil }
                        return Hero(
                            id: hero.id,
                            slug: hero.slug,
                            name: hero.name,
                            portraitURL: hero.portraitURL,
                            role: hero.role,
                            lane: hero.lane,
                            skins: skins
                        )
                    }
                }
                var values: [Hero] = []
                for await detail in group {
                    if let detail { values.append(detail) }
                }
                return values
            }
            resolved.append(contentsOf: details)
        }

        guard !resolved.isEmpty else { throw CatalogError.invalidHeroDetails }
        return resolved
    }

    /// Fetch skin metadata for one selected hero only.
    static func fetchSkinDetails(for hero: Hero) async throws -> [Skin] {
        let stub = HeroStub(
            slug: hero.slug, name: hero.name, roles: hero.role,
            lanes: hero.lane, id: hero.id
        )
        return try await fetchHero(stub).skins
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
            let rawIDText = rawID.map { String(describing: $0) } ?? ""
            let parsedID = Int(rawIDText)
            let id = (parsedID != nil && parsedID! > 0) ? parsedID! : index + 1
            let sourceSkinID = (parsedID != nil && parsedID! > 0) ? rawIDText : nil
            let idText = rawIDText.isEmpty ? String(id) : rawIDText
            let portraitPath = skinPortraits[idText] as? String
                ?? skinPortraits[String(id)] as? String
            let illustrationPath = illustrations[name] as? String
            let artwork = imageURL(portraitPath) ?? imageURL(illustrationPath)
            let rarity = raw["rarity"] as? String ?? raw["label"] as? String ?? "Skin"
            return Skin(
                id: id,
                sourceSkinID: sourceSkinID,
                name: name,
                type: rarity,
                imageURL: artwork,
                downloadURL: nil,
                fromSkin: nil
            )
        }

        return Hero(
            id: stub.id,
            slug: stub.slug,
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
