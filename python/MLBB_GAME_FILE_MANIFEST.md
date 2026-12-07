# MLBB game-file manifest

REIN can apply exact effect filename corrections when a manifest has been generated
from a real, current MLBB iOS file list. It deliberately ships with an empty mapping:
the Verde IPA documents this feature, but its proprietary `IosNames.bin` resource
was not decoded into a trustworthy filename table. Do not add guessed names.

The runtime reads `mlbb_game_file_manifest.json` beside
`mlbb_ios_converter.py`. Schema:

```json
{
  "schemaVersion": 1,
  "gameVersion": "verified game build/date",
  "effectNameMappings": {
    "old_effect_bundle.unity3d": "canonical_effect_bundle.unity3d",
    "Art/Effect/old_name.bytes": "Art/Effect/canonical_name.bytes"
  }
}
```

Mapping keys are exact old path strings (or exact basenames); values are exact
canonical relative paths or basenames from the verified game file list. Matching
is case-insensitive, but replacements are otherwise literal. Paths containing
absolute roots or `..` are rejected. If two source files map to the same output
path, conversion fails rather than silently overwriting one.

The ZIP importer also checks extensionless/obfuscated members for UnityFS,
UnityRaw, UnityWeb, or UnityArchive signatures. It only renames a detected hidden
bundle when an exact manifest mapping identifies its canonical `.unity3d` path.
Without that mapping it stops with an actionable error instead of packaging a
random filename that the game may never load.

The converter applies these mappings to copied asset paths and exact serialized
string values. It does not guess based on partial names. The manifest is staged
into the embedded iOS runtime by both the Xcode build script and
`scripts/prepare_runtime.sh`.

The converter also audits serialized Unity PPtrs in dependency-bearing object
types. It verifies that each non-local FileID still points to a populated external
CAB table slot. It does not require game-owned CABs to be present in the mod ZIP,
because those are resolved from the installed game.


## Current data status

The checked-in manifest is intentionally empty because no verified current MLBB
file-name table was extracted from the reference IPA. The converter-side support is
ready, but actual effect-name corrections and hidden-name recovery require real
canonical names from the user's installed game build. A successful build or ZIP
CRC check alone does not prove the skin loads in-game.
