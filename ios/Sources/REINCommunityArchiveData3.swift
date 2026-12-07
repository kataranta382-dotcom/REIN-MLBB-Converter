import Foundation

enum REINCommunityArchiveData3 {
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
        "id": "2024SKINSCRIPT-AAMON SOUL VESSELS",
        "category": "SKIN",
        "hero": "AAMON",
        "fromSkin": null,
        "skin": "SOUL VESSELS",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/AAMON%20SOUL%20VESSELS.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA ALLSTAR",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "ALLSTAR",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20ALLSTAR.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA BACKUP",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "BACKUP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20BACKUP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA BLAZING EPIC",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "BLAZING EPIC",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20BLAZING%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA COLLECTOR",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA HERO",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "HERO",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20HERO.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA STARLIGHT",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ESMERALDA VALENTINE",
        "category": "SKIN",
        "hero": "ESMERALDA",
        "fromSkin": null,
        "skin": "VALENTINE",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ESMERALDA%20VALENTINE.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-GUSION STARLIGHT",
        "category": "SKIN",
        "hero": "GUSION",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/GUSION%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-HANABI SOUL VESSELS",
        "category": "SKIN",
        "hero": "HANABI",
        "fromSkin": null,
        "skin": "SOUL VESSELS",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/HANABI%20SOUL%20VESSELS.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-KADITA CREATE",
        "category": "SKIN",
        "hero": "KADITA",
        "fromSkin": null,
        "skin": "CREATE",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/KADITA%20CREATE.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LAYLA COLLECTOR",
        "category": "SKIN",
        "hero": "LAYLA",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LAYLA%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LING BACKUP REVAMP",
        "category": "SKIN",
        "hero": "LING",
        "fromSkin": null,
        "skin": "BACKUP REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LING%20BACKUP%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LING COLLECTOR REVAMP",
        "category": "SKIN",
        "hero": "LING",
        "fromSkin": null,
        "skin": "COLLECTOR REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LING%20COLLECTOR%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LING DRAGON TAMER REVAMP",
        "category": "SKIN",
        "hero": "LING",
        "fromSkin": null,
        "skin": "DRAGON TAMER REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LING%20DRAGON%20TAMER%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LING KUNFU REVAMP",
        "category": "SKIN",
        "hero": "LING",
        "fromSkin": null,
        "skin": "KUNFU REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LING%20KUNFU%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-LING STARLIGHT REVAMP",
        "category": "SKIN",
        "hero": "LING",
        "fromSkin": null,
        "skin": "STARLIGHT REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/LING%20STARLIGHT%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-VALENTINA MSC",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": null,
        "skin": "MSC",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/VALENTINA%20MSC.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-YIN JJK",
        "category": "CUSTOM",
        "hero": "YIN",
        "fromSkin": null,
        "skin": "JJK",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/YIN%20JJK.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ZHASK BACKUP",
        "category": "SKIN",
        "hero": "ZHASK",
        "fromSkin": null,
        "skin": "BACKUP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ZHASK%20BACKUP.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ZHASK EPIC",
        "category": "SKIN",
        "hero": "ZHASK",
        "fromSkin": null,
        "skin": "EPIC",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ZHASK%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ZHASK ZODIAC",
        "category": "SKIN",
        "hero": "ZHASK",
        "fromSkin": null,
        "skin": "ZODIAC",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ZHASK%20ZODIAC.zip",
        "imageURL": null
      },
      {
        "id": "2024SKINSCRIPT-ZILONG CHAMPOO REVAMP",
        "category": "SKIN",
        "hero": "ZILONG",
        "fromSkin": null,
        "skin": "CHAMPOO REVAMP",
        "source": "azizboy2007/2024SKINSCRIPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/2024SKINSCRIPT/main/ZILONG%20CHAMPOO%20REVAMP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Abyss to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Abyss",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Abyss%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Basic to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Basic",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Basic%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Collector to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Collector",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Collector%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Legend",
        "category": "SKIN",
        "hero": "Alpha",
        "fromSkin": null,
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Luckybox to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Luckybox",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Luckybox%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Season to Legend",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Season",
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Season%20to%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Special to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Special",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Special%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alpha Starlight to LEGEND",
        "category": "SLOT",
        "hero": "Alpha",
        "fromSkin": "Starlight",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alpha%20Starlight%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Empire Agent to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Empire Agent",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Empire%20Agent%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Epic to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Epic",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Epic%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Legend",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Lightborn to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lightborn",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Lightborn%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Season to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Season",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Season%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Special to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Special",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Special%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Starlight to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Starlight",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Starlight%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Valentine to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Valentine",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Valentine%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard Valentine",
        "category": "SKIN",
        "hero": "Alucard",
        "fromSkin": null,
        "skin": "Valentine",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20Valentine.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Alucard basic to LEGEND",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "basic",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Alucard%20basic%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Badang Basic to SaintSeiya",
        "category": "CUSTOM",
        "hero": "Badang",
        "fromSkin": "Basic",
        "skin": "SaintSeiya",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Badang%20Basic%20to%20SaintSeiya.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Badang SaintSeiya",
        "category": "CUSTOM",
        "hero": "Badang",
        "fromSkin": null,
        "skin": "SaintSeiya",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Badang%20SaintSeiya.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Badang Special to SaintSeiya",
        "category": "CUSTOM",
        "hero": "Badang",
        "fromSkin": "Special",
        "skin": "SaintSeiya",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Badang%20Special%20to%20SaintSeiya.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Badang pegasusseiya to SAINTSEIYA",
        "category": "CUSTOM",
        "hero": "Badang",
        "fromSkin": "pegasusseiya",
        "skin": "SAINTSEIYA",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Badang%20pegasusseiya%20to%20SAINTSEIYA.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Basic to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Basic",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Basic%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Basic to STUN",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Basic",
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Basic%20to%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Dragon Shiryu to STUN",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Dragon Shiryu",
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Dragon%20Shiryu%20to%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Elite to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Elite",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Elite%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Elite to STUN",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Elite",
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Elite%20to%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou LibraShiryu",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Luckybox to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Luckybox",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Luckybox%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou STUN",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Special to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Special",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Special%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Special to STUN",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Special",
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Special%20to%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Starlight to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Starlight",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Starlight%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Starlight to STUN",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Starlight",
        "skin": "STUN",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Starlight%20to%20STUN.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Chou Stun to LibraShiryu",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Stun",
        "skin": "LibraShiryu",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Chou%20Stun%20to%20LibraShiryu.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Floryn Basic to Collector",
        "category": "SLOT",
        "hero": "Floryn",
        "fromSkin": "Basic",
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Floryn%20Basic%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Floryn Collector",
        "category": "SKIN",
        "hero": "Floryn",
        "fromSkin": null,
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Floryn%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Floryn Elite to Collector",
        "category": "SLOT",
        "hero": "Floryn",
        "fromSkin": "Elite",
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Floryn%20Elite%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Floryn Sanrio to COLLECTOR",
        "category": "SLOT",
        "hero": "Floryn",
        "fromSkin": "Sanrio",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Floryn%20Sanrio%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Floryn Summer to COLLECTOR",
        "category": "SLOT",
        "hero": "Floryn",
        "fromSkin": "Summer",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Floryn%20Summer%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Basic to NeoBEAST",
        "category": "SLOT",
        "hero": "Fredrinn",
        "fromSkin": "Basic",
        "skin": "NeoBEAST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Basic%20to%20NeoBEAST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Basic to Sparkle",
        "category": "SLOT",
        "hero": "Fredrinn",
        "fromSkin": "Basic",
        "skin": "Sparkle",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Basic%20to%20Sparkle.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Elite to NeoBeast",
        "category": "SLOT",
        "hero": "Fredrinn",
        "fromSkin": "Elite",
        "skin": "NeoBeast",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Elite%20to%20NeoBeast.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Elite to Sparkle",
        "category": "SLOT",
        "hero": "Fredrinn",
        "fromSkin": "Elite",
        "skin": "Sparkle",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Elite%20to%20Sparkle.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn NeoBeast",
        "category": "SKIN",
        "hero": "Fredrinn",
        "fromSkin": null,
        "skin": "NeoBeast",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20NeoBeast.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Sparkle to NeoBeast",
        "category": "SLOT",
        "hero": "Fredrinn",
        "fromSkin": "Sparkle",
        "skin": "NeoBeast",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Sparkle%20to%20NeoBeast.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Fredrinn Sparkle",
        "category": "SKIN",
        "hero": "Fredrinn",
        "fromSkin": null,
        "skin": "Sparkle",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Fredrinn%20Sparkle.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Basic to Legend",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Basic",
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Basic%20to%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Christmas to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Christmas",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Christmas%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Elite to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Elite",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Elite%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Legend",
        "category": "SKIN",
        "hero": "Freya",
        "fromSkin": null,
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Luckybox to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Luckybox",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Luckybox%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya RavenShogun to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "RavenShogun",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20RavenShogun%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Saber to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Saber",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Saber%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Starlight to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Starlight",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Starlight%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Freya Summer to LEGEND",
        "category": "SLOT",
        "hero": "Freya",
        "fromSkin": "Summer",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Freya%20Summer%20to%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion 11 to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "11",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%2011%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion 11.11 to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "11.11",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%2011.11%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Basic to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Basic",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Basic%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Basic to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "Basic",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Basic%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Collector",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Elite to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Elite",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Elite%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Elite to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "Elite",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Elite%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Epic to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Epic",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Epic%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Epic to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "Epic",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Epic%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Legend to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "Legend",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Legend%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion StarlightNew to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "StarlightNew",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20StarlightNew%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion StarlightNew to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "StarlightNew",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20StarlightNew%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion StarlightOld To KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "StarlightOld",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20StarlightOld%20To%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion StarlightOld to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "StarlightOld",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20StarlightOld%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion VENOM TO KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "VENOM",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20VENOM%20TO%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Valentine to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Valentine",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Valentine%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Valentine to KOF",
        "category": "CUSTOM",
        "hero": "Gusion",
        "fromSkin": "Valentine",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Valentine%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Gusion Venom to COLLECTOR",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Venom",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Gusion%20Venom%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Karina Basic to KOF",
        "category": "CUSTOM",
        "hero": "Karina",
        "fromSkin": "Basic",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Karina%20Basic%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Karina Elite to KOF",
        "category": "CUSTOM",
        "hero": "Karina",
        "fromSkin": "Elite",
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Karina%20Elite%20to%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Karina KOF",
        "category": "CUSTOM",
        "hero": "Karina",
        "fromSkin": null,
        "skin": "KOF",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Karina%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Basic to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Basic",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Basic%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Champion to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Champion",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Champion%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Christmas to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Christmas",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Christmas%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot DawningStars",
        "category": "SKIN",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot DragonTamer to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "DragonTamer",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20DragonTamer%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Elite to Dawning Stars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Elite",
        "skin": "Dawning Stars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Elite%20to%20Dawning%20Stars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Epic to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Epic",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Epic%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Kinshin to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Kinshin",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Kinshin%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Luckybox to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Luckybox",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Luckybox%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Starlight to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Starlight",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Starlight%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lanselot Zodiac to DawningStars",
        "category": "SLOT",
        "hero": "Lancelot",
        "fromSkin": "Zodiac",
        "skin": "DawningStars",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lanselot%20Zodiac%20to%20DawningStars.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling Basic to Collector",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "Basic",
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20Basic%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling Collector",
        "category": "SKIN",
        "hero": "Ling",
        "fromSkin": null,
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling DTamer to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "DTamer",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20DTamer%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling KungFu to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "KungFu",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20KungFu%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling MWorld to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "MWorld",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20MWorld%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling NeoBeast to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "NeoBeast",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20NeoBeast%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Ling Starlight to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "Starlight",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Ling%20Starlight%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Lunox Legend",
        "category": "SKIN",
        "hero": "Lunox",
        "fromSkin": null,
        "skin": "Legend",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Lunox%20Legend.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Melissa Basic to NOBARA",
        "category": "CUSTOM",
        "hero": "Melissa",
        "fromSkin": "Basic",
        "skin": "NOBARA",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Melissa%20Basic%20to%20NOBARA.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Melissa Collector to NOBARA",
        "category": "CUSTOM",
        "hero": "Melissa",
        "fromSkin": "Collector",
        "skin": "NOBARA",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Melissa%20Collector%20to%20NOBARA.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Melissa Nobara",
        "category": "CUSTOM",
        "hero": "Melissa",
        "fromSkin": null,
        "skin": "Nobara",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Melissa%20Nobara.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Melissa Sparkle to NOBARA",
        "category": "CUSTOM",
        "hero": "Melissa",
        "fromSkin": "Sparkle",
        "skin": "NOBARA",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Melissa%20Sparkle%20to%20NOBARA.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Melissa Starlight to NOBARA",
        "category": "CUSTOM",
        "hero": "Melissa",
        "fromSkin": "Starlight",
        "skin": "NOBARA",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Melissa%20Starlight%20to%20NOBARA.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov ABYSS",
        "category": "SKIN",
        "hero": "Moskov",
        "fromSkin": null,
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Basic to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Basic",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Basic%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Elite to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Elite",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Elite%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Epic to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Epic",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Epic%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Season to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Season",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Season%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Special to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Special",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Special%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-A1 Moscov Starlight to ABYSS",
        "category": "SLOT",
        "hero": "Moskov",
        "fromSkin": "Starlight",
        "skin": "ABYSS",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/A1%20Moscov%20Starlight%20to%20ABYSS.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI ANNIV TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "ANNIV",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20ANNIV%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI ELITE STREAM TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "ELITE STREAM",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20ELITE%20STREAM%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI ELITEMONK TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "ELITEMONK",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20ELITEMONK%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI HALLOWEEN TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "HALLOWEEN",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20HALLOWEEN%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": null,
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI SEASON TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "SEASON",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20SEASON%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-AKAI SUMMER TO KUNGFU",
        "category": "SKIN",
        "hero": "AKAI",
        "fromSkin": "SUMMER",
        "skin": "KUNGFU",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/AKAI%20SUMMER%20TO%20KUNGFU.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ARLOT BASIC TO STARLIGHT",
        "category": "SKIN",
        "hero": "ARLOT",
        "fromSkin": "BASIC",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ARLOT%20BASIC%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ARLOTT BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "ARLOTT",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ARLOTT%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ARLOTT COLLECTOR",
        "category": "SKIN",
        "hero": "ARLOTT",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ARLOTT%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ARLOTT STARLIGHT TO COLLECTOR",
        "category": "SKIN",
        "hero": "ARLOTT",
        "fromSkin": "STARLIGHT",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ARLOTT%20STARLIGHT%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ARLOTT STARLIGHT",
        "category": "SKIN",
        "hero": "ARLOTT",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ARLOTT%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Aamon Collector",
        "category": "SKIN",
        "hero": "Aamon",
        "fromSkin": null,
        "skin": "Collector",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Aamon%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND BASIC TO EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "BASIC",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20BASIC%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND COLLECTOR",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND ELITE GHOUL TO EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "ELITE GHOUL",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20ELITE%20GHOUL%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND ELITE SVAGE TO EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "ELITE SVAGE",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20ELITE%20SVAGE%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": null,
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND SPECIAL POINTGUARD TO EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "SPECIAL POINTGUARD",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20SPECIAL%20POINTGUARD%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND SPECIAL RZOREDGE TO EPIC",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": "SPECIAL RZOREDGE",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20SPECIAL%20RZOREDGE%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BALMOND STARLIGHT",
        "category": "SKIN",
        "hero": "BALMOND",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BALMOND%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-BAMOND BASIC TO STARLIGHT",
        "category": "SKIN",
        "hero": "BAMOND",
        "fromSkin": "BASIC",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/BAMOND%20BASIC%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-FREYA BASIC TO LEGEND",
        "category": "SKIN",
        "hero": "FREYA",
        "fromSkin": "BASIC",
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/FREYA%20BASIC%20TO%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-FREYA BASIC TO LUCKYBOX",
        "category": "SKIN",
        "hero": "FREYA",
        "fromSkin": "BASIC",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/FREYA%20BASIC%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-FREYA LEGEND",
        "category": "SKIN",
        "hero": "FREYA",
        "fromSkin": null,
        "skin": "LEGEND",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/FREYA%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-FREYA LUCKYBOX",
        "category": "SKIN",
        "hero": "FREYA",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/FREYA%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Fanny Anniversary",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Anniversary",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Fanny%20Anniversary.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-GATOTKACA BASIC TO LUCKYBOX",
        "category": "SKIN",
        "hero": "GATOTKACA",
        "fromSkin": "BASIC",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/GATOTKACA%20BASIC%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-GATOTKACA LUCKYBOX",
        "category": "SKIN",
        "hero": "GATOTKACA",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/GATOTKACA%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-GROCK EPIC",
        "category": "SKIN",
        "hero": "GROCK",
        "fromSkin": null,
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/GROCK%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Guinevere Aspirant",
        "category": "SKIN",
        "hero": "Guinevere",
        "fromSkin": null,
        "skin": "Aspirant",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Guinevere%20Aspirant.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Joy Champion",
        "category": "SKIN",
        "hero": "Joy",
        "fromSkin": null,
        "skin": "Champion",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Joy%20Champion.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA ANNUAL STAARLIGHT TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "ANNUAL STAARLIGHT",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20ANNUAL%20STAARLIGHT%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA ANNUAL STAR",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "ANNUAL STAR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20ANNUAL%20STAR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA ANNUAL STARLIGHT TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "ANNUAL STARLIGHT",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20ANNUAL%20STARLIGHT%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO EPIC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BASIC TO STARLIGHT",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BASIC",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BASIC%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BTC TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "BTC",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BTC%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "EPIC",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "EPIC",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "EPIC",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC TO LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "EPIC",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC TO STARLIGHT",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "EPIC",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EPIC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "EPIC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA LUCKYBOX TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "LUCKYBOX",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20LUCKYBOX%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SPECIAL TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SPECIAL",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SPECIAL%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SPECIAL TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SPECIAL",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SPECIAL%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SPECIAL TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SPECIAL",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SPECIAL%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SPECIAL TO LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SPECIAL",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SPECIAL%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SPECIAL TO STARLIGHT",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SPECIAL",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SPECIAL%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA STARLIGHT TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "STARLIGHT",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20STARLIGHT%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA STARLIGHT TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "STARLIGHT",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20STARLIGHT%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA STARLIGHT TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "STARLIGHT",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20STARLIGHT%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA STARLIGHT TO LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "STARLIGHT",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20STARLIGHT%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA STARLIGHT",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SUMMER TO ANNUAL",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SUMMER",
        "skin": "ANNUAL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SUMMER%20TO%20ANNUAL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SUMMER TO BTC",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SUMMER",
        "skin": "BTC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SUMMER%20TO%20BTC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SUMMER TO EXORCIST",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SUMMER",
        "skin": "EXORCIST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SUMMER%20TO%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SUMMER TO LUCKYBOX",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SUMMER",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SUMMER%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAGURA SUMMER TO STARLIGHT",
        "category": "SKIN",
        "hero": "KAGURA",
        "fromSkin": "SUMMER",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAGURA%20SUMMER%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-KAJA LUCKYBOX",
        "category": "SKIN",
        "hero": "KAJA",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/KAJA%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Kagura Special",
        "category": "SKIN",
        "hero": "Kagura",
        "fromSkin": null,
        "skin": "Special",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Kagura%20Special.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Layla Nexus Sea",
        "category": "SKIN",
        "hero": "Layla",
        "fromSkin": null,
        "skin": "Nexus Sea",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Layla%20Nexus%20Sea.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Lunox MPL",
        "category": "SKIN",
        "hero": "Lunox",
        "fromSkin": null,
        "skin": "MPL",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Lunox%20MPL.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MARTIS LUCKYBOX",
        "category": "SKIN",
        "hero": "MARTIS",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MARTIS%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MINSITTHAR STARLIGHT",
        "category": "SKIN",
        "hero": "MINSITTHAR",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MINSITTHAR%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ALLSTAR TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ALLSTAR",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ALLSTAR%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ANIV TO ATOMICPOP",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ANIV",
        "skin": "ATOMICPOP",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ANIV%20TO%20ATOMICPOP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ANNIV TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ANNIV",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ANNIV%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ANNIV TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ANNIV",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ANNIV%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ANNIV TO VALENTINE",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ANNIV",
        "skin": "VALENTINE",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ANNIV%20TO%20VALENTINE.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ATOMIC POP",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": null,
        "skin": "ATOMIC POP",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ATOMIC%20POP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA CHRISTMAS TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "CHRISTMAS",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20CHRISTMAS%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ELITE JUNGLERANGER TO ATOMICPOP",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ELITE JUNGLERANGER",
        "skin": "ATOMICPOP",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ELITE%20JUNGLERANGER%20TO%20ATOMICPOP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ELITE TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ELITE",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ELITE%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA ELITE TO VALENTINE",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "ELITE",
        "skin": "VALENTINE",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20ELITE%20TO%20VALENTINE.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA JUNGLERANGER TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "JUNGLERANGER",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20JUNGLERANGER%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA JUNGLERANGER TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "JUNGLERANGER",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20JUNGLERANGER%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA LIMITED TO ATOMICPOP",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "LIMITED",
        "skin": "ATOMICPOP",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20LIMITED%20TO%20ATOMICPOP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA LIMITED TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "LIMITED",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20LIMITED%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA LIMITED TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "LIMITED",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20LIMITED%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": null,
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA STARLIGHT TO ATOMICPOP",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "STARLIGHT",
        "skin": "ATOMICPOP",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20STARLIGHT%20TO%20ATOMICPOP.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA STARLIGHT TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "STARLIGHT",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20STARLIGHT%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA STARLIGHT TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "STARLIGHT",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20STARLIGHT%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA SUZUHIME TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "SUZUHIME",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20SUZUHIME%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA SUZUHIME TO LUCKYBOX",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "SUZUHIME",
        "skin": "LUCKYBOX",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20SUZUHIME%20TO%20LUCKYBOX.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA VALENTINE TO COLLECTOR",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": "VALENTINE",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20VALENTINE%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-MIYA VALENTINE",
        "category": "SKIN",
        "hero": "MIYA",
        "fromSkin": null,
        "skin": "VALENTINE",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/MIYA%20VALENTINE.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Minsithar Elite",
        "category": "SKIN",
        "hero": "Minsithar",
        "fromSkin": null,
        "skin": "Elite",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Minsithar%20Elite.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ROGER BASIC TO PRIME",
        "category": "SKIN",
        "hero": "ROGER",
        "fromSkin": "BASIC",
        "skin": "PRIME",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ROGER%20BASIC%20TO%20PRIME.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ROGER BASIC TO TRANSFORMER",
        "category": "SKIN",
        "hero": "ROGER",
        "fromSkin": "BASIC",
        "skin": "TRANSFORMER",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ROGER%20BASIC%20TO%20TRANSFORMER.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ROGER PRIME",
        "category": "SKIN",
        "hero": "ROGER",
        "fromSkin": null,
        "skin": "PRIME",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ROGER%20PRIME.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-ROGER TRANSFORMER",
        "category": "SKIN",
        "hero": "ROGER",
        "fromSkin": null,
        "skin": "TRANSFORMER",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/ROGER%20TRANSFORMER.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN CELESTIALOUT TO LUNAR FEST",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "CELESTIALOUT",
        "skin": "LUNAR FEST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20CELESTIALOUT%20TO%20LUNAR%20FEST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN CELESTIALOUT TO STARLIGHT",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "CELESTIALOUT",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20CELESTIALOUT%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN ELITE TO COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "ELITE",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20ELITE%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN ELITE TO STARLIGHT",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "ELITE",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20ELITE%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN LUNARFEST",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": null,
        "skin": "LUNARFEST",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20LUNARFEST.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN SPECIAL ROCK TO COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "SPECIAL ROCK",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20SPECIAL%20ROCK%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN SPECIAL STREET TO COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "SPECIAL STREET",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20SPECIAL%20STREET%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN STARLIGHT TO COLLECTOR",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": "STARLIGHT",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20STARLIGHT%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-SUN STARLIGHT",
        "category": "SKIN",
        "hero": "SUN",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/SUN%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA ELITE TO COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": "ELITE",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20ELITE%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA EPIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": "EPIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20EPIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA SEASON TO COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": "SEASON",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20SEASON%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-TERIZLA SPECIAL TO COLLECTOR",
        "category": "SKIN",
        "hero": "TERIZLA",
        "fromSkin": "SPECIAL",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/TERIZLA%20SPECIAL%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-THAMUZ STARLIGHT",
        "category": "SKIN",
        "hero": "THAMUZ",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/THAMUZ%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Thamuz Nexus Sea",
        "category": "SKIN",
        "hero": "Thamuz",
        "fromSkin": null,
        "skin": "Nexus Sea",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Thamuz%20Nexus%20Sea.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA BASIC TO MSC",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "BASIC",
        "skin": "MSC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20BASIC%20TO%20MSC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA BASIC TO STARLIGHT",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "BASIC",
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20BASIC%20TO%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA COLLECTOR",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA ELITE TO COLLECTOR",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "ELITE",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20ELITE%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA MSC TO COLLECTOR",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "MSC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20MSC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA MSC",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": null,
        "skin": "MSC",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20MSC.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA STARLIGHT TO COLLECTOR",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": "STARLIGHT",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20STARLIGHT%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-VALENTINA STARLIGHT",
        "category": "SKIN",
        "hero": "VALENTINA",
        "fromSkin": null,
        "skin": "STARLIGHT",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/VALENTINA%20STARLIGHT.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Valentina Season",
        "category": "SKIN",
        "hero": "Valentina",
        "fromSkin": null,
        "skin": "Season",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Valentina%20Season.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Vexana Aspirant",
        "category": "SKIN",
        "hero": "Vexana",
        "fromSkin": null,
        "skin": "Aspirant",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Vexana%20Aspirant.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": null,
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN BASIC TO 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "BASIC",
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20BASIC%20TO%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN BASIC TO COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "BASIC",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20BASIC%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN BASIC TO MWORLD",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "BASIC",
        "skin": "MWORLD",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20BASIC%20TO%20MWORLD.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": null,
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN ELITE TO 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "ELITE",
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20ELITE%20TO%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN ELITE TO COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "ELITE",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20ELITE%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN ELITE TO MWORLD",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "ELITE",
        "skin": "MWORLD",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20ELITE%20TO%20MWORLD.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MPL TO 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "MPL",
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MPL%20TO%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MPL TO COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "MPL",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MPL%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MPL TO MWORLD",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "MPL",
        "skin": "MWORLD",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MPL%20TO%20MWORLD.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MWORLD TO 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "MWORLD",
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MWORLD%20TO%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MWORLD TO COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "MWORLD",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MWORLD%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN MWORLD",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": null,
        "skin": "MWORLD",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20MWORLD.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN STARLIGHT TO 11.11",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "STARLIGHT",
        "skin": "11.11",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20STARLIGHT%20TO%2011.11.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN STARLIGHT TO COLLECTOR",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "STARLIGHT",
        "skin": "COLLECTOR",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20STARLIGHT%20TO%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-WANWAN STARLIGHT TO MWORLD",
        "category": "SKIN",
        "hero": "WANWAN",
        "fromSkin": "STARLIGHT",
        "skin": "MWORLD",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/WANWAN%20STARLIGHT%20TO%20MWORLD.zip",
        "imageURL": null
      },
      {
        "id": "ZHUB-DSKTOP-SCRPT-Zhuxin Aniversary",
        "category": "SKIN",
        "hero": "Zhuxin",
        "fromSkin": null,
        "skin": "Aniversary",
        "source": "azizboy2007/ZHUB-DSKTOP-SCRPT",
        "url": "https://raw.githubusercontent.com/azizboy2007/ZHUB-DSKTOP-SCRPT/main/Zhuxin%20Aniversary.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Argus Basic to STARWARS",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "Basic",
        "skin": "STARWARS",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Argus%20Basic%20to%20STARWARS.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Argus Basic to Starlight",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "Basic",
        "skin": "Starlight",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Argus%20Basic%20to%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Argus Elite to STARWARS",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "Elite",
        "skin": "STARWARS",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Argus%20Elite%20to%20STARWARS.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Argus Season to STARWARS",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "Season",
        "skin": "STARWARS",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Argus%20Season%20to%20STARWARS.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Argus Starlight to STARWARS",
        "category": "SLOT",
        "hero": "Argus",
        "fromSkin": "Starlight",
        "skin": "STARWARS",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Argus%20Starlight%20to%20STARWARS.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Chou Basic to KOF New",
        "category": "CUSTOM",
        "hero": "Chou",
        "fromSkin": "Basic",
        "skin": "KOF New",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Chou%20Basic%20to%20KOF%20New.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Chou Elite to KOF New",
        "category": "CUSTOM",
        "hero": "Chou",
        "fromSkin": "Elite",
        "skin": "KOF New",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Chou%20Elite%20to%20KOF%20New.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Chou Special to KOF New",
        "category": "CUSTOM",
        "hero": "Chou",
        "fromSkin": "Special",
        "skin": "KOF New",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Chou%20Special%20to%20KOF%20New.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Chou Starlight to KOF New",
        "category": "CUSTOM",
        "hero": "Chou",
        "fromSkin": "Starlight",
        "skin": "KOF New",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Chou%20Starlight%20to%20KOF%20New.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Floryn Basic to COLLECTOR",
        "category": "SLOT",
        "hero": "Floryn",
        "fromSkin": "Basic",
        "skin": "COLLECTOR",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Floryn%20Basic%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-GORD BASIC TO LEGEND",
        "category": "SKIN",
        "hero": "GORD",
        "fromSkin": "BASIC",
        "skin": "LEGEND",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/GORD%20BASIC%20TO%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-GORD SEASON TO LEGEND",
        "category": "SKIN",
        "hero": "GORD",
        "fromSkin": "SEASON",
        "skin": "LEGEND",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/GORD%20SEASON%20TO%20LEGEND.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Guinevere Basic to KOF New",
        "category": "CUSTOM",
        "hero": "Guinevere",
        "fromSkin": "Basic",
        "skin": "KOF New",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Guinevere%20Basic%20to%20KOF%20New.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Lesley Basic to ASPIRANT",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "Basic",
        "skin": "ASPIRANT",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Lesley%20Basic%20to%20ASPIRANT.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Lesley Valentine to ASPIRANT",
        "category": "SLOT",
        "hero": "Lesley",
        "fromSkin": "Valentine",
        "skin": "ASPIRANT",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Lesley%20Valentine%20to%20ASPIRANT.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Ling Basic to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "Basic",
        "skin": "COLLECTOR",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Ling%20Basic%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Ling DTamer to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "DTamer",
        "skin": "COLLECTOR",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Ling%20DTamer%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Ling Special to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "Special",
        "skin": "COLLECTOR",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Ling%20Special%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Ling Starlight to COLLECTOR",
        "category": "SLOT",
        "hero": "Ling",
        "fromSkin": "Starlight",
        "skin": "COLLECTOR",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Ling%20Starlight%20to%20COLLECTOR.zip",
        "imageURL": null
      },
      {
        "id": "SKIN-UPGRADE-2025-Mathilda Basic to EPIC",
        "category": "SLOT",
        "hero": "Mathilda",
        "fromSkin": "Basic",
        "skin": "EPIC",
        "source": "azizboy2007/SKIN-UPGRADE-2025",
        "url": "https://raw.githubusercontent.com/azizboy2007/SKIN-UPGRADE-2025/main/Mathilda%20Basic%20to%20EPIC.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - K.O.F",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "K.O.F",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20K.O.F.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - MGL Artist",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "MGL Artist",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20MGL%20Artist.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - MPL S2",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "MPL S2",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20MPL%20S2.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - Star 2019",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "Star 2019",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20Star%202019.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - Star Influencer",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "Star Influencer",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20Star%20Influencer.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - Stardom",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "Stardom",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20Stardom.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - V.E.N.O.M",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "V.E.N.O.M",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20V.E.N.O.M.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Border - Zodiac",
        "category": "OTHER",
        "hero": "Border",
        "fromSkin": null,
        "skin": "Zodiac",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Border%20-%20Zodiac.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Chou Old Generation",
        "category": "OTHER",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "Old Generation",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Chou%20Old%20Generation.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Fanny Old Generation",
        "category": "OTHER",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Old Generation",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Fanny%20Old%20Generation.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Fire Crown With Sound",
        "category": "OTHER",
        "hero": "Fire",
        "fromSkin": null,
        "skin": "Crown With Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Fire%20Crown%20With%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Lancelot Old Generation",
        "category": "OTHER",
        "hero": "Lancelot",
        "fromSkin": null,
        "skin": "Old Generation",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Lancelot%20Old%20Generation.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Layla Old Generation",
        "category": "OTHER",
        "hero": "Layla",
        "fromSkin": null,
        "skin": "Old Generation",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Layla%20Old%20Generation.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Return of the Sword No Sound",
        "category": "OTHER",
        "hero": "Return",
        "fromSkin": null,
        "skin": "of the Sword No Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Return%20of%20the%20Sword%20No%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-SOAC With Sound",
        "category": "OTHER",
        "hero": "SOAC",
        "fromSkin": null,
        "skin": "With Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/SOAC%20With%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-SOEF No Sound",
        "category": "OTHER",
        "hero": "SOEF",
        "fromSkin": null,
        "skin": "No Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/SOEF%20No%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Snowman No Sound",
        "category": "OTHER",
        "hero": "Snowman",
        "fromSkin": null,
        "skin": "No Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Snowman%20No%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Summer Gala No Sound",
        "category": "OTHER",
        "hero": "Summer",
        "fromSkin": null,
        "skin": "Gala No Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Summer%20Gala%20No%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Super Return No Sound",
        "category": "OTHER",
        "hero": "Super",
        "fromSkin": null,
        "skin": "Return No Sound",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Super%20Return%20No%20Sound.zip",
        "imageURL": null
      },
      {
        "id": "Fighter_Skins_Image-Zilong Old Generation",
        "category": "OTHER",
        "hero": "Zilong",
        "fromSkin": null,
        "skin": "Old Generation",
        "source": "azizboy2007/Fighter_Skins_Image",
        "url": "https://raw.githubusercontent.com/azizboy2007/Fighter_Skins_Image/main/Zilong%20Old%20Generation.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT- Recall Starwars to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/%20Recall%20Starwars%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE Anpu Sepuh",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "Anpu Sepuh",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20Anpu%20Sepuh.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE Chou Itll Work",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "Chou Itll Work",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20Chou%20Itll%20Work.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE NAVI ID 2025",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "NAVI ID 2025",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20NAVI%20ID%202025.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE TLID 2025",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "TLID 2025",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20TLID%202025.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE TLPH 2025",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "TLPH 2025",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20TLPH%202025.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-EMOTE URADA ASAR 2025",
        "category": "EMOTE",
        "hero": "EMOTE",
        "fromSkin": null,
        "skin": "URADA ASAR 2025",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/EMOTE%20URADA%20ASAR%202025.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL 5TH ANNIV TO CONVERGING BLADE",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "5TH ANNIV",
        "skin": "CONVERGING BLADE",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%205TH%20ANNIV%20TO%20CONVERGING%20BLADE.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL ATOMIC TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "ATOMIC",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20ATOMIC%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL AtomicPop to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "AtomicPop",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20AtomicPop%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Avatar of Time",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Avatar of Time",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Avatar%20of%20Time.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL CLASSIC TO CONVERGING BLADE",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "CLASSIC",
        "skin": "CONVERGING BLADE",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20CLASSIC%20TO%20CONVERGING%20BLADE.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL CLASSIC TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "CLASSIC",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20CLASSIC%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL CyberDragon",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "CyberDragon",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20CyberDragon.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL DEFAULT KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "DEFAULT KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20DEFAULT%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL DEWA",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Dashing Cat",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Dashing Cat",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Dashing%20Cat.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Ducati",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Ducati",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Ducati.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Ethereal Butterfly",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Ethereal Butterfly",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Ethereal%20Butterfly.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL FCAP",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "FCAP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20FCAP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Foreboding",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Foreboding",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Foreboding.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Fortification",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Fortification",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Fortification.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL HALLOWEEN TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "HALLOWEEN",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20HALLOWEEN%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL KOF",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "KOF",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20KOF.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M3 to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M3",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M3%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M4 TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M4",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M4%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M4 to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M4",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M4%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M5 TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M5",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M5%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M5 to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M5",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M5%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M6 TO CONVERGING BLADE",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M6",
        "skin": "CONVERGING BLADE",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M6%20TO%20CONVERGING%20BLADE.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M6 TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M6",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M6%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL M6 to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "M6",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20M6%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Neobeast",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Neobeast",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Neobeast.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL ORRIENTALFG TO CONVERGING BLADE",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "ORRIENTALFG",
        "skin": "CONVERGING BLADE",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20ORRIENTALFG%20TO%20CONVERGING%20BLADE.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL ORRIENTALFG TO HXH",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "ORRIENTALFG",
        "skin": "HXH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20ORRIENTALFG%20TO%20HXH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Orochi",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Orochi",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Orochi.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL OrrientalFg to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "OrrientalFg",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20OrrientalFg%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Rythmetic Echo",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Rythmetic Echo",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Rythmetic%20Echo.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Shadow Knight",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Shadow Knight",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Shadow%20Knight.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Shadow Wisdom",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Shadow Wisdom",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Shadow%20Wisdom.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Snowman",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Snowman",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Snowman.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Starwars to KINSHIN",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": "Starwars",
        "skin": "KINSHIN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Starwars%20to%20KINSHIN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Summer Gala",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Summer Gala",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Summer%20Gala.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Super Return",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Super Return",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Super%20Return.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL The Return of EXORCIST",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "The Return of EXORCIST",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20The%20Return%20of%20EXORCIST.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Wings of Judgment",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Wings of Judgment",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Wings%20of%20Judgment.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-RECALL Wonder Park",
        "category": "RECALL",
        "hero": "RECALL",
        "fromSkin": null,
        "skin": "Wonder Park",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/RECALL%20Wonder%20Park.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall 515MWorld to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "515MWorld",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20515MWorld%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall 515Mworld to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "515Mworld",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20515Mworld%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall 515Party to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "515Party",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20515Party%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall 515Party2021 to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "515Party2021",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20515Party2021%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall 515Shuttle to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "515Shuttle",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20515Shuttle%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Atomic Pop to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Atomic Pop",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Atomic%20Pop%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Atomic Pop to GEEKID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Atomic Pop",
        "skin": "GEEKID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Atomic%20Pop%20to%20GEEKID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Atomic Pop to RSG",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Atomic Pop",
        "skin": "RSG",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Atomic%20Pop%20to%20RSG.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Atomic Pop to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Atomic Pop",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Atomic%20Pop%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Atomic to FNOP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Atomic",
        "skin": "FNOP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Atomic%20to%20FNOP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall AtomicPop to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "AtomicPop",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20AtomicPop%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall AtomicPop to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "AtomicPop",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20AtomicPop%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall AtomicPop to RORA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "AtomicPop",
        "skin": "RORA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20AtomicPop%20to%20RORA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall AtomicPop to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "AtomicPop",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20AtomicPop%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall BACKUP 2025",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": null,
        "skin": "BACKUP 2025",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20BACKUP%202025.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Blazing West to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Blazing West",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Blazing%20West%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Blazing West to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Blazing West",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Blazing%20West%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Blazing to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Blazing",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Blazing%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Halloween to GEEKID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Halloween",
        "skin": "GEEKID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Halloween%20to%20GEEKID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Halloween to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Halloween",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Halloween%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Halloween to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Halloween",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Halloween%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Light and Dark to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Light and Dark",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Light%20and%20Dark%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall LightDark to GEEKID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "LightDark",
        "skin": "GEEKID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20LightDark%20to%20GEEKID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall LightDark to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "LightDark",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20LightDark%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall LightDark to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "LightDark",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20LightDark%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M3 to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M3",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M3%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M3 to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M3",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M3%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M3 to FNOP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M3",
        "skin": "FNOP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M3%20to%20FNOP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M3 to RSG",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M3",
        "skin": "RSG",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M3%20to%20RSG.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M3 to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M3",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M3%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to FNOP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "FNOP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20FNOP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to RORA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "RORA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20RORA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to RSG",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "RSG",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20RSG.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M4 to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M4",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M4%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M5 to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M5",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M5%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M5 to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M5",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M5%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M5 to RORA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M5",
        "skin": "RORA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M5%20to%20RORA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall M5 to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "M5",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20M5%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrientalFg to RBL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrientalFg",
        "skin": "RBL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrientalFg%20to%20RBL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrientalFg to TLID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrientalFg",
        "skin": "TLID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrientalFg%20to%20TLID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg Super Return",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": null,
        "skin": "OrrientalFg Super Return",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20Super%20Return.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to FCAP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "FCAP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20FCAP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to FNOP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "FNOP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20FNOP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to GEEKID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "GEEKID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20GEEKID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to RORA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "RORA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20RORA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to RSG",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "RSG",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20RSG.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to SNOWMAN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "SNOWMAN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20SNOWMAN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall OrrientalFg to TNC",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "OrrientalFg",
        "skin": "TNC",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20OrrientalFg%20to%20TNC.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Party King to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Party King",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Party%20King%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall PartyKing515 to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "PartyKing515",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20PartyKing515%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall PartyKing515 to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "PartyKing515",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20PartyKing515%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall PartyStar to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "PartyStar",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20PartyStar%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Snowman to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Snowman",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Snowman%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Sparkle to EVOS",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Sparkle",
        "skin": "EVOS",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Sparkle%20to%20EVOS.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to DEWA",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "DEWA",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20DEWA.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to FNOP",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "FNOP",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20FNOP.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to GEEK ID",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "GEEK ID",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20GEEK%20ID.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to RSG",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "RSG",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20RSG.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Starwars to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Starwars",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Starwars%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Stellar Brilliance to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Stellar Brilliance",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Stellar%20Brilliance%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall SuperReturn to FIRECROWN",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "SuperReturn",
        "skin": "FIRECROWN",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20SuperReturn%20to%20FIRECROWN.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Transformer to SEAL ANVIL",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Transformer",
        "skin": "SEAL ANVIL",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Transformer%20to%20SEAL%20ANVIL.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-Recall Transformer to TLPH",
        "category": "RECALL",
        "hero": "Recall",
        "fromSkin": "Transformer",
        "skin": "TLPH",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/Recall%20Transformer%20to%20TLPH.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-asar",
        "category": "RECALL",
        "hero": "Asar",
        "fromSkin": null,
        "skin": "asar",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/asar.zip",
        "imageURL": null
      },
      {
        "id": "BATTLE-EFFECT-hapart",
        "category": "RECALL",
        "hero": "Hapart",
        "fromSkin": null,
        "skin": "hapart",
        "source": "azizboy2007/BATTLE-EFFECT",
        "url": "https://raw.githubusercontent.com/azizboy2007/BATTLE-EFFECT/main/hapart.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP 515 High Sanctum",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "515 High Sanctum",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20515%20High%20Sanctum.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP 515 Medium Sanctum",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "515 Medium Sanctum",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20515%20Medium%20Sanctum.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP Chinese High Sanctum",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "Chinese High Sanctum",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20Chinese%20High%20Sanctum.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP Chinese Medium Sanctum",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "Chinese Medium Sanctum",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20Chinese%20Medium%20Sanctum.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP Highway High Imperial",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "Highway High Imperial",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20Highway%20High%20Imperial.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP LOL High Sanctum",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "LOL High Sanctum",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20LOL%20High%20Sanctum.zip",
        "imageURL": null
      },
      {
        "id": "Custom-Map-MAP Old Map High Imperial",
        "category": "MAP",
        "hero": "MAP",
        "fromSkin": null,
        "skin": "Old Map High Imperial",
        "source": "azizboy2007/Custom-Map",
        "url": "https://raw.githubusercontent.com/azizboy2007/Custom-Map/main/MAP%20Old%20Map%20High%20Imperial.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Empire Agent to Lightborn",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Empire Agent",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Empire%20Agent%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Empire Agent to Obiwan Kenobi",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Empire Agent",
        "skin": "Obiwan Kenobi",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Empire%20Agent%20to%20Obiwan%20Kenobi.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Empire Agent to Obsidian Blade",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Empire Agent",
        "skin": "Obsidian Blade",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Empire%20Agent%20to%20Obsidian%20Blade.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Empire Agent to Romantic Fantacy",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Empire Agent",
        "skin": "Romantic Fantacy",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Empire%20Agent%20to%20Romantic%20Fantacy.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Fiery Inferno to Child of Fall",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Fiery Inferno",
        "skin": "Child of Fall",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Fiery%20Inferno%20to%20Child%20of%20Fall.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Fiery Inferno to Chilld Of Fall",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Fiery Inferno",
        "skin": "Chilld Of Fall",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Fiery%20Inferno%20to%20Chilld%20Of%20Fall.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Lone Hero to Child of Fall",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lone Hero",
        "skin": "Child of Fall",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Lone%20Hero%20to%20Child%20of%20Fall.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Lone Hero to Lightborn",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lone Hero",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Lone%20Hero%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Lone Hero to Obiwan Kenobi",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lone Hero",
        "skin": "Obiwan Kenobi",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Lone%20Hero%20to%20Obiwan%20Kenobi.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Lone Hero to Obsidian Blade",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lone Hero",
        "skin": "Obsidian Blade",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Lone%20Hero%20to%20Obsidian%20Blade.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Alucard - Lone Hero to Romantic Fantacy",
        "category": "SLOT",
        "hero": "Alucard",
        "fromSkin": "Lone Hero",
        "skin": "Romantic Fantacy",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Alucard%20-%20Lone%20Hero%20to%20Romantic%20Fantacy.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Benedetta - Normal to Collector",
        "category": "SLOT",
        "hero": "Benedetta",
        "fromSkin": "Normal",
        "skin": "Collector",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Benedetta%20-%20Normal%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Benedetta - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Benedetta",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Benedetta%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Ballistic to Dragon Boy",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Ballistic",
        "skin": "Dragon Boy",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Ballistic%20to%20Dragon%20Boy.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Ballistic to Iori Yagami",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Ballistic",
        "skin": "Iori Yagami",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Ballistic%20to%20Iori%20Yagami.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Ballistic to Thunder Fist",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Ballistic",
        "skin": "Thunder Fist",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Ballistic%20to%20Thunder%20Fist.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Hip Hop to Dragon Boy",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Hip Hop",
        "skin": "Dragon Boy",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Hip%20Hop%20to%20Dragon%20Boy.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Hip Hop to Iori Yagami",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Hip Hop",
        "skin": "Iori Yagami",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Hip%20Hop%20to%20Iori%20Yagami.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Hip Hop to Thunder Fist",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Hip Hop",
        "skin": "Thunder Fist",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Hip%20Hop%20to%20Thunder%20Fist.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Muay Thai to Dragon Boy",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Muay Thai",
        "skin": "Dragon Boy",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Muay%20Thai%20to%20Dragon%20Boy.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Muay Thai to Iori Yagami",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Muay Thai",
        "skin": "Iori Yagami",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Muay%20Thai%20to%20Iori%20Yagami.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Muay Thai to Thunderfist",
        "category": "SLOT",
        "hero": "Chou",
        "fromSkin": "Muay Thai",
        "skin": "Thunderfist",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Muay%20Thai%20to%20Thunderfist.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Chou - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Chou",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Chou%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Campus Youth to Blade of Kibou",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Campus Youth",
        "skin": "Blade of Kibou",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Campus%20Youth%20to%20Blade%20of%20Kibou.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Campus Youth to Christmas Carnival",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Campus Youth",
        "skin": "Christmas Carnival",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Campus%20Youth%20to%20Christmas%20Carnival.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Campus Youth to Lifeguard",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Campus Youth",
        "skin": "Lifeguard",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Campus%20Youth%20to%20Lifeguard.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Campus Youth to Lightborn",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Campus Youth",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Campus%20Youth%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Campus Youth to Skylark",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Campus Youth",
        "skin": "Skylark",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Campus%20Youth%20to%20Skylark.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Imperial Warrior to Blade of Kibou",
        "category": "MAP",
        "hero": "Fanny",
        "fromSkin": "Imperial Warrior",
        "skin": "Blade of Kibou",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Imperial%20Warrior%20to%20Blade%20of%20Kibou.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Imperial Warrior to Christmas Carnival",
        "category": "MAP",
        "hero": "Fanny",
        "fromSkin": "Imperial Warrior",
        "skin": "Christmas Carnival",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Imperial%20Warrior%20to%20Christmas%20Carnival.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Imperial Warrior to Lifeguard",
        "category": "MAP",
        "hero": "Fanny",
        "fromSkin": "Imperial Warrior",
        "skin": "Lifeguard",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Imperial%20Warrior%20to%20Lifeguard.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Imperial Warrior to Skylark",
        "category": "MAP",
        "hero": "Fanny",
        "fromSkin": "Imperial Warrior",
        "skin": "Skylark",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Imperial%20Warrior%20to%20Skylark.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Inperial Warrior to Lightborn",
        "category": "SLOT",
        "hero": "Fanny",
        "fromSkin": "Inperial Warrior",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Inperial%20Warrior%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Fanny - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Fanny",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Fanny%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Elite to AgentZ",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Elite",
        "skin": "AgentZ",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Elite%20to%20AgentZ.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Elite to Hellbringer",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Elite",
        "skin": "Hellbringer",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Elite%20to%20Hellbringer.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Elite to Lightborn",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Elite",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Elite%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Elite to Megatron",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Elite",
        "skin": "Megatron",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Elite%20to%20Megatron.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Elite to Starfall Knight",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Elite",
        "skin": "Starfall Knight",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Elite%20to%20Starfall%20Knight.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Normal to Agent Z",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Normal",
        "skin": "Agent Z",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Normal%20to%20Agent%20Z.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Normal to Hellbringer",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Normal",
        "skin": "Hellbringer",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Normal%20to%20Hellbringer.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Normal to Lightborn",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Normal",
        "skin": "Lightborn",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Normal%20to%20Lightborn.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Normal to Megatron",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Normal",
        "skin": "Megatron",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Normal%20to%20Megatron.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Normal to Starfall Knight",
        "category": "SLOT",
        "hero": "Granger",
        "fromSkin": "Normal",
        "skin": "Starfall Knight",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Normal%20to%20Starfall%20Knight.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Granger - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Granger",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Granger%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Cyber Opss to Cosmic Gleam",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Cyber Opss",
        "skin": "Cosmic Gleam",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Cyber%20Opss%20to%20Cosmic%20Gleam.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Cyber Opss to K' Dash",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Cyber Opss",
        "skin": "K Dash",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Cyber%20Opss%20to%20K'%20Dash.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Cyber Opss to Night Owl",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Cyber Opss",
        "skin": "Night Owl",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Cyber%20Opss%20to%20Night%20Owl.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Hairstylish to Cosmic Gleam",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Hairstylish",
        "skin": "Cosmic Gleam",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Hairstylish%20to%20Cosmic%20Gleam.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Hairstylish to K' Dash",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Hairstylish",
        "skin": "K Dash",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Hairstylish%20to%20K'%20Dash.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Haistylish to Night Owl ",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Haistylish",
        "skin": "Night Owl",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Haistylish%20to%20Night%20Owl%20.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Gusion",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Sonata to Cosmic Gleam",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Sonata",
        "skin": "Cosmic Gleam",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Sonata%20to%20Cosmic%20Gleam.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Sonata to K' Dash",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Sonata",
        "skin": "K Dash",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Sonata%20to%20K'%20Dash.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Gusion - Sonata to Night Owl",
        "category": "SLOT",
        "hero": "Gusion",
        "fromSkin": "Sonata",
        "skin": "Night Owl",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Gusion%20-%20Sonata%20to%20Night%20Owl.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Enforcer to Biological Weapon",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Enforcer",
        "skin": "Biological Weapon",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Enforcer%20to%20Biological%20Weapon.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Enforcer to Experiment21",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Enforcer",
        "skin": "Experiment21",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Enforcer%20to%20Experiment21.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Enforcer to Obscurity",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Enforcer",
        "skin": "Obscurity",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Enforcer%20to%20Obscurity.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Enforcer to Shura",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Enforcer",
        "skin": "Shura",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Enforcer%20to%20Shura.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Hayabusa",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Spacetime to Biological",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Spacetime",
        "skin": "Biological",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Spacetime%20to%20Biological.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Spacetime to Experiment21",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Spacetime",
        "skin": "Experiment21",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Spacetime%20to%20Experiment21.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Spacetime to Shadow obscurity",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Spacetime",
        "skin": "Shadow obscurity",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Spacetime%20to%20Shadow%20obscurity.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Hayabusa - Spacetime to Shura",
        "category": "SLOT",
        "hero": "Hayabusa",
        "fromSkin": "Spacetime",
        "skin": "Shura",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Hayabusa%20-%20Spacetime%20to%20Shura.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Normal to Cyborg Wolf",
        "category": "SLOT",
        "hero": "Roger",
        "fromSkin": "Normal",
        "skin": "Cyborg Wolf",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Normal%20to%20Cyborg%20Wolf.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Normal to Dr Beast",
        "category": "SLOT",
        "hero": "Roger",
        "fromSkin": "Normal",
        "skin": "Dr Beast",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Normal%20to%20Dr%20Beast.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Normal to M3",
        "category": "SLOT",
        "hero": "Roger",
        "fromSkin": "Normal",
        "skin": "M3",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Normal%20to%20M3.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Normal to Phantom Pirate",
        "category": "SLOT",
        "hero": "Roger",
        "fromSkin": "Normal",
        "skin": "Phantom Pirate",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Normal%20to%20Phantom%20Pirate.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Normal to Prime",
        "category": "SLOT",
        "hero": "Roger",
        "fromSkin": "Normal",
        "skin": "Prime",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Normal%20to%20Prime.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Roger - Skin Converter Backup",
        "category": "SKIN",
        "hero": "Roger",
        "fromSkin": null,
        "skin": "Skin Converter Backup",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Roger%20-%20Skin%20Converter%20Backup.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Elite Warrior to Changbanpo",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Elite Warrior",
        "skin": "Changbanpo",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Elite%20Warrior%20to%20Changbanpo.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Elite Warrior to Collector",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Elite Warrior",
        "skin": "Collector",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Elite%20Warrior%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Elite Warrior to Glorius General",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Elite Warrior",
        "skin": "Glorius General",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Elite%20Warrior%20to%20Glorius%20General.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Elite Warrior to Summer Wave",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Elite Warrior",
        "skin": "Summer Wave",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Elite%20Warrior%20to%20Summer%20Wave.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Loyal Spear to Collector",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Loyal Spear",
        "skin": "Collector",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Loyal%20Spear%20to%20Collector.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Loyal Spear to Glorius General",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Loyal Spear",
        "skin": "Glorius General",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Loyal%20Spear%20to%20Glorius%20General.zip",
        "imageURL": null
      },
      {
        "id": "Skin-Converter-Zilong - Loyal Spear to Summer Wave",
        "category": "SLOT",
        "hero": "Zilong",
        "fromSkin": "Loyal Spear",
        "skin": "Summer Wave",
        "source": "azizboy2007/Skin-Converter",
        "url": "https://raw.githubusercontent.com/azizboy2007/Skin-Converter/main/Zilong%20-%20Loyal%20Spear%20to%20Summer%20Wave.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Ancient Warden",
        "category": "OTHER",
        "hero": "Ancient",
        "fromSkin": null,
        "skin": "Warden",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Ancient%20Warden.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Backup Trail",
        "category": "OTHER",
        "hero": "Backup",
        "fromSkin": null,
        "skin": "Trail",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Backup%20Trail.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-CodenameStorm",
        "category": "OTHER",
        "hero": "CodenameStorm",
        "fromSkin": null,
        "skin": "CodenameStorm",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/CodenameStorm.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Conqueror",
        "category": "OTHER",
        "hero": "Conqueror",
        "fromSkin": null,
        "skin": "Conqueror",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Conqueror.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Cosmic Blaze",
        "category": "OTHER",
        "hero": "Cosmic",
        "fromSkin": null,
        "skin": "Blaze",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Cosmic%20Blaze.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Cosmic Gleam",
        "category": "OTHER",
        "hero": "Cosmic",
        "fromSkin": null,
        "skin": "Gleam",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Cosmic%20Gleam.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Crimson Lion",
        "category": "OTHER",
        "hero": "Crimson",
        "fromSkin": null,
        "skin": "Lion",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Crimson%20Lion.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Cyber Agent",
        "category": "OTHER",
        "hero": "Cyber",
        "fromSkin": null,
        "skin": "Agent",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Cyber%20Agent.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Devine Goddess",
        "category": "OTHER",
        "hero": "Devine",
        "fromSkin": null,
        "skin": "Goddess",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Devine%20Goddess.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Eternal Guardian",
        "category": "OTHER",
        "hero": "Eternal",
        "fromSkin": null,
        "skin": "Guardian",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Eternal%20Guardian.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Fied Hunter",
        "category": "OTHER",
        "hero": "Fied",
        "fromSkin": null,
        "skin": "Hunter",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Fied%20Hunter.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Infernal Blaze",
        "category": "OTHER",
        "hero": "Infernal",
        "fromSkin": null,
        "skin": "Blaze",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Infernal%20Blaze.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Iron Hound",
        "category": "OTHER",
        "hero": "Iron",
        "fromSkin": null,
        "skin": "Hound",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Iron%20Hound.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Johnson Legend Trail",
        "category": "OTHER",
        "hero": "Johnson",
        "fromSkin": null,
        "skin": "Legend Trail",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Johnson%20Legend%20Trail.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-King of Hell",
        "category": "OTHER",
        "hero": "King",
        "fromSkin": null,
        "skin": "of Hell",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/King%20of%20Hell.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-M4 Glorry",
        "category": "OTHER",
        "hero": "M4",
        "fromSkin": null,
        "skin": "Glorry",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/M4%20Glorry.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-M5 Glory",
        "category": "OTHER",
        "hero": "M5",
        "fromSkin": null,
        "skin": "Glory",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/M5%20Glory.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-M6 Glory",
        "category": "OTHER",
        "hero": "M6",
        "fromSkin": null,
        "skin": "Glory",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/M6%20Glory.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Melissa Starlight",
        "category": "OTHER",
        "hero": "Melissa",
        "fromSkin": null,
        "skin": "Starlight",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Melissa%20Starlight.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Modena Butterfly",
        "category": "OTHER",
        "hero": "Modena",
        "fromSkin": null,
        "skin": "Butterfly",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Modena%20Butterfly.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Obsidian Blade",
        "category": "OTHER",
        "hero": "Obsidian",
        "fromSkin": null,
        "skin": "Blade",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Obsidian%20Blade.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Sanctified Flame",
        "category": "OTHER",
        "hero": "Sanctified",
        "fromSkin": null,
        "skin": "Flame",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Sanctified%20Flame.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Star Eforcer",
        "category": "OTHER",
        "hero": "Star",
        "fromSkin": null,
        "skin": "Eforcer",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Star%20Eforcer.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Stellar Briliance",
        "category": "OTHER",
        "hero": "Stellar",
        "fromSkin": null,
        "skin": "Briliance",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Stellar%20Briliance.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Violet Spear",
        "category": "OTHER",
        "hero": "Violet",
        "fromSkin": null,
        "skin": "Spear",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Violet%20Spear.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Yuzhong Prime Trail",
        "category": "OTHER",
        "hero": "Yuzhong",
        "fromSkin": null,
        "skin": "Prime Trail",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Yuzhong%20Prime%20Trail.zip",
        "imageURL": null
      },
      {
        "id": "Trail-Effect-Yuzhong Prime",
        "category": "OTHER",
        "hero": "Yuzhong",
        "fromSkin": null,
        "skin": "Prime",
        "source": "azizboy2007/Trail-Effect",
        "url": "https://raw.githubusercontent.com/azizboy2007/Trail-Effect/main/Yuzhong%20Prime.zip",
        "imageURL": null
      }
    ]
    """#
    static let entries: [Entry] = (try? JSONDecoder().decode([Entry].self, from: Data(catalogJSON.utf8))) ?? []
}
