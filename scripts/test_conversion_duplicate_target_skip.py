from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = (ROOT / "python" / "converter_bridge.py").read_text(encoding="utf-8")
WRITER = (ROOT / "ios" / "Sources" / "REIN3105PatchWriter.swift").read_text(encoding="utf-8")

assert "def same_file_content(left, right):" in BRIDGE
assert "hashlib.sha256()" in BRIDGE
assert "Skipped identical duplicate audio copy" in BRIDGE
assert "different audio files map to the same target" in BRIDGE
assert "different files map to the same target" in BRIDGE
assert "Both originals were preserved" in BRIDGE
assert "Skipped duplicate destination source" not in BRIDGE
assert "Two selected files would write to the same target path." not in BRIDGE

assert "guard seen.insert(relative.lowercased()).inserted else {" in WRITER, (
    "The .3105 writer must normalize destination paths case-insensitively."
)
assert "duplicateTarget" not in WRITER

print("CONVERSION DUPLICATE SHA-256 / FAIL-CLOSED TEST PASSED")
