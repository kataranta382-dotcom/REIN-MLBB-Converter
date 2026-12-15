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
