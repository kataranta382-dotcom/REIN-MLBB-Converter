import Foundation

/// Resolves a verified source Skin ID to the user-selected script-ID offset.
/// Only the two supported offsets are accepted so the UI and XML writer cannot
/// silently drift to different ID schemes.
enum REINScriptSkinID {
    static func resolve(sourceID: String?, offset: Int) -> String? {
        guard offset == 1000 || offset == 2000,
              let rawID = sourceID,
              !rawID.isEmpty,
              rawID.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }),
              let numericID = Int(rawID),
              numericID > 0,
              numericID <= Int.max - offset else {
            return nil
        }
        return String(numericID + offset)
    }
}
