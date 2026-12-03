# REIN MLBB Converter

REIN MLBB Converter is an iOS SwiftUI front end for the recovered Unity asset conversion engine supplied by the project owner.

**Current status: source recovery / local build preparation. It is not yet a verified, signed, distributable IPA.**

## What was recovered

- `ios/Sources/REINConverterApp.swift` — REIN-branded SwiftUI interface based on the uploaded Swift source.
- `ios/Sources/PythonConverter.swift` — reconstructed Swift-to-PythonKit bridge. The original Swift source referenced `PythonConverter.shared` but did not include that class implementation.
- `python/mlbb_ios_converter.py` — conversion engine extracted from the uploaded IPA.
- `python/converter_bridge.py` — iOS conversion wrapper extracted from the uploaded IPA and rebranded to use REIN storage paths.
- `python/verified_shader_mappings.json` — mapping configuration from the uploaded IPA.
- `project.yml` and `ios/Info.plist` — XcodeGen project definition and REIN app identity.

The original IPA was inspected. Its bundle identity was `com.isha.converter.ios`, its display name was `Isha Converter iOS`, and it contained a Python 3.14 iOS runtime, extension frameworks, Python packages, and game-specific shader reference bundles. The original executable is a compiled arm64 iOS binary. Editing its plist or renaming its app folder does not create a valid REIN installable build; the app must be rebuilt and signed for the intended distribution method. This repository does **not** patch and repackage the original IPA.

## Prepare the local iOS runtime

The binary Python runtime and MLBB shader bundles are intentionally not committed to this public source repository. They are extracted locally from the owner's original IPA when building on a Mac:

```bash
chmod +x scripts/prepare_runtime.sh
./scripts/prepare_runtime.sh /path/to/ISHA_Converter_iOS.ipa
```

This creates `ios/Runtime/` containing the Python 3.14 framework, its extension frameworks, Python standard library, the bundled Python packages, converter scripts, and shader references. The directory is excluded by `.gitignore`; do not push it to a public repository unless you have confirmed redistribution rights for every included binary and game asset.

## Generate and build in Xcode (macOS required)

Requirements:

- macOS with Xcode installed
- XcodeGen (`brew install xcodegen`)
- An Apple signing identity and provisioning profile for device installation / distribution
- The local runtime prepared using the command above

Then run:

```bash
xcodegen generate
xcodebuild -project REINMLBBConverter.xcodeproj \
  -scheme REINMLBBConverter \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/REINMLBBConverter.xcarchive \
  archive
```

The app targets iOS 15+ and the runtime recovered from the supplied IPA is an iOS device runtime. The recovered IPA only showed an arm64 iPhoneOS build; simulator support has not been established. Xcode must embed and sign the local Python and extension frameworks with the same developer identity as the app.

For an IPA export, create an ExportOptions.plist in Xcode using the distribution method and team associated with your Apple Developer account, then run `xcodebuild -exportArchive`. Do not commit certificates, private keys, provisioning profiles, or export credentials.

## GitHub public release

1. Create a public GitHub repository named `REIN-MLBB-Converter`.
2. Upload the contents of this folder (not the parent folder) or push with Git.
3. Confirm that `ios/Runtime/` is absent from the commit.
4. Review third-party licenses and confirm rights to publish all source code and mappings before choosing a license.
5. Use GitHub Releases for source archives. Publish an IPA only after a successful device build, signing, and testing.

The included GitHub Actions workflow checks Python syntax. It does not produce an IPA because the private local runtime, Apple signing identity, and provisioning profile are not part of the public source repository.

## Known limitations that must be resolved before calling this release-ready

- The Swift bridge was reconstructed from the visible Python interface and PythonKit behavior; it has not been compiled or exercised on an iPhone in this environment.
- The recovered Python engine's `ConvertOptions` does not expose the old Swift UI texture-quality selection. That non-functional picker was removed from the REIN UI rather than presenting an option that has no effect.
- Python package versions and all transitive license notices were not recoverable from the provided source files as a complete lockfile. Review them before public distribution.
- The original IPA's MLBB shader bundles may be subject to third-party/game asset restrictions. They are excluded from GitHub output by design.
- No Apple Developer signing credentials were supplied, so no validly signed REIN IPA can be produced here.
- No successful conversion test against a representative input bundle has been run as part of this source reconstruction.

## Technical references

- PythonKit: https://github.com/pvieito/PythonKit
- CPython iOS embedding documentation: https://docs.python.org/3/using/ios.html

## License status

No license is declared yet. Do not add an open-source license until ownership and third-party terms have been reviewed.

## Create YangJiiii-compatible `.3105` patches

The iOS app includes a separate **3105 Patch Creator**. It writes unprotected schema-v3 packages using the public `3105PATCH\0` envelope, binary property lists, AES-GCM payload encryption, and SHA-256 replacement digests. The package does not ask for or store a password; unprotected `.3105` files are still encrypted internally with a randomly generated content key included in the package envelope, matching the public codec's unprotected mode.

In the app, open **3105 Patch Creator**, enter the patch name, the exact target app bundle identifier, and a relative target folder, then select replacement files and export the `.3105` file. Each selected file is mapped to `<target folder>/<original filename>`. Use a target path and bundle identifier that match the app container layout expected by 3105; REIN does not guess either value and does not itself apply patches to MLBB.

Compatibility is implemented against the public YangJiiii/3105 schema-v3 source codec. It does not claim support for later unpublished schema versions or custom v9-only operations such as settings, merge operations, or App Group-specific metadata. Package export compatibility is separate from whether a particular MLBB file/path is valid or safe to apply on a device. Back up app data before applying any patch.
