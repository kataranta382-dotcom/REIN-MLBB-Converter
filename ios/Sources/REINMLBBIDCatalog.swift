import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Read-only metadata lookup for the public MLBB reference catalogues.
///
/// Rone Arena supplies the numeric Hero ID. MLBBDex supplies each hero's
/// numbered skin catalogue and artwork metadata. These values are retained as
/// website-reference IDs only: they are never substituted for REIN's verified
/// source Skin ID Slot or the selected +1000/+2000 script offset.
enum REINMLBBIDCatalog {
    struct SkinRecord: Equatable, Sendable {
        let id: String
        let name: String
    }

    struct Metadata: Sendable {
        let heroID: String?
        /// Keys are normalized skin names; values are MLBBDex catalogue IDs.
        let skinIDs: [String: String]
        let fetchedAt: Date
    }

    private static let cacheLifetime: TimeInterval = 24 * 60 * 60
    private static let heroIndexCacheKey = "rein.mlbb.ids.rone.hero-index.v1"

    enum CatalogError: LocalizedError {
        case invalidURL
        case invalidResponse
        case heroNotFound(String)
        case noMatchingMetadata(String)

        var errorDescription: String? {
            switch self {
            case .invalidURL:
                return "The public catalogue URL is invalid."
            case .invalidResponse:
                return "The public catalogue returned an unreadable response."
            case .heroNotFound(let name):
                return "No exact Hero ID match was found for \(name)."
            case .noMatchingMetadata(let name):
                return "No public Hero ID or exact skin-name matches were found for \(name)."
            }
        }
    }

    /// Fetches a hero ID and skin catalogue IDs independently. Failure of one
    /// provider does not discard usable data from the other provider.
    static func fetchMetadata(
        for heroSlug: String,
        heroName: String,
        localSkinNames: [String] = [],
        forceRefresh: Bool = false
    ) async throws -> Metadata {
        let heroID = try? await fetchHeroID(for: heroName, forceRefresh: forceRefresh)
        let skinRecords = try? await fetchSkinRecords(for: heroSlug, forceRefresh: forceRefresh)
        let matched = matchedSkinIDs(
            localSkinNames: localSkinNames,
            records: skinRecords ?? []
        )

        guard heroID != nil || !matched.isEmpty else {
            throw CatalogError.noMatchingMetadata(heroName)
        }

        return Metadata(
            heroID: heroID,
            skinIDs: matched,
            fetchedAt: Date()
        )
    }

    static func fetchHeroID(for heroName: String, forceRefresh: Bool = false) async throws -> String {
        guard let url = URL(string: "https://arena.fastapicloud.dev/api/heroes?size=200&index=1&lang=en") else {
            throw CatalogError.invalidURL
        }
        let data = try await responseData(
            from: url,
            cacheKey: heroIndexCacheKey,
            forceRefresh: forceRefresh
        )
        guard let id = decodeHeroID(from: data, matching: heroName) else {
            throw CatalogError.heroNotFound(heroName)
        }
        return id
    }

    static func fetchSkinRecords(
        for heroSlug: String,
        forceRefresh: Bool = false
    ) async throws -> [SkinRecord] {
        let safeSlug = heroSlug.lowercased()
        guard !safeSlug.isEmpty,
              safeSlug.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }),
              let url = URL(string: "https://mlbbdex.com/api/v1/heroes/\(safeSlug)") else {
            throw CatalogError.invalidURL
        }
        let data = try await responseData(
            from: url,
            cacheKey: "rein.mlbb.ids.mlbbdex.\(safeSlug).v1",
            forceRefresh: forceRefresh
        )
        let records = decodeSkinRecords(from: data)
        guard !records.isEmpty else { throw CatalogError.invalidResponse }
        return records
    }

    /// Exact normalized-name matching only. Ambiguous duplicate names are
    /// omitted rather than guessed.
    static func matchedSkinIDs(
        localSkinNames: [String],
        records: [SkinRecord]
    ) -> [String: String] {
        let requestedNames = localSkinNames.isEmpty
            ? records.map(\.name)
            : localSkinNames
        var result: [String: String] = [:]

        for name in requestedNames {
            let key = nameKey(name)
            guard !key.isEmpty else { continue }
            let matches = records.filter { nameKey($0.name) == key }
            let identifiers = Set(matches.map(\.id))
            if matches.count == 1, identifiers.count == 1, let id = identifiers.first {
                result[key] = id
            }
        }
        return result
    }

    static func nameKey(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// Exposed for deterministic contract tests; does not perform network I/O.
    static func decodeHeroID(from data: Data, matching heroName: String) -> String? {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let payload = root["data"] as? [String: Any],
            let records = payload["records"] as? [[String: Any]]
        else { return nil }

        let wanted = nameKey(heroName)
        let matches: [String] = records.compactMap { record in
            guard
                let data = record["data"] as? [String: Any],
                let heroID = stringValue(data["hero_id"]),
                let hero = data["hero"] as? [String: Any],
                let heroData = hero["data"] as? [String: Any],
                let name = heroData["name"] as? String,
                nameKey(name) == wanted
            else { return nil }
            return heroID
        }
        let unique = Set(matches)
        return matches.count == 1 && unique.count == 1 ? unique.first : nil
    }

    /// Exposed for deterministic contract tests; preserves numeric IDs as text.
    static func decodeSkinRecords(from data: Data) -> [SkinRecord] {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let payload = root["data"] as? [String: Any],
            let skins = payload["skins"] as? [[String: Any]]
        else { return [] }

        return skins.compactMap { skin in
            guard
                let id = stringValue(skin["id"]),
                let name = skin["name"] as? String,
                !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return nil }
            return SkinRecord(
                id: id,
                name: name.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
    }

    private static func responseData(
        from url: URL,
        cacheKey: String,
        forceRefresh: Bool
    ) async throws -> Data {
        let defaults = UserDefaults.standard
        let timestampKey = cacheKey + ".fetchedAt"
        let cached = defaults.data(forKey: cacheKey)
        let timestamp = defaults.object(forKey: timestampKey) as? Double

        if !forceRefresh,
           let cached,
           let timestamp,
           Date().timeIntervalSince1970 - timestamp < cacheLifetime {
            return cached
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 15
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)
            guard
                let http = response as? HTTPURLResponse,
                (200...299).contains(http.statusCode),
                !data.isEmpty
            else {
                throw CatalogError.invalidResponse
            }

            defaults.set(data, forKey: cacheKey)
            defaults.set(Date().timeIntervalSince1970, forKey: timestampKey)
            return data
        } catch {
            // Continue to show the last successful catalogue snapshot when
            // the community service is temporarily unavailable.
            if let cached { return cached }
            throw error
        }
    }

    private static func stringValue(_ value: Any?) -> String? {
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }
}
