import Foundation

@main
enum TestREINOfficialSkinIDCatalog {
    static func main() {
        let freya = REINOfficialSkinIDCatalog.curatedSkins(forHeroName: "Freya") ?? []
        let expected: [(String, String)] = [
            ("Valkyrie", "221"),
            ("Dark Rose", "222"),
            ("Dragon Hunter", "223"),
            ("Beach Sweetheart", "224"),
            ("War Angel", "225"),
            ("Gladiator", "226"),
            ("Christmas Carnival", "227"),
            ("Raven Shogun", "228"),
            ("S.A.B.E.R. Manhunter", "229"),
            ("Galactic Vanquisher", "2210"),
            ("Starborn Resolve", "2211"),
            ("Blaze of Dawn / Ardent Blaze", "2212")
        ]

        precondition(freya.count == expected.count, "Freya must expose all twelve supplied official base Skin IDs.")
        for (index, pair) in expected.enumerated() {
            let skin = freya[index]
            precondition(skin.name == pair.0 && skin.baseID == pair.1, "Incorrect Freya skin mapping at index \(index).")
            precondition(skin.plus1000 == REINScriptSkinID.resolve(sourceID: pair.1, offset: 1000))
            precondition(skin.plus2000 == REINScriptSkinID.resolve(sourceID: pair.1, offset: 2000))
        }

        precondition(freya[0].plus1000 == "1221", "Freya 221 + 1000 must resolve to 1221.")
        precondition(freya[0].plus2000 == "2221", "Freya 221 + 2000 must resolve to 2221.")
        precondition(freya[9].plus1000 == "3210", "Freya 2210 + 1000 must resolve to 3210.")
        precondition(freya[9].plus2000 == "4210", "Freya 2210 + 2000 must resolve to 4210.")
        precondition(REINDefaultSkinIDDetector.defaultSkinID(forHeroName: "Freya") == "221")

        let derived = REINOfficialSkinIDCatalog.baseIDFromImageURL(
            URL(string: "https://example.invalid/Hero102614-portrait.png"),
            heroName: "Chou"
        )
        precondition(derived == "2614", "A matching Hero image asset ID should be resolved after the known 10-prefix form.")
        precondition(
            REINOfficialSkinIDCatalog.validatedBaseID("221", forHeroName: "Edith") == nil,
            "A base ID from a different hero must not be accepted."
        )

        print("OFFICIAL BASE SKIN ID AND OFFSET TESTS PASSED")
    }
}
