import json
import tempfile
import unittest
import warnings
import zipfile
from pathlib import Path

from python.aetherfx_zip_scanner import scan_aetherfx_archive


class AetherFXZipDuplicateScanTests(unittest.TestCase):
    def _scan(self, members):
        with tempfile.TemporaryDirectory() as temporary:
            archive_path = Path(temporary) / "aetherfx.zip"
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                with zipfile.ZipFile(archive_path, "w") as archive:
                    for name, payload in members:
                        archive.writestr(name, payload)
            return scan_aetherfx_archive(str(archive_path))

    def test_identical_duplicate_target_is_reported_as_safe(self):
        metadata = json.dumps({"heroID": 103, "skinID": 1035}).encode()
        result = self._scan([
            ("manifest.json", metadata),
            ("manifest.json", metadata),
        ])
        self.assertEqual(result["duplicateIdenticalCount"], 1)
        self.assertEqual(result["duplicateConflicts"], [])

    def test_different_content_at_same_target_is_reported_as_conflict(self):
        result = self._scan([
            ("manifest.json", b'{"heroID":103,"skinID":1035,"source":"one"}'),
            ("manifest.json", b'{"heroID":103,"skinID":1035,"source":"two"}'),
        ])
        self.assertEqual(result["duplicateIdenticalCount"], 0)
        self.assertEqual(result["duplicateConflicts"], ["manifest.json"])

    def test_case_insensitive_paths_are_the_same_target(self):
        metadata = json.dumps({"heroID": 103, "skinID": 1035}).encode()
        result = self._scan([
            ("manifest.json", metadata),
            ("Art/iOS/hero_103_1035.unity3d", b"first-payload"),
            ("art/ios/HERO_103_1035.UNITY3D", b"different-payload"),
        ])
        self.assertEqual(
            result["duplicateConflicts"],
            ["Art/iOS/hero_103_1035.unity3d", "art/ios/HERO_103_1035.UNITY3D"],
        )


if __name__ == "__main__":
    unittest.main()
