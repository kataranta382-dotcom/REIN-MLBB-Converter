import Foundation

/// The single source used for REIN's hero, skin artwork and direct skin ZIP catalogue.
enum REINAssetSources {
    struct Source: Identifiable {
        let id: String
        let name: String
        let url: URL
        let purpose: String
        let providesDownloadablePackages: Bool
    }

    static let all: [Source] = [
        .init(
            id: "juancho-masterkit",
            name: "Juancho / MasterKit",
            url: URL(string: "https://github.com/missnapokita/masterkiter")!,
            purpose: "Bundled hero and skin records, matching artwork thumbnails, upgrade rows and direct ZIP links.",
            providesDownloadablePackages: true
        )
    ]
}
