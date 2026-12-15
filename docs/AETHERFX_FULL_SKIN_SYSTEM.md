# AetherFX 2.1 full skin-system integration

Target branch: `integration/build-1304-full-feature-set`

## Included in the REIN feature branch

- Skin metadata model and JSON round-trip: `tag`, `skinTag`, `replaceTag`, `tier`, model/portrait stems, icon/landscape metadata, `extraCodenames`, and unknown future fields.
- Transformation flags: `secondFormEnabled`, `radiantKitEnabled`, and `dynamicPortraitEnabled`.
- AetherFX `replaceSid` / `defSid` resolution remains separate from the REIN Skin ID Slot. REIN slot text preserves leading zeroes and remains the source for REIN's own SSkinScale selection.
- Document `BattleSystemConfig.xml` SSkinScale patching and explicit STransformationScale model-name matching.
- Skin Browser tier/tag artwork display using the bundled skin catalog metadata.
- A per-skin orchestration plan enumerating BattleConfig O1Il, Trigger O1Il, HeroCostume, HeroModelSplit, second-form, radiant-kit, and dynamic-portrait operations.
- Strict MLBB `Document.unity3d` container directory inspection with bounds and duplicate-name checks.
- A fixture-tested plain `HeroModelSplit.bytes` reader/writer for the verified unmasked, non-dynamic table flag (`0x30`). When appending, the source row's reserved field is copied; when updating an existing target, its reserved field is preserved. The rebuilt MLBB container is reparsed and every payload is read back for verification.
- ZIP preflight reports MLBB container summaries and `HeroModelSplit` rows. The container writer only rebuilds directories whose original payload ranges are contiguous and complete; it refuses gaps, overlaps, or trailing unreferenced bytes. This is structural inspection only; it does not infer missing AetherFX `defSid` / `replaceSid` metadata or mark a ZIP conversion-ready.

## Binary work that is explicitly not yet enabled

The APK analysis identified O1Il's binary rewrite families (numeric IDs, a special 8-byte marker, a 21-byte structured pattern, length-prefixed asset names, Atlas strings, and numeric text). It also identified the GameTable parser/writer and the tables consumed by the AetherFX orchestrator. However, the exact O1Il call-site parameter mapping and byte-for-byte fixtures from the matching MLBB game-data version are not part of the checked-in REIN source at this stage.

Therefore `python/aetherfx_pipeline.py` creates an auditable operation plan but sets `binary_ready=False`. It refuses to report a successful conversion or write guessed binary edits. The stages not yet enabled end-to-end are:

1. BattleConfig O1Il payload transformation.
2. Trigger O1Il payload transformation.
3. HeroCostume.bytes source-record copy to replacement ID.
4. HeroModelSplit.bytes ID remapping — the codec exists, but package-specific source/target mapping and matching-version records still require validation.
5. Second-form asset switching.
6. Radiant-kit asset switching.
7. Dynamic portrait asset switching.

## Verification gate before an IPA

Do not mark the feature complete until all seven binary stages have fixture-based tests against the same game-data version, rebuilt Document/BattleConfig bundles reopen successfully, output tables pass structural validation, and the converted skin is verified in the MLBB client. A source compile or XML unit test is not in-game verification. A ZIP containing only Android assets is not an iOS conversion fixture. The Lukas sample is a 924-entry MLBB Document from an Android path and is not byte-identical to the currently bundled production Document; it is a reference fixture, not a drop-in production replacement.

No changes to `main`, the license system, or the original working UI are implied by this feature branch. No IPA is produced by this documentation/plan commit.
