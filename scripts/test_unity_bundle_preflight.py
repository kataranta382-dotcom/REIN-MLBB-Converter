#!/usr/bin/env python3
"""Regression tests for the UnityFS readability preflight."""
from __future__ import annotations

import importlib.util
import tempfile
from pathlib import Path
from types import SimpleNamespace

BRIDGE = Path(__file__).resolve().parents[1] / "python" / "converter_bridge.py"
spec = importlib.util.spec_from_file_location("rein_converter_bridge_preflight_test", BRIDGE)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
validate = module._validate_unity_bundle_readability
stage_ios_art = module._stage_ios_platform_art_sources


class FakeUnityPy:
    def __init__(self, broken=()):
        self.broken = set(broken)
        self.calls = []

    def load(self, path):
        self.calls.append(path)
        if Path(path).name in self.broken:
            raise EOFError("Expected to read 2384 bytes, but only read 2184 bytes")
        return SimpleNamespace(objects=[object(), object()])


def main():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        (root / "good.unity3d").write_bytes(b"UnityFS" + b"\0" * 64)
        (root / "bad.unity3d").write_bytes(b"UnityFS" + b"\0" * 32)
        (root / "opaque.unity3d").write_bytes(b"BNK" + b"\0" * 12)
        fake = FakeUnityPy({"bad.unity3d"})
        messages = []
        try:
            validate(root, messages.append, fake)
        except RuntimeError as exc:
            message = str(exc)
            assert "bad.unity3d" in message
            assert "Expected to read 2384 bytes" in message
            assert "No conversion output was committed" in message
        else:
            raise AssertionError("Unreadable UnityFS bundle must stop preflight")
        assert len(fake.calls) == 2
        assert any("good.unity3d" in item and "OK" in item for item in messages)
        assert any("bad.unity3d" in item and "FAILED" in item for item in messages)
        assert all("opaque.unity3d" not in call for call in fake.calls)

        clean = root / "clean"
        clean.mkdir()
        (clean / "only.unity3d").write_bytes(b"UnityFS" + b"\0" * 64)
        result = validate(clean, lambda _: None, FakeUnityPy())
        assert result == {"checked": 1, "failed": 0}

        # A matching iOS Art bundle makes the Android copy redundant. The
        # temporary staging tree omits Android only; the user's source remains.
        paired = root / "paired"
        android = paired / "Ruby Aspirant - Basic Logo" / "Art" / "android" / "x" / "same.unity3d"
        ios = paired / "Ruby Aspirant - Basic Logo" / "Art" / "ios" / "x" / "same.unity3d"
        android.parent.mkdir(parents=True)
        ios.parent.mkdir(parents=True)
        android.write_bytes(b"UnityFS" + b"\\0" * 64)
        ios.write_bytes(b"UnityFS" + b"\\0" * 64)
        paired_stage, redundant = stage_ios_art(paired, root / "paired_stage", lambda _: None)
        assert redundant == 1
        assert android.is_file()
        assert not (paired_stage / android.relative_to(paired)).exists()
        assert (paired_stage / ios.relative_to(paired)).is_file()
        paired_fake = FakeUnityPy()
        assert validate(paired_stage, lambda _: None, paired_fake, skip_unreadable_android_art=True) == {"checked": 1, "failed": 0}
        assert len(paired_fake.calls) == 1

        # An Android-only Art bundle that cannot be parsed is isolated from the
        # private staging copy with a visible warning; the original is retained.
        damaged = root / "damaged"
        bad_android = damaged / "Art" / "android" / "x" / "bad.unity3d"
        good = damaged / "Art" / "ios" / "other.unity3d"
        bad_android.parent.mkdir(parents=True)
        good.parent.mkdir(parents=True)
        bad_android.write_bytes(b"UnityFS" + b"\\0" * 64)
        good.write_bytes(b"UnityFS" + b"\\0" * 64)
        damaged_stage, _ = stage_ios_art(damaged, root / "damaged_stage", lambda _: None)
        warnings = []
        damaged_fake = FakeUnityPy({"bad.unity3d"})
        assert validate(damaged_stage, warnings.append, damaged_fake, skip_unreadable_android_art=True) == {"checked": 1, "failed": 0}
        assert bad_android.is_file()
        assert not (damaged_stage / bad_android.relative_to(damaged)).exists()
        assert any("asset may be missing from output" in message for message in warnings)

    print("UNITY BUNDLE READABILITY PREFLIGHT TESTS PASSED")


if __name__ == "__main__":
    main()
