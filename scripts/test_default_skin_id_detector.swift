import Foundation

@main
struct TestREINDefaultSkinIDDetector {
    static func main() {
        precondition(REINDefaultSkinIDDetector.detect(title: "Aamon - Duke of Shards") == 1091)
        precondition(REINDefaultSkinIDDetector.detect(title: "Akai - Panda Warrior") == 91)
        precondition(REINDefaultSkinIDDetector.detect(title: "Thamuz — Lord Lava") == 721)
        precondition(REINDefaultSkinIDDetector.detect(title: "Dori - Shepherd of Smiles") == 1341)
        precondition(REINDefaultSkinIDDetector.heroName(forNutcrackerHeroID: 134) == "Dori")
        precondition(REINDefaultSkinIDDetector.detect(title: "Aamon - Soul Reaver") == nil)
        precondition(REINDefaultSkinIDDetector.detect(title: "Aamon_1091.zip") == nil)
        precondition(REINDefaultSkinIDDetector.detect(title: "Unknown Hero - Unknown Skin") == nil)
        print("NATIVE VERIFIED DEFAULT-SKIN ID DETECTOR TESTS PASSED")
    }
}
