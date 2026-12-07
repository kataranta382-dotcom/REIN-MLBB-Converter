import Foundation

enum REINCommunityArchiveData2 {
    struct Entry: Decodable, Identifiable {
        let id: String
        let category: String
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: String
        let imageURL: String?
    }
    private static let catalogJSON = #"""
    [
      {
        "id": "revamp_new-bene backup",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/bene%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-bene collector",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/bene%20collector.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-bene duacti",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "duacti",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/bene%20duacti.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-bene star",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "star",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/bene%20star.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-fanny aspirants",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "aspirants",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/fanny%20aspirants.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-fanny backup",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/fanny%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-fanny lightborn",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "lightborn",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/fanny%20lightborn.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-guin backup",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/guin%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-guin kof",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "kof",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/guin%20kof.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-guin legend",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/guin%20legend.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-gusion backup",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/gusion%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-gusion collector",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/gusion%20collector.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-gusion kof",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "kof",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/gusion%20kof.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-gusion legend",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/gusion%20legend.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-gusion venom",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "venom",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/gusion%20venom.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-haya abbys",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "abbys",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/haya%20abbys.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-haya annual",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "annual",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/haya%20annual.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-haya backup",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/haya%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-haya epic",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/haya%20epic.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-helcurt revamp zodiac",
        "category": "SKIN",
        "hero": "Helcurt",
        "fromSkin": null,
        "skin": "revamp zodiac",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/helcurt%20revamp%20zodiac.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-lancelot backup",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/lancelot%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-lancelot hero",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "hero",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/lancelot%20hero.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-lancelot zodiac",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "zodiac",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/lancelot%20zodiac.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-ling backup",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/ling%20backup.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-ling collector",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/ling%20collector.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-ling kungfu",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "kungfu",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/ling%20kungfu.zip",
        "imageURL": null
      },
      {
        "id": "revamp_new-ling star",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "star",
        "source": "missnapokita/revamp_new",
        "url": "https://raw.githubusercontent.com/missnapokita/revamp_new/main/ling%20star.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-Lancelot keshin",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "keshin",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/Lancelot%20keshin.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha abys",
        "category": "SKIN",
        "hero": "Alpha",
        "fromSkin": null,
        "skin": "abys",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20abys.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha collector",
        "category": "SKIN",
        "hero": "Alpha",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha normal to abys",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "normal",
        "skin": "abys",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20normal%20to%20abys.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha normal to collector",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha season to abys",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "season",
        "skin": "abys",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20season%20to%20abys.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha season to collector",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "season",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20season%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha special to abys",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "special",
        "skin": "abys",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20special%20to%20abys.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alpha special to collector",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "special",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alpha%20special%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-alu x kyo2",
        "category": "CUSTOM",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "x kyo2",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/alu%20x%20kyo2.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela annual",
        "category": "SKIN",
        "hero": "Angela",
        "fromSkin": null,
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela aspirants2",
        "category": "SKIN",
        "hero": "Angela",
        "fromSkin": null,
        "skin": "aspirants2",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20aspirants2.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela collector",
        "category": "SKIN",
        "hero": "Angela",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela hallo to annual",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "hallo",
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20hallo%20to%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela halow to sanrio",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "halow",
        "skin": "sanrio",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20halow%20to%20sanrio.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela keshin",
        "category": "SKIN",
        "hero": "Angela",
        "fromSkin": null,
        "skin": "keshin",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20keshin.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela normal to annual",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "normal",
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20normal%20to%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela normal to aspirants",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "normal",
        "skin": "aspirants",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20normal%20to%20aspirants.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela normal to collector",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela normal to sanrio",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "normal",
        "skin": "sanrio",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20normal%20to%20sanrio.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela star to annual",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "star",
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20star%20to%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela star to aspirants",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "star",
        "skin": "aspirants",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20star%20to%20aspirants.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela star to collector",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "star",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20star%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela star to sanrio",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "star",
        "skin": "sanrio",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20star%20to%20sanrio.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela summer to annual",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "summer",
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20summer%20to%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela summer to collector",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "summer",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20summer%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-angela summer to sanrio",
        "category": "SLOT",
        "hero": "Angela",
        "fromSkin": "summer",
        "skin": "sanrio",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/angela%20summer%20to%20sanrio.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-argus elite to starwars",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "elite",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/argus%20elite%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-argus normal to starwars",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "normal",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/argus%20normal%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-argus s to starwars",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "s",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/argus%20s%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-argus star to starwars",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "star",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/argus%20star%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-atlas collector",
        "category": "SKIN",
        "hero": "Atlas",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/atlas%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang collector",
        "category": "SKIN",
        "hero": "Badang",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang gold",
        "category": "SKIN",
        "hero": "Badang",
        "fromSkin": null,
        "skin": "gold",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20gold.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang normal to collector",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang normal to gold",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "normal",
        "skin": "gold",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20normal%20to%20gold.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang normal to zodiac",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "normal",
        "skin": "zodiac",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20normal%20to%20zodiac.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang special to collector",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "special",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20special%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang special to gold",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "special",
        "skin": "gold",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20special%20to%20gold.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang special to zodiac",
        "category": "SLOT",
        "hero": "Badang",
        "fromSkin": "special",
        "skin": "zodiac",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20special%20to%20zodiac.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-badang zodiac",
        "category": "SKIN",
        "hero": "Badang",
        "fromSkin": null,
        "skin": "zodiac",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/badang%20zodiac.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-clint epic",
        "category": "SKIN",
        "hero": "Clint",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/clint%20epic.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops collector",
        "category": "SKIN",
        "hero": "Cyclops",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops elite to starwars",
        "category": "SLOT",
        "hero": "Cyclops",
        "fromSkin": "elite",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20elite%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops normal to collector",
        "category": "SLOT",
        "hero": "Cyclops",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops normal to starwars",
        "category": "SLOT",
        "hero": "Cyclops",
        "fromSkin": "normal",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20normal%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops season to starwars",
        "category": "SLOT",
        "hero": "Cyclops",
        "fromSkin": "season",
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20season%20to%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-cyclops starwars",
        "category": "SKIN",
        "hero": "Cyclops",
        "fromSkin": null,
        "skin": "starwars",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/cyclops%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth collector",
        "category": "SKIN",
        "hero": "Dyrroth",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth kof",
        "category": "SKIN",
        "hero": "Dyrroth",
        "fromSkin": null,
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth normal to collector",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth normal to kof",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "normal",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20normal%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth normal to venom",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "normal",
        "skin": "venom",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20normal%20to%20venom.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth star to collector",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "star",
        "skin": "collector",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20star%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth star to kof",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "star",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20star%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth star to venom",
        "category": "SLOT",
        "hero": "Dyrroth",
        "fromSkin": "star",
        "skin": "venom",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20star%20to%20venom.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-dyrroth venom",
        "category": "SKIN",
        "hero": "Dyrroth",
        "fromSkin": null,
        "skin": "venom",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/dyrroth%20venom.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin kof",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin legend",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20legend.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin normal to kof",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "normal",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20normal%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin normal to legend",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "normal",
        "skin": "legend",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20normal%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin sakura to kof",
        "category": "CUSTOM",
        "hero": "Guinevere",
        "fromSkin": "sakura",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20sakura%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin sakura to legend",
        "category": "CUSTOM",
        "hero": "Guinevere",
        "fromSkin": "sakura",
        "skin": "legend",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20sakura%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin special to kof",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "special",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20special%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin special to legend",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "special",
        "skin": "legend",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20special%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin star to kof",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "star",
        "skin": "kof",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20star%20to%20kof.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-guin star to legend",
        "category": "SLOT",
        "hero": "Guinevere",
        "fromSkin": "star",
        "skin": "legend",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/guin%20star%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-hayabusa annual",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/hayabusa%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-hayabusa epic",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/hayabusa%20epic.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-hayabusa exorcist",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "exorcist",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/hayabusa%20exorcist.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-hayabusa shura",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "shura",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/hayabusa%20shura.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-kagura annual",
        "category": "SKIN",
        "hero": "Kagura",
        "fromSkin": null,
        "skin": "annual",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/kagura%20annual.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-kagura beyond",
        "category": "SKIN",
        "hero": "Kagura",
        "fromSkin": null,
        "skin": "beyond",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/kagura%20beyond.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-kagura exorcist",
        "category": "SKIN",
        "hero": "Kagura",
        "fromSkin": null,
        "skin": "exorcist",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/kagura%20exorcist.zip",
        "imageURL": null
      },
      {
        "id": "august_skin2024-karrie keshin",
        "category": "SKIN",
        "hero": "Karrie",
        "fromSkin": null,
        "skin": "keshin",
        "source": "missnapokita/august_skin2024",
        "url": "https://raw.githubusercontent.com/missnapokita/august_skin2024/main/karrie%20keshin.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-aldous mistbender",
        "category": "SKIN",
        "hero": "Aldous",
        "fromSkin": null,
        "skin": "mistbender",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/aldous%20mistbender.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-aldous normal to mist",
        "category": "SLOT",
        "hero": "Aldous",
        "fromSkin": "normal",
        "skin": "mist",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/aldous%20normal%20to%20mist.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-alu normal to legend",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "normal",
        "skin": "legend",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/alu%20normal%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-alu s2 to legend",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "s2",
        "skin": "legend",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/alu%20s2%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-alucard legend",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/alucard%20legend.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-faramis mythic",
        "category": "SKIN",
        "hero": "Faramis",
        "fromSkin": null,
        "skin": "mythic",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/faramis%20mythic.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-firecrown",
        "category": "RECALL",
        "hero": "Firecrown",
        "fromSkin": null,
        "skin": "firecrown",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/firecrown.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-freya legend",
        "category": "SKIN",
        "hero": "Freya",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/freya%20legend.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-gatot epic",
        "category": "SKIN",
        "hero": "Gatot",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/gatot%20epic.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-harith xmas",
        "category": "SKIN",
        "hero": "Harith",
        "fromSkin": null,
        "skin": "xmas",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/harith%20xmas.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-joy elite",
        "category": "SKIN",
        "hero": "Joy",
        "fromSkin": null,
        "skin": "elite",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/joy%20elite.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-kimmy m5 special",
        "category": "SKIN",
        "hero": "Kimmy",
        "fromSkin": null,
        "skin": "m5 special",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/kimmy%20m5%20special.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-lapu collector",
        "category": "SKIN",
        "hero": "Lapu",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/lapu%20collector.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-ling collector",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/ling%20collector.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-ling normal to collector",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/ling%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-martis zodiac revamp",
        "category": "SKIN",
        "hero": "Martis",
        "fromSkin": null,
        "skin": "zodiac revamp",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/martis%20zodiac%20revamp.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-nana mist",
        "category": "SKIN",
        "hero": "Nana",
        "fromSkin": null,
        "skin": "mist",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/nana%20mist.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-nana normal to mist",
        "category": "SLOT",
        "hero": "Nana",
        "fromSkin": "normal",
        "skin": "mist",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/nana%20normal%20to%20mist.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-seal of anvil",
        "category": "RECALL",
        "hero": "Seal",
        "fromSkin": null,
        "skin": "of anvil",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/seal%20of%20anvil.zip",
        "imageURL": null
      },
      {
        "id": "January2023_up-vexana collector",
        "category": "SKIN",
        "hero": "Vexana",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/January2023_up",
        "url": "https://raw.githubusercontent.com/missnapokita/January2023_up/main/vexana%20collector.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-argus elite to vulcan ",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "elite",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20elite%20to%20vulcan%20.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-argus nor to vulcan",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "nor",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20nor%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-argus s tp vulcan",
        "category": "SKIN",
        "hero": "Argus",
        "fromSkin": null,
        "skin": "s tp vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20s%20tp%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-argus vulcan",
        "category": "SKIN",
        "hero": "Argus",
        "fromSkin": null,
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-balmond elite g to vulcan",
        "category": "SLOT",
        "hero": "Balmond",
        "fromSkin": "elite g",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20elite%20g%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-balmond elite s to vulcan",
        "category": "SLOT",
        "hero": "Balmond",
        "fromSkin": "elite s",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20elite%20s%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-balmond nor to vulcan",
        "category": "SLOT",
        "hero": "Balmond",
        "fromSkin": "nor",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20nor%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-balmond vulcan",
        "category": "SKIN",
        "hero": "Balmond",
        "fromSkin": null,
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-baxia msc",
        "category": "SKIN",
        "hero": "Baxia",
        "fromSkin": null,
        "skin": "msc",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20msc.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-baxia nor to msc",
        "category": "SLOT",
        "hero": "Baxia",
        "fromSkin": "nor",
        "skin": "msc",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20nor%20to%20msc.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-baxia s to msc",
        "category": "SLOT",
        "hero": "Baxia",
        "fromSkin": "s",
        "skin": "msc",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20s%20to%20msc.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-hc elite to vulcan",
        "category": "SLOT",
        "hero": "Helcurt",
        "fromSkin": "elite",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20elite%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-hc nor to vulcan",
        "category": "SLOT",
        "hero": "Helcurt",
        "fromSkin": "nor",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20nor%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-hc vulcan",
        "category": "SKIN",
        "hero": "Helcurt",
        "fromSkin": null,
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-sun elitem to vulcan",
        "category": "SLOT",
        "hero": "Sun",
        "fromSkin": "elitem",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20elitem%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-sun s to vulcan",
        "category": "SLOT",
        "hero": "Sun",
        "fromSkin": "s",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20s%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-sun spe to vulcan",
        "category": "SLOT",
        "hero": "Sun",
        "fromSkin": "spe",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20spe%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "vulcan-skins-sun star to vulcan",
        "category": "SLOT",
        "hero": "Sun",
        "fromSkin": "star",
        "skin": "vulcan",
        "source": "missnapokita/vulcan-skins",
        "url": "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20star%20to%20vulcan.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-Loading Intro Backup",
        "category": "RECALL",
        "hero": "Loading",
        "fromSkin": null,
        "skin": "Intro Backup",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/Loading%20Intro%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-bini jhoana",
        "category": "RECALL",
        "hero": "Bini",
        "fromSkin": null,
        "skin": "jhoana",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/bini%20jhoana.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-emote backup",
        "category": "RECALL",
        "hero": "Emote",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/emote%20backup.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-emote chou kof",
        "category": "RECALL",
        "hero": "Emote",
        "fromSkin": null,
        "skin": "chou kof",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/emote%20chou%20kof.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-fire crown",
        "category": "RECALL",
        "hero": "Fire",
        "fromSkin": null,
        "skin": "crown",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/fire%20crown.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-recall backup",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/recall%20backup.zip",
        "imageURL": null
      },
      {
        "id": "June-Recall-2024-seal of anvil",
        "category": "RECALL",
        "hero": "Seal",
        "fromSkin": null,
        "skin": "of anvil",
        "source": "missnapokita/June-Recall-2024",
        "url": "https://raw.githubusercontent.com/missnapokita/June-Recall-2024/main/seal%20of%20anvil.zip",
        "imageURL": null
      },
      {
        "id": "map-script-imperial backup high",
        "category": "MAP",
        "hero": "Imperial",
        "fromSkin": null,
        "skin": "backup high",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/imperial%20backup%20high.zip",
        "imageURL": null
      },
      {
        "id": "map-script-imperial backup low",
        "category": "MAP",
        "hero": "Imperial",
        "fromSkin": null,
        "skin": "backup low",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/imperial%20backup%20low.zip",
        "imageURL": null
      },
      {
        "id": "map-script-imperial night mode high",
        "category": "MAP",
        "hero": "Imperial",
        "fromSkin": null,
        "skin": "night mode high",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/imperial%20night%20mode%20high.zip",
        "imageURL": null
      },
      {
        "id": "map-script-imperial night mode low",
        "category": "MAP",
        "hero": "Imperial",
        "fromSkin": null,
        "skin": "night mode low",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/imperial%20night%20mode%20low.zip",
        "imageURL": null
      },
      {
        "id": "map-script-santrum backup",
        "category": "MAP",
        "hero": "Santrum",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/santrum%20backup.zip",
        "imageURL": null
      },
      {
        "id": "map-script-santrum night mode high",
        "category": "MAP",
        "hero": "Santrum",
        "fromSkin": null,
        "skin": "night mode high",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/santrum%20night%20mode%20high.zip",
        "imageURL": null
      },
      {
        "id": "map-script-santrum night mode low",
        "category": "MAP",
        "hero": "Santrum",
        "fromSkin": null,
        "skin": "night mode low",
        "source": "missnapokita/map-script",
        "url": "https://raw.githubusercontent.com/missnapokita/map-script/main/santrum%20night%20mode%20low.zip",
        "imageURL": null
      }
    ]
    """#
    static let entries: [Entry] = (try? JSONDecoder().decode([Entry].self, from: Data(catalogJSON.utf8))) ?? []
}
