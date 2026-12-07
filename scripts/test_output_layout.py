#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from converter_bridge import (
    _normalize_converted_output,
    _normalized_asset_relative_path,
    _validate_zip_matches_tree,
)


class OutputLayoutTests(unittest.TestCase):
    def test_known_asset_paths_are_mapped_to_ios_documents_tree(self):
        cases = {
            "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d":
                "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/Audio/android/bgm.unity3d":
                "com.mobile.legends/Documents/dragon2017/Assets/Audio/ios/bgm.unity3d",
            "com.mobile.legends/files/dragon2017/Assets/UI/android/icon.unity3d":
                "com.mobile.legends/Documents/dragon2017/Assets/UI/ios/icon.unity3d",
            "com.mobile.legends/files/dragon2017/Document/android/config.xml":
                "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/config.xml",
        }
        for source, expected in cases.items():
            with self.subTest(source=source):
                self.assertEqual(
                    _normalized_asset_relative_path(Path(source)).as_posix(),
                    expected,
                )

    def test_directory_and_zip_have_identical_normalized_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            output.mkdir()
            source_files = {
                "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d": b"hero",
                "com.mobile.legends/files/dragon2017/Assets/Audio/android/bgm.unity3d": b"audio",
                "com.mobile.legends/files/dragon2017/Assets/UI/android/icon.unity3d": b"ui",
                "com.mobile.legends/files/dragon2017/Document/android/config.xml": b"document",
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
                "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d",
                "com.mobile.legends/Documents/dragon2017/Assets/Audio/ios/bgm.unity3d",
                "com.mobile.legends/Documents/dragon2017/Assets/UI/ios/icon.unity3d",
                "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/config.xml",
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
                output / "com.mobile.legends/Documents/dragon2017/Assets/Document"
            )
            self.assertFalse(document.exists())
            with zipfile.ZipFile(archive_path) as archive:
                self.assertFalse(any("/Document/" in name for name in archive.namelist()))

    def test_zip_validation_requires_exact_tree_inventory_and_bytes(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            source = output / "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d"
            source.parent.mkdir(parents=True)
            source.write_bytes(b"converted hero bundle")
            archive_path = base / "converted.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.write(source, source.relative_to(output).as_posix())

            self.assertEqual(_validate_zip_matches_tree(output, archive_path), 1)

            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr(
                    "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d",
                    b"stale bundle",
                )
            with self.assertRaisesRegex(RuntimeError, "content differs"):
                _validate_zip_matches_tree(output, archive_path)

    def test_identical_duplicate_paths_are_deduplicated(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            for relative in (
                "com.mobile.legends/files/dragon2017/Assets/UI/android/Atlas.unity3d",
                "com.mobile.legends/files/dragon2017/Assets/UI/ios/Atlas.unity3d",
            ):
                target = output / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(b"identical bundle")
            archive_path = base / "converted.zip"
            _normalize_converted_output(output, archive_path)
            files = [item for item in output.rglob("*") if item.is_file()]
            self.assertEqual(len(files), 1)
            self.assertEqual(files[0].read_bytes(), b"identical bundle")
            with zipfile.ZipFile(archive_path) as archive:
                self.assertEqual(len(archive.namelist()), 1)
                self.assertIsNone(archive.testzip())

    def test_different_duplicate_paths_are_preserved_with_stable_suffix(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            output = base / "converted"
            for relative, payload in (
                ("com.mobile.legends/files/dragon2017/Assets/UI/android/Atlas.unity3d", b"bundle A"),
                ("com.mobile.legends/files/dragon2017/Assets/UI/ios/Atlas.unity3d", b"bundle B"),
            ):
                target = output / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(payload)
            archive_path = base / "converted.zip"
            _normalize_converted_output(output, archive_path)
            expected = {
                "com.mobile.legends/Documents/dragon2017/Assets/UI/ios/Atlas.unity3d": b"bundle A",
                "com.mobile.legends/Documents/dragon2017/Assets/UI/ios/Atlas__duplicate_2.unity3d": b"bundle B",
            }
            actual = {
                item.relative_to(output).as_posix(): item.read_bytes()
                for item in output.rglob("*") if item.is_file()
            }
            self.assertEqual(actual, expected)
            with zipfile.ZipFile(archive_path) as archive:
                self.assertEqual(set(archive.namelist()), set(expected))
                self.assertIsNone(archive.testzip())
                for name, payload in expected.items():
                    self.assertEqual(archive.read(name), payload)


if __name__ == "__main__":
    unittest.main(verbosity=2)
