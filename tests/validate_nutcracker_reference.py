from __future__ import annotations

import argparse
import tempfile
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

import UnityPy

from converter_bridge import apply_skin_scale


def extract_document(archive_path: Path, destination: Path) -> Path:
    with zipfile.ZipFile(archive_path) as archive:
        matches = [
            item for item in archive.infolist()
            if not item.is_dir() and Path(item.filename).name.lower() == "document.unity3d"
        ]
        if len(matches) != 1:
            raise AssertionError(
                f"{archive_path.name}: expected exactly one Document.unity3d, found "
                f"archive entries: {[item.filename for item in archive.infolist()[:100]]}"
            )
        destination.write_bytes(archive.read(matches[0]))
    return destination


def read_battle_config(bundle_path: Path) -> tuple[str, str]:
    env = UnityPy.load(str(bundle_path))
    matches = []
    for obj in env.objects:
        if obj.type.name != "TextAsset":
            continue
        data = obj.read()
        name = str(getattr(data, "m_Name", ""))
        script = getattr(data, "m_Script", "")
        if isinstance(script, bytes):
            script = script.decode("utf-8-sig")
        if "battlesystemconfig" in name.lower():
            matches.append((name, str(script)))
    if len(matches) != 1:
        raise AssertionError(
            f"{bundle_path.name}: expected one BattleSystemConfig TextAsset, found {len(matches)}"
        )
    return matches[0]


def scale_for(xml_text: str, skin_id: int) -> float | None:
    root = ET.fromstring(xml_text)
    values = [
        float(node.attrib["fScale"])
        for node in root.iter()
        if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
        and node.attrib.get("iSkinID") == str(skin_id)
        and "fScale" in node.attrib
    ]
    if len(values) > 1:
        raise AssertionError(f"Duplicate SSkinScale entries for skin {skin_id}: {values}")
    return values[0] if values else None


def verify_saved_bundle(path: Path, skin_id: int, percent: int) -> None:
    _, xml_text = read_battle_config(path)
    actual = scale_for(xml_text, skin_id)
    expected = percent / 100.0
    if actual is None or abs(actual - expected) > 1e-6:
        raise AssertionError(
            f"Serialized bundle verification failed for skin {skin_id}: "
            f"expected {expected}, got {actual}"
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--original-zip", required=True, type=Path)
    parser.add_argument("--modified-zip", required=True, type=Path)
    args = parser.parse_args()

    with tempfile.TemporaryDirectory(prefix="rein-nutcracker-reference-") as temp:
        root = Path(temp)
        original = extract_document(args.original_zip, root / "original_Document.unity3d")
        modified = extract_document(args.modified_zip, root / "modified_Document.unity3d")

        _, original_xml = read_battle_config(original)
        _, modified_xml = read_battle_config(modified)
        original_value = scale_for(original_xml, 2261)
        modified_value = scale_for(modified_xml, 2261)

        if original_value == 2.56:
            raise AssertionError("Original reference unexpectedly already contains Skin ID 2261 at 2.56")
        if modified_value is None or abs(modified_value - 2.56) > 1e-6:
            raise AssertionError(
                f"Modified reference mismatch: expected Skin ID 2261 at 2.56, got {modified_value}"
            )

        output_256 = root / "out-256"
        result_256 = apply_skin_scale(str(original), str(output_256), 2261, 256)
        verify_saved_bundle(Path(__import__("json").loads(result_256)["output"]), 2261, 256)

        output_70 = root / "out-70"
        result_70 = apply_skin_scale(str(original), str(output_70), 2261, 70)
        verify_saved_bundle(Path(__import__("json").loads(result_70)["output"]), 2261, 70)

        print("PASS: original and modified NutCracker references inspected")
        print(f"PASS: modified reference has Skin ID 2261 fScale={modified_value}")
        print("PASS: REIN serialized and reopened Document.unity3d at 256%")
        print("PASS: REIN serialized and reopened Document.unity3d at 70%")


if __name__ == "__main__":
    main()
