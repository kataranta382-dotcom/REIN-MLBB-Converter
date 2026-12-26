import Foundation

/// Loads the ZIP catalogue indexed from Missnapokita's public repository trees.
/// Only verified MLBB hero names are accepted for skin packages; non-skin asset
/// repositories use their own catalogue labels instead of inventing hero names.
enum REINMissnapokitaRepositoryCatalog {
    struct Entry: Identifiable {
        let id: UUID
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: URL?
        let imageURL: URL?
        let category: String
        let tier: String?
        let series: String?
        let catalogUpdatedAt: String?
    }

    static let entries: [Entry] = load()

    private static func string(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func key(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static let heroAliases: [String: String] = [
        "alu": "Alucard", "bene": "Benedetta", "dy": "Dyrroth", "dyroth": "Dyrroth",
        "gus": "Gusion", "haya": "Hayabusa", "lance": "Lancelot", "guin": "Guinevere",
        "odeth": "Odette", "oddeth": "Odette", "sele": "Selena", "selana": "Selena",
        "yss": "Yi Sun-shin", "yz": "Yu Zhong", "paq": "Paquito", "mosov": "Moskov",
        "moscov": "Moskov", "leo": "Leomord", "js": "Johnson", "suyu": "Suyou",
        "suyuo": "Suyou", "aulos": "Aulus", "cylops": "Cyclops", "phov": "Phoveus",
        "bordy": "Brody", "mat": "Martis", "minsi": "Minsitthar", "fred": "Fredrinn",
        "lapu": "Lapu-Lapu", "popol": "Popol and Kupa", "wan": "Wanwan",
        "esme": "Esmeralda", "xb": "X.Borg", "clod": "Claude", "silvana": "Silvanna",
        "gatot": "Gatotkaca", "carmila": "Carmilla", "erithel": "Irithel", "mellisa": "Melissa",
        "fredrin": "Fredrinn", "guine": "Guinevere", "minotour": "Minotaur", "soyou": "Suyou",
        "wanwa": "Wanwan", "climt": "Clint", "fan": "Fanny", "frey": "Freya", "vexa": "Vexana",
        "hana": "Hanabi", "cecillion": "Cecilion", "nata": "Natalia", "bea": "Beatrix",
        "valintina": "Valentina", "fredlin": "Fredrinn", "nathalia": "Natalia",
        "minsithar": "Minsitthar", "moskov": "Moskov", "suyou": "Suyou", "lucax": "Lukas",
        "kagu": "Kagura", "louyi": "Luo Yi", "lou": "Luo Yi", "glo": "Gloo",
        "hil": "Hilda", "zhu": "Zhuxin", "mino": "Minotaur", "brod": "Brody",
        "lyla": "Layla", "noalan": "Nolan", "martiz": "Martis"
    ]

    private static func canonicalHero(_ raw: String) -> String {
        heroAliases[key(raw)] ?? raw
    }

    private static func heroNames() -> Set<String> {
        if let file = Bundle.main.url(forResource: "missnapokita_masterkit_hero_names", withExtension: "json", subdirectory: "Catalog"),
           let data = try? Data(contentsOf: file),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let names = root["heroes"] as? [String] {
            return Set(names.map(key))
        }

        // The generated helper file is optional. Fall back to heroes in the
        // bundled source catalogues so ordinary ZIP entries are not all hidden.
        let sourceHeroes = REINMissnapokitaCatalog.entries.map { key(canonicalHero($0.hero)) }
        let heroIndex = REINMissnapokitaHeroCatalog.entries.map { key(canonicalHero($0.hero)) }
        return Set(sourceHeroes + heroIndex)
    }

    private static func archiveURL(_ raw: String?) -> URL? {
        guard let raw, let value = URL(string: raw),
              value.scheme?.lowercased() == "https", value.host != nil else { return nil }
        let ext = URL(fileURLWithPath: value.path).pathExtension.lowercased()
        guard ext == "zip" || ext == "unity3d" else { return nil }
        return value
    }

    private static func imageURL(_ raw: String?) -> URL? {
        guard let raw, let value = URL(string: raw),
              value.scheme?.lowercased() == "https", value.host != nil else { return nil }
        let path = value.path.lowercased()
        if path.contains("-portrait.") || path.contains("default_image") || path.contains("default-image") {
            return nil
        }
        return value
    }

    /// Match only artwork whose filename explicitly identifies both the hero and
    /// the skin family. Timestamp-only image names remain unattached rather than
    /// being guessed from repository order.
    private static func tin0521ArtworkURL(
        for hero: String,
        skin: String,
        assets: [[String: Any]]
    ) -> URL? {
        let heroKey = key(canonicalHero(hero))
        let skinKey = key(skin)
        guard !heroKey.isEmpty, !skinKey.isEmpty else { return nil }

        var heroAliases = [heroKey]
        if heroKey == "cecilion" { heroAliases.append("cecillion") }
        if heroKey == "yi sunshin" || heroKey == "yisunshin" { heroAliases.append("yss") }

        var skinAliases = [skinKey]
        switch skinKey {
        case "vessel", "vessels", "soulvessel", "soulvessels":
            skinAliases += ["vessel", "vessels", "soul"]
        case "eternal", "ethernal":
            skinAliases += ["eternal", "ethernal"]
        case "valen", "valentine", "valentines":
            skinAliases += ["valen", "valentine", "valentines"]
        case "spongebob", "sponge":
            skinAliases += ["sponge", "spongebob"]
        case "star", "stars":
            skinAliases += ["star", "stars"]
        default:
            break
        }

        let candidates: [(filename: String, url: URL)] = assets.compactMap { row in
            guard string(row["kind"]) == "skin-artwork",
                  let filename = string(row["fileName"]) ?? string(row["path"]),
                  let rawURL = string(row["url"]),
                  let url = imageURL(rawURL) else { return nil }
            let filenameKey = key(URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent)
            guard heroAliases.contains(where: { filenameKey.contains($0) }),
                  skinAliases.contains(where: { filenameKey.contains($0) }) else { return nil }
            return (filename, url)
        }

        return candidates.sorted { lhs, rhs in
            let lhsWallpaper = lhs.filename.localizedCaseInsensitiveContains("wallpaper")
            let rhsWallpaper = rhs.filename.localizedCaseInsensitiveContains("wallpaper")
            if lhsWallpaper != rhsWallpaper { return !lhsWallpaper }
            return lhs.filename.localizedStandardCompare(rhs.filename) == .orderedAscending
        }.first?.url
    }

    private static func assetCategory(source: String, skin: String, proposed: String?) -> (String, String?) {
        let sourceKey = key(source)
        let skinKey = key(skin)
        if proposed == "Exclusive Skins" { return ("Exclusive Skins", "Exclusive Skins") }
        if let proposed,
           ["Maps", "Recalls", "Emotes", "Trails", "Borders", "Other Assets", "Battle Effects", "Elimination", "Graffiti", "Notification", "Respawn"].contains(proposed) {
            return (proposed, proposed)
        }
        if sourceKey == "missnapokitaupdatedskin" { return (proposed ?? "Skins", nil) }
        if sourceKey == "missnapokitaskins", skinKey == "commobilelegends" {
            return ("Other Assets", "Other Assets")
        }
        if sourceKey == "missnapokitaskins" {
            return (proposed ?? (skin.localizedCaseInsensitiveContains(" to ") ? "Skin Upgrades" : "Skins"), nil)
        }
        if sourceKey.contains("border") { return ("Borders", "Borders") }
        if sourceKey.contains("emote") || skinKey.contains("emote") { return ("Emotes", "Emotes") }
        if sourceKey.contains("graffiti") || skinKey.contains("graffiti") { return ("Graffiti", "Graffiti") }
        if sourceKey.contains("trail") || skinKey.contains("trail") { return ("Trails", "Trails") }
        if sourceKey.contains("notification") { return ("Notification", "Notification") }
        if sourceKey.contains("respawn") { return ("Respawn", "Respawn") }
        if skinKey.contains("loadingintro") { return ("Battle Effects", "Battle Effects") }
        if sourceKey.contains("recall") { return ("Recalls", "Recall Effects") }
        if sourceKey.contains("elimination") { return ("Elimination", "Elimination Effects") }
        if sourceKey.contains("map") { return ("Maps", "Maps") }
        if sourceKey.contains("radiant") { return ("Radiant Kits", "Radiant Kits") }
        if sourceKey.contains("vulcan") { return ("Vulcan Skins", nil) }
        if sourceKey.contains("anime") { return ("Anime Skins", nil) }
        if sourceKey.contains("custom") || sourceKey.contains("exclu") { return ("Custom Skins", nil) }
        if sourceKey.contains("upgrade") || sourceKey.contains("upgrafe") || skin.localizedCaseInsensitiveContains(" to ") {
            return ("Skin Upgrades", nil)
        }
        return (proposed ?? "Skins", nil)
    }

    static func load() -> [Entry] {
        guard let file = Bundle.main.url(forResource: "missnapokita_repository_packages", withExtension: "json", subdirectory: "Catalog"),
              let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["entries"] as? [[String: Any]] else { return [] }

        let knownHeroes = heroNames()
        let heroArtwork = REINMissnapokitaHeroCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(canonicalHero(item.hero)) + "|" + key(item.skin), image)
        }
        let masterArtwork = REINMissnapokitaCatalog.entries.compactMap { item -> (String, URL)? in
            guard let image = item.imageURL else { return nil }
            return (key(canonicalHero(item.hero)) + "|" + key(item.skin), image)
        }
        let imageLookup = Dictionary(heroArtwork + masterArtwork, uniquingKeysWith: { first, _ in first })

        var seenURLs = Set<String>()
        var result: [Entry] = []
        for row in rows {
            guard let rawSkin = string(row["skin"]),
                  let source = string(row["source"]),
                  let rawDownload = string(row["url"]),
                  let download = archiveURL(rawDownload) else { continue }
            let catalogDate = REINMissnapokitaMetadata.recentDate(
                for: rawDownload,
                explicit: string(row["sourceUpdatedAt"])
            )
            let sourceKey = source.lowercased()
            let includeIndexedRepository = sourceKey.hasPrefix("missnapokita/")
            guard catalogDate != nil || includeIndexedRepository else { continue }

            var rawHero = string(row["hero"]) ?? ""
            var skin = rawSkin
            var fromSkin = string(row["fromSkin"])
            let (category, assetHero) = assetCategory(source: source, skin: skin, proposed: string(row["category"]))

            if let assetHero {
                rawHero = assetHero
            } else {
                let hero = canonicalHero(rawHero)
                guard !hero.isEmpty, knownHeroes.contains(key(hero)) else { continue }
                rawHero = hero
            }

            if fromSkin == nil,
               let range = skin.range(of: " to ", options: [.caseInsensitive]) {
                let base = String(skin[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let target = String(skin[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !base.isEmpty && !target.isEmpty {
                    fromSkin = base.capitalized
                    skin = target
                }
            }

            let urlKey = download.absoluteString.lowercased()
            guard seenURLs.insert(urlKey).inserted else { continue }

            let exactImage = imageURL(string(row["imageURL"]))
            let matchedImage = assetHero == nil ? imageLookup[key(rawHero) + "|" + key(skin)] : nil
            let tags = row["tags"] as? [String] ?? []
            let labels = REINMissnapokitaMetadata.classification(
                tags: tags,
                skinName: skin,
                category: category
            )
            result.append(Entry(
                id: UUID(),
                hero: rawHero,
                fromSkin: fromSkin,
                skin: skin,
                source: source,
                url: download,
                imageURL: exactImage ?? matchedImage,
                category: category,
                tier: labels.tier,
                series: labels.series,
                catalogUpdatedAt: catalogDate
            ))
        }
        // Add every Tin0521 ZIP package using its exact upstream filename and
        // source URL. Artwork-only and metadata-only repositories are kept in
        // separate JSON resources and are never treated as downloadable skins.
        let tinArtworkRows: [[String: Any]] = {
            guard let assetFile = Bundle.main.url(
                forResource: "tin0521_assets",
                withExtension: "json",
                subdirectory: "Catalog"
            ),
            let assetData = try? Data(contentsOf: assetFile),
            let assetRoot = try? JSONSerialization.jsonObject(with: assetData) as? [String: Any],
            let assetRows = assetRoot["entries"] as? [[String: Any]] else { return [] }
            return assetRows
        }()

        if let tinFile = Bundle.main.url(forResource: "tin0521_packages", withExtension: "json", subdirectory: "Catalog"),
           let tinData = try? Data(contentsOf: tinFile),
           let tinRoot = try? JSONSerialization.jsonObject(with: tinData) as? [String: Any],
           let tinRows = tinRoot["entries"] as? [[String: Any]] {
            for row in tinRows {
                guard let rawHero = string(row["hero"]),
                      let source = string(row["source"]),
                      let rawSkin = string(row["skin"]),
                      let rawDownload = string(row["url"]),
                      let download = archiveURL(rawDownload),
                      URL(fileURLWithPath: download.path).pathExtension.lowercased() == "zip" else { continue }

                let urlKey = download.absoluteString.lowercased()
                guard seenURLs.insert(urlKey).inserted else { continue }

                let hero = canonicalHero(rawHero)
                let tags = row["tags"] as? [String] ?? []
                let labels = REINMissnapokitaMetadata.classification(
                    tags: tags,
                    skinName: rawSkin,
                    category: "Skins"
                )
                result.append(Entry(
                    id: UUID(),
                    hero: hero,
                    fromSkin: string(row["fromSkin"]),
                    skin: rawSkin,
                    source: source,
                    url: download,
                    imageURL: imageURL(string(row["imageURL"]))
                        ?? imageLookup[key(hero) + "|" + key(rawSkin)]
                        ?? tin0521ArtworkURL(for: hero, skin: rawSkin, assets: tinArtworkRows),
                    category: "Skins",
                    tier: string(row["tier"]) ?? labels.tier,
                    series: labels.series,
                    catalogUpdatedAt: nil
                ))
            }
        }

        return result
    }
}
