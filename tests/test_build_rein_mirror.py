import hashlib
import tempfile
import unittest
from pathlib import Path

from tools.build_rein_mirror import (
    MirrorError,
    safe_filename,
    sha256_file,
    validate_https_url,
    validate_rights,
)


class BuildREINMirrorTests(unittest.TestCase):
    def test_requires_https(self):
        self.assertEqual(
            validate_https_url("https://mirror.example/manifest.json"),
            "https://mirror.example/manifest.json",
        )
        for value in ("http://mirror.example/file.zip", "file:///tmp/file.zip", "not-a-url"):
            with self.subTest(value=value):
                with self.assertRaises(MirrorError):
                    validate_https_url(value)

    def test_rejects_embedded_credentials(self):
        with self.assertRaises(MirrorError):
            validate_https_url("https://user:pass@mirror.example/file.zip")

    def test_rights_must_be_explicit(self):
        self.assertEqual(validate_rights("permission_granted"), "permission_granted")
        with self.assertRaises(MirrorError):
            validate_rights(None)
        with self.assertRaises(MirrorError):
            validate_rights("unknown")

    def test_filename_is_confined_to_one_path_component(self):
        self.assertEqual(safe_filename("../skin pack.zip", ".zip"), "skin pack.zip")
        with self.assertRaises(MirrorError):
            safe_filename("../skin.pack", ".zip")

    def test_streaming_sha256_helper(self):
        with tempfile.TemporaryDirectory() as directory:
            file_path = Path(directory) / "sample.zip"
            payload = b"REIN mirror checksum fixture"
            file_path.write_bytes(payload)
            self.assertEqual(sha256_file(file_path), hashlib.sha256(payload).hexdigest())


if __name__ == "__main__":
    unittest.main()
