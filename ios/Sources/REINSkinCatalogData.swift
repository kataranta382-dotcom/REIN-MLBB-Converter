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

        // Newly discovered Sfile ZIP candidates — downloadable pages, not yet validated in-game.
        .init(id: "sfile-granger-m7", hero: "Granger", fromSkin: nil, skin: "Collector M7", source: "Sfile community upload (unverified)", url: "https://sfile.co/2GMBDNeQuIm", imageURL: nil),
        .init(id: "sfile-clint-m2-revamp", hero: "Clint", fromSkin: nil, skin: "M2 Revamp", source: "Sfile community upload (unverified)", url: "https://sfile.co/SZkfmSyCDXY", imageURL: nil),
        .init(id: "sfile-terizla-collector", hero: "Terizla", fromSkin: nil, skin: "Collector", source: "Sfile community upload (unverified)", url: "https://sfile.co/3tCwDAsB5KG", imageURL: nil),
        .init(id: "sfile-roger-metro-zero", hero: "Roger", fromSkin: nil, skin: "Metro Zero", source: "Sfile community upload (unverified)", url: "https://sfile.co/eYg97Ab15MX", imageURL: nil),
        .init(id: "sfile-ling-collector", hero: "Ling", fromSkin: nil, skin: "Collector", source: "Sfile community upload (unverified)", url: "https://sfile.co/3eZJ2wx9BK0", imageURL: nil),
        .init(id: "sfile-selena-zenith", hero: "Selena", fromSkin: nil, skin: "Zenith", source: "Sfile community upload (unverified)", url: "https://sfile.co/22Y31GuAk0P", imageURL: nil),
        .init(id: "sfile-johnson-legend", hero: "Johnson", fromSkin: nil, skin: "Legend", source: "Sfile community upload (unverified)", url: "https://sfile.co/4UqPCuMfoI2", imageURL: nil),
        .init(id: "sfile-gusion-collector", hero: "Gusion", fromSkin: nil, skin: "Collector", source: "Sfile community upload (unverified)", url: "https://sfile.co/lvFCDwJAmRx", imageURL: nil),
        .init(id: "sfile-aamon-collector", hero: "Aamon", fromSkin: nil, skin: "Collector", source: "Sfile community upload (unverified)", url: "https://sfile.co/ryG4t2ewzq5", imageURL: nil),
        .init(id: "sfile-gloo-patrick", hero: "Gloo", fromSkin: nil, skin: "x Patrick", source: "Sfile community upload (unverified)", url: "https://sfile.co/4FFX0x4Hl6e", imageURL: nil),
        .init(id: "sfile-aamon-soul-vessel", hero: "Aamon", fromSkin: nil, skin: "Soul Vessel", source: "Sfile community upload (unverified)", url: "https://sfile.co/1VrVHYuGWE7", imageURL: nil),
        .init(id: "sfile-gongjianshou-quarantine", hero: "Unidentified", fromSkin: nil, skin: "Gongjianshou Script (quarantine)", source: "Sfile community upload — quarantine pending hero identification and archive scan", url: "https://sfile.co/1YjSbR5csxF", imageURL: nil),

        // Additional 2025–2026 Sfile ZIP candidates — pages listed; archives not yet scanned or tested.
        .init(id: "sfile-aldous-mistbender-2026", hero: "Aldous", fromSkin: nil, skin: "Mistbender NEW UPDATE", source: "Sfile community upload (2026; unverified)", url: "https://sfile.co/omxmiGz1uVC", imageURL: nil),
        .init(id: "sfile-julian-kurapika-default-logo", hero: "Julian", fromSkin: nil, skin: "Kurapika Default + Logo", source: "Sfile community upload (2026; unverified)", url: "https://sfile.co/6D1IrU6oWtQ", imageURL: nil),
        .init(id: "sfile-julian-kurapika-basic-logo", hero: "Julian", fromSkin: nil, skin: "Kurapika Basic Logo", source: "Sfile community upload (2026; unverified)", url: "https://sfile.co/2sdWpV53kF9", imageURL: nil),
        .init(id: "sfile-beatrix-fmvp-default", hero: "Beatrix", fromSkin: nil, skin: "FMVP Default", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/6HecNmUNdSA", imageURL: nil),
        .init(id: "sfile-beatrix-fmvp-kelra", hero: "Beatrix", fromSkin: nil, skin: "FMVP Kelra", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/3PVvEz9X1SO", imageURL: nil),
        .init(id: "sfile-ruby-aspirants-updated", hero: "Ruby", fromSkin: nil, skin: "Aspirants Updated", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/51NJtmJMXKX", imageURL: nil),
        .init(id: "sfile-fanny-aspirants-9th-pace", hero: "Fanny", fromSkin: nil, skin: "Aspirants 9th Pace", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/2wH3TiIpJyo", imageURL: nil),
        .init(id: "sfile-joy-starlight-champion", hero: "Joy", fromSkin: nil, skin: "Starlight Champion", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/blkfd5stfq7", imageURL: nil),
        .init(id: "sfile-tigreal-collector", hero: "Tigreal", fromSkin: nil, skin: "Collector", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/2awvYpehIcZ", imageURL: nil),
        .init(id: "sfile-aldous-collector", hero: "Aldous", fromSkin: nil, skin: "Collector", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/2hNZ48zHqcO", imageURL: nil),
        .init(id: "sfile-hayabusa-exorcist", hero: "Hayabusa", fromSkin: nil, skin: "Exorcist", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/aCQuYV98cgq", imageURL: nil),
        .init(id: "sfile-lukas-naruto", hero: "Lukas", fromSkin: nil, skin: "Naruto", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/aRGEfgt8pUK", imageURL: nil),
        .init(id: "sfile-fanny-aspirant-arrxyz", hero: "Fanny", fromSkin: nil, skin: "Aspirant Arrxyz", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/9r2cPs8SJyv", imageURL: nil),
        .init(id: "sfile-paquito-collector", hero: "Paquito", fromSkin: nil, skin: "Collector", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/7EfkprdCSIK", imageURL: nil),
        .init(id: "sfile-cecilion-collector", hero: "Cecilion", fromSkin: nil, skin: "Collector", source: "Sfile community upload (2025; unverified)", url: "https://sfile.co/3miIMxAkKA2", imageURL: nil),
    ]
}
