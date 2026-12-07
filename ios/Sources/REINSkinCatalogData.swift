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

        // Kimmy Collector variant ZIPs — separately retained because each variant has distinct archive contents.
        .init(id: "sfile-kimmy-collector-default-2025", hero: "Kimmy", fromSkin: nil, skin: "Default", source: "Sfile ZIP verified; SHA-256 726b46336214b9e65ec078ae0bd4b2fa658b0e291fdfb0ca06ac1500cd6fe8be", url: "https://sfile.co/Qzst7g1iKfA", imageURL: nil),
        .init(id: "sfile-kimmy-dragon-tamer-2025", hero: "Kimmy", fromSkin: nil, skin: "Dragon Tamer", source: "Sfile ZIP verified; SHA-256 276dfd1ee96c49f3093a5faa538b8351385cbe93c948ebc5ba108207765ce313", url: "https://sfile.co/BBIBW3Z1Ptg", imageURL: nil),
        .init(id: "sfile-kimmy-special-rising-nova-2025", hero: "Kimmy", fromSkin: nil, skin: "Special Rising Nova", source: "Sfile ZIP verified; SHA-256 19c5ae09d0caf82845706e9d4ee085bcea67d2e3be33a5850f54006d2d07b4d8", url: "https://sfile.co/ATXrn8K6wgy", imageURL: nil),
        .init(id: "sfile-kimmy-special-charge-leader-2025", hero: "Kimmy", fromSkin: nil, skin: "Special Charge Leader", source: "Sfile ZIP verified; SHA-256 a943d2951e70ff66491d32ae7b29368bac773b09eb3fb7cafc81b6c3c710f404", url: "https://sfile.co/unQw7CC95o5", imageURL: nil),
        .init(id: "sfile-kimmy-basic-2026", hero: "Kimmy", fromSkin: nil, skin: "Basic", source: "Sfile ZIP verified; SHA-256 23e35724dc774c80b4ad20477ab332c62647ff8f392d1f8e9867a3b485c6aed6", url: "https://sfile.co/rmaAYqlcwXk", imageURL: nil),
        .init(id: "sfile-kimmy-starlight-2025", hero: "Kimmy", fromSkin: nil, skin: "Starlight", source: "Sfile ZIP verified; SHA-256 926cc78aaa4565f65993be7719f825520e93d018ebaf31a59c81b7b205439b6e", url: "https://sfile.co/Lx8GjtWyXBu", imageURL: nil),
        .init(id: "sfile-kimmy-special-2025", hero: "Kimmy", fromSkin: nil, skin: "Special", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/2EvKXHDsp6W", imageURL: nil),
        .init(id: "sfile-kimmy-replace-default-2025", hero: "Kimmy", fromSkin: nil, skin: "Replace Default", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/2RDXI8ajHOo", imageURL: nil),
        .init(id: "sfile-kimmy-special-nova-2025", hero: "Kimmy", fromSkin: nil, skin: "Special Nova", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/QgFyqNkZPGF", imageURL: nil),
        .init(id: "sfile-kimmy-luckybox-2025", hero: "Kimmy", fromSkin: nil, skin: "Luckybox", source: "Sfile ZIP verified; SHA-256 7db6b2abb82061455281fdd26d95392373b3dfe5e4618023a7c3c12e58ccaf7d", url: "https://sfile.co/AUWHu4zVwxd", imageURL: nil),
        .init(id: "sfile-kimmy-replace-basic-2025", hero: "Kimmy", fromSkin: nil, skin: "Replace Basic", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/slKpMM94oEf", imageURL: nil),

        // Additional Sfile 2026 ZIP variants — each distinct variant is a separate catalog entry.
        .init(id: "sfile-beatrix-prime-default-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Default", source: "Sfile ZIP verified; SHA-256 209fc7b6267c18b469c8f2602dda21ad0693b4d3a414e57637b25ae0373b33a2", url: "https://sfile.co/oekXFG8Hngj", imageURL: nil),
        .init(id: "sfile-freya-m8-starlight-old-2026", hero: "Freya", fromSkin: nil, skin: "M8 Starlight Old", source: "Sfile ZIP verified; SHA-256 a30a9d5f1b04ad1fc3d5120e95f267426a7279494e3c893b1e94ce528b920a04", url: "https://sfile.co/1svj0tkSNFX", imageURL: nil),
        .init(id: "sfile-freya-m8-elite-2026", hero: "Freya", fromSkin: nil, skin: "M8 Elite", source: "Sfile ZIP verified; SHA-256 ebc7f4e6fdd322a797bddc30f9e8e26254d7e80e659bb6554defa189ff26345c", url: "https://sfile.co/RSzBqr4xc0E", imageURL: nil),
        .init(id: "sfile-freya-m8-basic-2026", hero: "Freya", fromSkin: nil, skin: "M8 Basic", source: "Sfile ZIP verified; SHA-256 80bed88939c3dfb97c506458fb3011676b6d224dafa49b32d03c4ebc81af937", url: "https://sfile.co/l7ZL4xtTrg8", imageURL: nil),
        .init(id: "sfile-freya-m8-default-2026", hero: "Freya", fromSkin: nil, skin: "M8 Default", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/giwHV8ngXmO", imageURL: nil),
        .init(id: "sfile-kalea-tohru-default-2026", hero: "Kalea", fromSkin: nil, skin: "Tohru Default", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/KKW2GrTHFkZ", imageURL: nil),
        .init(id: "sfile-chou-street-fighter-special-2026", hero: "Chou", fromSkin: nil, skin: "Street Fighter Special", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/aCrrJ8escNL", imageURL: nil),
        .init(id: "sfile-chou-street-fighter-elite-2026", hero: "Chou", fromSkin: nil, skin: "Street Fighter Elite", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/pXHX9o2pQ59", imageURL: nil),
        .init(id: "sfile-chou-street-fighter-basic-2026", hero: "Chou", fromSkin: nil, skin: "Street Fighter Basic", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/t5jgJ1cPdWr", imageURL: nil),
        .init(id: "sfile-chou-street-fighter-default-2026", hero: "Chou", fromSkin: nil, skin: "Street Fighter Default", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/rrArrZDMGTZ", imageURL: nil),

        // Sfile 2026 category-page ZIP variants; variants are retained separately.
        .init(id: "sfile-suyou-sasuke-basic-2026", hero: "Suyou", fromSkin: nil, skin: "Sasuke Basic", source: "Sfile ZIP verified; SHA-256 ac33db88bd42a732956506208cba119381a709a7a62cf2a5b5f496986abe8b99", url: "https://sfile.co/loa9LK4fGzf", imageURL: nil),

        // Beatrix Prime package variants; separate archive identities retained independently.
        .init(id: "sfile-beatrix-prime-special-2025", hero: "Beatrix", fromSkin: nil, skin: "Prime Special", source: "Sfile ZIP verified; SHA-256 a61ada1b27ca368bf555302f123fcd7b00729c9d8341cc43c9dafa8fae3ee17f", url: "https://sfile.co/7iaiyJjX8cY", imageURL: nil),
        .init(id: "sfile-beatrix-prime-default-logo-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Default Logo", source: "Sfile ZIP verified; SHA-256 85023e1f241e769c90e659bbbe01cf514504c110adc0aabec94d9500676bd392", url: "https://sfile.co/ZqEnfzB5Bwg", imageURL: nil),
        .init(id: "sfile-beatrix-prime-elite-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Elite", source: "Sfile ZIP verified; SHA-256 1ace520369bb6c9fb46c1cf2aa2413c1cc1b8bff31d86c967ca82edc02b689d7", url: "https://sfile.co/N6fqUq9wWL1", imageURL: nil),
        .init(id: "sfile-beatrix-prime-default-ryu-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Default (Ryu)", source: "Sfile ZIP verified; SHA-256 93230761129467944825fc304e394088da819245e732ead2c86c10f9d6860db7", url: "https://sfile.co/7eDly7BdpVw", imageURL: nil),
        .init(id: "sfile-beatrix-prime-basic-logo-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Basic Logo", source: "Sfile ZIP verified; SHA-256 09e9667ab78db4f0689ff6561a8acb8bcaa780bf38085e4c90758266a926ba11", url: "https://sfile.co/KiTtztaqVYO", imageURL: nil),
        .init(id: "sfile-beatrix-prime-basic-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Basic", source: "Sfile ZIP verified; SHA-256 a030a9321ccfe17ed88c11ac149a31e7ad02d654c8c9b27acea12f633a6151dc", url: "https://sfile.co/9xtuMOsGtlZ", imageURL: nil),
        .init(id: "sfile-beatrix-prime-replace-default-logo-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Replace Default Logo", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/2hAUfVh2ywq", imageURL: nil),
        .init(id: "sfile-beatrix-prime-replace-default-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Replace Default", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/hkLbcF8Ggnn", imageURL: nil),
        .init(id: "sfile-beatrix-prime-m4-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime M4", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/7avbw78H8AY", imageURL: nil),
        .init(id: "sfile-beatrix-prime-replace-elite-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Replace Elite", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/wv8fTKMkSt9", imageURL: nil),
        .init(id: "sfile-beatrix-prime-default-040325-2026", hero: "Beatrix", fromSkin: nil, skin: "Prime Default 040325", source: "Sfile application/zip page verified; archive hash not captured", url: "https://sfile.co/bdNUm7wmuk7", imageURL: nil),
    ]
}
