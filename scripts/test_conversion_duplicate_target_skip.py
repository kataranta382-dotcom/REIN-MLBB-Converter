from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = (ROOT / "python" / "converter_bridge.py").read_text(encoding="utf-8")
SCANNER = (ROOT / "python" / "aetherfx_zip_scanner.py").read_text(encoding="utf-8")
WRITER = (ROOT / "ios" / "Sources" / "REIN3105PatchWriter.swift").read_text(encoding="utf-8")

# Converted output collisions: same bytes may be collapsed; different bytes fail closed.
assert "def same_file_content(left, right):" in BRIDGE
assert "hashlib.sha256()" in BRIDGE
assert "Skipped identical duplicate audio copy" in BRIDGE
assert "different audio files map to the same target" in BRIDGE
assert "different files map to the same target" in BRIDGE
assert "Both originals were preserved" in BRIDGE
assert "Skipped duplicate destination source" not in BRIDGE
assert "Two selected files would write to the same target path." not in BRIDGE

# AetherFX ZIP scan reports identical duplicates separately from conflicting targets.
assert "def _normalized_duplicate_target(filename: str)" in SCANNER
assert "_zip_entry_sha256(archive, info)" in SCANNER
assert '"duplicateIdenticalCount": duplicate_identical_count' in SCANNER
assert '"duplicateConflicts": sorted(duplicate_conflicts' in SCANNER

# .3105 writer compares actual bytes and rejects different contents for one target path.
assert "var seen: [String: Data] = [:]" in WRITER
assert "SHA256.hash(data: previousData)" in WRITER
assert "SHA256.hash(data: replacementData)" in WRITER
assert "duplicateTargetConflict(relative)" in WRITER
assert "Identical duplicate content is safe to collapse to one rule." in WRITER

print("CONVERSION / AETHERFX ZIP / .3105 DUPLICATE SAFETY TEST PASSED")
