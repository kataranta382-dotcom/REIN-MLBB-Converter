import Foundation

/// External MLBB data repositories used as catalog, artwork, and research sources.
/// These repositories are not treated as downloadable conversion packages.
enum REINAssetSources {
    struct Source: Identifiable {
        let id: String
        let name: String
        let url: URL
        let purpose: String
        let providesDownloadablePackages: Bool
    }

    static let all: [Source] = [
        .init(id: "sparkies-splash", name: "Sparkies01 / Splash", url: URL(string: "https://github.com/Sparkies01/Splash")!, purpose: "Original-resolution hero and skin splash artwork; secondary artwork source.", providesDownloadablePackages: false),
        .init(id: "qalesya-mlbb", name: "qalesyaSN / mlbb", url: URL(string: "https://github.com/qalesyaSN/mlbb")!, purpose: "Additional hero and skin image/data repository; asset structure requires validation.", providesDownloadablePackages: false),
        .init(id: "mydearmoon-dump", name: "MyDearMoon / MLBB-Dump", url: URL(string: "https://github.com/MyDearMoon/MLBB-Dump")!, purpose: "Android IL2CPP dump and technical research reference; not a skin ZIP catalog.", providesDownloadablePackages: false),
        .init(id: "ceplin-database", name: "Ceplin03 / database-mlbb.Mobile-Legends-Bang-Bang", url: URL(string: "https://github.com/Ceplin03/database-mlbb.Mobile-Legends-Bang-Bang")!, purpose: "Structured hero, item, and esports metadata with hero imagery.", providesDownloadablePackages: false),
        .init(id: "achedon-mlbb", name: "achedon12 / mlbb (MLBBDex)", url: URL(string: "https://github.com/achedon12/mlbb")!, purpose: "Public hero and skin metadata/API reference; primary catalog identity source remains MLBBDex.", providesDownloadablePackages: false),
        .init(id: "mlbbdex", name: "MLBBDex", url: URL(string: "https://mlbbdex.com")!, purpose: "Primary live hero/skin identity and artwork catalog.", providesDownloadablePackages: false)
    ]
}
