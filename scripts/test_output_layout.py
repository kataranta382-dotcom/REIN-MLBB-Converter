#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from converter_bridge import (
    _files_identical,
    _streams_identical,
    _write_fast_output_zip,
    _normalize_converted_output,
    _normalized_asset_relative_path,
    _output_stem,
)


class OutputLayoutTests(unittest.TestCase):
    def test_duplicate_file_comparison_is_streamed_in_bounded_chunks(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            left = root / "left.unity3d"
            right = root / "right.unity3d"
            payload = bytes(range(256)) * 64
            left.write_bytes(payload)
            right.write_bytes(payload)
            with patch.object(Path, "read_bytes", side_effect=AssertionError("whole-file read is forbidden")):
                self.assertTrue(_files_identical(left, right, chunk_size=31))
                right.write_bytes(payload + b"different")
                self.assertFalse(_files_identical(left, right, chunk_size=31))

    def test_generated_numeric_skin_source_prefix_is_removed_from_output_names(self):
        self.assertEqual(
            _output_stem("38292sk2929suyou basic to sasuke.zip"),
            "suyou basic to sasuke",
        )
        self.assertEqual(
            _output_stem("12345_Thamuz Elite to Vessel.unity3d"),
            "Thamuz Elite to Vessel",
        )
        self.assertEqual(
            _output_stem("Suyou Basic to Sasuke.zip"),
            "Suyou Basic to Sasuke",
        )

    def test_fast_output_zip_stores_unity_and_audio_and_deflates_small_config(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            unity_payload = (b"UnityFS\\x00" + bytes(range(256))) * 64
            bnk_payload = b"BKHD\\x00unchanged Wwise bank bytes"
            wem_payload = b"RIFF\\x00unchanged Wwise media bytes"
            config_payload = b"<BattleSystemConfig><Value>1</Value></BattleSystemConfig>"
            files = {
                "hero.unity3d": unity_payload,
                "voice.bnk": bnk_payload,
                "voice.wem": wem_payload,
                "BattleSystemConfig.xml": config_payload,
                "texture.png": b"\\x89PNG\\r\\n\\x1a\\n" + b"compressed-image-payload",
            }
            for name, payload in files.items():
                (root / name).write_bytes(payload)

            archive_path = root.parent / (root.name + "-fast-output.zip")
            try:
                _write_fast_output_zip(root, archive_path, validate=True)
                with zipfile.ZipFile(archive_path, "r") as archive:
                    self.assertIsNone(archive.testzip())
                    self.assertEqual(set(archive.namelist()), set(files))
                    self.assertEqual(archive.getinfo("hero.unity3d").compress_type, zipfile.ZIP_STORED)
                    self.assertEqual(archive.getinfo("voice.bnk").compress_type, zipfile.ZIP_STORED)
                    self.assertEqual(archive.getinfo("voice.wem").compress_type, zipfile.ZIP_STORED)
                    self.assertEqual(archive.getinfo("texture.png").compress_type, zipfile.ZIP_STORED)
                    self.assertEqual(archive.getinfo("BattleSystemConfig.xml").compress_type, zipfile.ZIP_DEFLATED)
                    for name, payload in files.items():
                        self.assertEqual(archive.read(name), payload, name)
            finally:
                archive_path.unlink(missing_ok=True)

    def test_fast_output_zip_rejects_empty_converted_tree(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "empty"
            root.mkdir()
            archive_path = root.parent / "empty.zip"
            with self.assertRaisesRegex(RuntimeError, "empty"):
                _write_fast_output_zip(root, archive_path, validate=True)
            self.assertFalse(archive_path.exists())

    def test_zip_member_matches_disk_file_without_loading_whole_document(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "Document.unity3d"
            archive_path = root / "result.zip"
            payload = bytes(range(256)) * 128
            source.write_bytes(payload)
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.write(source, "assets/Document/ios/Document.unity3d")
            with zipfile.ZipFile(archive_path, "r") as archive:
                with archive.open("assets/Document/ios/Document.unity3d") as zipped:
                    with source.open("rb") as disk:
                        self.assertTrue(_streams_identical(zipped, disk, chunk_size=37))

    def test_known_asset_paths_are_mapped_to_ios_documents_tree(self):
        cases = {
            "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/Audio/android/bgm.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/bgm.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/Audio-ios-BNK/Banks/voice.bnk":
                "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/Banks/voice.bnk",
            "com.mobile.legends/files/dragon2017/Assets/Audio/Audio-ios-BNK/Banks/voice.bnk":
                "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/Banks/voice.bnk",
            "com.mobile.legends/files/dragon2017/Assets/Audio/iOS/BNK/voice.bnk":
                "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/BNK/voice.bnk",
            "com.mobile.legends/files/dragon2017/Assets/ART/iOS/hero.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/Document/iOS/Document.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/UI/android/icon.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/UI/ios/icon.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/config.xml":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/config.xml",
            "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/source_document.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/source_document.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/BattleConfig.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/LoadResSplit_astc.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResSplit_astc.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/LoadResVar_astc.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResVar_astc.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/ResCheckConf.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/ResCheckConf.unity3d",
        }
        for source, expected in cases.items():
            with self.subTest(source=source):
                normalized = _normalized_asset_relative_path(Path(source)).as_posix()
                self.assertEqual(normalized, expected)
                self.assertNotIn("/Assets/", normalized)
                self.assertNotIn("/iOS/", normalized)
                self.assertNotIn("/IOS/", normalized)

    def test_directory_and_zip_have_identical_normalized_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            output.mkdir()
            source_files = {
                "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d": b"hero",
                "com.mobile.legends/files/dragon2017/Assets/Audio/android/bgm.unity3d": b"audio",
                "com.mobile.legends/files/dragon2017/Assets/UI/android/icon.unity3d": b"ui",
                "com.mobile.legends/files/dragon2017/Document/android/config.xml": b"document config",
                "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d": b"document bundle",
                "com.mobile.legends/files/dragon2017/Document/android/source_document.unity3d": b"other named companion",
                "com.mobile.legends/files/dragon2017/Document/android/BattleConfig.unity3d": b"battle config",
                "com.mobile.legends/files/dragon2017/Document/android/LoadResSplit_astc.unity3d": b"loadres split",
                "com.mobile.legends/files/dragon2017/Document/android/LoadResVar_astc.unity3d": b"loadres var",
                "com.mobile.legends/files/dragon2017/Document/android/ResCheckConf.unity3d": b"res check conf",
            }
            for relative, payload in source_files.items():
                target = output / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(payload)

            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                for item in output.rglob("*"):
                    if item.is_file():
                        archive.write(item, item.relative_to(output).as_posix())

            _normalize_converted_output(output, archive_path)
            expected = {
                "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/bgm.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/UI/ios/icon.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/config.xml",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/source_document.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResSplit_astc.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResVar_astc.unity3d",
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/ResCheckConf.unity3d",
            }
            tree_paths = {
                item.relative_to(output).as_posix()
                for item in output.rglob("*") if item.is_file()
            }
            with zipfile.ZipFile(archive_path) as archive:
                self.assertIsNone(archive.testzip())
                zip_paths = set(archive.namelist())
            self.assertEqual(tree_paths, expected)
            self.assertEqual(zip_paths, expected)

    def test_document_folder_is_not_created_when_no_document_files_exist(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            source = output / "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d"
            source.parent.mkdir(parents=True)
            source.write_bytes(b"hero")
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.write(source, source.relative_to(output).as_posix())

            _normalize_converted_output(output, archive_path)
            document = (
                output / "com.mobile.legends/Documents/dragon2017/assets/Document"
            )
            self.assertFalse(document.exists())
            with zipfile.ZipFile(archive_path) as archive:
                self.assertFalse(any("/Document/" in name for name in archive.namelist()))

    def test_ios_asset_wins_over_android_counterpart(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            android = output / "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d"
            ios = output / "com.mobile.legends/files/dragon2017/Assets/Art/iOS/hero.unity3d"
            android.parent.mkdir(parents=True, exist_ok=True)
            ios.parent.mkdir(parents=True, exist_ok=True)
            android.write_bytes(b"android-version")
            ios.write_bytes(b"ios-version")
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.write(android, android.relative_to(output).as_posix())
                archive.write(ios, ios.relative_to(output).as_posix())

            _normalize_converted_output(output, archive_path)
            expected = output / "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d"
            self.assertEqual(expected.read_bytes(), b"ios-version")
            self.assertFalse(android.exists())
            self.assertFalse(ios.exists())
            with zipfile.ZipFile(archive_path) as archive:
                self.assertEqual(archive.read(expected.relative_to(output).as_posix()), b"ios-version")

    def test_top_level_android_script_document_wins_over_assets_document_copy(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            secondary = output / (
                "com.mobile.legends/files/dragon2017/Assets/Document/android/Document.unity3d"
            )
            edited = output / (
                "com.mobile.legends/files/dragon2017/Document/android/Document.unity3d"
            )
            secondary.parent.mkdir(parents=True, exist_ok=True)
            edited.parent.mkdir(parents=True, exist_ok=True)
            secondary.write_bytes(b"stale-assets-document")
            edited.write_bytes(b"android-script-edited-document")
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.write(secondary, secondary.relative_to(output).as_posix())
                archive.write(edited, edited.relative_to(output).as_posix())

            _normalize_converted_output(output, archive_path)
            expected = (
                output / "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            )
            self.assertEqual(expected.read_bytes(), b"android-script-edited-document")
            with zipfile.ZipFile(archive_path) as archive:
                self.assertEqual(
                    archive.read(expected.relative_to(output).as_posix()),
                    b"android-script-edited-document",
                )

    def test_different_same_platform_assets_still_fail_safely(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            for relative, payload in (
                ("com.mobile.legends/files/dragon2017/Assets/Art/ios/hero.unity3d", b"first"),
                ("Documents/dragon2017/Assets/Art/ios/hero.unity3d", b"second"),
            ):
                target = output / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(payload)
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                for item in output.rglob("*"):
                    if item.is_file():
                        archive.write(item, item.relative_to(output).as_posix())

            with self.assertRaisesRegex(RuntimeError, "different files still map"):
                _normalize_converted_output(output, archive_path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
