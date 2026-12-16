#!/usr/bin/env python3
"""Regression tests for MLBB-container-aware AetherFX ZIP preflight."""
from __future__ import annotations

import struct
import sys
import tempfile
import warnings
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from aetherfx_zip_scanner import scan_aetherfx_archive  # noqa: E402


def varint(value: int) -> bytes:
    out = bytearray()
    while value >= 0x80:
        out.append((value & 0x7F) | 0x80)
        value >>= 7
    out.append(value)
    return bytes(out)


def make_table(rows=None) -> bytes:
    out = bytearray(b"$mulonggame_table_1\x000")
    rows = rows or (
        (2271, "hero_Lukas_shou_skin_high_add"),
        (2273, "hero_Lukas_jiuwei_skin02_high_add"),
    )
    out.extend(struct.pack("<II", len(rows), 3))
    for skin_id, model in rows:
        encoded = model.encode("utf-8")
        out.extend(struct.pack("<II", skin_id, 0))
        out.extend(varint(len(encoded)))
        out.extend(encoded)
    return bytes(out)



def make_indexed_table_033() -> bytes:
    """Minimal indexed HeroCostume-shaped fixture using the production envelope."""
    rows = [(1011, b"opaque-HeroCostume-row")]
    out = bytearray(
        b"$mulonggame_table_1\x00"
        + b"\x33"
        + struct.pack("<II", 1, 97)
        + b"\x00" * 33
    )
    index = []
    for key, payload in rows:
        index.append((key, len(out) - 29))
        out.extend(payload)
    footer_offset = len(out)
    struct.pack_into("<I", out, 29, footer_offset)
    out.extend(struct.pack("<II", 8, 1))
    for key, offset in index:
        out.extend(struct.pack("<II", key, offset))
    return bytes(out)


