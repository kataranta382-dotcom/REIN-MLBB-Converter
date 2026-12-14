#!/usr/bin/env python3
"""Verify missing optional iOS codec frameworks do not block the 1304 fallback path."""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

import converter_bridge


def main() -> None:
    original = converter_bridge._install_ios_astc_encoder
    messages: list[str] = []
    try:
        def missing(_converter, _quality):
            raise RuntimeError("missing iOS ASTC encoder framework")

        converter_bridge._install_ios_astc_encoder = missing
        installed = converter_bridge._install_ios_astc_encoder_with_fallback(
            object(), "high", messages.append
        )
        assert installed is False
        assert len(messages) == 1
        assert "UnityPy built-in ASTC compression fallback" in messages[0]

        def available(_converter, _quality):
            return None

        converter_bridge._install_ios_astc_encoder = available
        messages.clear()
        installed = converter_bridge._install_ios_astc_encoder_with_fallback(
            object(), "high", messages.append
        )
        assert installed is True
        assert messages == ["Native iOS ASTC encoder installed; quality=high"]

        def invalid(_converter, _quality):
            raise ValueError("invalid quality")

        converter_bridge._install_ios_astc_encoder = invalid
        try:
            converter_bridge._install_ios_astc_encoder_with_fallback(
                object(), "unknown", messages.append
            )
        except ValueError:
            pass
        else:
            raise AssertionError("invalid texture quality must not be swallowed")
    finally:
        converter_bridge._install_ios_astc_encoder = original

    print("OPTIONAL NATIVE ASTC FALLBACK TESTS PASSED")


if __name__ == "__main__":
    main()
