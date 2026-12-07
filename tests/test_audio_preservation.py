import tempfile
import unittest
import zipfile
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))

from converter_bridge import _preserve_audio_bnk


class PreserveAudioBNKTests(unittest.TestCase):
    def test_copies_android_audio_byte_for_byte_to_ios_layout(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive_path = root / "skin.zip"
            payload = bytes(range(256)) + b"\x00REIN-BNK"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr(
                    "com.mobile.legends/Documents/dragon2017/Assets/Audio/android/voice.bnk",
                    payload,
                )
                archive.writestr("unrelated/voice.bnk", b"must-not-copy")
            output = root / "converted"
            output.mkdir()

            count = _preserve_audio_bnk(archive_path, output)

            target = (output / "com.mobile.legends/Documents/dragon2017/"
                      "Assets/Audio/ios/voice.bnk")
            self.assertEqual(count, 1)
            self.assertEqual(target.read_bytes(), payload)

    def test_normalizes_windows_separators_in_zip_entry_names(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive_path = root / "skin.zip"
            payload = b"windows-path-audio"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr(r"Assets\\Audio\\android\\voice\\hero.bnk", payload)
            output = root / "converted"
            output.mkdir()
            count = _preserve_audio_bnk(archive_path, output)
            target = output / "com.mobile.legends/Documents/dragon2017/Assets/Audio/ios/voice/hero.bnk"
            self.assertEqual(count, 1)
            self.assertEqual(target.read_bytes(), payload)

    def test_keeps_nested_audio_paths_and_directory_inputs(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "source"
            audio = source / "Assets/Audio/android/voice/hero.bnk"
            audio.parent.mkdir(parents=True)
            payload = b"original-audio-data"
            audio.write_bytes(payload)
            output = root / "converted"
            output.mkdir()

            count = _preserve_audio_bnk(source, output)

            target = (output / "com.mobile.legends/Documents/dragon2017/"
                      "Assets/Audio/ios/voice/hero.bnk")
            self.assertEqual(count, 1)
            self.assertEqual(target.read_bytes(), payload)

    def test_deduplicates_identical_audio_and_preserves_conflicts(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive_path = root / "skin.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("Assets/Audio/android/voice.bnk", b"first")
                archive.writestr("Assets/Audio/ios/voice.bnk", b"second")
            output = root / "converted"
            output.mkdir()

            count = _preserve_audio_bnk(archive_path, output)

            folder = (output / "com.mobile.legends/Documents/dragon2017/"
                      "Assets/Audio/ios")
            self.assertEqual(count, 2)
            self.assertEqual((folder / "voice.bnk").read_bytes(), b"first")
            self.assertEqual((folder / "voice__duplicate_2.bnk").read_bytes(), b"second")


if __name__ == "__main__":
    unittest.main()
