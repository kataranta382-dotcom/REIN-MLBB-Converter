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
    assert parsed.rows, "The production HeroCostume indexed table must contain at least one row."
    source_id = 1011 if 1011 in rows_by_key else parsed.rows[0].key
    target_id = 0xFFFFFFFF
    while target_id in rows_by_key or target_id == source_id:
        target_id -= 1
    assert target_id > 0
    cloned_table = clone_indexed_table_033_row(costume_bytes, source_id, target_id)
    cloned = parse_indexed_table_033(cloned_table)
    cloned_by_key = {row.key: row.payload for row in cloned.rows}
    assert len(cloned.rows) == len(parsed.rows) + 1
    assert cloned_by_key[source_id] == rows_by_key[source_id]
    assert cloned_by_key[target_id] == rows_by_key[source_id]
    for key, payload in rows_by_key.items():
        assert cloned_by_key[key] == payload, f"Existing HeroCostume row {key} changed."

    # Exercise the complete production Document wrapper too. The MLBB container
    # is rebuilt from a private in-memory copy, and all unrelated table payloads
    # must remain byte-for-byte identical.
    original_document = source.read_bytes()
    patched_document = probe_hero_costume_row_clone_in_document(
        original_document, source_id=source_id, target_id=target_id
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
    for name, expected_flag in (
        ("NextTrigger.bytes", 0x31),
        ("PerformanceTrigger.bytes", 0x33),
        ("SeasonRotationTrigger.bytes", 0x31),
    ):
        payload = table_payloads.get(name)
        assert payload is not None, f"Production Document is missing {name}."
        assert payload.startswith(b"$mulonggame_table_1\x00")
        assert len(payload) >= 29, f"Production trigger table {name} is truncated."
        flag = payload[20]
        row_count, column_count = struct.unpack_from("<II", payload, 21)
        assert flag == expected_flag
        assert row_count > 0, f"Production trigger table {name} has no rows."
        assert column_count > 0, f"Production trigger table {name} has no columns."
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
    assert original_last_skin_line < original_first_transform_line, (
        "The production Document must place SSkinScale before STransformationScale."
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
    original_scale_attributes_by_id = {}
    for node in original_scales:
        skin_id = node.attrib.get("iSkinID", "").strip()
        original_scale_attributes_by_id.setdefault(skin_id, []).append(dict(node.attrib))
    pre_existing_duplicate_ids = {
        skin_id for skin_id, records in original_scale_attributes_by_id.items()
        if skin_id and len(records) > 1
    }
    existing_skin_ids = set(original_scale_attributes_by_id)
    test_skin_ids = []
    candidate_skin_id = 0xF0000001
    while len(test_skin_ids) < 5:
        if str(candidate_skin_id) not in existing_skin_ids:
            test_skin_ids.append(candidate_skin_id)
        candidate_skin_id += 1
        if candidate_skin_id > 0xFFFFFFFF:
            raise AssertionError("Could not allocate five unused regression Skin IDs.")
    batch = [
        {"skinID": test_skin_ids[0], "percent": 70, "name": "REIN regression A"},
        {"skinID": test_skin_ids[1], "percent": 85, "name": "REIN regression B"},
        {"skinID": test_skin_ids[2], "percent": 125, "name": "REIN regression C"},
        {"skinID": test_skin_ids[3], "percent": 200, "name": "REIN regression D"},
        {"skinID": test_skin_ids[4], "percent": 500, "name": "REIN regression E"},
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
        reported_duplicates = set(map(str, first["preExistingDuplicateIdsPreserved"]))
        assert reported_duplicates == pre_existing_duplicate_ids, (
            "The writer must report every pre-existing duplicate Skin ID from this Document."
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
        assert insertion_line == original_last_skin_line, (
            "Expected new SSkinScale entries to append to the final existing "
            f"scale line {original_last_skin_line}; found line {insertion_line}."
        )
        transformation_lines = [
            index + 1 for index, line in enumerate(output_lines)
            if "<STransformationScale" in line
        ]
        assert transformation_lines and min(transformation_lines) == original_first_transform_line, (
            "Appending Skin IDs must not shift the existing transformation block; "
            f"found {transformation_lines[:3]}."
        )
        print(
            "SSkinScale placement verified: five new IDs appended on the existing "
            f"final scale line {insertion_line}; blank lines retained; "
            f"STransformationScale remains on line {min(transformation_lines)}."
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
        output_scale_attributes_by_id = {}
        for node in skin_nodes:
            skin_id = node.attrib.get("iSkinID", "").strip()
            output_scale_attributes_by_id.setdefault(skin_id, []).append(dict(node.attrib))
        for skin_id, original_records in original_scale_attributes_by_id.items():
            assert output_id_counts[skin_id] == original_id_counts[skin_id], (
                f"Existing Skin ID {skin_id} count changed during Document save."
            )
            assert output_scale_attributes_by_id.get(skin_id, []) == original_records, (
                f"Existing SSkinScale records for Skin ID {skin_id} changed."
            )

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
        update = [{"skinID": test_skin_ids[0], "percent": 333, "name": "REIN regression A updated"}]
        second = json.loads(apply_skin_scale_batch_safe(
            str(output), str(output.parent), json.dumps(update)
        ))
        assert second["ok"] is True and second["verified"] is True
        assert Path(second["output"]) == output
        _, _, second_root, second_xml = read_config(Path(second["output"]))
        second_nodes = [
            node for node in second_root.iter()
            if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
            and node.attrib.get("iSkinID", "").strip() == str(test_skin_ids[0])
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
            test_skin_ids[0],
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
