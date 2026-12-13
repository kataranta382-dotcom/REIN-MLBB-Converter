import tempfile
import unittest
import zipfile
from pathlib import Path

from python.converter_bridge import _normalize_converted_output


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

    def test_conflicting_documents_from_same_platform_are_not_silently_discarded(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "converted"
            first = output / "Document" / "android" / "Document.unity3d"
            second = output / "Document" / "android" / "nested" / "Document.unity3d"
            first.parent.mkdir(parents=True)
            second.parent.mkdir(parents=True)
            first.write_bytes(b"android-document-one")
            second.write_bytes(b"android-document-two")
            archive = root / "converted.zip"

            with self.assertRaisesRegex(RuntimeError, "Output layout conflict"):
                _normalize_converted_output(output, archive)


if __name__ == "__main__":
    unittest.main()
