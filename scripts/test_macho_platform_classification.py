#!/usr/bin/env python3
"""Regression guard for Mach-O load-command platform classification."""
from pathlib import Path

source = (Path(__file__).resolve().parent / "verify_1304_install_envelope.py").read_text(
    encoding="utf-8"
)
assert "if platform == 2:" in source, "Physical iOS device platform 2 must be accepted."
assert "elif platform == 7:" in source, "iOS Simulator platform 7 must be rejected."
assert "elif command == 0x26:" not in source, (
    "LC_FUNCTION_STARTS (0x26) must not be treated as a simulator marker."
)
assert "command == 0x25" in source, "Legacy LC_VERSION_MIN_IPHONEOS must remain supported."
print("MACH-O DEVICE/SIMULATOR PLATFORM CLASSIFICATION REGRESSION PASSED")
