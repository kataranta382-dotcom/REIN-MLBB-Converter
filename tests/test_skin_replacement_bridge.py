import tempfile
import unittest
import zipfile
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))

from skin_replacement_bridge import SkinReplacementError, merge_skin_packages


class SkinReplacementBridgeTests(unittest.TestCase):
    def make_zip(self, path: Path, files: dict[str, bytes]) -> None:
        with zipfile.ZipFile(path, "w") as archive:
            for name, data in files.items():
                archive.writestr(name, data)

    def test_exact_path_replacement_preserves_other_base_files(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            base = root / "base.zip"
            replacement = root / "epic.zip"
            output = root / "merged.zip"
            self.make_zip(base, {
                "dragon2017/Assets/Art/Hero001.unity3d": b"default",
                "dragon2017/Assets/UI/Hero001_icon.unity3d": b"icon",
                "readme.txt": b"keep",
            })
            self.make_zip(replacement, {
                "dragon2017/Assets/Art/Hero001.unity3d": b"epic",
            })

            result = merge_skin_packages(str(base), str(replacement), str(output))
            self.assertEqual(result["replacedBundles"], 1)
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read("dragon2017/Assets/Art/Hero001.unity3d"), b"epic")
                self.assertEqual(archive.read("dragon2017/Assets/UI/Hero001_icon.unity3d"), b"icon")
                self.assertEqual(archive.read("readme.txt"), b"keep")
                self.assertIsNone(archive.testzip())

    def test_unique_basename_mapping_supports_different_folder_prefix(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            base, replacement, output = root / "base.zip", root / "skin.zip", root / "out.zip"
            self.make_zip(base, {"base/Art/HeroA.unity3d": b"old"})
            self.make_zip(replacement, {"skin_export/HeroA.unity3d": b"new"})
            result = merge_skin_packages(str(base), str(replacement), str(output))
            self.assertEqual(result["replacedBundles"], 1)
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read("base/Art/HeroA.unity3d"), b"new")

    def test_ambiguous_basename_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            base, replacement, output = root / "base.zip", root / "skin.zip", root / "out.zip"
            self.make_zip(base, {"a/HeroA.unity3d": b"one", "b/HeroA.unity3d": b"two"})
            self.make_zip(replacement, {"skin/HeroA.unity3d": b"new"})
            with self.assertRaisesRegex(SkinReplacementError, "ambiguous"):
                merge_skin_packages(str(base), str(replacement), str(output))
            self.assertFalse(output.exists())

    def test_missing_bundle_match_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            base, replacement, output = root / "base.zip", root / "skin.zip", root / "out.zip"
            self.make_zip(base, {"a/HeroA.unity3d": b"one"})
            self.make_zip(replacement, {"skin/HeroB.unity3d": b"new"})
            with self.assertRaisesRegex(SkinReplacementError, "not found"):
                merge_skin_packages(str(base), str(replacement), str(output))

    def test_path_traversal_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            base, replacement, output = root / "base.zip", root / "skin.zip", root / "out.zip"
            self.make_zip(base, {"a/HeroA.unity3d": b"one"})
            self.make_zip(replacement, {"../HeroA.unity3d": b"new"})
            with self.assertRaises(SkinReplacementError):
                merge_skin_packages(str(base), str(replacement), str(output))


if __name__ == "__main__":
    unittest.main()
