import Foundation

@main
enum TestREINMLBBIDCatalog {
    static func main() {
        let heroPayload = Data("""
        {
          "code": 0,
          "message": "OK",
          "data": {
            "records": [
              {
                "data": {
                  "hero": { "data": { "name": "Marcel" } },
                  "hero_id": 132
                }
              },
              {
                "data": {
                  "hero": { "data": { "name": "Miya" } },
                  "hero_id": 2
                }
              }
            ],
            "total": 2
          }
        }
        """.utf8)

        precondition(
            REINMLBBIDCatalog.decodeHeroID(from: heroPayload, matching: "Marcel") == "132",
            "Rone Arena hero_id must be read from data.records[].data.hero_id."
        )
        precondition(
            REINMLBBIDCatalog.decodeHeroID(from: heroPayload, matching: "miya") == "2",
            "Hero matching must be case-insensitive."
        )
        precondition(
            REINMLBBIDCatalog.decodeHeroID(from: heroPayload, matching: "Unknown") == nil,
            "Unknown heroes must not receive guessed IDs."
        )

        let skinPayload = Data("""
        {
          "data": {
            "slug": "khufra",
            "name": "Khufra",
            "skins": [
              { "id": "781", "name": "Desert Tyrant" },
              { "id": "782", "name": "Desert Owl" },
              { "id": "783", "name": "Apophis" }
            ]
          },
          "source": {
            "name": "Mobile Legends Wiki",
            "license": "CC BY-SA"
          }
        }
        """.utf8)

        let records = REINMLBBIDCatalog.decodeSkinRecords(from: skinPayload)
        precondition(records.count == 3, "All valid public skin records should be parsed.")

        let exactMatches = REINMLBBIDCatalog.matchedSkinIDs(
            localSkinNames: ["Desert Owl", "Apophis", "No Matching Skin"],
            records: records
        )
        precondition(exactMatches["desertowl"] == "782", "Exact skin name should map to its MLBBDex catalogue ID.")
        precondition(exactMatches["apophis"] == "783", "Exact skin name should map to its MLBBDex catalogue ID.")
        precondition(exactMatches["nomatchingskin"] == nil, "Unmatched names must not receive guessed IDs.")

        let noLocalSkins = REINMLBBIDCatalog.matchedSkinIDs(
            localSkinNames: [],
            records: records
        )
        precondition(noLocalSkins.isEmpty, "An empty local catalogue must not import every website skin ID.")

        let ambiguous = [
            REINMLBBIDCatalog.SkinRecord(id: "900", name: "Duplicate"),
            REINMLBBIDCatalog.SkinRecord(id: "901", name: "Duplicate")
        ]
        let ambiguousMatches = REINMLBBIDCatalog.matchedSkinIDs(
            localSkinNames: ["Duplicate"],
            records: ambiguous
        )
        precondition(ambiguousMatches["duplicate"] == nil, "Ambiguous matches must be omitted.")

        print("MLBB public Hero/Skin ID catalogue contract tests passed.")
    }
}
