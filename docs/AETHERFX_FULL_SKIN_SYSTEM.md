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

## Lukas Android fixture findings

The uploaded Lukas ZIP is an Android source fixture for the existing REIN converter; it is not already an iOS-ready payload. The built-in converter accepts Android Unity bundle paths, converts supported Unity assets, normalizes output hierarchy to `Art/ios`, `UI/ios`, `Document/ios`, and `Audio/ios`, and preserves BNK bytes unchanged:

- It contains 288 `.unity3d` files: 276 UnityFS bundles (39,127,357 bytes) and 12 opaque MLBB companion containers (85,499,847 bytes), plus five BNK audio files. The 12 companions include a 924-entry `Document.unity3d`, a 984-entry `BattleConfig.unity3d`, multiple `LoadResSplit` / `LoadResVar` containers, and `ResCheckConf.unity3d`. All are under Android paths; ZIP CRC validation passes. The converter preflight limit was raised from 256 to 384 actual UnityFS bundles, and the opaque companion count/bytes are now logged separately. The converter now preserves `Document.unity3d`, `BattleConfig.unity3d`, `LoadResSplit*`, `LoadResVar*`, and `ResCheckConf.unity3d` as separate output files; the previous broad Document-folder rename could collapse all `.unity3d` files under that category into `Document.unity3d` and trigger collisions.
- `Document` contains five `HeroModelSplit` rows. An earlier filename-only scan found exact expected `Art/android/h/<modelStem>.unity3d` filename matches for 2 of 5 rows. The user has clarified that skin ID `2273` is already modified inside the selected ZIP's `Document.unity3d`. Therefore, the absence of an exact expected Art filename must not be treated as evidence that the `2273` change is missing or that its modification should be overwritten. The scanner now reports this only as “no exact model bundle filename match”; it does not label the bundle missing because it does not parse UnityFS contents or resolve alternate internal asset names. The actual `2273` record, its referenced assets, and the selected Document payload still require binary-level reinspection together before any AetherFX rewrite is enabled.
- `HeroCostume.bytes` uses header flags `0x33`, with 1,739 records and 97 columns. It is masked/dynamic; its row schema and safe record-copy writer remain unverified.
- `BattleConfig` contains `Trigger.bytes` plus 208 `Trigger_extra_*.bytes` tables. Their O1Il parameter mapping and payload writer are not verified.
- The original BNK files are only inventoried; they are never converted or modified by this AetherFX work.

These findings explain why the Lukas package is not marked AetherFX-injection-ready. No IDs are inferred from its filenames, and the target model bundle is not silently substituted with a differently named skin asset.
## Verification gate before an IPA

Do not mark the feature complete until all seven binary stages have fixture-based tests against the same game-data version, rebuilt Document/BattleConfig bundles reopen successfully, output tables pass structural validation, and the converted skin is verified in the MLBB client. A source compile or XML unit test is not in-game verification. An Android ZIP is a valid source input for REIN's Android-to-iOS converter; it is not iOS-ready until conversion completes. Path normalization alone does not convert Unity payloads. The Lukas sample's Document is not byte-identical to the currently bundled production Document; keep it as the selected source fixture and do not replace the app's built-in production Document with it.

No changes to `main`, the license system, or the original working UI are implied by this feature branch. The AetherFX UI now offers the existing REIN conversion engine for the selected Android ZIP and exports its converted iOS ZIP. This does not enable the still-unverified AetherFX binary table stages.


## AetherFX public ZIP catalog (2026-12-16)

- The REIN app now has a separate AetherFX public Telegram feed scanner for `https://t.me/aetherfxphchat`. It paginates the public preview feed (up to 30 pages per sync), accepts only ZIP document attachments hosted on Telegram domains, and exposes each accepted file as an in-app Download action.
- ZIP filenames associated with gameplay cheats are excluded before appearing in the catalog. The explicit exclusions include `franco_auto_aim_hook.zip` and `franco_long_range.zip`; broader cheat-related filename tokens are also filtered.
- The existing 898 ZIP links in `skins.json` remain the general community/Juancho catalogue. They are not counted or labeled as AetherFX files.
- Public-feed discovery currently does not establish a verified cosmetic ZIP download from the AetherFX channel. The app therefore reports zero verified cosmetic ZIPs when none are found, rather than relabeling the general catalogue or inventing download URLs. A user-supplied original cosmetic ZIP can still be imported from the same REIN screen, preflight-scanned, and handed to the existing Android-to-iOS converter.
- The Telegram feed parser and filename exclusions have source-contract checks. Network behavior, the actual public feed response, iOS download, and on-device conversion still require a device run; a source check is not an iOS runtime test.


