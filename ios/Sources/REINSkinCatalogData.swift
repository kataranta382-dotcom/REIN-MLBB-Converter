import Foundation

/// Verified community package inventory. A nil fromSkin means the archive is
/// downloadable, but is intentionally excluded from automatic skin-to-skin
/// matching until its exact source skin is confirmed.
enum REINSkinCatalogData {
    struct Entry: Identifiable {
        let id: String
        let hero: String
        let fromSkin: String?
        let skin: String
        let source: String
        let url: String
        let imageURL: String?
    }

    static let entries: [Entry] = [
        // missnapokita/bagong-custom-skins — 16 ZIP archives
        .init(id: "custom-aamon-soul", hero: "Aamon", fromSkin: nil, skin: "Soul", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/aamon%20soul.zip", imageURL: nil),
        .init(id: "custom-alpha-home-lander", hero: "Alpha", fromSkin: nil, skin: "Home Lander", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/alpha%20home%20lander.zip", imageURL: nil),
        .init(id: "custom-alpha-igris", hero: "Alpha", fromSkin: nil, skin: "Igris", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/alpha%20igris.zip", imageURL: nil),
        .init(id: "custom-argus-blade-rakasha", hero: "Argus", fromSkin: nil, skin: "Blade of Rakasha", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/argus%20blade%20of%20rakasha.zip", imageURL: nil),
        .init(id: "custom-balmond-big-smoke", hero: "Balmond", fromSkin: nil, skin: "Big Smoke", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/balmond%20big%20smoke.zip", imageURL: nil),
        .init(id: "custom-guinevere-electric-diva", hero: "Guinevere", fromSkin: nil, skin: "Electric Diva", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/guin%20electric%20diva.zip", imageURL: nil),
        .init(id: "custom-kadita-all-star", hero: "Kadita", fromSkin: nil, skin: "All Star", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/kadita%20all%20star.zip", imageURL: nil),
        .init(id: "custom-khufra-jake", hero: "Khufra", fromSkin: nil, skin: "Jake", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/khufra%20jake.zip", imageURL: nil),
        .init(id: "custom-lancelot-lans", hero: "Lancelot", fromSkin: nil, skin: "Lans", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/lans.zip", imageURL: nil),
        .init(id: "custom-moskov-collector", hero: "Moskov", fromSkin: nil, skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-elite", hero: "Moskov", fromSkin: "Elite", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20elite%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-normal", hero: "Moskov", fromSkin: "Normal", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20nor%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-special", hero: "Moskov", fromSkin: "Special", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20s%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-old-starlight", hero: "Moskov", fromSkin: "Starlight", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/mosov%20old%20star%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-paihi", hero: "Paquito", fromSkin: nil, skin: "Paihi", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/paihi.zip", imageURL: nil),
        .init(id: "custom-paquito-cj", hero: "Paquito", fromSkin: nil, skin: "CJ", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/paquito%20cj.zip", imageURL: nil),

        // missnapokita/vulcan-skins — 18 ZIP archives
        .init(id: "vulcan-argus-elite", hero: "Argus", fromSkin: "Elite", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20elite%20to%20vulcan%20.zip", imageURL: nil),
        .init(id: "vulcan-argus-normal", hero: "Argus", fromSkin: "Normal", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20nor%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-argus-special-unclear", hero: "Argus", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20s%20tp%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-argus-unspecified", hero: "Argus", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-balmond-elite-g", hero: "Balmond", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20elite%20g%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-balmond-elite-s", hero: "Balmond", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20elite%20s%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-balmond-normal", hero: "Balmond", fromSkin: "Normal", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20nor%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-balmond-unspecified", hero: "Balmond", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-baxia-unspecified", hero: "Baxia", fromSkin: nil, skin: "MSC", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20msc.zip", imageURL: nil),
        .init(id: "vulcan-baxia-normal", hero: "Baxia", fromSkin: "Normal", skin: "MSC", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20nor%20to%20msc.zip", imageURL: nil),
        .init(id: "vulcan-baxia-special", hero: "Baxia", fromSkin: "Special", skin: "MSC", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20s%20to%20msc.zip", imageURL: nil),
        .init(id: "vulcan-helcurt-elite", hero: "Helcurt", fromSkin: "Elite", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20elite%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-helcurt-normal", hero: "Helcurt", fromSkin: "Normal", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20nor%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-helcurt-unspecified", hero: "Helcurt", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/hc%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-sun-elite", hero: "Sun", fromSkin: "Elite", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20elitem%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-sun-special-short", hero: "Sun", fromSkin: nil, skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20s%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-sun-special", hero: "Sun", fromSkin: "Special", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20spe%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-sun-starlight", hero: "Sun", fromSkin: "Starlight", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20star%20to%20vulcan.zip", imageURL: nil),
    ]
}
