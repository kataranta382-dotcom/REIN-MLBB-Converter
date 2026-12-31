import Foundation

/// Verified game Skin IDs are kept separate from catalogue keys and website IDs.
/// IDs are resolved from explicit mappings or matching in-game artwork filenames;
/// row positions and opaque catalogue keys are never treated as game IDs.
enum REINOfficialSkinIDCatalog {
    struct Skin: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
        let rarity: String
        let baseID: String?

        var plus1000: String? {
            guard let baseID else { return nil }
            return REINScriptSkinID.resolve(sourceID: baseID, offset: 1000)
        }

        var plus2000: String? {
            guard let baseID else { return nil }
            return REINScriptSkinID.resolve(sourceID: baseID, offset: 2000)
        }
    }

    private static let freya: [Skin] = [
        Skin(id: "base:221", name: "Valkyrie", rarity: "Default", baseID: "221"),
        Skin(id: "base:222", name: "Dark Rose", rarity: "Basic", baseID: "222"),
        Skin(id: "base:223", name: "Dragon Hunter", rarity: "Starlight", baseID: "223"),
        Skin(id: "base:224", name: "Beach Sweetheart", rarity: "Summer", baseID: "224"),
        Skin(id: "base:225", name: "War Angel", rarity: "Lucky Box", baseID: "225"),
        Skin(id: "base:226", name: "Gladiator", rarity: "Elite", baseID: "226"),
        Skin(id: "base:227", name: "Christmas Carnival", rarity: "Christmas", baseID: "227"),
        Skin(id: "base:228", name: "Raven Shogun", rarity: "Epic", baseID: "228"),
        Skin(id: "base:229", name: "S.A.B.E.R. Manhunter", rarity: "S.A.B.E.R.", baseID: "229"),
        Skin(id: "base:2210", name: "Galactic Vanquisher", rarity: "Legend", baseID: "2210"),
        Skin(id: "base:2211", name: "Starborn Resolve", rarity: "Starlight", baseID: "2211"),
        Skin(id: "base:2212", name: "Blaze of Dawn / Ardent Blaze", rarity: "M8", baseID: "2212")
    ]

    static func defaultSkinName(forHeroName heroName: String) -> String? {
        let names: [String: String] = [
            "alpha": "Blade of Enmity",
            "selena": "Abyssal Witch",
            "bruno": "The Protector",
            "obsidia": "Sovereign of Darksend",
            "dori": "Shepherd of Smiles",
            "hirara": "Fallen Scarlet",
            "marcel": "Soul Photographer"
        ]
        return names[normalized(heroName)]
    }

    static func curatedSkins(forHeroName heroName: String) -> [Skin]? {
        normalized(heroName) == "freya" ? freya : nil
    }

    static func skins(for hero: REINJuanchoHeroCatalog.Hero) -> [Skin] {
        if let curated = curatedSkins(forHeroName: hero.name) {
            return curated
        }

        var result: [Skin] = []
        for item in hero.skins {
            let baseID = validatedBaseID(item.sourceSkinID, forHeroName: hero.name)
                ?? baseIDFromImageURL(item.imageURL, heroName: hero.name)
            let cleanName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanName.isEmpty else { continue }
            let stableID = baseID.map { "base:\($0)" } ?? "name:\(normalized(cleanName))"
            let choice = Skin(
                id: stableID,
                name: cleanName,
                rarity: item.type,
                baseID: baseID
            )
            if !result.contains(where: { $0.id == choice.id || normalized($0.name) == normalized(choice.name) }) {
                result.append(choice)
            }
        }

        if let defaultID = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: hero.name),
           !result.contains(where: { $0.baseID == defaultID }) {
            result.insert(
                Skin(
                    id: "base:\(defaultID)",
                    name: defaultSkinName(forHeroName: hero.name) ?? "Default",
                    rarity: "Default",
                    baseID: defaultID
                ),
                at: 0
            )
        }

        let prefix = heroIDPrefix(forHeroName: hero.name) ?? ""
        return result.sorted { lhs, rhs in
            if prefix.isEmpty {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            let leftNumber = lhs.baseID.flatMap { $0.hasPrefix(prefix) ? Int($0.dropFirst(prefix.count)) : nil }
            let rightNumber = rhs.baseID.flatMap { $0.hasPrefix(prefix) ? Int($0.dropFirst(prefix.count)) : nil }
            switch (leftNumber, rightNumber) {
            case let (left?, right?) where left != right: return left < right
            case (_?, nil): return true
            case (nil, _?): return false
            default: return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    /// Converts an artwork filename such as Hero224-portrait.png or
    /// Hero102210-portrait.png into a base ID only when it matches this hero.
    static func baseIDFromImageURL(_ url: URL?, heroName: String) -> String? {
        guard let url,
              let expression = try? NSRegularExpression(pattern: #"Hero([0-9]{2,})"#, options: [.caseInsensitive]) else {
            return nil
        }
        let filename = url.lastPathComponent
        let range = NSRange(filename.startIndex..<filename.endIndex, in: filename)
        guard let match = expression.firstMatch(in: filename, range: range),
              let digitsRange = Range(match.range(at: 1), in: filename) else {
            return nil
        }
        let digits = String(filename[digitsRange])
        let candidates = [digits, digits.hasPrefix("10") ? String(digits.dropFirst(2)) : ""]
        for candidate in candidates where !candidate.isEmpty {
            if let valid = validatedBaseID(candidate, forHeroName: heroName) {
                return valid
            }
        }
        return nil
    }

    static func validatedBaseID(_ raw: String?, forHeroName heroName: String) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.range(of: #"^[0-9]{2,9}$"#, options: .regularExpression) != nil,
              let prefix = heroIDPrefix(forHeroName: heroName),
              value.hasPrefix(prefix),
              value.count > prefix.count,
              let numeric = Int(value),
              numeric > 0 else {
            return nil
        }
        return value
    }

    static func heroIDPrefix(forHeroName heroName: String) -> String? {
        guard let defaultID = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: heroName),
              defaultID.count > 1 else {
            return nil
        }
        return String(defaultID.dropLast())
    }

    private static func normalized(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}
