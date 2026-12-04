import Foundation

/// Read-only artwork fallbacks from two public MLBB data projects.
/// MLBBDex contributes recent skin artwork; the Moonton scraper contributes
/// official hero portraits/splash art. Neither source supplies REIN package URLs.
enum REINExternalArtworkSources {
    private static let mlbbDexBase = URL(string: "https://mlbbdex.com")!
    private static let moontonEndpoint = URL(string: "https://api.gms.moontontech.com/api/gms/source/2669606/2756564")!

    static func fetchRecentSkinArtwork() async throws -> [String: URL] {
        let url = mlbbDexBase.appendingPathComponent("api/v1/skins")
            .appending(queryItems: [URLQueryItem(name: "limit", value: "100")])
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response)

        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = root?["data"] as? [[String: Any]] ?? []

        // The skins endpoint uses the hero slug; resolve it to the display name
        // used by REIN's package catalogue before matching.
        let heroesURL = mlbbDexBase.appendingPathComponent("api/v1/heroes")
        var heroesRequest = URLRequest(url: heroesURL)
        heroesRequest.timeoutInterval = 25
        heroesRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        let (heroesData, heroesResponse) = try await URLSession.shared.data(for: heroesRequest)
        try validate(heroesResponse)
        let heroesRoot = try JSONSerialization.jsonObject(with: heroesData) as? [String: Any]
        let heroRows = heroesRoot?["data"] as? [[String: Any]] ?? []
        let heroNames = Dictionary(
            heroRows.compactMap { row -> (String, String)? in
                guard let slug = row["slug"] as? String,
                      let name = row["name"] as? String else { return nil }
                return (slug, name)
            },
            uniquingKeysWith: { first, _ in first }
        )

        var output: [String: URL] = [:]
        for row in rows {
            guard let heroSlug = row["hero"] as? String,
                  let skin = row["name"] as? String,
                  let image = row["image"] as? String,
                  let imageURL = secureURL(image) else { continue }
            let heroName = heroNames[heroSlug] ?? heroSlug
            output[matchKey(heroName, skin)] = imageURL
        }
        return output
    }

    static func fetchMoontonHeroPortraits() async throws -> [String: URL] {
        var request = URLRequest(url: moontonEndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let payload: [String: Any] = [
            "pageSize": 200,
            "pageIndex": 1,
            "filters": [],
            "sorts": [["data": ["field": "hero_id", "order": "desc"], "type": "sequence"]],
            "fields": [],
            "object": []
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response)

        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let dataObject = root?["data"] as? [String: Any]
        let records = dataObject?["records"] as? [[String: Any]] ?? []
        var output: [String: URL] = [:]

        for record in records {
            guard let raw = record["data"] as? [String: Any] else { continue }
            let hero = (raw["hero"] as? [String: Any])?["data"] as? [String: Any] ?? raw
            guard let name = hero["name"] as? String else { continue }
            let candidate = (hero["smallmap"] as? String)
                ?? (hero["head"] as? String)
                ?? (raw["painting"] as? String)
                ?? (hero["painting"] as? String)
            if let candidate, let imageURL = secureURL(candidate) {
                output[normalize(name)] = imageURL
            }
        }
        return output
    }

    static func matchKey(_ hero: String, _ skin: String) -> String {
        normalize(hero) + "|" + normalize(skin)
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func secureURL(_ value: String) -> URL? {
        guard let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
}