def make_container(table: bytes | None = None) -> bytes:
    payloads = {
        "HeroModelSplit.bytes": table or make_table(),
        "HeroCostume.bytes": make_indexed_table_033(),
        "Trigger.bytes": b"trigger-table-fixture",
        "Trigger_extra_1.bytes": b"trigger-extra-fixture",
        "BattleSystemConfig.xml": b"encoded-config-fixture",
    }
    names = list(payloads)
    directory = bytearray(b"MLBB" + struct.pack("<I", len(names)))
    offset = 0
    for name in names:
        encoded = name.encode("utf-8")
        payload = payloads[name]
        directory.extend(struct.pack("<I", len(encoded)))
        directory.extend(encoded)
        directory.extend(struct.pack("<II", len(payload), offset))
        offset += len(payload)
    return bytes(directory) + b"".join(payloads[name] for name in names)


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="aetherfx-zip-preflight-") as temp:
        root = Path(temp)
        valid_zip = root / "lukas-reference.zip"
        with zipfile.ZipFile(valid_zip, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(
                "com.mobile.legends/files/dragon2017/assets/Document/android/Document.unity3d",
                make_container(),
            )
            archive.writestr("Art/android/h/hero_Lukas.unity3d", b"UnityFS\x00not-parsed")
            archive.writestr("Art/android/h/hero_Lukas_shou_skin_high_add.unity3d", b"UnityFS\x00model")
            archive.writestr("Art/android/h/hero_Lukas_jiuwei_skin02_high_add.unity3d", b"UnityFS\x00target")
            archive.writestr("readme.txt", "Lukas sample package; no AetherFX SID metadata.")

        result = scan_aetherfx_archive(str(valid_zip))
        assert result["ok"] is True
        assert result["mlbbContainersInspected"] == 1
        assert result["conversionReady"] is False
        assert result["heroID"] is None
        assert result["skinID"] is None
        assert result["defSid"] is None
        assert result["replaceSid"] is None
        assert result["detectionSource"] == "mlbb_container_structure_only"
        summary = "\n".join(result["containerSummaries"])
        assert "HeroModelSplit 2 rows" in summary
        assert "2273=hero_Lukas_jiuwei_skin02_high_add" in summary
        assert "HeroCostume indexed 0x33 table: 1 rows/97 columns" in summary
        assert "opaque row clone codec verified; field values not decoded" in summary
        assert "Trigger present; 1 Trigger_extra tables (O1Il writer not enabled)" in summary
        assert "exact model bundle filenames matched 2/2" in summary

        # Identical duplicates at one normalized target path are reported but safe.
        identical_zip = root / "identical-duplicate.zip"
        metadata = b'{"heroID":103,"skinID":1035}'
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(identical_zip, "w") as archive:
                archive.writestr("manifest.json", metadata)
                archive.writestr("manifest.json", metadata)
        identical = scan_aetherfx_archive(str(identical_zip))
        assert identical["duplicateIdenticalCount"] == 1
        assert identical["duplicateConflicts"] == []

        # Different bytes at the same path must be reported as a conflict.
        conflict_zip = root / "conflicting-duplicate.zip"
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(conflict_zip, "w") as archive:
                archive.writestr("manifest.json", b'{"heroID":103,"skinID":1035,"revision":"one"}')
                archive.writestr("manifest.json", b'{"heroID":103,"skinID":1035,"revision":"two"}')
        conflict = scan_aetherfx_archive(str(conflict_zip))
        assert conflict["duplicateIdenticalCount"] == 0
        assert conflict["duplicateConflicts"] == ["manifest.json"]

        # Case-only path differences are the same iOS target path.
        case_conflict_zip = root / "case-conflicting-duplicate.zip"
        with zipfile.ZipFile(case_conflict_zip, "w") as archive:
            archive.writestr("manifest.json", metadata)
            archive.writestr("Art/iOS/hero.unity3d", b"first-payload")
            archive.writestr("art/ios/HERO.UNITY3D", b"different-payload")
        case_conflict = scan_aetherfx_archive(str(case_conflict_zip))
        assert case_conflict["duplicateConflicts"] == [
            "Art/iOS/hero.unity3d", "art/ios/HERO.UNITY3D"
        ]

        # Android and iOS source trees that route to one iOS destination
        # must be reported as the same target before any conversion begins.
        platform_conflict_zip = root / "platform-alias-conflict.zip"
        with zipfile.ZipFile(platform_conflict_zip, "w") as archive:
            archive.writestr("manifest.json", metadata)
            archive.writestr("Art/android/h/hero_103_1035.unity3d", b"android-payload")
            archive.writestr(
                "Documents/dragon2017/assets/Art/ios/h/hero_103_1035.unity3d",
                b"ios-payload",
            )
        platform_conflict = scan_aetherfx_archive(str(platform_conflict_zip))
        assert platform_conflict["duplicateConflicts"] == [
            "Art/android/h/hero_103_1035.unity3d",
            "Documents/dragon2017/assets/Art/ios/h/hero_103_1035.unity3d",
        ]

        # Document.unity3d has one explicit, user-protective priority rule:
        # the top-level edited Android script copy outranks the Assets copy.
        document_priority_zip = root / "document-priority.zip"
        with zipfile.ZipFile(document_priority_zip, "w") as archive:
            archive.writestr("manifest.json", metadata)
            archive.writestr(
                "Documents/dragon2017/assets/Document/ios/Document.unity3d",
                b"stale-ios-document",
            )
            archive.writestr(
                "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d",
                b"edited-android-document",
            )
        document_priority = scan_aetherfx_archive(str(document_priority_zip))
        assert document_priority["duplicateConflicts"] == []

        # Different Document bundles at equal source priority remain conflicts.
        document_equal_priority_zip = root / "document-equal-priority.zip"
        with zipfile.ZipFile(document_equal_priority_zip, "w") as archive:
            archive.writestr("manifest.json", metadata)
            archive.writestr(
                "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d",
                b"first-edited-document",
            )
            archive.writestr(
                "Documents/dragon2017/Document/android/Document.unity3d",
                b"second-edited-document",
            )
        document_equal_priority = scan_aetherfx_archive(str(document_equal_priority_zip))
        assert document_equal_priority["duplicateConflicts"] == [
            "Documents/dragon2017/Document/android/Document.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d",
        ]

        # A differently named UnityFS asset is not proof that the model is
        # missing: the scanner checks exact filenames only and does not inspect
        # UnityFS contents or trace modified Document aliases.
        unmatched_zip = root / "lukas-unmatched-model-name.zip"
        with zipfile.ZipFile(unmatched_zip, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(
                "com.mobile.legends/files/dragon2017/assets/Document/android/Document.unity3d",
                make_container(),
            )
            archive.writestr("Art/android/h/hero_Lukas_shou_skin_high_add.unity3d", b"UnityFS\x00model")
            archive.writestr("Art/android/h/hero_Lukas_jiuwei_skin02_alias.unity3d", b"UnityFS\x00different-name")
        unmatched = scan_aetherfx_archive(str(unmatched_zip))
        unmatched_summary = "\n".join(unmatched["containerSummaries"])
        assert "no exact model bundle filename match:" in unmatched_summary
        assert "2273=hero_Lukas_jiuwei_skin02_high_add.unity3d" in unmatched_summary
        assert "UnityFS contents not inspected" in unmatched_summary
        assert unmatched["conversionReady"] is False

        # A first-skin table token may use "@i" while its asset filename
        # uses "01". Report this as a possible alias, not an exact/verified match.
        alias_zip = root / "lukas-alias-candidate.zip"
        alias_table = make_table([(2272, "hero_Lukas_shou_skin@i_high_add")])
        with zipfile.ZipFile(alias_zip, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("Document/android/Document.unity3d", make_container(alias_table))
            archive.writestr(
                "Art/android/models/hero_Lukas_shou_skin01_high_add.unity3d",
                b"UnityFS\x00alias-candidate",
            )
        alias_result = scan_aetherfx_archive(str(alias_zip))
        alias_summary = "\n".join(alias_result["containerSummaries"])
        assert "exact model bundle filenames matched 0/1" in alias_summary
        assert "possible filename alias candidates (not verified): 2272=hero_lukas_shou_skin01_high_add.unity3d" in alias_summary
        assert "not counted as exact matches" in alias_summary
        assert "UnityFS contents not inspected" in alias_summary

        metadata_only_zip = root / "unrecognized.zip"
        with zipfile.ZipFile(metadata_only_zip, "w") as archive:
            archive.writestr("Art/android/h/hero_Lukas.unity3d", b"UnityFS\x00not-parsed")
            archive.writestr("readme.txt", "No explicit IDs and no MLBB container.")

        try:
            scan_aetherfx_archive(str(metadata_only_zip))
        except ValueError as exc:
            assert "no valid MLBB container" in str(exc)
        else:
            raise AssertionError("A random UnityFS file must not count as a valid MLBB table fixture.")

    print("AETHERFX ZIP SCANNER TESTS PASSED")
    print("MLBB wrapper inspection is accepted as preflight only; no missing IDs are guessed and conversion stays disabled.")


if __name__ == "__main__":
    main()
