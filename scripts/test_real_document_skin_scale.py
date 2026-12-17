#!/usr/bin/env python3
"""Exercise the iOS SSkinScale batch writer against the real bundled MLBB Document."""
from __future__ import annotations

import base64
import json
import sys
import tempfile
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from converter_bridge import (  # noqa: E402
    _read_mlbb_document_directory,
    apply_skin_scale_batch_safe,
    apply_skin_scale_to_selected_skin_zip,
)


def read_config(path: Path):
    with path.open("rb") as stream:
        entries, payload_start, file_size = _read_mlbb_document_directory(stream)
        matches = [item for item in entries if item["name"] == "BattleSystemConfig.xml"]
        assert len(matches) == 1, f"Expected exactly one BattleSystemConfig.xml, found {len(matches)}"
        item = matches[0]
        stream.seek(payload_start + item["offset"])
        encoded = stream.read(item["size"])
        assert len(encoded) == item["size"]
    xml = base64.b64decode(encoded, validate=True).decode("utf-8-sig")
    return entries, file_size, ET.fromstring(xml), xml


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: test_real_document_skin_scale.py /path/to/Document.unity3d")
    source = Path(sys.argv[1])
    assert source.is_file() and source.stat().st_size > 30_000_000, (
        "Expected the real 36 MB bundled Document.unity3d."
    )
    with source.open("rb") as stream:
        assert stream.read(4) == b"MLBB", "The bundled Document must use the MLBB container."

    original_entries, original_size, original_root, original_xml = read_config(source)
    original_xml_lines = original_xml.splitlines()
    original_skin_lines = [
        index + 1 for index, line in enumerate(original_xml_lines)
        if "<SSkinScale" in line
    ]
    original_transform_lines = [
        index + 1 for index, line in enumerate(original_xml_lines)
        if "<STransformationScale" in line
    ]
    assert original_skin_lines, "The production Document has no SSkinScale entries."
    assert original_transform_lines, "The production Document has no STransformationScale entries."
    original_last_skin_line = max(original_skin_lines)
    original_first_transform_line = min(original_transform_lines)
    assert original_last_skin_line == 4060, (
        f"Expected the final existing SSkinScale on physical line 4060; "
        f"found {original_last_skin_line}."
    )
    assert original_first_transform_line > original_last_skin_line, (
        "The STransformationScale block must remain after the SSkinScale block; "
        f"found first STransformationScale line {original_first_transform_line}."
    )
    original_transforms = [
        dict(node.attrib)
        for node in original_root.iter()
        if node.tag.rsplit("}", 1)[-1] == "STransformationScale"
    ]
    original_scales = [
        node for node in original_root.iter()
        if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
    ]
    duplicate_101511 = [
        node for node in original_scales
        if node.attrib.get("iSkinID", "").strip() == "101511"
    ]
    assert len(duplicate_101511) == 2, (
        "The pinned production Document fixture changed: expected the known duplicate 101511."
    )
    assert dict(duplicate_101511[0].attrib) == dict(duplicate_101511[1].attrib), (
        "The known duplicate 101511 entries conflict; do not silently discard either value."
    )

    batch = [
        {"skinID": 987654321, "percent": 70, "name": "REIN regression A"},
        {"skinID": 987654322, "percent": 85, "name": "REIN regression B"},
        {"skinID": 987654323, "percent": 125, "name": "REIN regression C"},
        {"skinID": 987654324, "percent": 200, "name": "REIN regression D"},
        {"skinID": 987654325, "percent": 500, "name": "REIN regression E"},
    ]

    with tempfile.TemporaryDirectory(prefix="rein-real-document-scale-") as temp:
        root = Path(temp)
        first = json.loads(apply_skin_scale_batch_safe(
            str(source), str(root / "first"), json.dumps(batch)
        ))
        assert first["ok"] is True and first["verified"] is True
        assert first["entryCount"] == len(batch)
        assert first["documentEntryCount"] == len(original_entries)
        assert first["preservedUntouchedEntries"] == len(original_entries) - 1
        assert first["originalBytes"] == original_size
        assert "101511" in first["preExistingDuplicateIdsPreserved"], (
            "The report must disclose the existing duplicate that was preserved."
        )

        output = Path(first["output"])
        assert output.is_file() and output.stat().st_size > 30_000_000
        output_entries, output_size, output_root, output_xml = read_config(output)
        assert len(output_entries) == len(original_entries)
        assert output_size == output.stat().st_size

        # The five newly-added Skin IDs must share one physical XML line.
        output_lines = output_xml.splitlines()
        inserted_lines = {}
        for item in batch:
            matching_lines = [
                index + 1 for index, line in enumerate(output_lines)
                if f'iSkinID="{item["skinID"]}"' in line
                or f"iSkinID='{item['skinID']}'" in line
            ]
            assert len(matching_lines) == 1, (
                f"Expected one physical line for new Skin ID {item['skinID']}; "
                f"found {matching_lines}"
            )
            inserted_lines[item["skinID"]] = matching_lines[0]
        unique_insert_lines = set(inserted_lines.values())
        assert len(unique_insert_lines) == 1, (
            f"New SSkinScale entries were split across lines: {inserted_lines}"
        )
        insertion_line = next(iter(unique_insert_lines))
        assert insertion_line == original_last_skin_line == 4060, (
            "Expected new SSkinScale entries to append to the final existing "
            f"scale line 4060; found line {insertion_line}."
        )
        transformation_lines = [
            index + 1 for index, line in enumerate(output_lines)
            if "<STransformationScale" in line
        ]
        assert transformation_lines and min(transformation_lines) == original_first_transform_line, (
            "Appending Skin IDs must not shift the existing transformation block; "
            f"expected line {original_first_transform_line}, found {transformation_lines[:3]}."
        )
        print(
            "SSkinScale placement verified: five new IDs appended on existing "
            f"physical line {original_last_skin_line}; blank lines retained; "
            f"STransformationScale remains on line {original_first_transform_line}."
        )

        output_transforms = [
            dict(node.attrib)
            for node in output_root.iter()
            if node.tag.rsplit("}", 1)[-1] == "STransformationScale"
        ]
        assert output_transforms == original_transforms, (
            "STransformationScale data changed during the real-document save."
        )

        skin_nodes = [
            node for node in output_root.iter()
            if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
        ]
        original_id_counts = Counter(
            node.attrib.get("iSkinID", "").strip() for node in original_scales
        )
        output_id_counts = Counter(
            node.attrib.get("iSkinID", "").strip() for node in skin_nodes
        )
        pre_existing_duplicates = {
            skin_id: count for skin_id, count in original_id_counts.items()
            if skin_id and count > 1
        }
        for skin_id, count in pre_existing_duplicates.items():
            assert output_id_counts[skin_id] == count, (
                f"Unrelated existing duplicate {skin_id} must be preserved unchanged."
            )
        assert output_id_counts["101511"] == 2

        for item in batch:
            skin_id = str(item["skinID"])
            assert output_id_counts[skin_id] == 1, (
                f"Newly written Skin ID {skin_id} must occur exactly once."
            )
            matches = [
                node for node in skin_nodes
                if node.attrib.get("iSkinID", "").strip() == skin_id
            ]
            actual = float(matches[0].attrib["fScale"])
            assert abs(actual - item["percent"] / 100.0) < 1e-6

        # Exercise a second Save against the prior output and ensure update-not-append semantics.
        update = [{"skinID": 987654321, "percent": 333, "name": "REIN regression A updated"}]
        second = json.loads(apply_skin_scale_batch_safe(
            str(output), str(output.parent), json.dumps(update)
        ))
        assert second["ok"] is True and second["verified"] is True
        assert Path(second["output"]) == output
        _, _, second_root, second_xml = read_config(Path(second["output"]))
        second_nodes = [
            node for node in second_root.iter()
            if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
            and node.attrib.get("iSkinID", "").strip() == "987654321"
        ]
        assert len(second_nodes) == 1
        assert abs(float(second_nodes[0].attrib["fScale"]) - 3.33) < 1e-6

        # Verify the selected-skin ZIP receives the same accumulated Document,
        # saved with the exact game filename and canonical lowercase assets path.
        source_skin_zip = root / "source-skin.zip"
        art_member = "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d"
        old_document_member = (
            "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/old_document.unity3d"
        )
        with zipfile.ZipFile(source_skin_zip, "w", compression=zipfile.ZIP_STORED) as archive:
            archive.writestr(art_member, b"preserved hero asset")
            archive.writestr(old_document_member, b"obsolete Document asset")

        packaged = json.loads(apply_skin_scale_to_selected_skin_zip(
            str(second["output"]),
            str(source_skin_zip),
            str(root / "packaged"),
            987654321,
            333,
        ))
        assert packaged["ok"] is True and packaged["verified"] is True
        expected_member = (
            "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
        )
        assert packaged["zipDocumentPath"] == expected_member
        accumulated = Path(packaged["documentPath"])
        assert accumulated.name == "Document.unity3d"
        assert accumulated.parent.name == "Accumulated"
        with zipfile.ZipFile(packaged["output"], "r") as archive:
            assert archive.testzip() is None
            names = archive.namelist()
            assert names.count(expected_member) == 1
            assert art_member in names
            assert old_document_member not in names
            info = archive.getinfo(expected_member)
            assert info.file_size == accumulated.stat().st_size
            packaged_hash = __import__("hashlib").sha256()
            with archive.open(expected_member, "r") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    packaged_hash.update(chunk)
            accumulated_hash = __import__("hashlib").sha256()
            with accumulated.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    accumulated_hash.update(chunk)
            assert packaged_hash.digest() == accumulated_hash.digest()

    print(
        "REAL DOCUMENT SSkinScale BATCH TEST PASSED: "
        f"{len(original_entries)} entries, {original_size} bytes, "
        f"{len(batch)} Skin IDs in one streaming repack, untouched assets verified."
    )


if __name__ == "__main__":
    main()
