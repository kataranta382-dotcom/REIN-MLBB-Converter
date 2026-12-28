import Foundation

/// Native, metadata-free resolver for exact verified default-skin titles.
/// This intentionally does not guess IDs for non-default skins or catalog IDs.
enum REINDefaultSkinIDDetector {
    private static let verifiedDefaultIDs: [String: Int] = [
        "aamon|dukeofshards": 1091,
        "akai|pandawarrior": 91,
        "aldous|contractor": 641,
        "alice|queenofblood": 41,
        "alpha|bladeofenmity": 281,
        "alucard|demonhunter": 71,
        "angela|bunnylove": 551,
        "argus|darkangel": 451,
        "arlott|lonelancer": 1201,
        "atlas|oceangladiator": 931,
        "aulus|warriorofferocity": 1081,
        "aurora|maidenoftheglacier": 361,
        "badang|tribalwarrior": 771,
        "balmond|bloodybeast": 21,
        "bane|frozenking": 111,
        "barats|dinorider": 991,
        "baxia|mystictortoise": 871,
        "beatrix|dawnbreaksoldier": 1051,
        "belerick|guardofnature": 701,
        "benedetta|shadowranger": 971,
        "brody|thelonestar": 1001,
        "bruno|theprotector": 121,
        "carmilla|shadowoftwilight": 921,
        "cecilion|embraceofnight": 911,
        "change|moonpalaceimmortal": 611,
        "chip|phasetechnician": 1241,
        "chou|kungfuboy": 261,
        "cici|buoyantperformer": 1231,
        "claude|masterthief": 651,
        "clint|westjustice": 131,
        "cyclops|starsoulmagician": 331,
        "diggie|timekeeper": 481,
        "dyrroth|princeoftheabyss": 851,
        "edith|ancientguard": 1111,
        "esmeralda|astrologer": 811,
        "estes|moonelfking": 341,
        "eudora|lightningweaver": 151,
        "fanny|bladedancer": 171,
        "faramis|soulbinder": 761,
        "floryn|thebuddinghope": 1121,
        "franco|frozenwarrior": 101,
        "fredrinn|rogueappraiser": 1171,
        "freya|valkyrie": 221,
        "gatotkaca|mightylegend": 411,
        "gloo|swampspirits": 1041,
        "gord|professorofthemystics": 231,
        "granger|deathchanter": 791,
        "grock|fortresstitan": 441,
        "guinevere|msviolet": 801,
        "gusion|holyblade": 561,
        "hanabi|scarletflower": 601,
        "hanzo|akumaninja": 691,
        "harith|timetraveler": 731,
        "harley|magegenius": 421,
        "hayabusa|crimsonshadow": 211,
        "helcurt|shadowbringer": 511,
        "hilda|powerofmegalith": 351,
        "hirara|fallenscarlet": 1331,
        "hylos|grandwarden": 491,
        "irithel|jungleheart": 431,
        "ixia|archlightoutlaw": 1211,
        "jawhead|steelsweetheart": 541,
        "johnson|wildengine": 321,
        "joy|flashofmiracle": 1181,
        "julian|scarletraven": 1161,
        "kadita|oceangoddess": 751,
        "kagura|onmyoujimaster": 251,
        "kaja|nazarking": 621,
        "kalea|surgingwave": 1281,
        "karina|shadowblade": 81,
        "karrie|loststar": 401,
        "khaleed|desertscimitar": 981,
        "khufra|deserttyrant": 781,
        "kimmy|hoverjetoutrider": 711,
        "lancelot|bladeofroses": 471,
        "lapulapu|courageousblade": 371,
        "layla|energygunner": 181,
        "leomord|swornsword": 671,
        "lesley|deadlysniper": 531,
        "ling|cyanfinch": 841,
        "lolita|steelelf": 201,
        "lukas|beastoflight": 1271,
        "lunox|twilightgoddess": 681,
        "luoyi|yinyanggeomancer": 961,
        "lylia|littlewitch": 861,
        "marcel|soulphotographer": 1321,
        "martis|ashuraking": 581,
        "masha|wildoatsfist": 881,
        "mathilda|swiftplume": 1021,
        "melissa|cursedneedle": 1141,
        "minotaur|sonofminos": 191,
        "minsitthar|courageouswarrior": 741,
        "miya|moonlightarcher": 11,
        "moskov|spearofquiescence": 311,
        "nana|sweetleonin": 51,
        "natalia|brightclaw": 241,
        "natan|spacetimewalker": 1071,
        "nolan|cosmicwayfinder": 1221,
        "novaria|starrebel": 1191,
        "obsidia|sovereignofdarksend": 1301,
        "odette|swanprincess": 461,
        "paquito|theheavenlyfist": 1031,
        "pharsa|wingsofvengeance": 521,
        "phoveus|chainsofsin": 1061,
        "popolandkupa|icefieldcompanions": 941,
        "rafaela|wingsofholiness": 141,
        "roger|direwolfhunter": 391,
        "ruby|littleredhood": 291,
        "saber|wanderingsword": 31,
        "selena|abyssalwitch": 631,
        "silvanna|imperialknightess": 901,
        "sora|shiftingcloud": 1311,
        "sun|monkeyking": 271,
        "suyou|maskoftheimmortal": 1261,
        "terizla|executioner": 821,
        "thamuz|lordlava": 721,
        "tigreal|warriorofdawn": 61,
        "uranus|aetherealdefender": 591,
        "vale|windtalker": 661,
        "valentina|prophetessofthenight": 1101,
        "valir|sonofflames": 571,
        "vexana|shimmerofhope": 381,
        "wanwan|agiletiger": 891,
        "xborg|firagaarmor": 831,
        "xavier|defieroflight": 1151,
        "yisunshin|paenlonglegend": 301,
        "yin|martialgenius": 1131,
        "yuzhong|blackdragon": 951,
        "yve|astrowarden": 1011,
        "zetian|celestialempress": 1291,
        "zhask|thekingofswarms": 501,
        "zhuxin|beaconofspirits": 1251,
        "zilong|spearofdragon": 161,
    ]

