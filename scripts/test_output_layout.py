#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from converter_bridge import _normalize_converted_output, _normalized_asset_relative_path, _output_stem


class OutputLayoutTests(unittest.TestCase):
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
            "com.mobile.legends/files/dragon2017/Assets/Document/iOS/source_document.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/UI/android/icon.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/UI/ios/icon.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/config.xml":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/config.xml",
            "com.mobile.legends/files/dragon2017/Document/android/source_document.unity3d":
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d",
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
                "com.mobile.legends/files/dragon2017/Document/android/source_document.unity3d": b"document bundle",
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

    def test_conflicting_paths_fail_instead_of_overwriting(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            for relative in (
                "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d",
                "com.mobile.legends/files/dragon2017/Assets/Art/iOS/hero.unity3d",
            ):
                target = output / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(relative.encode())
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                for item in output.rglob("*"):
                    if item.is_file():
                        archive.write(item, item.relative_to(output).as_posix())

            with self.assertRaisesRegex(RuntimeError, "Output layout conflict"):
                _normalize_converted_output(output, archive_path)


if __name__ == "__main__":
    unittest.main(verbosity=2)
