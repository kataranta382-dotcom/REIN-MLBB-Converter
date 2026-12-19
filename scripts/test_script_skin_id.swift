import Foundation

@main
struct TestScriptSkinID {
    static func expect(_ actual: String?, _ expected: String?, _ label: String) {
        precondition(actual == expected, "\(label): expected \(String(describing: expected)), got \(String(describing: actual))")
    }

    static func main() {
        expect(REINScriptSkinID.resolve(sourceID: "098", offset: 1000), "1098", "Akai source 098 at +1000")
        expect(REINScriptSkinID.resolve(sourceID: "098", offset: 2000), "2098", "Akai source 098 at +2000")
        expect(REINScriptSkinID.resolve(sourceID: "091", offset: 1000), "1091", "Source 091 at +1000")
        expect(REINScriptSkinID.resolve(sourceID: "091", offset: 2000), "2091", "Source 091 at +2000")
        expect(REINScriptSkinID.resolve(sourceID: "094", offset: 1000), "1094", "Source 094 at +1000")
        expect(REINScriptSkinID.resolve(sourceID: "094", offset: 2000), "2094", "Source 094 at +2000")
        expect(REINScriptSkinID.resolve(sourceID: "1261", offset: 1000), "2261", "Suyou source 1261 at +1000")
        expect(REINScriptSkinID.resolve(sourceID: "1261", offset: 2000), "3261", "Suyou source 1261 at +2000")

        expect(REINScriptSkinID.resolve(sourceID: nil, offset: 1000), nil, "Missing source ID")
        expect(REINScriptSkinID.resolve(sourceID: "", offset: 1000), nil, "Empty source ID")
        expect(REINScriptSkinID.resolve(sourceID: "0", offset: 1000), nil, "Zero source ID")
        expect(REINScriptSkinID.resolve(sourceID: "09A", offset: 1000), nil, "Non-numeric source ID")
        expect(REINScriptSkinID.resolve(sourceID: " 098", offset: 1000), nil, "Whitespace source ID")
        expect(REINScriptSkinID.resolve(sourceID: "098", offset: 1500), nil, "Unsupported offset")
        expect(REINScriptSkinID.resolve(sourceID: String(Int.max), offset: 1000), nil, "Integer overflow")
        print("SCRIPT SKIN ID OFFSET TESTS PASSED")
    }
}
