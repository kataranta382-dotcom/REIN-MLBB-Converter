#!/usr/bin/env python3
"""Regression contract for the proven Build #1300 framework-signing layout."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/ios-build.yml").read_text(encoding="utf-8")
PROJECT = (ROOT / "project.yml").read_text(encoding="utf-8")
CODEC_BUILD = (ROOT / "scripts/build_ios_texture_codecs.sh").read_text(encoding="utf-8")
SIGN_SCRIPT = (ROOT / "scripts/sign_embedded_frameworks_adhoc.sh").read_text(encoding="utf-8")
VERIFIER = (ROOT / "scripts/verify_1304_install_envelope.py").read_text(encoding="utf-8")

# The previously working Build #1300 runtime shipped its embedded runtime
# frameworks with valid ad-hoc signatures. Never remove or replace those.
for fragment in (
    'MODE="${2:-preserve-reference-signatures}"',
    'codesign --force --sign - --timestamp=none "$FRAMEWORK"',
    'HighTextureDecoder.framework|AstcEncoder.framework)',
    'codesign --verify --strict --verbose=0 "$FRAMEWORK"',
    'FRAMEWORK/_CodeSignature/CodeResources',
):
    assert fragment in SIGN_SCRIPT, f"Reference framework signature handling missing: {fragment}"

for forbidden in ("codesign --remove-signature", "find \"$FRAMEWORK\" -type d -name _CodeSignature", "rm -rf"):
    assert forbidden not in SIGN_SCRIPT, f"Framework signatures must not be stripped: {forbidden}"

for framework in ('$DECODER_FRAMEWORK', '$ASTC_FRAMEWORK'):
    assert framework in CODEC_BUILD, f"Native codec framework is not included: {framework}"
assert 'rm -rf "$DECODER_FRAMEWORK/_CodeSignature"' not in CODEC_BUILD
assert 'rm -rf "$ASTC_FRAMEWORK/_CodeSignature"' not in CODEC_BUILD

SOURCE_WORKFLOW = (ROOT / ".github/workflows/source-checks.yml").read_text(encoding="utf-8")
assert any(
    line.strip() in {
        "run: python scripts/test_adhoc_framework_signing_contract.py",
        "run: python3 scripts/test_adhoc_framework_signing_contract.py",
    }
    for line in SOURCE_WORKFLOW.splitlines()
), "Source-check workflow must execute the signing contract test"
assert "CFBundleSupportedPlatforms" in CODEC_BUILD
assert CODEC_BUILD.count("<key>CFBundleSupportedPlatforms</key>") == 2
assert "EXPECTED_BASE_FRAMEWORKS = 82" in VERIFIER
assert "len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS" in VERIFIER
assert "no additions" in VERIFIER
assert "EXPECTED_FRAMEWORK_AGGREGATE_SHA256" in VERIFIER
assert "python3 scripts/test_adhoc_framework_signing_contract.py" in WORKFLOW
assert "bash scripts/build_ios_texture_codecs.sh" not in WORKFLOW
assert "cargo test --manifest-path native/high_texture_decoder/Cargo.toml --release" in WORKFLOW
sign_step = WORKFLOW.index("- name: Verify and preserve the original embedded framework signatures")
package_step = WORKFLOW.index("- name: Package unsigned IPA")
verify_step = WORKFLOW.index('bash scripts/sign_embedded_frameworks_adhoc.sh "$VERIFY_APP" verify-reference-signatures')
upload_step = WORKFLOW.index("- name: Upload unsigned IPA")
assert sign_step < package_step < verify_step < upload_step

converter = PROJECT.split("  REINAdmin:", 1)[0]
assert "CODE_SIGN_STYLE: Automatic" in converter
assert "CODE_SIGNING_ALLOWED: NO" not in converter
assert "CODE_SIGNING_REQUIRED: NO" not in converter
assert "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
assert "CODE_SIGN_STYLE=Manual" not in WORKFLOW
assert "CODE_SIGNING_REQUIRED=NO" not in WORKFLOW

assert "Upload unsigned IPA" in WORKFLOW
assert "REIN-MLBB-Converter-Unsigned.ipa" in WORKFLOW
assert "MAIN_APP_LEFT_UNSIGNED_FOR_SIDELoading=YES" in SIGN_SCRIPT

print("BUILD #1300 FRAMEWORK SIGNING COMPATIBILITY CONTRACT PASSED")
