#!/usr/bin/env python3
from __future__ import annotations

import io
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from converter_bridge import (
    _build_compatible_convert_options,
    _validate_unityfs_declared_size,
)


def unityfs_fixture(declared_size: int, trailing_bytes: int = 0) -> bytes:
    prefix = (
        b"UnityFS\\x00"
        + struct.pack(">I", 6)
        + b"2022.3.0\\x00"
        + b"2022.3.0f1\\x00"
    )
    payload = b"UNITYFS-PAYLOAD"
    actual_size = len(prefix) + 8 + len(payload) + trailing_bytes
    if declared_size < 0:
        declared_size = actual_size - trailing_bytes
    return prefix + declared_size.to_bytes(8, "big") + payload + (b"F" * trailing_bytes)


def test_unityfs_size_validation() -> None:
    payload_with_footer = unityfs_fixture(declared_size=-1, trailing_bytes=43)
    declared = int.from_bytes(
        payload_with_footer[
            8 + 4 + len(b"2022.3.0\\x00") + len(b"2022.3.0f1\\x00"):
            8 + 4 + len(b"2022.3.0\\x00") + len(b"2022.3.0f1\\x00") + 8
        ],
        "big",
    )
    # A mirror-added footer is accepted only when the declared UnityFS payload
    # fits inside the available file bytes.
    _validate_unityfs_declared_size(
        io.BytesIO(payload_with_footer), len(payload_with_footer), "footer-bundle.unity3d"
    )
    assert declared < len(payload_with_footer)

    truncated = unityfs_fixture(declared_size=9999)
    try:
        _validate_unityfs_declared_size(
            io.BytesIO(truncated), len(truncated), "truncated-bundle.unity3d"
        )
    except ValueError as exc:
        assert "header declares 9999 bytes" in str(exc)
    else:
        raise AssertionError("UnityFS bundle with a declared size larger than the file was accepted")


def test_convert_options_runtime_compatibility() -> None:
    class LegacyConvertOptions:
        def __init__(
            self,
            create_zip=True,
            full_validation=True,
            strict_matching=True,
            preserve_shadows=True,
        ):
            self.values = {
                "create_zip": create_zip,
                "full_validation": full_validation,
                "strict_matching": strict_matching,
                "preserve_shadows": preserve_shadows,
            }

    notices: list[str] = []
    legacy = _build_compatible_convert_options(
        LegacyConvertOptions, "ultra", notices.append
    )
    assert legacy.values == {
        "create_zip": True,
        "full_validation": True,
        "strict_matching": True,
        "preserve_shadows": True,
    }
    assert notices and "texture_quality" in notices[0]

    class ModernConvertOptions:
        def __init__(self, **kwargs):
            self.values = kwargs

    modern = _build_compatible_convert_options(
        ModernConvertOptions, "ultra"
    )
    assert modern.values["texture_quality"] == "ultra"
    assert modern.values["create_zip"] is True
    assert modern.values["preserve_shadows"] is True


def main() -> None:
    test_unityfs_size_validation()
    test_convert_options_runtime_compatibility()
    print("CONVERTER RUNTIME COMPATIBILITY TESTS PASSED")


if __name__ == "__main__":
    main()
