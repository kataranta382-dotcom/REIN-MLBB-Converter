#!/usr/bin/env python3
"""Regression tests for the UnityFS readability preflight."""
from __future__ import annotations

import ast
import importlib.util
import io
import struct
import tempfile
from pathlib import Path
from types import SimpleNamespace

BRIDGE = Path(__file__).resolve().parents[1] / "python" / "converter_bridge.py"
spec = importlib.util.spec_from_file_location("rein_converter_bridge_preflight_test", BRIDGE)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
validate = module._validate_unity_bundle_readability


class FakeUnityPy:
    def __init__(self, broken=()):
        self.broken = set(broken)
        self.calls = []

    def load(self, path):
        self.calls.append(path)
        if Path(path).name in self.broken:
            raise EOFError("Expected to read 2384 bytes, but only read 2184 bytes")
        return SimpleNamespace(objects=[object(), object()])


def _unityfs_header(declared_size: int) -> bytes:
    return (
        b"UnityFS\x00"
        + struct.pack(">I", 6)
        + b"2019.4.0\x00"
        + b"revision\x00"
        + struct.pack(">Q", declared_size)
    )


def test_unityfs_declared_size_allows_trailing_bytes():
    header = _unityfs_header(0)
    actual_size = len(header) + 43
    declared = _unityfs_header(len(header))
    # The declared payload fits: additional trailing bytes are tolerated here
    # and remain subject to the subsequent full UnityPy readability preflight.
    module._validate_unityfs_declared_size(
        io.BytesIO(declared + b"\x00" * 43),
        actual_size,
        "Document/android/LoadResMgr_xxh_and.unity3d",
    )

    # Exact reported MLBB companion case: 1,823 bytes declared, 1,866 present.
    # This size preflight must allow the 43 trailing bytes; UnityPy readability
    # validation later decides whether the declared bundle payload is parseable.
    reported_header = _unityfs_header(1823)
    reported_actual_size = 1866
    module._validate_unityfs_declared_size(
        io.BytesIO(reported_header + b"\x00" * (reported_actual_size - len(reported_header))),
        reported_actual_size,
        "Document/android/LoadResMgr_xxh_and.unity3d",
    )

    # Exact-size bundles remain valid.
    exact = _unityfs_header(len(_unityfs_header(0)))
    module._validate_unityfs_declared_size(
        io.BytesIO(exact), len(exact), "exact.unity3d"
    )

    # A header that requires more bytes than exist is still rejected.
    truncated = _unityfs_header(len(header) + 1)
    try:
        module._validate_unityfs_declared_size(
            io.BytesIO(truncated), len(truncated) - 1, "truncated.unity3d"
        )
    except ValueError as exc:
        assert "Truncated UnityFS bundle" in str(exc)
    else:
        raise AssertionError("A genuinely truncated UnityFS bundle must fail")



def _single_cab_raw_unityfs(payload_size=2072, block_overstatement=232, node_size=None):
    """Build a front-metadata, one-block raw UnityFS with a CAB-size proof."""
    node_size = payload_size if node_size is None else node_size
    payload = (
        struct.pack(">IIIII", 64, node_size, 22, 128, 1)
        + bytes(max(0, payload_size - 20))
    )
    info = (
        bytes(16)
        + struct.pack(">I", 1)
        + struct.pack(">IIH", payload_size + block_overstatement,
                      payload_size + block_overstatement, 0)
        + struct.pack(">I", 1)
        + struct.pack(">QQI", 0, node_size, 0)
        + b"CAB-" + b"a" * 32 + b"\x00"
    )
    before_size = (
        b"UnityFS\x00" + struct.pack(">I", 6)
        + b"2019.4.0f1\x00" + b"2022.3.0f1\x00"
    )
    info_header = struct.pack(">III", len(info), len(info), 0x40)
    declared_size = len(before_size) + 8 + len(info_header) + len(info) + len(payload)
    return before_size + struct.pack(">Q", declared_size) + info_header + info + payload


def test_safe_232_byte_raw_block_metadata_repair():
    with tempfile.TemporaryDirectory(prefix="rein_skin_archive_") as temporary:
        stage = Path(temporary) / "expanded_skin_tree" / "Android" / "hpy"
        stage.mkdir(parents=True)
        bundle = stage / "hero_moshushi_skin.unity3d"
        original = _single_cab_raw_unityfs()
        bundle.write_bytes(original)

        # Exercise the same directory preflight used immediately before conversion.
        result = module._preflight_ios_input(stage.parents[1], Path(temporary) / "logs")
        assert result["unityBundles"] == 1
        repaired = bundle.read_bytes()
        before_size_length = len(
            b"UnityFS\x00" + struct.pack(">I", 6)
            + b"2019.4.0f1\x00" + b"2022.3.0f1\x00"
        )
        info_offset = before_size_length + 8 + 12
        assert struct.unpack_from(">II", repaired, info_offset + 20) == (2072, 2072)
        # Only the two redundant block-table lengths may change.
        assert repaired[:info_offset + 20] == original[:info_offset + 20]
        assert repaired[info_offset + 28:] == original[info_offset + 28:]

        # If the CAB itself claims bytes that are not physically present, do not
        # repair the block table or silently truncate the source bundle.
        truncated = stage / "truncated.unity3d"
        truncated_original = _single_cab_raw_unityfs(node_size=2304)
        truncated.write_bytes(truncated_original)
        assert module._normalize_unityfs_raw_block_metadata(truncated) is False
        assert truncated.read_bytes() == truncated_original

def test_normal_conversion_defers_duplicate_unitypy_parse():
    source = BRIDGE.read_text(encoding="utf-8")
    tree = ast.parse(source, filename=str(BRIDGE))
    conversion = next(
        node for node in tree.body
        if isinstance(node, ast.FunctionDef) and node.name == "run_conversion"
    )

    calls = set()
    for node in ast.walk(conversion):
        if not isinstance(node, ast.Call):
            continue
        if isinstance(node.func, ast.Name):
            calls.add(node.func.id)
        elif isinstance(node.func, ast.Attribute):
            calls.add(ast.unparse(node.func))

    assert "_preflight_ios_input" not in calls, (
        "Normal conversion must not run a separate input inventory/header scan."
    )
    assert "_stage_without_empty_unity_companions" not in calls, (
        "Normal conversion must not recursively enumerate the input folder before conversion."
    )
    assert "_validate_unity_bundle_readability" not in calls
    assert "_zip_has_nested_archives" not in calls, (
        "Normal conversion must not scan ZIP entries to detect nested archives."
    )
    assert "_expand_nested_skin_archives" not in calls, (
        "Normal conversion must not stage or recursively expand nested ZIP archives."
    )
    assert "converter.convert" in calls
    assert "ZIP pre-scan disabled: selected package passed directly to one-pass extraction." in source
    assert "PROGRESS 3%: Input accepted; one-pass extraction starts in converter." in source

    # The optional structural preflight helper remains available to diagnostics/tests,
    # but it is no longer called by the normal conversion path.
    preflight = next(
        node for node in tree.body
        if isinstance(node, ast.FunctionDef) and node.name == "_preflight_ios_input"
    )
    preflight_calls = {
        node.func.id for node in ast.walk(preflight)
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name)
    }
    assert "_normalize_unityfs_raw_block_metadata" in preflight_calls


def main():
    test_unityfs_declared_size_allows_trailing_bytes()
    test_safe_232_byte_raw_block_metadata_repair()
    test_normal_conversion_defers_duplicate_unitypy_parse()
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
    print("UNITY BUNDLE READABILITY PREFLIGHT TESTS PASSED")


if __name__ == "__main__":
    main()
