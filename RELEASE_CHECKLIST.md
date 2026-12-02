# REIN release checklist

## Source repository
- [ ] Confirm ownership and permission to publish every source file.
- [ ] Review third-party dependency licenses and preserve required notices.
- [ ] Confirm no `ios/Runtime/`, MLBB shader bundles, IPA, certificate, or provisioning profile is committed.
- [ ] Choose a license only after the ownership review.
- [ ] Run GitHub Actions source checks.

## iOS build
- [ ] Run `scripts/prepare_runtime.sh` locally with the owner's original IPA.
- [ ] Generate the project with XcodeGen on macOS.
- [ ] Compile and archive for a physical iOS device.
- [ ] Resolve Python framework embedding / signing errors.
- [ ] Test importing UnityPy, Pillow, and texture2ddecoder on a physical device.
- [ ] Test one legally obtained Android Unity bundle and verify the output ZIP.
- [ ] Test large files, low-storage handling, app backgrounding, and failure diagnostics.
- [ ] Add texture-quality controls only if the Python engine is updated to apply them.

## Distribution
- [ ] Sign with the publisher's own Apple Developer identity.
- [ ] Test the exported IPA on a clean supported device.
- [ ] Prepare privacy, support, and license documentation.
- [ ] Publish source on GitHub.
- [ ] Publish IPA only after signing and rights checks are complete.
