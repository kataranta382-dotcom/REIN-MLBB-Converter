from __future__ import annotations

import json
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from h_folder_skin_assets import _is_h_skin_member, inspect_h_folder_skin_assets


class HFolderSkinAssetTests(unittest.TestCase):
    def test_only_base_android_h_skin_paths_are_indexed(self):
        valid = [
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin.add",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin01",
            "Art/android/h/hero_xiongmeng_skin02.add",
            "Art/android/h/hero_xiongmeng_skin03.add",
        ]
        for path in valid:
            self.assertTrue(_is_h_skin_member(path), path)
        invalid = [
            "Art/android/h/hero_xiongmeng_skin_high_add.unity3d",
            "Art/android/h/hero_xiongmeng_skin_low_add.unity3d",
            "Art/android/l/hero_xiongmeng_skin.add",
            "Art/ios/h/hero_xiongmeng_skin.add",
            "Art/android/h/texture_skin.add",
        ]
        for path in invalid:
            self.assertFalse(_is_h_skin_member(path), path)
        self.assertTrue(_is_h_skin_member("Art/ios/h/hero_xiongmeng_skin.add", allow_ios=True))

    def test_conversion_inspection_writes_sidecar_outside_game_output(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source_zip = root / "input.zip"
            with zipfile.ZipFile(source_zip, "w") as archive:
                archive.writestr("Art/android/h/hero_xiongmeng_skin.add", b"x")
                archive.writestr("Art/android/h/hero_xiongmeng_skin_high_add.unity3d", b"x")
            converted = root / "converted"
            (converted / "Art/ios/h").mkdir(parents=True)
            (converted / "Art/ios/h/hero_xiongmeng_skin01").write_bytes(b"x")
            reports = root / "reports"

            result = json.loads(inspect_h_folder_skin_assets(str(source_zip), str(converted), str(reports), "Miya.zip"))
            self.assertTrue(result["ok"])
            self.assertEqual(result["sourceCount"], 1)
            self.assertEqual(result["convertedCount"], 1)
            sidecar = Path(result["sidecar"])
            self.assertEqual(sidecar.parent, reports)
            self.assertTrue(sidecar.is_file())
            payload = json.loads(sidecar.read_text(encoding="utf-8"))
            self.assertEqual(payload["source_assets"], ["Art/android/h/hero_xiongmeng_skin.add"])
            self.assertEqual(payload["converted_assets"], ["Art/ios/h/hero_xiongmeng_skin01"])


if __name__ == "__main__":
    unittest.main()
