#!/usr/bin/env python3
"""Regression tests for MLBB-container-aware AetherFX ZIP preflight."""
from __future__ import annotations

import struct
import sys
import tempfile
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


def make_table() -> bytes:
    out = bytearray(b"$mulonggame_table_1\x000")
    out.extend(struct.pack("<II", 2, 3))
    for skin_id, model in (
        (2271, "hero_Lukas_shou_skin_high_add"),
        (2273, "hero_Lukas_jiuwei_skin02_high_add"),
    ):
        encoded = model.encode("utf-8")
        out.extend(struct.pack("<II", skin_id, 0))
        out.extend(varint(len(encoded)))
        out.extend(encoded)
    return bytes(out)


def make_container() -> bytes:
    payloads = {
        "HeroModelSplit.bytes": make_table(),
        "HeroCostume.bytes": b"encrypted-and-dynamic-fixture",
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
        assert "HeroCostume present (masked/dynamic writer not enabled)" in summary
        assert "Trigger present; 1 Trigger_extra tables (O1Il writer not enabled)" in summary
        assert "exact model bundle filenames matched 2/2" in summary

        # A differently named UnityFS asset is not proof that the model is
        # missing: the scanner checks exact filenames only and does not inspect
        # UnityFS contents or trace modified Document aliases.
        unmatched_zip = root / "lukas-unmatched-model-name.zip"
        with zipfile.ZipFile(unmatched_zip, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(
                "com.mobile.legends/files/dragon2017/assets/Document/android/Document.unity3d",
                make_container(),
            )
            archive.writestr("Art/android/h/hero_Lukas_shou_skin_high_add.unity3d", b"UnityFS\\x00model")
            archive.writestr("Art/android/h/hero_Lukas_jiuwei_skin02_alias.unity3d", b"UnityFS\\x00different-name")
        unmatched = scan_aetherfx_archive(str(unmatched_zip))
        unmatched_summary = "\\n".join(unmatched["containerSummaries"])
        assert "no exact model bundle filename match:" in unmatched_summary
        assert "2273=hero_Lukas_jiuwei_skin02_high_add.unity3d" in unmatched_summary
        assert "UnityFS contents not inspected" in unmatched_summary
        assert unmatched["conversionReady"] is False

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
