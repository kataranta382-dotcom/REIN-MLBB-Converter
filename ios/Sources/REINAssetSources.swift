import Foundation

/// External MLBB data repositories used by REIN.
/// Downloadable replacement packages are listed only when their FROM -> TO
/// mapping is explicit; other repositories are retained as research references.
enum REINAssetSources {
    struct Source: Identifiable {
        let id: String
        let name: String
        let url: URL
        let purpose: String
        let providesDownloadablePackages: Bool
    }

    static let all: [Source] = [
        .init(id: "vulcan-skins", name: "missnapokita / vulcan-skins", url: URL(string: "https://github.com/missnapokita/vulcan-skins")!, purpose: "Current hero replacement ZIPs; only explicit source-skin to Vulcan/MSC mappings are enabled.", providesDownloadablePackages: true),
        .init(id: "bagong-custom-skins", name: "missnapokita / bagong-custom-skins", url: URL(string: "https://github.com/missnapokita/bagong-custom-skins")!, purpose: "Current custom-skin ZIPs; explicit Moskov source-to-Collector packages are enabled.", providesDownloadablePackages: true),
        .init(id: "johnkurt-skin-review", name: "Johnkurt200 / Skin", url: URL(string: "https://github.com/Johnkurt200/Skin")!, purpose: "Recent ZIP archive repository; timestamped filenames do not reliably declare the source skin, so packages are withheld from automatic replacement until mapped.", providesDownloadablePackages: false),
        .init(id: "rec4l-recall", name: "injctr / REC4L", url: URL(string: "https://github.com/injctr/REC4L")!, purpose: "Recall-effect and themed recall archives, not hero skin replacement packages.", providesDownloadablePackages: false),
        .init(id: "missnapokita-maps", name: "missnapokita / maps", url: URL(string: "https://github.com/missnapokita/maps")!, purpose: "Map and environment packs; kept separate from the hero skin replacement catalog.", providesDownloadablePackages: false),
        .init(id: "sparkies-splash", name: "Sparkies01 / Splash", url: URL(string: "https://github.com/Sparkies01/Splash")!, purpose: "Original-resolution hero and skin splash artwork; secondary artwork source.", providesDownloadablePackages: false),
        .init(id: "mydearmoon-dump", name: "MyDearMoon / MLBB-Dump", url: URL(string: "https://github.com/MyDearMoon/MLBB-Dump")!, purpose: "Android IL2CPP dump and technical research reference; not a skin ZIP catalog.", providesDownloadablePackages: false),
        .init(id: "ceplin-database", name: "Ceplin03 / database-mlbb.Mobile-Legends-Bang-Bang", url: URL(string: "https://github.com/Ceplin03/database-mlbb.Mobile-Legends-Bang-Bang")!, purpose: "Structured hero, item, and esports metadata with hero imagery.", providesDownloadablePackages: false),
        .init(id: "achedon-mlbb", name: "achedon12 / mlbb (MLBBDex)", url: URL(string: "https://github.com/achedon12/mlbb")!, purpose: "Public hero and skin metadata/API reference; primary catalog identity source remains MLBBDex.", providesDownloadablePackages: false),
        .init(id: "mlbbdex", name: "MLBBDex", url: URL(string: "https://mlbbdex.com")!, purpose: "Primary live hero/skin identity and artwork catalog.", providesDownloadablePackages: false)
    ]
}
