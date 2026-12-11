import Foundation

/// Date and skin-type metadata for the June–December 2026 Missnapokita catalogue.
enum REINMissnapokitaMetadata {
    static let cutoffDate = "2026-06-01"
    static let endDate = "2026-12-12"

    // Last-push dates verified from upstream GitHub repository metadata.
    // These are source-maintenance dates, not official MLBB release dates.
    private static let sourceDates: [String: String] = [
        "missnapokita/bisaya": "2026-12-10",
        "zetsuya05/nov29": "2026-11-29",
        "meow00001/files": "2026-10-22",
        "mr-nutcracker/ntx": "2026-11-28",
        "azizboy2007/td2389rop111": "2026-10-11",
        "missnapokita/bagong-custom-skins": "2026-07-29",
        "missnapokita/anime_aug26": "2026-09-14",
        "missnapokita/vulcan-skins": "2026-07-22",
        "missnapokita/sep26": "2026-09-14",
        "injector-origin/random-files": "2026-07-18",
        "missnapokita/maps": "2026-07-30",
        "missnapokita/custom-skin-ngayong-2026": "2026-07-30",
        "missnapokita/exclu": "2026-10-06"
    ]

    static func recentDate(for rawURL: String?, explicit: String? = nil) -> String? {
        if let explicit {
            let date = String(explicit.prefix(10))
            return isInWindow(date) ? date : nil
        }
        guard let rawURL else { return nil }
        // When the individual asset filename contains a YYYYMMDD stamp, use
        // that date rather than the repository's last-push date. This prevents
        // an old package in a recently updated repository from being labelled
        // as a new 2026 skin.
        if rawURL.range(of: #"20\\d{6}"#, options: .regularExpression) != nil {
            return dateFromAsset(rawURL)
        }
        guard let components = URLComponents(string: rawURL),
              let host = components.host?.lowercased(),
              host == "github.com" || host == "raw.githubusercontent.com" else { return nil }
        let parts = components.path.split(separator: "/").map(String.init)
        guard parts.count >= 2 else { return nil }
        let key = "\(parts[0])/\(parts[1])".lowercased()
        guard let date = sourceDates[key], isInWindow(date) else { return nil }
        return date
    }

