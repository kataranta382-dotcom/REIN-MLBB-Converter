import Foundation

/// Local hero and skin index built only from the bundled Juancho/MasterKit catalogue.
/// No separate live skin service or third-party skin index is requested.
enum REINJuanchoHeroCatalog {
    struct Hero: Identifiable, Sendable {
        let id: Int
        let slug: String
        let name: String
        /// Explicit game Hero ID from source metadata; never infer from local row index.
        let gameHeroID: String?
        let portraitURL: URL?
        let role: String
        let lane: String
        let skins: [Skin]
    }

    struct Skin: Identifiable, Sendable {
        let id: Int
        /// Juancho's catalogue IDs are usually text keys (for example, aamon_001).
        /// Only a numeric value is exposed as a verified game Skin ID.
        let sourceSkinID: String?
        let catalogKey: String?
        let name: String
        let type: String
        let imageURL: URL?
        let downloadURL: URL?
        let fromSkin: String?
        let assetNames: [String]
        let zipScanStatus: String?
    }

    private static let indexedHeroes: [Hero] = loadBundledHeroes()

    static func fetchHeroes() async throws -> [Hero] {
        let result = indexedHeroes
        guard !result.isEmpty else { throw CatalogError.emptyCatalogue }
        return result
    }

    static func fetchAllHeroSkinDetails() async throws -> [Hero] {
        let result = indexedHeroes
        guard !result.isEmpty else { throw CatalogError.emptyCatalogue }
        return result
    }

    static func fetchSkinDetails(for hero: Hero) async throws -> [Skin] {
        guard let match = indexedHeroes.first(where: {
            $0.slug.localizedCaseInsensitiveCompare(hero.slug) == .orderedSame
                || $0.name.localizedCaseInsensitiveCompare(hero.name) == .orderedSame
        }) else {
            throw CatalogError.heroNotFound(hero.name)
        }
        return match.skins
    }

    private static func loadBundledHeroes() -> [Hero] {
        guard let root = loadSkinRoot(),
              let rows = root["heroes"] as? [[String: Any]] else { return [] }

        let zipIndex = loadZIPAssetIndex()

        var result = rows.enumerated().compactMap { heroIndex, rawHero -> Hero? in
            guard let rawName = clean(rawHero["name"]),
                  let slug = clean(rawHero["id"]) else { return nil }
            // Preserve the MasterKit source key/slug while showing the current
            // display spelling in the app.
            let name = rawName.localizedCaseInsensitiveCompare("Khalea") == .orderedSame
                ? "Kalea"
                : rawName

            let category = clean(rawHero["category"]) ?? "Other"
            let gameHeroID = clean(rawHero["hero_id"]) ?? clean(rawHero["heroId"]) ?? clean(rawHero["game_hero_id"])
            let rawSkins = rawHero["skins"] as? [[String: Any]] ?? []
            let skins = rawSkins.enumerated().compactMap { skinIndex, rawSkin -> Skin? in
                // Keep the catalogue key separate from a real numeric game Skin ID.
                // Juancho keys such as "aamon_001" are identifiers, not iSkinID values.
                let catalogKey = clean(rawSkin["catalog_key"])
                    ?? clean(rawSkin["id"])
                    ?? clean(rawSkin["slug"])
                let numericIDCandidate = clean(rawSkin["skin_id"])
                    ?? clean(rawSkin["skinId"])
                    ?? clean(rawSkin["game_skin_id"])
                    ?? clean(rawSkin["gameSkinId"])
                    ?? clean(rawSkin["iSkinID"])
                    ?? (catalogKey.flatMap { Int($0) == nil ? nil : $0 })
                guard let skinName = clean(rawSkin["skin_name"])
                        ?? clean(rawSkin["name"])
                        ?? catalogKey else { return nil }

                let tags = rawSkin["tags"] as? [[String: Any]] ?? []
                let explicitTier = clean(rawSkin["tier"]) ?? clean(rawSkin["rarity"]) ?? clean(rawSkin["skin_type"]) ?? clean(rawSkin["type"])
                let skinType = rarityName(in: tags, fallback: explicitTier ?? skinName)
                let explicitNumericID = numericIDCandidate.flatMap { value -> String? in
                    guard value.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }),
                          let parsed = Int(value), parsed > 0 else { return nil }
                    return value
                }
                // The bundled catalog often uses opaque keys (for example, aamon_003)
                // instead of game Skin IDs. When the artwork filename contains the
                // official HeroNNN portrait code, resolve it against this hero's
                // verified default-ID prefix. Never treat the catalog row number as an ID.
                let artworkNumericID = REINOfficialSkinIDCatalog.baseIDFromImageURL(
                    validHTTPSURL(clean(rawSkin["image"])),
                    heroName: name
                )
                let numericID = explicitNumericID
                    ?? artworkNumericID

                return Skin(
                    id: skinIndex + 1,
                    sourceSkinID: numericID,
                    catalogKey: catalogKey,
                    name: skinName,
                    type: skinType,
                    imageURL: validHTTPSURL(clean(rawSkin["image"])),
                    downloadURL: validZIPURL(clean(rawSkin["script"])),
                    fromSkin: nil,
                    assetNames: zipIndex[key(slug) + "|" + key(catalogKey ?? "")]?.assetFiles ?? [],
                    zipScanStatus: zipIndex[key(slug) + "|" + key(catalogKey ?? "")]?.scanStatus
                )
            }