    /// Returns the exact verified default-skin iSkinID for a hero name.
    static func defaultSkinID(forHeroName heroName: String) -> String? {
        let wanted = normalize(heroName)
        let matches = verifiedDefaultIDs.compactMap { key, value -> String? in
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, parts[0] == wanted else { return nil }
            return String(value)
        }
        let unique = Set(matches)
        return matches.count == 1 ? unique.first : nil
    }

    /// Resolves NutCracker's numeric heroId using the verified default iSkinID table.
    /// MLBB's default skin IDs are heroId * 10 + 1 (for example, hero 3 -> skin 31).
    /// This keeps the mapping deterministic and available immediately, without a live catalog fetch.
    static func heroName(forNutcrackerHeroID heroID: Int) -> String? {
        if heroID == 134 { return "Dori" }
        let matches = verifiedDefaultIDs.compactMap { key, value -> String? in
            guard value / 10 == heroID, value % 10 == 1 else { return nil }
            return key.split(separator: "|", maxSplits: 1).first.map(String.init)
        }
        let unique = Set(matches)
        guard unique.count == 1, let match = unique.first else { return nil }
        let displayNames: [String: String] = [
            "dori": "Dori",
            "lapulapu": "Lapu-Lapu",
            "luoyi": "Luo Yi",
            "yisunshin": "Yi Sun-Shin",
            "popolandkupa": "Popol and Kupa",
            "xborg": "X.Borg",
            "change": "Chang'e"
        ]
        return displayNames[match] ?? (match.prefix(1).uppercased() + match.dropFirst())
    }

    static func detect(title: String) -> Int? {
        let separators = [" - ", " – ", " — "]
        guard let separator = separators.first(where: { title.contains($0) }) else {
            return nil
        }
        let parts = title.components(separatedBy: separator)
        guard parts.count == 2 else { return nil }
        let hero = normalize(parts[0])
        let skin = normalize(parts[1])
        guard !hero.isEmpty, !skin.isEmpty else { return nil }
        return verifiedDefaultIDs["\(hero)|\(skin)"]
    }

    private static func normalize(_ value: String) -> String {
        String(value.lowercased().filter { $0.isLetter || $0.isNumber })
    }
}