    static func dateFromAsset(_ rawURL: String?) -> String? {
        guard let rawURL,
              let range = rawURL.range(of: #"20\d{6}"#, options: .regularExpression) else { return nil }
        let stamp = String(rawURL[range])
        guard stamp.count == 8 else { return nil }
        let date = "\(stamp.prefix(4))-\(stamp.dropFirst(4).prefix(2))-\(stamp.suffix(2))"
        return isInWindow(date) ? date : nil
    }

    private static func isInWindow(_ date: String) -> Bool {
        date >= cutoffDate && date <= endDate
    }

    static func classification(
        tags: [String],
        skinName: String,
        category: String? = nil
    ) -> (tier: String?, series: String?) {
        let tagKeys = Set(tags.map { normalize($0) })
        let skinKey = normalize(skinName)
        let tierOptions: [(String, String)] = [
            ("basic", "Basic"), ("elite", "Elite"), ("special", "Special"),
            ("epic", "Epic"), ("starlight", "Starlight"),
            ("collector", "Collector"), ("legend", "Legend")
        ]
        var tier = tierOptions.first(where: {
            tagKeys.contains($0.0) || skinKey.contains($0.0)
        })?.1
        if tier == nil, category == "Skins", ["default", "basic", "original"].contains(skinKey) {
            tier = "Basic"
        }

        let seriesOptions: [(String, String)] = [
            ("neobeast", "NeoBeast"), ("aspirants", "Aspirants"),
            ("aspirant", "Aspirants"), ("exorcist", "Exorcists"),
            ("starwars", "Star Wars"), ("kof", "KOF"),
            ("transformers", "Transformers"), ("zodiac", "Zodiac"),
            ("ducati", "Ducati"), ("soulvessels", "Soul Vessels"),
            ("naruto", "Naruto"), ("jjk", "Jujutsu Kaisen"),
            ("m1", "M1 Series"), ("m2", "M2 Series"),
            ("m3", "M3 Series"), ("m4", "M4 Series"), ("m5", "M5 Series"),
            ("m6", "M6 Series"), ("msc", "MSC"), ("valentine", "Valentine"),
            ("halloween", "Halloween"), ("christmas", "Christmas"),
            ("summer", "Summer"), ("anniversary", "Anniversary")
        ]
        var series = seriesOptions.first(where: {
            tagKeys.contains($0.0) || skinKey.contains($0.0)
        })?.1

        if category == "Vulcan Skins" { series = "Vulcan" }
        if category == "Anime Skins", series == nil { series = "Anime" }
        if category == "Custom Skins", tier == nil, series == nil { series = "Custom" }
        if category == "Skin Upgrades", tier == nil, series == nil { series = "Skin Upgrade" }
        return (tier, series)
    }

    private static func normalize(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// Additional catalogs and indexed ZIP assets collected from missnapokita repositories.
/// The original source JSON is bundled unchanged in Catalog/missnapokita_masterkit.json.
enum REINMissnapokitaCatalog {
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

    private static func load() -> [Entry] {
        guard let file = Bundle.main.url(forResource: "missnapokita_masterkit", withExtension: "json", subdirectory: "Catalog"),
              let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sources = root["sources"] as? [String: Any] else { return [] }

        func object(_ source: String) -> Any? {
            (sources[source] as? [String: Any])?["data"]
        }
        func string(_ value: Any?) -> String? {
            guard let value = value as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        func enabled(_ value: Any?) -> Bool { (value as? Bool) ?? true }
        func normalized(_ value: String) -> String {
            value.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let heroAliases: [String: String] = [
            "alu": "Alucard", "bene": "Benedetta", "dy": "Dyrroth", "dyroth": "Dyrroth",
            "gus": "Gusion", "haya": "Hayabusa", "lance": "Lancelot", "guin": "Guinevere",
            "odeth": "Odette", "oddeth": "Odette", "sele": "Selena", "selana": "Selena",
            "yss": "Yi Sun-shin", "yz": "Yu Zhong", "paq": "Paquito", "mosov": "Moskov",
            "moscov": "Moskov", "leo": "Leomord", "js": "Johnson", "suyu": "Suyou",
            "suyuo": "Suyou", "aulos": "Aulus", "cylops": "Cyclops", "phov": "Phoveus",
            "bordy": "Brody", "mat": "Martis", "minsi": "Minsitthar", "fred": "Fredrinn",
            "lapu": "Lapu-Lapu", "popol": "Popol and Kupa", "wan": "Wanwan",
            "esme": "Esmeralda", "xb": "X.Borg", "clod": "Claude", "silvana": "Silvanna",
            "gatot": "Gatotkaca", "fan": "Fanny", "frey": "Freya", "vexa": "Vexana",
            "hana": "Hanabi", "cecillion": "Cecilion", "nata": "Natalia", "bea": "Beatrix",
            "valintina": "Valentina", "fredlin": "Fredrinn", "nathalia": "Natalia",
            "kagu": "Kagura", "louyi": "Luo Yi", "lou": "Luo Yi", "glo": "Gloo",
            "hil": "Hilda", "zhu": "Zhuxin", "mino": "Minotaur", "brod": "Brody",
            "lyla": "Layla", "noalan": "Nolan", "martiz": "Martis", "brun": "Bruno",
            "kim": "Kimmy", "kag": "Kagura", "les": "Lesley", "cy": "Cyclops",
            "flryn": "Floryn", "jh": "Johnson", "luo": "Luo Yi", "tig": "Tigreal",
            "chang": "Chang'e", "sil": "Silvanna", "phrasa": "Pharsa", "ace": "Phoveus"
        ]
        func canonicalHero(_ raw: String) -> String {
            heroAliases[normalized(raw)] ?? raw.capitalized
        }
        func validURL(_ raw: String?) -> URL? {
            guard let raw,
                  var parts = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  parts.scheme?.lowercased() == "https",
                  let host = parts.host, !host.isEmpty else { return nil }
            if host.lowercased() == "github.com" {
                let path = parts.path.split(separator: "/").map(String.init)
                if path.count >= 5, path[2] == "blob" {
                    parts.host = "raw.githubusercontent.com"
                    parts.path = "/" + ([path[0], path[1]] + Array(path.dropFirst(3))).joined(separator: "/")
                }
            }
            guard let url = parts.url else { return nil }
            return url
        }
        func imageURL(_ raw: String?) -> URL? {
            guard let url = validURL(raw) else { return nil }
            let path = url.path.lowercased()
            // Hero portraits are not skin-specific artwork; never show them as skin previews.
            if path.contains("-portrait.") || path.contains("default_image") || path.contains("default-image") {
                return nil
            }
            return url
        }
        func downloadURL(_ raw: String?) -> URL? {
            guard let url = validURL(raw) else { return nil }
            let ext = URL(fileURLWithPath: url.path).pathExtension.lowercased()
            return (ext == "zip" || ext == "unity3d") ? url : nil
        }

        var output: [Entry] = []
        var seen = Set<String>()
        var skinImages: [String: String] = [:]
        var skinTags: [String: [String]] = [:]
        for item in REINMissnapokitaHeroCatalog.entries {
            if let image = item.imageURL {
                skinImages[normalized(canonicalHero(item.hero)) + "|" + normalized(item.skin)] = image.absoluteString
            }
        }

        func add(
            hero: String?,
            skin: String?,
            from: String? = nil,
            image: String?,
            link: String?,
            category: String,
            source: String,
            isEnabled: Bool = true,
            tags: [String] = [],
            updatedAt: String? = nil
        ) {
            let heroName = (hero?.isEmpty == false ? hero! : category)
            let skinName = (skin?.isEmpty == false ? skin! : "Unnamed package")
            guard let catalogDate = REINMissnapokitaMetadata.recentDate(
                for: link,
                explicit: updatedAt
            ) else { return }
            let url = isEnabled ? downloadURL(link) : nil
            let preview = imageURL(image)
            let labels = REINMissnapokitaMetadata.classification(
                tags: tags,
                skinName: skinName,
                category: category
            )
            let key = [category, normalized(heroName), normalized(from ?? ""), normalized(skinName), url?.absoluteString ?? "no-link"].joined(separator: "|")
            guard seen.insert(key).inserted else { return }
            output.append(Entry(
                id: UUID(),
                hero: heroName,
                fromSkin: from,
                skin: skinName,
                source: source + (isEnabled ? "" : " • disabled upstream"),
                url: url,
                imageURL: preview,
                category: category,
                tier: labels.tier,
                series: labels.series,
                catalogUpdatedAt: catalogDate
            ))
        }

        if let root = object("masterkiter/skins.json") as? [String: Any] {
            for hero in root["heroes"] as? [[String: Any]] ?? [] {
                let heroName = string(hero["name"]) ?? string(hero["id"]) ?? "Unknown hero"
                for skin in hero["skins"] as? [[String: Any]] ?? [] {
                    let name = string(skin["skin_name"]) ?? string(skin["name"])
                    let tags = (skin["tags"] as? [[String: Any]] ?? []).compactMap {
                        string($0["name"]) ?? string($0["id"])
                    }
                    if let name, let image = imageURL(string(skin["image"])) {
                        skinImages[normalized(heroName) + "|" + normalized(name)] = image.absoluteString
                        skinTags[normalized(heroName) + "|" + normalized(name)] = tags
                    }
                    add(hero: heroName, skin: name, image: string(skin["image"]), link: string(skin["script"]), category: "Skins", source: "missnapokita/masterkiter • skins.json", isEnabled: enabled(hero["enabled"]) && enabled(skin["enabled"]), tags: tags)
                    if let backup = string(skin["backup_script"]) {
                        add(hero: heroName, skin: name.map { $0 + " • Backup" }, image: string(skin["image"]), link: backup, category: "Skins", source: "missnapokita/masterkiter • skins.json", isEnabled: enabled(hero["enabled"]) && enabled(skin["enabled"]), tags: tags)
                    }
                }
            }
        }

        if let root = object("masterkiter/skin_upgrades.json") as? [String: Any] {
            for group in root["skin_upgrades"] as? [[String: Any]] ?? [] {
                let hero = string(group["hero"]) ?? "Unknown hero"
                let base = string(group["base_name"])
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    let targetEnabled = enabled(group["enabled"]) && enabled(target["enabled"])
                    let script = string(target["script"]) ?? string(group["backup_script"])
                    let targetTags = (target["skin_tags"] as? [String] ?? [])
                        + (group["skin_tags"] as? [String] ?? [])
                    add(
                        hero: hero,
                        skin: string(target["name"]),
                        from: base,
                        image: string(target["image"]) ?? string(group["base_image"]),
                        link: script,
                        category: "Skin Upgrades",
                        source: "missnapokita/masterkiter • skin_upgrades.json",
                        isEnabled: targetEnabled,
                        tags: targetTags
                    )
                }
            }
        }

        if let effects = object("masterkiter/battleeffects.json") as? [String: Any] {
            let categories: [(String, String)] = [("recall", "Recalls"), ("trail", "Trails"), ("emote", "Emotes"), ("elimination", "Elimination")]
            for (key, category) in categories {
                for item in effects[key] as? [[String: Any]] ?? [] {
                    add(hero: string(item["hero"]) ?? category, skin: string(item["name"]) ?? string(item["title"]), image: string(item["image"]), link: string(item["script"]) ?? string(item["url"]), category: category, source: "missnapokita/masterkiter • battleeffects.json", isEnabled: enabled(item["enabled"]))
                }
            }
        }

        if let kits = object("masterkiter/radiantkits.json") as? [[String: Any]] {
            let radiantHeroes = [
                "alpha.png": "Alpha", "alu.png": "Alucard", "franco.png": "Franco",
                "freya.png": "Freya", "gord.png": "Gord", "js.png": "Johnson",
                "lunox.png": "Lunox", "saber.png": "Saber"
            ]
            for kit in kits {
                let image = string(kit["image"])
                let imageName = image.flatMap { URL(string: $0)?.lastPathComponent.lowercased() }
                let hero = imageName.flatMap { radiantHeroes[$0] } ?? "Radiant Kits"
                add(hero: hero, skin: string(kit["name"]) ?? string(kit["title"]), image: image, link: string(kit["script"]) ?? string(kit["url"]), category: "Radiant Kits", source: "missnapokita/masterkiter • radiantkits.json", isEnabled: enabled(kit["enabled"]))
            }
        }

        if let maps = object("masterkiter/map.json") as? [[String: Any]] {
            for map in maps {
                let name = string(map["name"]) ?? string(map["title"]) ?? "Map"
                let image = string(map["image"]) ?? (map["images"] as? [String])?.first
                for key in map.keys.sorted() where key == "script" || key.hasPrefix("script") {
                    guard let link = string(map[key]) else { continue }
                    let suffix = key == "script" ? "" : String(key.dropFirst("script".count))
                    let variantImage = string(map[suffix.isEmpty ? "image" : "image\(suffix)"]) ?? image
                    add(hero: "Maps", skin: suffix.isEmpty ? name : "\(name) • Variant \(suffix)", image: variantImage, link: link, category: "Maps", source: "missnapokita/masterkiter • map.json")
                }
                if let variants = map["variants"] as? [String: Any] {
                    for key in variants.keys.sorted() {
                        if let link = string(variants[key]) {
                            add(hero: "Maps", skin: "\(name) • \(key.capitalized)", image: image, link: link, category: "Maps", source: "missnapokita/masterkiter • map.json")
                        }
                    }
                }
                if map.keys.contains(where: { $0 == "script" || $0.hasPrefix("script") }) == false {
                    add(hero: "Maps", skin: name, image: image, link: nil, category: "Maps", source: "missnapokita/masterkiter • map.json")
                }
            }
        }

        if let custom = object("masterkiter/custom.json") as? [[String: Any]] {
            for group in custom {
                let hero = string(group["hero_name"]) ?? string(group["name"]) ?? "Custom"
                let base = string(group["skin_name"]) ?? "Backup"
                add(hero: hero, skin: base, image: string(group["image"]), link: string(group["script"]), category: "Custom Skins", source: "missnapokita/masterkiter • custom.json", isEnabled: enabled(group["enabled"]))
                for target in group["targets"] as? [[String: Any]] ?? [] {
                    add(hero: string(target["hero_name"]) ?? hero, skin: string(target["skin_name"]), from: base, image: string(target["image"]), link: string(target["script"]), category: "Custom Skins", source: "missnapokita/masterkiter • custom.json", isEnabled: enabled(group["enabled"]) && enabled(target["enabled"]))
                }
            }
        }

        if let exclusive = object("exclu/exclusive.json") as? [String: Any] {
            for item in exclusive["exclusive_skins"] as? [[String: Any]] ?? [] {
                add(hero: string(item["hero_name"]) ?? string(item["hero"]) ?? "Exclusive", skin: string(item["skin_name"]) ?? string(item["name"]), image: string(item["image"]), link: string(item["script"]) ?? string(item["payload"]), category: "Exclusive Skins", source: "missnapokita/exclu • exclusive.json", isEnabled: enabled(item["enabled"]))
            }
        }

        if let recallSources = object("exclu/recall_effects.json") as? [[String: Any]] {
            for group in recallSources {
                let base = string(group["source"]) ?? "Recall"
                for replacement in group["replacements"] as? [[String: Any]] ?? [] {
                    add(hero: base, skin: string(replacement["name"]), from: base, image: string(replacement["image"]), link: string(replacement["zip"]), category: "Recalls", source: "missnapokita/exclu • recall_effects.json", isEnabled: enabled(replacement["enabled"]))
                }
            }
        }

        for indexSource in ["bisaya/.ghfu-large-files.json", "masterkiter/.ghfu-large-files.json"] {
            if let index = object(indexSource) as? [String: Any], let files = index["files"] as? [String: Any] {
                for path in files.keys.sorted() {
                    guard let metadata = files[path] as? [String: Any], let link = string(metadata["url"]) else { continue }
                    let filename = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                    let words = filename.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ").split(separator: " ").map(String.init)
                    let heroToken = words.first ?? "Community"
                    let hero = canonicalHero(heroToken)
                    var name = words.dropFirst().joined(separator: " ").capitalized
                    var fromSkin: String?
                    if let range = name.range(of: " to ", options: [.caseInsensitive]) {
                        fromSkin = String(name[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                        name = String(name[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    let folder = path.lowercased()
                    let folder = path.lowercased()
                    let category: String = folder.contains("map") ? "Maps"
                        : (folder.contains("recall") ? "Recalls"
                        : (folder.contains("emote") ? "Emotes"
                        : (folder.contains("anime") ? "Anime Skins"
                        : (fromSkin != nil ? "Skin Upgrades" : "Custom Skins"))))
                    let imageKey = normalized(hero) + "|" + normalized(name)
                    let image = skinImages[imageKey]
                    var tags = skinTags[imageKey] ?? []
                    if folder.contains("neo beast") || folder.contains("neobeast") { tags.append("neobeast") }
                    let labelPath = folder.replacingOccurrences(of: "_", with: " ")
                    for tier in ["basic", "elite", "special", "epic", "starlight", "collector", "legend"] where labelPath.contains(tier) {
                        tags.append(tier)
                    }
                    for series in ["aspirants", "exorcist", "transformers", "zodiac", "kof", "msc", "ducati"] where labelPath.contains(series) {
                        tags.append(series)
                    }
                    add(
                        hero: hero,
                        skin: name.isEmpty ? filename : name,
                        from: fromSkin,
                        image: image,
                        link: link,
                        category: category,
                        source: "missnapokita/\(indexSource) • \(path)",
                        tags: tags,
                        updatedAt: string(metadata["updated_at"])
                    )
                }
            }
        }

        return output
    }
}
