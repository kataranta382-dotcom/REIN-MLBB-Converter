import tempfile
import unittest
import zipfile
from pathlib import Path

from python.converter_bridge import (
    _normalize_converted_output,
    _preserve_selected_package_document,
)


class DocumentOutputCollisionTests(unittest.TestCase):
    def test_android_document_is_used_when_it_is_the_only_document(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "converted"
            source = output / "Document" / "android" / "Document.unity3d"
            source.parent.mkdir(parents=True)
            source.write_bytes(b"android-document")
            archive = root / "converted.zip"

            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"android-document")

    def test_android_script_document_wins_over_stale_ios_document(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "converted"
            android = output / "Document" / "android" / "Document.unity3d"
            ios = output / "Document" / "ios" / "Document.unity3d"
            android.parent.mkdir(parents=True)
            ios.parent.mkdir(parents=True)
            android.write_bytes(b"android-document")
            ios.write_bytes(b"ios-document")
            archive = root / "converted.zip"

            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"android-document")

    def test_selected_zip_document_replaces_conflicting_converted_copies(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            selected = root / "selected" / "com.mobile.legends" / "files" / "dragon2017" / "Assets" / "Document" / "edited_document.unity3d"
            selected.parent.mkdir(parents=True)
            selected.write_bytes(b"edited-android-script-document")

            output = root / "converted"
            stale_ios = output / "Document" / "ios" / "Document.unity3d"
            stale_android = output / "Document" / "android" / "Document.unity3d"
            stale_ios.parent.mkdir(parents=True)
            stale_android.parent.mkdir(parents=True)
            stale_ios.write_bytes(b"stale-ios-document")
            stale_android.write_bytes(b"converted-android-copy")

            archive = root / "converted.zip"
            self.assertTrue(_preserve_selected_package_document(selected.parents[5], output))
            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.namelist().count(expected), 1)
                self.assertEqual(result.read(expected), b"edited-android-script-document")

    def test_root_level_document_bundle_in_selected_zip_is_preserved(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "selected"
            source.mkdir()
            (source / "Document.unity3d").write_bytes(b"root-level-edited-document")

            output = root / "converted"
            stale = output / "Document" / "ios" / "Document.unity3d"
            stale.parent.mkdir(parents=True)
            stale.write_bytes(b"stale-ios-document")
            archive = root / "converted.zip"

            self.assertTrue(_preserve_selected_package_document(source, output))
            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"root-level-edited-document")

    def test_android_document_source_is_preferred_over_ios_copy_inside_selected_zip(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "selected"
            android = source / "Assets" / "Document" / "android" / "Document.unity3d"
            ios = source / "Assets" / "Document" / "ios" / "Document.unity3d"
            android.parent.mkdir(parents=True)
            ios.parent.mkdir(parents=True)
            android.write_bytes(b"edited-android-document")
            ios.write_bytes(b"stale-ios-document")

            output = root / "converted"
            output.mkdir()
            archive = root / "converted.zip"
            self.assertTrue(_preserve_selected_package_document(source, output))
            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"edited-android-document")

    def test_top_level_android_script_document_wins_over_assets_android_copy(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "converted"
            first = output / "Document" / "android" / "Document.unity3d"
            second = (
                output / "com.mobile.legends" / "files" / "dragon2017"
                / "Assets" / "Document" / "android" / "Document.unity3d"
            )
            first.parent.mkdir(parents=True)
            second.parent.mkdir(parents=True)
            first.write_bytes(b"android-script-document")
            second.write_bytes(b"assets-android-document")
            archive = root / "converted.zip"

            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.namelist().count(expected), 1)
                self.assertEqual(result.read(expected), b"android-script-document")

    def test_exact_document_bundle_wins_over_source_document_alias(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "selected"
            exact = (
                source / "com.mobile.legends/files/dragon2017/Assets"
                / "Document/android/Document.unity3d"
            )
            alias = (
                source / "com.mobile.legends/files/dragon2017/Assets"
                / "Document/android/SourceDocument.unity3d"
            )
            exact.parent.mkdir(parents=True)
            alias.parent.mkdir(parents=True, exist_ok=True)
            exact.write_bytes(b"verified-selected-document")
            alias.write_bytes(b"stale-source-document-alias")

            output = root / "converted"
            stale = output / "Document/ios/Document.unity3d"
            stale.parent.mkdir(parents=True)
            stale.write_bytes(b"stale-converter-document")
            archive = root / "converted.zip"

            self.assertTrue(_preserve_selected_package_document(source, output))
            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.namelist().count(expected), 1)
                self.assertEqual(result.read(expected), b"verified-selected-document")

    def test_source_document_alias_is_used_when_it_is_the_only_document_candidate(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "selected"
            alias = (
                source / "com.mobile.legends/files/dragon2017/Assets"
                / "Document/android/SourceDocument.unity3d"
            )
            alias.parent.mkdir(parents=True)
            alias.write_bytes(b"source-document-alias")

            output = root / "converted"
            output.mkdir()
            archive = root / "converted.zip"

            self.assertTrue(_preserve_selected_package_document(source, output))
            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"source-document-alias")

    def test_top_level_document_source_wins_over_nested_android_mirror(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "converted"
            first = output / "Document" / "android" / "Document.unity3d"
            second = (
                output / "com.mobile.legends" / "files" / "dragon2017"
                / "Document" / "android" / "Document.unity3d"
            )
            first.parent.mkdir(parents=True)
            second.parent.mkdir(parents=True)
            first.write_bytes(b"android-document-one")
            second.write_bytes(b"android-document-two")
            archive = root / "converted.zip"

            _normalize_converted_output(output, archive)

            expected = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(result.read(expected), b"android-document-one")


if __name__ == "__main__":
    unittest.main()
