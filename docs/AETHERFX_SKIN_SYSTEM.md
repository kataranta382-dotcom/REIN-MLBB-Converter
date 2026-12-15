# AetherFX 2.1 skin-system integration

This branch adds a separately testable parser and BattleSystemConfig XML patch
helper based on the AetherFX 2.1 APK analysis.

## Preserved metadata

The parser keeps the APK's independent tag, skinTag, replaceTag, and tier
values. It also retains secondFormEnabled, radiantKitEnabled,
dynamicPortraitEnabled, customScale, default/replacement IDs and short IDs,
model/portrait stems, URLs, and extraCodenames. Unknown JSON keys are retained
when round-tripping records.

AetherFX's effective replacement ID is replaceSid when positive, otherwise
defSid. This is not a REIN Skin ID Slot. The transform-plan API accepts the
REIN slot separately and preserves leading zeroes.

## BattleSystemConfig XML

For a non-default custom scale, the helper:
- adds or updates exactly one SSkinScale entry under the single root
  AModelScale block, using AetherFX's effective replacement ID;
- multiplies fScale for STransformationScale rows whose sModelName matches
  an explicitly supplied model-name set; and
- rejects ambiguous AModelScale blocks, duplicate selected skin-scale rows,
  malformed XML, and invalid matching transformation scales.

The AetherFX bytecode's II0O guard skips scaling work when the clamped custom
scale is 1.0. customScale is finite and clamped to 0.5 through 1.8.

## Explicit limitations

This does not claim that the complete AetherFX binary conversion engine has
been ported. HeroCostume.bytes, HeroModelSplit.bytes, BattleConfig binary
O1Il transformations, additional table patches, and second-form/radiant asset
dependency selection still require verified binary implementations and real
game input files. The APK contains code/schema but not those game assets. Do
not mark those paths as supported until fixtures and an in-game test confirm.


## REIN iOS connection

The isolated feature branch now also wires the verified Skin ID scanner and the Document SSkinScale writer into the iOS app:

- The Skin Browser selection triggers bounded ZIP metadata detection. It does not parse arbitrary Unity bundles inside the iOS process.
- A detected slot remains a decimal string so leading zeroes survive. The optional 0, +1000, and +2000 mapping is applied separately.
- When a base Document.unity3d is imported or found in the bundled runtime, the conversion bridge adds the selected SSkinScale entry to BattleSystemConfig.xml, verifies the saved Document, includes it in the selected skin ZIP, and retains an accumulated Document for later selections.
- The separate SSkinScale tab allows manual Document import, slot/offset selection, 10%–500% scale, and verified standalone Document output.
- The browser enriches its skin cards with the exact first classification tag and icon from the bundled skins.json catalogue where that hero/skin pair exists. Source game-data ID remains labelled separately from REIN Skin ID Slot.

If ZIP metadata has no single explicit Skin ID, Hero ID, or verified default skin title, the scanner fails closed and the ordinary skin conversion proceeds without an SSkinScale write. It does not infer an ID from a skin name, catalog row index, AetherFX defSid/replaceSid, or a wiki ID.

## Remaining binary transformation work

The APK parser, metadata mapping, and XML-scale behaviors are not the entire AetherFX skin transformation engine. The binary O1Il rewrites in BattleConfig.unity3d, Trigger data, HeroCostume.bytes, HeroModelSplit.bytes, and related Document tables are not yet ported into REIN. Second-form, radiant-kit, dynamic-portrait, and extraCodenames are parsed and available in the transformation plan, but their actual asset dependency and in-game switching behavior is not claimed as implemented. The uploaded APK does not contain the game Document/BattleConfig/table payloads needed to validate those binary changes. A real matching game-data fixture and in-game test are still required before those features can be marked complete.

This branch intentionally does not merge into main or trigger an IPA build.