## AetherFX 4.4 Cloud Vault compatibility audit (2026-12-22)

The uploaded `Aether.FX_4.4.apks` package was downloaded from the REIN Private Runtime release and verified against its published SHA-256 digest:

- Package SHA-256: `324c2ea865fccf4fe0dee3635914d2899064e336afcfeee5106c98936c6cbdb3`
- Four APK splits were present. `base.apk` contains `classes.dex` and `classes2.dex`; the arm64 split contains `libaether_guard.so` and ONNX Runtime libraries.
- The installed package itself does not contain the runtime `mlbb_hero_wiki_assets.json` catalog. The only embedded JSON found in the APK is an ad-viewer configuration file.

### Verified Cloud Vault structure

The decompiled 4.4 application source contains a Cloud Vault key/bundle client:

- `GET /v2/vault/key` and `GET /v2/vault/bundle` are requested with the app's `X-Aether-Session` header.
- The key response is signature-checked by the app. The bundle response carries version, SHA-256, key, hero-count and skin-count headers.
- The runtime bundle is AES-GCM encrypted, uses the first 12 bytes as the nonce, authenticates the version as AAD, and contains GZIP-compressed JSON after decryption.
- The verified payload map must contain `mlbb_hero_wiki_assets.json`. Other runtime metadata files include `mlbb_fx_vault.json` and `mlbb_hero_statistics.json`.
- The app enforces an official Play Store build / signed session path. REIN does not copy the app's session, key-signature, attestation, or device-verification logic and does not attempt to bypass these checks.

The metadata schema used by the 4.4 skin browser includes `heroes[]` with `hero_id`, `hero`, `slug`, and nested `skins[]` rows. Skin rows use `skin_id`, `wiki_skin_id`, `skin_name`, `tier`, `skin_tag`, `skin_tag_url`, `landscape_url`, `portrait_url`, `skin_icon_url`, and/or `icon_url`.

The inspected native Cloud Vault metadata reader does not identify a per-skin `.zip` URL field. The APK also does not contain a static skin-ZIP catalog. AetherFX has a separate Cloud Sync path for missing MLBB resource packs (`.unity3d` / `.bnk`) which writes into its local verified asset vault; that is not the same thing as a public skin-ZIP directory. The user's observed in-app ZIP download UI may be served by another runtime/UI component; the decompiled metadata and sync source inspected here do not establish its URL contract.

### REIN 4.4 metadata import

- The existing AetherFX JSON importer already accepts `heroes[].skins[]`. The parser now also maps the 4.4 `skin_icon_url`, `icon_url`, `hero_icon_url`, and `skin_tag_url` artwork fields.
- A metadata-only row remains metadata-only. `skin_id` and `wiki_skin_id` are catalog/wiki identifiers; they are never substituted for MLBB `defSid` or `replaceSid`.
- A skin download action is shown only when a record includes an explicit HTTPS download-source field. Artwork URLs are never converted to ZIP links. Any downloaded archive still passes the existing ZIP validation and preflight path.
- `tools/prepare_aetherfx44_vault_metadata.py` normalizes an already-exported `mlbb_hero_wiki_assets.json` file for REIN import. It does not contact the Vault API, decrypt `aether_vault.enc`, create sessions, or derive missing IDs/ZIP links.

### Remaining integration boundary

The 4.4 Cloud Vault bundle is app-session and official-build gated. A direct live Cloud Vault client in REIN iOS is not implemented. Until an authorized export of the runtime wiki metadata or a documented public ZIP feed is available, REIN can support imported 4.4 metadata and explicitly supplied HTTPS ZIP links, but it must not claim a live 4.4 catalog sync or invent skin download URLs.

The 4.4 audit and compatibility changes are isolated on `audit/aetherfx-44-cloudvault-20261222`. The REIN AetherFX Settings page now bundles a read-only package-findings panel for the 4.4 JSON references, Cloud Vault transport, stock-backup paths, transformation markers, and internal resource names. It also offers an export of the imported AetherFX catalog as a metadata-only backup; importing that JSON restores the catalog locally, not the game's stock files. No live Vault session or stock-resource restore is implemented. The new package-findings model and manifest are checked by `scripts/test_aetherfx44_package_findings.py`.
