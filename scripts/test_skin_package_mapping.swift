import Foundation

@main
struct TestSkinPackageMapping {
    static func expect(
        _ pair: (from: String, to: String)?,
        _ from: String?,
        _ to: String?,
        _ label: String
    ) {
        precondition(pair?.from == from && pair?.to == to,
                     "\(label): expected \(String(describing: from)) → \(String(describing: to)), got \(String(describing: pair))")
    }

    static func main() {
        expect(
            REINSkinPackageMapping.pair(
                url: URL(string: "https://example.com/basic_to_epic.zip"),
                hero: "Miya",
                skin: "basic_to_epic"
            ),
            "Basic",
            "Epic",
            "underscore-delimited replacement filename"
        )
        expect(
            REINSkinPackageMapping.pair(
                url: URL(string: "https://example.com/moskov%20elite%20to%20collector.zip"),
                hero: "moskov",
                skin: "moskov elite to collector"
            ),
            "Elite",
            "Collector",
            "hero-prefixed source filename"
        )
        expect(
            REINSkinPackageMapping.pair(
                url: URL(string: "https://example.com/balmond-elite-s-to-vulcan.zip"),
                hero: "balmond",
                skin: "balmond elite s to vulcan"
            ),
            "Elite S",
            "Vulcan",
            "hyphen-delimited filename"
        )
        expect(
            REINSkinPackageMapping.pair(
                url: nil,
                hero: "Clint",
                skin: "Soul Vessel",
                explicitFrom: "Basic"
            ),
            "Basic",
            "Soul Vessel",
            "explicit catalogue mapping"
        )
        expect(
            REINSkinPackageMapping.pair(
                url: URL(string: "https://example.com/aamon_soul.zip"),
                hero: "Aamon",
                skin: "aamon soul"
            ),
            nil,
            nil,
            "ordinary custom skin has no fabricated replacement pair"
        )
        print("SKIN PACKAGE MAPPING TESTS PASSED")
    }
}
