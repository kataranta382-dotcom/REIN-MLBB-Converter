from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = (ROOT / "python" / "converter_bridge.py").read_text(encoding="utf-8")
APP = (ROOT / "ios" / "Sources" / "REINConverterApp.swift").read_text(encoding="utf-8")
WRITER = (ROOT / "ios" / "Sources" / "REIN3105PatchWriter.swift").read_text(encoding="utf-8")

MESSAGE = "Two selected files would write to the same target path."

assert BRIDGE.count(MESSAGE) >= 2, (
    "Generic asset collisions and audio destination collisions must report "
    "the explicit duplicate target-path error."
)
assert MESSAGE in WRITER, (
    "The 3105 writer must retain the same duplicate destination error wording."
)
assert '"Conversion Error"' in APP and "Text(errorMessage ??" in APP, (
    "The converter must surface the returned error in its Conversion Error alert."
)

print("CONVERSION DUPLICATE TARGET ERROR TEST PASSED")
