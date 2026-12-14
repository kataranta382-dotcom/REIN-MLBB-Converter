#!/usr/bin/env python3
"""Contract tests for a SideStore-ready unsigned IPA signing envelope."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/ios-build.yml").read_text(encoding="utf-8")
CODEC_BUILD = (ROOT / "scripts/build_ios_texture_codecs.sh").read_text(encoding="utf-8")
SIGN_SCRIPT = (ROOT / "scripts/sign_embedded_frameworks_adhoc.sh").read_text(encoding="utf-8")

for fragment in (
    'MODE="${2:-strip-for-sideload}"',
    'codesign --remove-signature "$FRAMEWORK"',
    '[[ "$MODE" != "strip-for-sideload" && "$MODE" != "verify-stripped" ]]',
    'if [[ "$MODE" == "strip-for-sideload" ]]; then',
    'find "$FRAMEWORK" -type d -name _CodeSignature',
):
    assert fragment in SIGN_SCRIPT, f"SideStore framework cleanup is missing: {fragment}"

for framework in ("$DECODER_FRAMEWORK", "$ASTC_FRAMEWORK"):
    assert framework in CODEC_BUILD, f"Native codec framework is not included: {framework}"
assert "codesign --force --sign -" not in CODEC_BUILD

assert "python3 scripts/test_adhoc_framework_signing_contract.py" in WORKFLOW
strip_step = WORKFLOW.index("- name: Strip inherited framework signatures for SideStore re-signing")
package_step = WORKFLOW.index("- name: Package unsigned IPA")
verify_step = WORKFLOW.index('bash scripts/sign_embedded_frameworks_adhoc.sh "$VERIFY_APP" verify-stripped')
upload_step = WORKFLOW.index("- name: Upload unsigned IPA")
assert strip_step < package_step < verify_step < upload_step

assert "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
assert 'bash scripts/sign_embedded_frameworks_adhoc.sh "$APP" strip-for-sideload' in WORKFLOW
assert "embedded.mobileprovision" in WORKFLOW
assert "_CodeSignature/" in WORKFLOW
assert "SideStore" in WORKFLOW

print("SIDESTORE CLEAN FRAMEWORK SIGNATURE CONTRACT PASSED")
