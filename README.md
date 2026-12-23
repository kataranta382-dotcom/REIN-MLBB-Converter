# REIN MLBB Converter

REIN is an iOS SwiftUI application for the recovered Unity asset conversion engine and a `.3105` patch-package creator. The unsupported manual MLBB destination-folder patch manager has been removed; REIN does not directly modify MLBB's private app container.

## Current build status

The GitHub Actions workflows on branch `rein-gaming-dark-ui` currently:

- Compile the Python converter sources.
- Parse and type-check the iOS Swift sources.
- Run the schema-v3 `.3105` writer smoke test, including envelope parsing, AES-GCM decryption, payload metadata, replacement digests, and unsafe-path rejection.
- Build and validate an unsigned iOS archive, package an unsigned IPA, and upload both artifacts.

A successful CI build does not mean the app is signed for installation, tested on a physical iPhone, or verified against a live MLBB installation. The unsigned IPA requires an appropriate signing and installation workflow before device use.

## Build artifacts

Open the [REIN iOS Build workflow](https://github.com/kataranta382-dotcom/REIN-MLBB-Converter/actions/workflows/ios-build.yml) on the `rein-gaming-dark-ui` branch. Open the latest successful run and download:

- `REIN-MLBB-Converter-Unsigned-IPA`
- `REIN-iOS-Unsigned-Archive`

GitHub Actions artifacts expire according to the retention period shown by GitHub.

## Converter engine and runtime

- `ios/Sources/REINConverterApp.swift` — SwiftUI app entry point and navigation.
- `ios/Sources/REINPatchCreatorView.swift` and `ios/Sources/REIN3105PatchWriter.swift` — `.3105` package creation. There is no in-app private-container patch/apply feature.
- `ios/Sources/PythonConverter.swift` — Swift-to-PythonKit bridge.
- `python/mlbb_ios_converter.py` — recovered Unity asset conversion engine.
- `python/converter_bridge.py` — iOS conversion wrapper.
- `python/verified_shader_mappings.json` — shader mapping data.
- `project.yml` and `ios/Info.plist` — XcodeGen project configuration and app metadata.

The Python runtime and associated frameworks are supplied to the CI build through the configured private runtime source; they are not committed to this public repository. Do not publish extracted runtime binaries or game assets unless redistribution rights have been confirmed.

## Create an unprotected YangJiiii `.3105` package

The app's **3105 Patch Creator** writes the public schema-v3 package format used by the [YangJiiii/3105](https://github.com/YangJiiii/3105) source codec:

- Magic prefix: `3105PATCH\\0`
- Binary property-list envelope and payload.
- AES-GCM authenticated payload encryption.
- Random 32-byte content key embedded in the unprotected envelope.
- SHA-256 content-key fingerprint and per-replacement-file digests.
- `isPasswordProtected = false`; no password prompt or password-derived key.

To create a package, enter the patch name, exact target app bundle identifier, and a safe relative destination folder. Select replacement files and export the resulting `.3105`. Each file is mapped to `<target folder>/<original filename>`.

**Important compatibility boundary:** CI verifies the writer's schema-v3 structure and its own decrypt/validation round trip. It has not yet verified importing the output in the actual YangJiiii app or applying it to an MLBB installation. The bundle identifier and relative path must match the target app's real container layout. The writer does not guess those values and does not apply patches to MLBB. The former manual Destination Folder Patch Manager was removed because it could not provide the direct YangJiiii-style private-container workflow you requested.

The implementation targets the public schema-v3 codec. It does not claim support for unpublished or later schema versions, or features introduced in later versions such as settings-driven placeholders, merge operations, and App Group workspace behavior.

## Verde-style asset file manager

The feature branch includes a scoped asset file manager under **More → File Injection**:

- Recursive browsing and search inside the user-selected `Documents/dragon2017/assets` folder, with metadata preview, favorites, copy, move, rename, and delete confirmation.
- ZIP preflight that rejects unsafe paths and symbolic links, identifies supported iOS `Art`, `UI`, and `Audio` files, calculates SHA-256 digests, previews target paths, and blocks duplicate destinations with different contents.
- `Document.unity3d` is routed to `Document/ios/Document.unity3d`. `battleconfig.unity3d` and `BattleSystemConfig.unity3d` are detected but require an explicit relative destination path; the tool does not guess an undocumented MLBB path.
- Transactional direct-folder writes: originals are backed up before any target is changed, a recovery manifest is written before the first replacement, and failed writes attempt rollback. Per-package restore, Restore All, and installed-file hash verification are included.
- A local Installed Library, installation history, and exportable diagnostics.
- The download view reuses the bundled REIN/Juancho/Tin0521 catalog source and saves ZIPs into `Documents/REINDownloads` before the user chooses to inspect and inject them.
- The Patch Export section opens the existing schema-v9 `.3105` creator; it does not apply patches to another app's private container.

**iOS file-access boundary:** direct folder operations work only when iOS Files exposes the selected folder and grants the app permission. The app cannot bypass iOS sandbox restrictions or open MLBB's hidden private container automatically. The user must select an accessible assets folder. This workflow has not yet been validated on a physical iPhone with a live MLBB folder.

## Safety and release limitations

- Back up target app data before applying any patch.
- Use patches only with apps and data you own.
- Absolute paths, traversal components, backslashes, control characters, and duplicate destinations are rejected.
- No successful end-to-end conversion against a representative MLBB asset bundle is claimed by CI.
- No physical-device install, signed distribution, or live YangJiiii import/apply test is claimed by the current automated checks.
- Review third-party licenses and confirm rights to publish source code, mappings, and any bundled assets before release.
- No open-source license is declared; do not assume the repository is licensed for reuse.

## Local iOS build

A macOS machine with Xcode and XcodeGen is required. Prepare the private runtime using the repository's configured runtime-preparation workflow, then generate and build the Xcode project with XcodeGen and `xcodebuild`. Device installation or distribution additionally requires a valid Apple signing identity and provisioning profile.

## Hero and skin catalogue

REIN uses the bundled Juancho/MasterKit catalogue as its single hero and skin source. The same local catalogue supplies the All Heroes index, per-hero skin cards, exact artwork thumbnails, source-slot replacement rows and direct ZIP URLs. The app does not request a separate live hero/skin API or use a second skin artwork catalogue.

Catalogue JSON is bundled under `ios/Resources/Catalog`; skin package URLs and package artwork continue to come from the bundled Juancho catalogue. The Heroes detail screen additionally looks up public ID references: Rone Arena supplies the numeric Hero ID, and MLBBDex supplies its numbered skin catalogue. These lookup requests are cached locally for 24 hours and can be refreshed manually. Exact normalized-name matches only are accepted; ambiguous or missing records are left blank.

Public website Skin IDs are reference metadata only. They do not overwrite the selected source Skin ID Slot and are never automatically passed to the existing +1000/+2000 script-offset resolver. A matching website name does not prove that an ID is valid for a downloaded replacement ZIP or a target `Document.unity3d` file. Artwork URLs remain preview-only and are never treated as download packages.
