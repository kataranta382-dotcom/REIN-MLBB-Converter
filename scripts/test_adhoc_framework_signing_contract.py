#!/usr/bin/env python3
"""Regression contract: keep optional native texture codec frameworks out of the iOS app."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/ios-build.yml").read_text(encoding="utf-8")
SOURCE_WORKFLOW = (ROOT / ".github/workflows/source-checks.yml").read_text(encoding="utf-8")
PROJECT = (ROOT / "project.yml").read_text(encoding="utf-8")
BRIDGE = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
VERIFIER = (ROOT / "scripts/verify_1304_install_envelope.py").read_text(encoding="utf-8")

for forbidden in (
    "build_ios_texture_codecs.sh",
    "sign_embedded_frameworks_adhoc.sh",
    "patch_runtime_texture_pipeline.py",
    "test_runtime_texture_pipeline.py",
    "test_astc_encoder_ffi.py",
    "test_high_texture_decoder.py",
    "high_texture_decoder.py ios/Runtime/app/",
    "AstcEncoder.framework/AstcEncoder",
    "HighTextureDecoder.framework/HighTextureDecoder",
):
    assert forbidden not in WORKFLOW, f"Native codec build integration remains: {forbidden}"

assert "AstcEncoder.framework" in WORKFLOW and "HighTextureDecoder.framework" in WORKFLOW
assert "rm -rf ios/Runtime/Frameworks/AstcEncoder.framework ios/Runtime/Frameworks/HighTextureDecoder.framework" in WORKFLOW
assert "rm -f ios/Runtime/app/high_texture_decoder.py" in WORKFLOW
assert "_install_ios_astc_encoder" not in BRIDGE
assert "AstcEncoder.framework" not in BRIDGE
assert "high_texture_decoder" not in BRIDGE
assert 'FORBIDDEN_NATIVE_FRAMEWORKS = {"AstcEncoder.framework", "HighTextureDecoder.framework"}' in VERIFIER
assert "if len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS:" in VERIFIER
assert "Only the two audited texture codec frameworks may be added." not in VERIFIER
assert "OPTIONAL NATIVE TEXTURE CODECS: excluded from the app bundle" in VERIFIER
assert "sign_embedded_frameworks_adhoc.sh" not in SOURCE_WORKFLOW
for stale_source_workflow_step in (
    "patch_runtime_texture_pipeline.py",
    "test_runtime_texture_pipeline.py",
    "test_astc_encoder_ffi.py",
    "test_high_texture_decoder.py",
    "cp python/high_texture_decoder.py",
):
    assert stale_source_workflow_step not in SOURCE_WORKFLOW, (
        f"Retired native codec audit step remains: {stale_source_workflow_step}"
    )
assert 'rm -rf "$RUNTIME_ROOT/Frameworks/AstcEncoder.framework" "$RUNTIME_ROOT/Frameworks/HighTextureDecoder.framework"' in SOURCE_WORKFLOW
assert 'if [ "$FRAMEWORK_COUNT" != "82" ]; then' in SOURCE_WORKFLOW
assert "Test Build #1304 install envelope excludes optional native codecs" in SOURCE_WORKFLOW
assert "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
assert "scripts/sign_ipa_with_profile.sh" in WORKFLOW

print("PASS: no optional native texture codec frameworks are built or embedded.")
print("PASS: the original 82 Build #1304 runtime frameworks are the only embedded frameworks.")
print("PASS: converter bridge has no AstcEncoder or HighTextureDecoder runtime dependency.")
