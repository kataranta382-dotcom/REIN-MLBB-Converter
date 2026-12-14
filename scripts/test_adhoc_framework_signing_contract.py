#!/usr/bin/env python3
"""Static contract tests for the unsigned IPA's nested-framework signing path."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/ios-build.yml").read_text(encoding="utf-8")
CODEC_BUILD = (ROOT / "scripts/build_ios_texture_codecs.sh").read_text(encoding="utf-8")
SIGN_SCRIPT = (ROOT / "scripts/sign_embedded_frameworks_adhoc.sh").read_text(encoding="utf-8")

required_signing_fragments = (
    'MODE="${2:-sign}"',
    'codesign --force --sign - --timestamp=none "$FRAMEWORK"',
    'codesign --verify --strict --verbose=2 "$FRAMEWORK"',
    '[[ "$MODE" != "sign" && "$MODE" != "verify-only" ]]',
    'if [[ "$MODE" == "sign" ]]; then',
)
for fragment in required_signing_fragments:
    assert fragment in SIGN_SCRIPT, f"Framework signing script is missing: {fragment}"

for framework in ("$DECODER_FRAMEWORK", "$ASTC_FRAMEWORK"):
    assert framework in CODEC_BUILD, f"Native codec framework is not included in signing: {framework}"
assert "codesign --force --sign - --timestamp=none" in CODEC_BUILD
assert "codesign --verify --strict --verbose=2" in CODEC_BUILD

assert "python3 scripts/test_adhoc_framework_signing_contract.py" in WORKFLOW
sign_step = WORKFLOW.index("- name: Ad-hoc sign and verify nested frameworks for local ESign/KSign")
package_step = WORKFLOW.index("- name: Package unsigned IPA")
verify_step = WORKFLOW.index('bash scripts/sign_embedded_frameworks_adhoc.sh "$VERIFY_APP" verify-only')
upload_step = WORKFLOW.index("- name: Upload unsigned IPA")
assert sign_step < package_step < verify_step < upload_step

# The main app must remain unsigned so the user's free certificate can be
# selected locally in ESign/KSign; the nested frameworks must be signed.
assert "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
assert 'bash scripts/sign_embedded_frameworks_adhoc.sh "$APP" sign' in WORKFLOW
assert "embedded.mobileprovision" in WORKFLOW
assert "_CodeSignature/" in WORKFLOW

print("AD-HOC NESTED FRAMEWORK SIGNING CONTRACT PASSED")
