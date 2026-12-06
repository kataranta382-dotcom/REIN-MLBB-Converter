import Foundation

/// External MLBB repositories used by REIN. Map packs are deliberately
/// categorized separately and never enter the hero skin replacement list.
enum REINAssetSources {
    enum Category: String {
        case skinPackages = "Skin packages"
        case mapPacks = "Map packs"
        case research = "Research"
    }

    struct Source: Identifiable {
        let id: String
        let name: String
        let url: URL
        let purpose: String
        let category: Category
        let providesDownloadablePackages: Bool
    }

    static let all: [Source] = [
        .init(id: "bagong-custom-skins", name: "missnapokita / bagong-custom-skins", url: URL(string: "https://github.com/missnapokita/bagong-custom-skins")!, purpose: "16 direct ZIP skin packages; individual packages are exposed only with verified hero and source-to-target metadata.", category: .skinPackages, providesDownloadablePackages: true),
        .init(id: "vulcan-skins", name: "missnapokita / vulcan-skins", url: URL(string: "https://github.com/missnapokita/vulcan-skins")!, purpose: "18 direct ZIP packages for Vulcan/MSC replacement variants; ambiguous source-skin labels remain download-only until verified.", category: .skinPackages, providesDownloadablePackages: true),
        .init(id: "missnapokita-maps", name: "missnapokita / maps", url: URL(string: "https://github.com/missnapokita/maps")!, purpose: "Separate map packs: Dark Low, Dark High, Dark Ultra, MPL High and LoL High. Never shown as hero skin packages.", category: .mapPacks, providesDownloadablePackages: true),
        .init(id: "johnkurt-skin-review", name: "Johnkurt200 / Skin", url: URL(string: "https://github.com/Johnkurt200/Skin")!, purpose: "Research-only archive; filenames do not reliably declare source skin mappings.", category: .research, providesDownloadablePackages: false),
        .init(id: "rec4l-recall", name: "injctr / REC4L", url: URL(string: "https://github.com/injctr/REC4L")!, purpose: "Recall-effect and themed recall archives, not hero skin replacement packages.", category: .research, providesDownloadablePackages: false),
        .init(id: "sparkies-splash", name: "Sparkies01 / Splash", url: URL(string: "https://github.com/Sparkies01/Splash")!, purpose: "Original-resolution hero and skin splash artwork; secondary artwork source.", category: .research, providesDownloadablePackages: false),
        .init(id: "mydearmoon-dump", name: "MyDearMoon / MLBB-Dump", url: URL(string: "https://github.com/MyDearMoon/MLBB-Dump")!, purpose: "Android IL2CPP dump and technical research reference; not a skin ZIP catalog.", category: .research, providesDownloadablePackages: false),
        .init(id: "ceplin-database", name: "Ceplin03 / database-mlbb.Mobile-Legends-Bang-Bang", url: URL(string: "https://github.com/Ceplin03/database-mlbb.Mobile-Legends-Bang-Bang")!, purpose: "Structured hero, item, and esports metadata with hero imagery.", category: .research, providesDownloadablePackages: false),
        .init(id: "achedon-mlbb", name: "achedon12 / mlbb (MLBBDex)", url: URL(string: "https://github.com/achedon12/mlbb")!, purpose: "Public hero and skin metadata/API reference; primary catalog identity source remains MLBBDex.", category: .research, providesDownloadablePackages: false),
        .init(id: "mlbbdex", name: "MLBBDex", url: URL(string: "https://mlbbdex.com")!, purpose: "Primary live hero/skin identity and artwork catalog.", category: .research, providesDownloadablePackages: false)
    ]
}
