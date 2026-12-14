#!/usr/bin/env python3
"""Regression tests for the updated app's iOS-device Mach-O envelope."""
from __future__ import annotations

import struct
import tempfile
from pathlib import Path

from verify_1304_install_envelope import verify_arm64_ios_device_executable

ROOT = Path(__file__).resolve().parents[1]
verifier = (ROOT / "scripts/verify_1304_install_envelope.py").read_text(encoding="utf-8")
codec_builder = (ROOT / "scripts/build_ios_texture_codecs.sh").read_text(encoding="utf-8")


def make_macho(*, cpu: int = 0x0100000C, platform: int = 2, minos: int = 0x000F0000) -> bytes:
    command = struct.pack("<IIIIII", 0x32, 24, platform, minos, 0x001A0000, 0)
    header = struct.pack("<IiiIIIII", 0xFEEDFACF, cpu, 0, 2, 1, len(command), 0, 0)
    return header + command


def expect_rejected(data: bytes, reason: str) -> None:
    with tempfile.TemporaryDirectory(prefix="rein-macho-check-") as folder:
        path = Path(folder) / "REINMLBBConverter"
        path.write_bytes(data)
        try:
            verify_arm64_ios_device_executable(path, "15.0")
        except SystemExit as error:
            assert reason in str(error), (reason, str(error))
        else:
            raise AssertionError(f"Expected executable rejection: {reason}")


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein-macho-check-") as folder:
        path = Path(folder) / "REINMLBBConverter"
        path.write_bytes(make_macho())
        result = verify_arm64_ios_device_executable(path, "15.0")
        assert result == "arm64 / iOS device / iOS 15.0"

    expect_rejected(make_macho(platform=7), "not iOS device platform")
    expect_rejected(make_macho(cpu=0x01000007), "not arm64")
    expect_rejected(make_macho(minos=0x00100000), "does not match Info.plist")
    expect_rejected(make_macho()[:36], "truncated")

    # Keep the known-installable framework set byte-identical. The app
    # executable itself is validated by architecture/platform/deployment target
    # because any shipped Swift UI fix necessarily changes its binary hash.
    assert "EXPECTED_BASE_FRAMEWORKS = 82" in verifier
    assert "EXPECTED_FRAMEWORK_AGGREGATE_SHA256" in verifier
    assert "verify_arm64_ios_device_executable(executable, minimum)" in verifier
    assert "EXPECTED_MAIN_EXECUTABLE_SHA256" in verifier  # historical Build #1304 reference
    assert "aarch64-apple-ios" in codec_builder
    assert "-target arm64-apple-ios15.0" in codec_builder
    print("UPDATED APP ARM64 IOS-DEVICE MACH-O TESTS PASSED")
    print("KSIGN 82-FRAMEWORK ENVELOPE REGRESSION PASSED")


if __name__ == "__main__":
    main()
