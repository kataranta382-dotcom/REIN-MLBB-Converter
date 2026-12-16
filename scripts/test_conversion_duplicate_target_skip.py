from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = (ROOT / "python" / "converter_bridge.py").read_text(encoding="utf-8")
WRITER = (ROOT / "ios" / "Sources" / "REIN3105PatchWriter.swift").read_text(encoding="utf-8")

assert "Skipped duplicate audio source" in BRIDGE, (
    "Audio destination collisions must skip the later source and preserve the first copy."
)
assert "Skipped duplicate destination source" in BRIDGE, (
    "General destination collisions must skip the later source and preserve the first copy."
)
assert "Two selected files would write to the same target path." not in BRIDGE, (
    "The converter must not abort on an ordinary duplicate destination."
)
assert "guard seen.insert(relative.lowercased()).inserted else {" in WRITER, (
    "The .3105 writer must skip later files that normalize to an already-used target path."
)
assert "duplicateTarget" not in WRITER, (
    "The .3105 writer must not surface duplicate target paths as a fatal error."
)

print("CONVERSION DUPLICATE TARGET SKIP TEST PASSED")
