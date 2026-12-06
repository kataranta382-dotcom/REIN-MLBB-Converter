import Foundation

/// Read-only hero and skin catalogue sourced from MLBBDex's public JSON API.
/// MLBBDex supplies identities and artwork only; it does not host conversion packages.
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
        let id: Int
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
            let loaded = try await withThrowingTaskGroup(of: (Int, Hero).self) { group in
                for (offset, stub) in batch.enumerated() {
                    group.addTask {
                        (offset, await fetchHeroWithRetry(stub))
                    }
                }
                var values: [(Int, Hero)] = []
                for try await value in group { values.append(value) }
                return values.sorted { $0.0 < $1.0 }.map { $0.1 }
            }
            heroes.append(contentsOf: loaded)
        }
        guard !heroes.isEmpty else { throw CatalogError.invalidHeroDetails }
        // Keep every hero from the authoritative index. A temporary detail-endpoint
        // failure must not silently remove that hero from the browser.
        return heroes
    }

    private static func fetchHeroWithRetry(_ stub: HeroStub) async -> Hero {
        for attempt in 0..<3 {
            do {
                return try await fetchHero(stub)
            } catch {
                if attempt < 2 {
                    try? await Task.sleep(nanoseconds: UInt64(attempt + 1) * 500_000_000)
                }
            }
        }
        return fallbackHero(stub)
    }

    private static func fallbackHero(_ stub: HeroStub) -> Hero {
        let matching = REINSkinCatalogData.entries.filter {
            normalized($0.hero) == normalized(stub.name)
                && isDirectPackage($0.url)
        }
        var seen = Set<String>()
        let skins: [Skin] = matching.enumerated().compactMap { index, entry in
            let key = normalized(entry.skin)
            guard !key.isEmpty, seen.insert(key).inserted else { return nil }
            return Skin(
                id: index + 1,
                name: entry.skin,
                type: entry.skin,
                imageURL: imageURL(entry.imageURL),
                downloadURL: URL(string: entry.url),
                fromSkin: entry.fromSkin
            )
        }
        let fallbackPortrait = matching.compactMap { imageURL($0.imageURL) }.first
        return Hero(
            id: stub.id,
            name: stub.name,
            portraitURL: fallbackPortrait,
            role: stub.roles.isEmpty ? "Other" : stub.roles,
            lane: stub.lanes,
            skins: skins
        )
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func isDirectPackage(_ value: String) -> Bool {
        guard let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host != "sfile.co", host != "www.sfile.co" else { return false }
        let ext = url.pathExtension.lowercased()
        return ext == "zip" || ext == "unity3d"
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
        let apiSkins: [Skin] = rawSkins.enumerated().compactMap { index, raw in
            guard let name = raw["name"] as? String else { return nil }
            let rawID = raw["id"]
            let idText = rawID.map { String(describing: $0) } ?? String(index + 1)
            let id = Int(idText) ?? index + 1
            let portraitPath = skinPortraits[idText] as? String
                ?? skinPortraits[String(id)] as? String
            let illustrationPath = illustrations[name] as? String
            let catalogueArtwork = REINSkinCatalogData.entries.first(where: {
                normalized($0.hero) == normalized(stub.name)
                    && (normalized($0.skin) == normalized(name)
                        || normalized($0.skin) == normalized(raw["rarity"] as? String ?? ""))
            }).flatMap { imageURL($0.imageURL) }
            let artwork = imageURL(portraitPath) ?? imageURL(illustrationPath) ?? catalogueArtwork
            let rarity = raw["rarity"] as? String ?? raw["label"] as? String ?? "Skin"
            return Skin(
                id: id,
                name: name,
                type: rarity,
                imageURL: artwork,
                downloadURL: nil,
                fromSkin: nil
            )
        }

        // Add community replacement targets that are not official MLBBDex skins
        // (for example custom "Vulcan" / "MSC" targets) so they appear in the
        // hero gallery and can be selected for an exact FROM -> TO package match.
        let heroPackages = REINSkinCatalogData.entries.enumerated().filter {
            normalized($0.element.hero) == normalized(stub.name)
                && $0.element.fromSkin != nil
                && URL(string: $0.element.url) != nil
        }
        var seenTargetKeys = Set(apiSkins.map { normalized($0.name) })
        let packageSkins: [Skin] = heroPackages.enumerated().compactMap { offset, pair in
            let entry = pair.element
            let targetKey = normalized(entry.skin)
            guard !targetKey.isEmpty, seenTargetKeys.insert(targetKey).inserted,
                  let url = URL(string: entry.url) else { return nil }
            return Skin(
                id: 1_000_000 + pair.offset,
                name: entry.skin,
                type: "Community replacement",
                imageURL: imageURL(entry.imageURL),
                downloadURL: url,
                fromSkin: entry.fromSkin
            )
        }
        let skins = apiSkins + packageSkins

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
