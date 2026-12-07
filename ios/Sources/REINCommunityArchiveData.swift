import Foundation

enum REINCommunityArchiveData {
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
        "id": "2024-eli-assets",
        "category": "SKIN",
        "hero": "Assets",
        "fromSkin": null,
        "skin": "assets",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/assets.zip",
        "imageURL": null
      },
      {
        "id": "2024-eli-eli backup",
        "category": "SKIN",
        "hero": "Eli",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/eli%20backup.zip",
        "imageURL": null
      },
      {
        "id": "2024-eli-k.o eli",
        "category": "SKIN",
        "hero": "K.o",
        "fromSkin": null,
        "skin": "eli",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/k.o%20eli.zip",
        "imageURL": null
      },
      {
        "id": "2024-eli-kof k.o eli",
        "category": "SKIN",
        "hero": "Kof",
        "fromSkin": null,
        "skin": "k.o eli",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/kof%20k.o%20eli.zip",
        "imageURL": null
      },
      {
        "id": "2024-eli-sanrio eli",
        "category": "SKIN",
        "hero": "Sanrio",
        "fromSkin": null,
        "skin": "eli",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/sanrio%20eli.zip",
        "imageURL": null
      },
      {
        "id": "2024-eli-trans ko eli",
        "category": "SKIN",
        "hero": "Trans",
        "fromSkin": null,
        "skin": "ko eli",
        "source": "missnapokita/2024-eli",
        "url": "https://raw.githubusercontent.com/missnapokita/2024-eli/main/trans%20ko%20eli.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Aamon Backup",
        "category": "SKIN",
        "hero": "Aamon",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Aamon%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Aamon Starlight",
        "category": "SKIN",
        "hero": "Aamon",
        "fromSkin": null,
        "skin": "Starlight",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Aamon%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Arlott Backup",
        "category": "SKIN",
        "hero": "Arlott",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Arlott%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Arlott Starlight",
        "category": "SKIN",
        "hero": "Arlott",
        "fromSkin": null,
        "skin": "Starlight",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Arlott%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta Backup",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta Death Oath",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Death Oath",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20Death%20Oath.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta MPL",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "MPL",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20MPL.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta Panigale V4S",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Panigale V4S",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20Panigale%20V4S.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta Special",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Special",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20Special.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Benedetta Starlight",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Starlight",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Benedetta%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Aspirant",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Aspirant",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Aspirant.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Backup",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Christmas",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Christmas",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Christmas.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Lighborn",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Lighborn",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Lighborn.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Mikaza",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Mikaza",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Mikaza.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Skylark",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Skylark",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Skylark.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Summer",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Summer",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Summer.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Fanny Valentines",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Valentines",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Fanny%20Valentines.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion 'K'",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "K",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20'K'.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion 11.11",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "11.11",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion Epic",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Epic",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20Epic.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion Legend",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Legend",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion Night Owl",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Night Owl",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20Night%20Owl.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion Valentine's",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Valentine s",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20Valentine's.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Gusion Venom",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Venom",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Gusion%20Venom.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hanzo Backup",
        "category": "SKIN",
        "hero": "Hanzo",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hanzo%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hanzo Special",
        "category": "SKIN",
        "hero": "Hanzo",
        "fromSkin": null,
        "skin": "Special",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hanzo%20Special.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Anual Starlight",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Anual Starlight",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Anual%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Backup",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Exorcist",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Exorcist",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Exorcist.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Shadow Of Security",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Shadow Of Security",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Shadow%20Of%20Security.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Shura",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Shura",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Shura.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Hayabusa Starlight",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Starlight",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Hayabusa%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Helcurt Backup",
        "category": "SKIN",
        "hero": "Helcurt",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Helcurt%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Helcurt Phantom Feline",
        "category": "SKIN",
        "hero": "Helcurt",
        "fromSkin": null,
        "skin": "Phantom Feline",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Helcurt%20Phantom%20Feline.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Helcurt Scorpion",
        "category": "SKIN",
        "hero": "Helcurt",
        "fromSkin": null,
        "skin": "Scorpion",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Helcurt%20Scorpion.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Backup",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Backup",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Champion",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Champion",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Champion.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Dawning",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Dawning",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Dawning.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Dragon Tamer",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Dragon Tamer",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Dragon%20Tamer.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Elite",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Elite",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Elite.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Royal Matador",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Royal Matador",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Royal%20Matador.zip",
        "imageURL": null
      },
      {
        "id": "Updated-Skin-Lancelot Zodiac",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Zodiac",
        "source": "missnapokita/Updated-Skin",
        "url": "https://raw.githubusercontent.com/missnapokita/Updated-Skin/main/Lancelot%20Zodiac.zip",
        "imageURL": null
      },
      {
        "id": "march26-frey nor to star",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "nor",
        "skin": "star",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/frey%20nor%20to%20star.zip",
        "imageURL": null
      },
      {
        "id": "march26-frey star",
        "category": "SKIN",
        "hero": "Freya",
        "fromSkin": null,
        "skin": "star",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/frey%20star.zip",
        "imageURL": null
      },
      {
        "id": "march26-lou yi create",
        "category": "SKIN",
        "hero": "Luo",
        "fromSkin": null,
        "skin": "yi create",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/lou%20yi%20create.zip",
        "imageURL": null
      },
      {
        "id": "march26-lou yi nor to epic",
        "category": "SLOT",
        "hero": "Luo",
        "fromSkin": "yi nor",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/lou%20yi%20nor%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-nolan epic",
        "category": "SKIN",
        "hero": "Nolan",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/nolan%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-nolan normal to epic",
        "category": "SLOT",
        "hero": "Nolan",
        "fromSkin": "normal",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/nolan%20normal%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-nolan star to epic",
        "category": "SLOT",
        "hero": "Nolan",
        "fromSkin": "star",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/nolan%20star%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-valir epic",
        "category": "SKIN",
        "hero": "Valir",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/valir%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-valir nor to epic",
        "category": "SLOT",
        "hero": "Valir",
        "fromSkin": "nor",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/valir%20nor%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-vexa epic",
        "category": "SKIN",
        "hero": "Vexana",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/vexa%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-vexa normal to epic",
        "category": "SLOT",
        "hero": "Vexana",
        "fromSkin": "normal",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/vexa%20normal%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "march26-vexa s to epic",
        "category": "SLOT",
        "hero": "Vexana",
        "fromSkin": "s",
        "skin": "epic",
        "source": "missnapokita/march26",
        "url": "https://raw.githubusercontent.com/missnapokita/march26/main/vexa%20s%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "Latest-Lancelot keshin",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "keshin",
        "source": "missnapokita/Latest",
        "url": "https://raw.githubusercontent.com/missnapokita/Latest/main/Lancelot%20keshin.zip",
        "imageURL": null
      },
      {
        "id": "Latest-atlas collector",
        "category": "SKIN",
        "hero": "Atlas",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/Latest",
        "url": "https://raw.githubusercontent.com/missnapokita/Latest/main/atlas%20collector.zip",
        "imageURL": null
      },
      {
        "id": "Latest-clint epic",
        "category": "SKIN",
        "hero": "Clint",
        "fromSkin": null,
        "skin": "epic",
        "source": "missnapokita/Latest",
        "url": "https://raw.githubusercontent.com/missnapokita/Latest/main/clint%20epic.zip",
        "imageURL": null
      },
      {
        "id": "Latest-karrie keshin",
        "category": "SKIN",
        "hero": "Karrie",
        "fromSkin": null,
        "skin": "keshin",
        "source": "missnapokita/Latest",
        "url": "https://raw.githubusercontent.com/missnapokita/Latest/main/karrie%20keshin.zip",
        "imageURL": null
      },
      {
        "id": "Latest-nata collector",
        "category": "SKIN",
        "hero": "Natalia",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/Latest",
        "url": "https://raw.githubusercontent.com/missnapokita/Latest/main/nata%20collector.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-aldous collector",
        "category": "SKIN",
        "hero": "Aldous",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/aldous%20collector.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-aldous trans",
        "category": "SKIN",
        "hero": "Aldous",
        "fromSkin": null,
        "skin": "trans",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/aldous%20trans.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-alu legend",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "legend",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/alu%20legend.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-alu lightborn",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "lightborn",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/alu%20lightborn.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-alu starwars",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "starwars",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/alu%20starwars.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-chou echo",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "echo",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/chou%20echo.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-chou hero",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "hero",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/chou%20hero.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-chou kof",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "kof",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/chou%20kof.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-xb revamp backup",
        "category": "SKIN",
        "hero": "X.Borg",
        "fromSkin": null,
        "skin": "revamp backup",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/xb%20revamp%20backup.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-xb starlight",
        "category": "SKIN",
        "hero": "X.Borg",
        "fromSkin": null,
        "skin": "starlight",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/xb%20starlight.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-xb trans",
        "category": "SKIN",
        "hero": "X.Borg",
        "fromSkin": null,
        "skin": "trans",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/xb%20trans.zip",
        "imageURL": null
      },
      {
        "id": "oct2023fighter-zilong collector",
        "category": "SKIN",
        "hero": "Zilong",
        "fromSkin": null,
        "skin": "collector",
        "source": "missnapokita/oct2023fighter",
        "url": "https://raw.githubusercontent.com/missnapokita/oct2023fighter/main/zilong%20collector.zip",
        "imageURL": null
      },
      {
        "id": "new2023-chou echo",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "echo",
        "source": "missnapokita/new2023",
        "url": "https://raw.githubusercontent.com/missnapokita/new2023/main/chou%20echo.zip",
        "imageURL": null
      },
      {
        "id": "new2023-chou normal to echo",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "normal",
        "skin": "echo",
        "source": "missnapokita/new2023",
        "url": "https://raw.githubusercontent.com/missnapokita/new2023/main/chou%20normal%20to%20echo.zip",
        "imageURL": null
      },
      {
        "id": "anime2-alucard x rengoku",
        "category": "CUSTOM",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "x rengoku",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/alucard%20x%20rengoku.zip",
        "imageURL": null
      },
      {
        "id": "anime2-badang x madara",
        "category": "CUSTOM",
        "hero": "Badang",
        "fromSkin": null,
        "skin": "x madara",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/badang%20x%20madara.zip",
        "imageURL": null
      },
      {
        "id": "anime2-esme daki",
        "category": "CUSTOM",
        "hero": "Esme",
        "fromSkin": null,
        "skin": "daki",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/esme%20daki.zip",
        "imageURL": null
      },
      {
        "id": "anime2-gusion x hisuka",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "x hisuka",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/gusion%20x%20hisuka.zip",
        "imageURL": null
      },
      {
        "id": "anime2-gusion x minato",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "x minato",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/gusion%20x%20minato.zip",
        "imageURL": null
      },
      {
        "id": "anime2-karina backup",
        "category": "CUSTOM",
        "hero": "Karina",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/karina%20backup.zip",
        "imageURL": null
      },
      {
        "id": "anime2-karina x sakura",
        "category": "CUSTOM",
        "hero": "Karina",
        "fromSkin": null,
        "skin": "x sakura",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/karina%20x%20sakura.zip",
        "imageURL": null
      },
      {
        "id": "anime2-ling x ichigo",
        "category": "CUSTOM",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "x ichigo",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/ling%20x%20ichigo.zip",
        "imageURL": null
      },
      {
        "id": "anime2-ling x toshiro",
        "category": "CUSTOM",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "x toshiro",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/ling%20x%20toshiro.zip",
        "imageURL": null
      },
      {
        "id": "anime2-lunox backup",
        "category": "CUSTOM",
        "hero": "Lunox",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/lunox%20backup.zip",
        "imageURL": null
      },
      {
        "id": "anime2-lunox x tatsumaki",
        "category": "CUSTOM",
        "hero": "Lunox",
        "fromSkin": null,
        "skin": "x tatsumaki",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/lunox%20x%20tatsumaki.zip",
        "imageURL": null
      },
      {
        "id": "anime2-martis x chainsawman",
        "category": "CUSTOM",
        "hero": "Martis",
        "fromSkin": null,
        "skin": "x chainsawman",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/martis%20x%20chainsawman.zip",
        "imageURL": null
      },
      {
        "id": "anime2-roger x parco galliard",
        "category": "CUSTOM",
        "hero": "Roger",
        "fromSkin": null,
        "skin": "x parco galliard",
        "source": "missnapokita/anime2",
        "url": "https://raw.githubusercontent.com/missnapokita/anime2/main/roger%20x%20parco%20galliard.zip",
        "imageURL": null
      },
      {
        "id": "skins-Moscov All Star",
        "category": "SKIN",
        "hero": "Moscov",
        "fromSkin": null,
        "skin": "All Star",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/Moscov%20All%20Star.zip",
        "imageURL": null
      },
      {
        "id": "skins-arlott backup",
        "category": "SKIN",
        "hero": "Arlott",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/arlott%20backup.zip",
        "imageURL": null
      },
      {
        "id": "skins-arlott normal",
        "category": "SKIN",
        "hero": "Arlott",
        "fromSkin": null,
        "skin": "normal",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/arlott%20normal.zip",
        "imageURL": null
      },
      {
        "id": "skins-beatrix normal to m4",
        "category": "SLOT",
        "hero": "Beatrix",
        "fromSkin": "normal",
        "skin": "m4",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/beatrix%20normal%20to%20m4.zip",
        "imageURL": null
      },
      {
        "id": "skins-beatrix normal to prime",
        "category": "SLOT",
        "hero": "Beatrix",
        "fromSkin": "normal",
        "skin": "prime",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/beatrix%20normal%20to%20prime.zip",
        "imageURL": null
      },
      {
        "id": "skins-beatrix normal to star",
        "category": "SLOT",
        "hero": "Beatrix",
        "fromSkin": "normal",
        "skin": "star",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/beatrix%20normal%20to%20star.zip",
        "imageURL": null
      },
      {
        "id": "skins-irithel ducati",
        "category": "SKIN",
        "hero": "Irithel",
        "fromSkin": null,
        "skin": "ducati",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/irithel%20ducati.zip",
        "imageURL": null
      },
      {
        "id": "skins-joy backup",
        "category": "SKIN",
        "hero": "Joy",
        "fromSkin": null,
        "skin": "backup",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/joy%20backup.zip",
        "imageURL": null
      },
      {
        "id": "skins-joy normal",
        "category": "SKIN",
        "hero": "Joy",
        "fromSkin": null,
        "skin": "normal",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/joy%20normal.zip",
        "imageURL": null
      },
      {
        "id": "skins-kadita normal to mpl",
        "category": "SLOT",
        "hero": "Kadita",
        "fromSkin": "normal",
        "skin": "mpl",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/kadita%20normal%20to%20mpl.zip",
        "imageURL": null
      },
      {
        "id": "skins-kaja epic skin",
        "category": "SKIN",
        "hero": "Kaja",
        "fromSkin": null,
        "skin": "epic skin",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/kaja%20epic%20skin.zip",
        "imageURL": null
      },
      {
        "id": "skins-karrie normal to annual",
        "category": "SLOT",
        "hero": "Karrie",
        "fromSkin": "normal",
        "skin": "annual",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/karrie%20normal%20to%20annual.zip",
        "imageURL": null
      },
      {
        "id": "skins-karrie normal to hawk",
        "category": "SLOT",
        "hero": "Karrie",
        "fromSkin": "normal",
        "skin": "hawk",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/karrie%20normal%20to%20hawk.zip",
        "imageURL": null
      },
      {
        "id": "skins-karrie normal to ice",
        "category": "SLOT",
        "hero": "Karrie",
        "fromSkin": "normal",
        "skin": "ice",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/karrie%20normal%20to%20ice.zip",
        "imageURL": null
      },
      {
        "id": "skins-lesley normal to collector",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/lesley%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "skins-lesley normal to epic revamp",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "normal",
        "skin": "epic revamp",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/lesley%20normal%20to%20epic%20revamp.zip",
        "imageURL": null
      },
      {
        "id": "skins-lesley normal to legend",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "normal",
        "skin": "legend",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/lesley%20normal%20to%20legend.zip",
        "imageURL": null
      },
      {
        "id": "skins-lesley normal to starlight",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "normal",
        "skin": "starlight",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/lesley%20normal%20to%20starlight.zip",
        "imageURL": null
      },
      {
        "id": "skins-melissa starlight",
        "category": "SKIN",
        "hero": "Melissa",
        "fromSkin": null,
        "skin": "starlight",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/melissa%20starlight.zip",
        "imageURL": null
      },
      {
        "id": "skins-natan normal to collector",
        "category": "SLOT",
        "hero": "Natan",
        "fromSkin": "normal",
        "skin": "collector",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/natan%20normal%20to%20collector.zip",
        "imageURL": null
      },
      {
        "id": "skins-odette normal to epic",
        "category": "SLOT",
        "hero": "Odette",
        "fromSkin": "normal",
        "skin": "epic",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/odette%20normal%20to%20epic.zip",
        "imageURL": null
      },
      {
        "id": "skins-odette normal to lunar",
        "category": "SLOT",
        "hero": "Odette",
        "fromSkin": "normal",
        "skin": "lunar",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/odette%20normal%20to%20lunar.zip",
        "imageURL": null
      },
      {
        "id": "skins-odette normal to zoadiac",
        "category": "SLOT",
        "hero": "Odette",
        "fromSkin": "normal",
        "skin": "zoadiac",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/odette%20normal%20to%20zoadiac.zip",
        "imageURL": null
      },
      {
        "id": "skins-pharsa epic skin",
        "category": "SKIN",
        "hero": "Pharsa",
        "fromSkin": null,
        "skin": "epic skin",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/pharsa%20epic%20skin.zip",
        "imageURL": null
      },
      {
        "id": "skins-vexana collector skin",
        "category": "SKIN",
        "hero": "Vexana",
        "fromSkin": null,
        "skin": "collector skin",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/vexana%20collector%20skin.zip",
        "imageURL": null
      },
      {
        "id": "skins-xavier normal to jjk",
        "category": "CUSTOM",
        "hero": "Xavier",
        "fromSkin": "normal",
        "skin": "jjk",
        "source": "missnapokita/skins",
        "url": "https://raw.githubusercontent.com/missnapokita/skins/main/xavier%20normal%20to%20jjk.zip",
        "imageURL": null
      }
    ]
    """#
    static let entries: [Entry] = (try? JSONDecoder().decode([Entry].self, from: Data(catalogJSON.utf8))) ?? []
}