            let portrait = skins.compactMap(\.imageURL).first
            return Hero(
                id: heroIndex + 1,
                slug: slug,
                name: name,
                gameHeroID: gameHeroID,
                portraitURL: portrait,
                role: category.capitalized,
                lane: "",
                skins: skins
            )
        }

        // Keep the Hero Scale picker current even when the older MasterKit skin
        // package snapshot does not yet contain a newly released hero. These
        // roster-only rows never invent downloadable ZIP entries or Skin IDs.
        let knownNames = loadKnownHeroNames()
        let knownKeys = Set(result.map { key($0.name) })
        for name in knownNames where !knownKeys.contains(key(name)) {
            let slug = name.lowercased()
                .replacingOccurrences(of: "&", with: "and")
                .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .joined(separator: "-")
            let role: String
            switch key(name) {
            case "dori": role = "Mage"
            case "hirara": role = "Assassin"
            case "marcel": role = "Support"
            default: role = "Other"
            }
            result.append(Hero(
                id: result.count + 1,
                slug: slug,
                name: name,
                gameHeroID: REINOfficialSkinIDCatalog.heroIDPrefix(forHeroName: name),
                portraitURL: nil,
                role: role,
                lane: "",
                skins: []
            ))
        }
        return result
    }

    private static func loadKnownHeroNames() -> [String] {
        // NutCracker is the independent current roster. Keep the historical
        // 131-name MasterKit source file untouched for existing catalog contracts.
        guard let url = Bundle.main.url(
            forResource: "nutcracker_catalog",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(forResource: "nutcracker_catalog", withExtension: "json"),
        let data = try? Data(contentsOf: url),
        let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let heroes = root["heroes"] as? [[String: Any]] else { return [] }
        return heroes.compactMap { item in
            guard let raw = item["name"] as? String else { return nil }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
    }

    private static func loadSkinRoot() -> [String: Any]? {
        // Prefer the separately bundled Juancho skins.json: it contains all
        // 900 hero/skin records. The embedded snapshot is a compatibility fallback.
        if let url = Bundle.main.url(
            forResource: "skins",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(forResource: "skins", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return root
        }

        guard let url = Bundle.main.url(
            forResource: "missnapokita_masterkit",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(forResource: "missnapokita_masterkit", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sources = root["sources"] as? [String: Any],
              let record = sources["masterkiter/skins.json"] as? [String: Any] else { return nil }
        return record["data"] as? [String: Any]
    }

    private struct ZIPAssetIndexRecord {
        let assetFiles: [String]
        let scanStatus: String
    }

    private static func key(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func loadZIPAssetIndex() -> [String: ZIPAssetIndexRecord] {
        guard let url = Bundle.main.url(
            forResource: "skin_zip_asset_index",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(forResource: "skin_zip_asset_index", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["entries"] as? [[String: Any]] else { return [:] }

        var result: [String: ZIPAssetIndexRecord] = [:]
        for row in rows {
            guard let heroID = clean(row["heroId"]),
                  let skinKey = clean(row["skinKey"]),
                  let status = clean(row["scanStatus"]) else { continue }
            result[key(heroID) + "|" + key(skinKey)] = ZIPAssetIndexRecord(
                assetFiles: row["assetFiles"] as? [String] ?? [],
                scanStatus: status
            )
        }
        return result
    }

    private static func rarityName(in tags: [[String: Any]], fallback: String) -> String {
        func category(_ raw: String?) -> String? {
            guard let raw else { return nil }
            let value = raw.lowercased().filter { $0.isLetter || $0.isNumber }
            if value.contains("backup") || value == "default" { return "Default" }
            if value == "common" || value == "basic" || value == "normal" || value == "nor" { return "Basic" }
            if value.contains("elite") { return "Elite" }
            if value.contains("special") || value == "spe" { return "Special" }
            if value.contains("dragontamer") { return "Epic" }
            if value.contains("epic") { return "Epic" }
            if value.contains("collector") { return "Collector" }
            if value.contains("legend") { return "Legend" }
            if value.contains("starlight") { return "Starlight" }
            if value.contains("season") { return "Season" }
            if value.contains("zodiac") { return "Zodiac" }
            if value.contains("mythic") { return "Mythic" }
            if value.contains("anniversary") { return "Anniversary" }
            return nil
        }
        for tag in tags {
            if let match = category(clean(tag["id"])) ?? category(clean(tag["name"])) {
                return match
            }
        }
        return category(fallback) ?? "Other"
    }

    private static func clean(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        let result = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    private static func validHTTPSURL(_ raw: String?) -> URL? {
        guard let raw,
              let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty else { return nil }
        return components.url
    }

    private static func validZIPURL(_ raw: String?) -> URL? {
        guard let url = validHTTPSURL(raw),
              url.pathExtension.lowercased() == "zip" else { return nil }
        return url
    }

    private enum CatalogError: LocalizedError {
        case emptyCatalogue
        case heroNotFound(String)

        var errorDescription: String? {
            switch self {
            case .emptyCatalogue:
                return "The bundled Juancho hero catalogue is empty or unreadable."
            case .heroNotFound(let hero):
                return "The Juancho catalogue has no hero record for \(hero)."
            }
        }
    }
}
