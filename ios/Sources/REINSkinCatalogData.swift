import Foundation

/// Verified, explicitly paired community replacement packages.
/// Only records with a declared FROM skin are exposed to automatic replacement matching.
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
        .init(id: "vulcan-argus-elite", hero: "Argus", fromSkin: "Elite", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20elite%20to%20vulcan%20.zip", imageURL: nil),
        .init(id: "vulcan-argus-normal", hero: "Argus", fromSkin: "Normal", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/argus%20nor%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-balmond-normal", hero: "Balmond", fromSkin: "Normal", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/balmond%20nor%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-baxia-normal", hero: "Baxia", fromSkin: "Normal", skin: "MSC", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20nor%20to%20msc.zip", imageURL: nil),
        .init(id: "vulcan-baxia-special", hero: "Baxia", fromSkin: "Special", skin: "MSC", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/baxia%20s%20to%20msc.zip", imageURL: nil),
        .init(id: "vulcan-sun-special", hero: "Sun", fromSkin: "Special", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20spe%20to%20vulcan.zip", imageURL: nil),
        .init(id: "vulcan-sun-starlight", hero: "Sun", fromSkin: "Starlight", skin: "Vulcan", source: "missnapokita/vulcan-skins", url: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/main/sun%20star%20to%20vulcan.zip", imageURL: nil),
        .init(id: "custom-moskov-elite", hero: "Moskov", fromSkin: "Elite", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20elite%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-normal", hero: "Moskov", fromSkin: "Normal", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20nor%20to%20collector.zip", imageURL: nil),
        .init(id: "custom-moskov-special", hero: "Moskov", fromSkin: "Special", skin: "Collector", source: "missnapokita/bagong-custom-skins", url: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/main/moscov%20s%20to%20collector.zip", imageURL: nil),
    ]
}
