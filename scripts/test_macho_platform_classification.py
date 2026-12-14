#!/usr/bin/env python3
"""Regression guard for the KSign-compatible Build #1304 install envelope."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
verifier = (ROOT / "scripts/verify_1304_install_envelope.py").read_text(encoding="utf-8")
codec_builder = (ROOT / "scripts/build_ios_texture_codecs.sh").read_text(encoding="utf-8")

# This compatibility IPA deliberately keeps the complete, known-installable
# framework set. New dynamic codec bundles are not packaged into this build.
assert "EXPECTED_BASE_FRAMEWORKS = 82" in verifier
assert "len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS" in verifier
assert "no additions" in verifier
assert "verify_arm64_framework" not in verifier

# The separately maintained native codec source still targets real iOS arm64,
# even though its frameworks are intentionally not added to this KSign IPA.
assert "aarch64-apple-ios" in codec_builder
assert "-target arm64-apple-ios15.0" in codec_builder
print("KSIGN 82-FRAMEWORK ENVELOPE AND IOS-ARM64 CODEC SOURCE REGRESSION PASSED")
