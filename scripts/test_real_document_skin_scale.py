#!/usr/bin/env python3
"""Exercise the iOS SSkinScale batch writer against the real bundled MLBB Document."""
from __future__ import annotations

import base64
import json
import sys
import struct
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
from aetherfx_mlbb_tables import (  # noqa: E402
    probe_hero_costume_row_clone_in_document,
    clone_indexed_table_033_row,
    parse_indexed_table_033,
    read_mlbb_payload,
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



def verify_real_document_indexed_tables(source: Path) -> None:
    """Verify HeroCostume's indexed row codec and adjacent production triggers."""
    with source.open("rb") as stream:
        entries, payload_start, file_size = _read_mlbb_document_directory(stream)
        assert file_size == source.stat().st_size
        by_name = {item["name"]: item for item in entries}
        assert "HeroCostume.bytes" in by_name
        costume_entry = by_name["HeroCostume.bytes"]
        stream.seek(payload_start + costume_entry["offset"])
        costume_bytes = stream.read(costume_entry["size"])
        assert len(costume_bytes) == costume_entry["size"]

        table_payloads = {}
        for name in (
            "NextTrigger.bytes",
            "PerformanceTrigger.bytes",
            "SeasonRotationTrigger.bytes",
            "HeroModelSplit.bytes",
            "BattleSystemConfig.xml",
        ):
            item = by_name.get(name)
            if item is None:
                continue
            stream.seek(payload_start + item["offset"])
            table_payloads[name] = stream.read(item["size"])
            assert len(table_payloads[name]) == item["size"]

    parsed = parse_indexed_table_033(costume_bytes)
    rows_by_key = {row.key: row.payload for row in parsed.rows}
    assert parsed.column_count == 97
    assert len(parsed.rows) == 1739
    assert 1011 in rows_by_key
    assert 987654321 not in rows_by_key

    cloned_table = clone_indexed_table_033_row(costume_bytes, 1011, 987654321)
    cloned = parse_indexed_table_033(cloned_table)
    cloned_by_key = {row.key: row.payload for row in cloned.rows}
    assert len(cloned.rows) == 1740
    assert cloned_by_key[1011] == rows_by_key[1011]
    assert cloned_by_key[987654321] == rows_by_key[1011]
    for key, payload in rows_by_key.items():
        assert cloned_by_key[key] == payload, f"Existing HeroCostume row {key} changed."

    # Exercise the complete production Document wrapper too. The MLBB container
    # is rebuilt from a private in-memory copy, and all unrelated table payloads
    # must remain byte-for-byte identical.
    original_document = source.read_bytes()
    patched_document = probe_hero_costume_row_clone_in_document(
        original_document, source_id=1011, target_id=987654321
    )
    patched_costume = parse_indexed_table_033(
        read_mlbb_payload(patched_document, "HeroCostume.bytes")
    )
    assert patched_costume == cloned
    for name, payload in table_payloads.items():
        assert read_mlbb_payload(patched_document, name) == payload, (
            f"Unrelated production Document entry changed: {name}"
        )

    # The built-in Document has three related trigger tables, not the separate
    # BattleConfig/Trigger.bytes table found in Android skin archives.
    trigger_headers = {}
    for name, expected_flag, expected_rows in (
        ("NextTrigger.bytes", 0x31, 442),
        ("PerformanceTrigger.bytes", 0x33, 676),
        ("SeasonRotationTrigger.bytes", 0x31, 498),
    ):
        payload = table_payloads[name]
        assert payload.startswith(b"$mulonggame_table_1\x00")
        flag = payload[20]
        row_count, column_count = struct.unpack_from("<II", payload, 21)
        assert flag == expected_flag
        assert row_count == expected_rows
        assert column_count == 27
        trigger_headers[name] = (flag, row_count, column_count)
        if flag == 0x33:
            indexed = parse_indexed_table_033(payload)
            assert len(indexed.rows) == row_count

    print(
        "REAL DOCUMENT HERO COSTUME INDEXED STRUCTURAL PROBE PASSED: "
        f"{len(parsed.rows)} source rows, {parsed.column_count} columns; "
        "opaque row clone mechanics only; all existing rows and unrelated Document entries preserved. "
        "97 field values/internal references were not decoded; output is not deployment-ready."
    )
    print(
        "BUILT-IN DOCUMENT TRIGGER INVENTORY: "
        + ", ".join(
            f"{name}=flag 0x{flag:02x}/{count} rows/{columns} cols"
            for name, (flag, count, columns) in trigger_headers.items()
        )
        + "; BattleConfig/Trigger.bytes is not inside this Document."
    )


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: test_real_document_skin_scale.py /path/to/Document.unity3d")
    source = Path(sys.argv[1])
    assert source.is_file() and source.stat().st_size > 30_000_000, (
        "Expected the real 36 MB bundled Document.unity3d."
    )
    with source.open("rb") as stream:
        assert stream.read(4) == b"MLBB", "The bundled Document must use the MLBB container."
    verify_real_document_indexed_tables(source)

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
    assert original_last_skin_line == 3921, (
        f"Expected the final existing SSkinScale on physical line 3921; "
        f"found {original_last_skin_line}."
    )
    assert original_first_transform_line == 3924, (
        f"Expected the first STransformationScale on physical line 3924; "
        f"found {original_first_transform_line}."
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
        assert insertion_line == original_last_skin_line == 3921, (
            "Expected new SSkinScale entries to append to the final existing "
            f"scale line 3921; found line {insertion_line}."
        )
        transformation_lines = [
            index + 1 for index, line in enumerate(output_lines)
            if "<STransformationScale" in line
        ]
        assert transformation_lines and min(transformation_lines) == original_first_transform_line == 3924, (
            "Appending Skin IDs must not shift the existing transformation block; "
            f"found {transformation_lines[:3]}."
        )
        print(
            "SSkinScale placement verified: five new IDs appended on existing "
            "physical line 3921; blank lines retained; STransformationScale remains on line 3924."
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
