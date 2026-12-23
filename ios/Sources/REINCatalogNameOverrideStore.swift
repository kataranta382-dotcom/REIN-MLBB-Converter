import Foundation

/// Display-only catalog labels. Overrides never change game IDs, archive names,
/// source URLs, or the underlying catalog records.
struct REINCatalogDisplayNames: Equatable {
    let hero: String
    let skin: String
}

enum REINCatalogNameOverrideStore {
    private struct StoredNames: Codable {
        var hero: String?
        var skin: String?
    }

    private static func decode(_ json: String) -> [String: StoredNames] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: StoredNames].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    static func resolve(
        key: String,
        originalHero: String,
        originalSkin: String,
        storedJSON: String
    ) -> REINCatalogDisplayNames {
        let stored = decode(storedJSON)[key]
        return REINCatalogDisplayNames(
            hero: cleaned(stored?.hero) ?? originalHero,
            skin: cleaned(stored?.skin) ?? originalSkin
        )
    }

    static func updating(
        storedJSON: String,
        key: String,
        hero: String,
        skin: String,
        originalHero: String,
        originalSkin: String
    ) -> String {
        guard !key.isEmpty else { return storedJSON }
        var values = decode(storedJSON)
        var updated = StoredNames(
            hero: cleaned(hero),
            skin: cleaned(skin)
        )

        if updated.hero?.localizedCaseInsensitiveCompare(originalHero) == .orderedSame {
            updated.hero = nil
        }
        if updated.skin?.localizedCaseInsensitiveCompare(originalSkin) == .orderedSame {
            updated.skin = nil
        }

        if updated.hero == nil && updated.skin == nil {
            values.removeValue(forKey: key)
        } else {
            values[key] = updated
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(values),
              let result = String(data: data, encoding: .utf8) else {
            return storedJSON
        }
        return result
    }
}
