import io
import tempfile
import unittest
import zipfile
from pathlib import Path

from python.converter_bridge import (
    _expand_nested_skin_archives,
    _preflight_ios_input,
    _stage_without_empty_unity_companions,
)


class EmptyUnityCompanionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "skin"
        self.source.mkdir()
        self.staging = self.root / "staging"

    def tearDown(self):
        self.temp.cleanup()

    def test_removes_empty_companion_from_staged_copy_and_keeps_original(self):
        valid_bundle = self.source / "Art" / "hero.unity3d"
        empty_companion = self.source / "AstcInPack" / "UI" / "android" / "Atlas_SkillIconAdd32_add.unity3d"
        other_file = self.source / "readme.txt"
        valid_bundle.parent.mkdir(parents=True)
        empty_companion.parent.mkdir(parents=True)
        valid_bundle.write_bytes(b"UnityFS\\x00valid-bundle")
        empty_companion.write_bytes(b"")
        other_file.write_text("keep", encoding="utf-8")

        messages = []
        staged, removed = _stage_without_empty_unity_companions(
            self.source, self.staging, messages.append
        )

        self.assertEqual(removed, 1)
        self.assertNotEqual(staged, self.source)
        self.assertFalse(
            (staged / "AstcInPack" / "UI" / "android" / "Atlas_SkillIconAdd32_add.unity3d").exists()
        )
        self.assertTrue(empty_companion.exists())
        self.assertEqual(empty_companion.stat().st_size, 0)
        self.assertEqual(
            (staged / "Art" / "hero.unity3d").read_bytes(),
            b"UnityFS\\x00valid-bundle",
        )
        self.assertEqual((staged / "readme.txt").read_text(encoding="utf-8"), "keep")
        self.assertTrue(any("original package was not changed" in item for item in messages))

        preflight = _preflight_ios_input(staged, self.root)
        self.assertEqual(preflight["unityBundles"], 1)
        self.assertEqual(preflight["opaqueUnityCompanions"], 0)

    def test_nested_zip_expansion_skips_empty_companions_in_the_same_pass(self):
        outer = self.root / "skin.zip"
        nested = io.BytesIO()
        with zipfile.ZipFile(nested, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("Art/hero.unity3d", b"UnityRaw\\x00valid-bundle")
            archive.writestr(
                "AstcInPack/UI/android/Atlas_SkillIconAdd32_add.unity3d",
                b"",
            )
            archive.writestr("readme.txt", b"keep")

        with zipfile.ZipFile(outer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("skin_payload.bin", nested.getvalue())
        original_outer_bytes = outer.read_bytes()

        staged = _expand_nested_skin_archives(outer, self.staging, lambda message: None)

        self.assertNotEqual(staged, outer)
        self.assertTrue(staged.is_dir())
        self.assertTrue((staged / "Art" / "hero.unity3d").is_file())
        self.assertFalse(
            (staged / "AstcInPack" / "UI" / "android" / "Atlas_SkillIconAdd32_add.unity3d").exists()
        )
        self.assertTrue((staged / "readme.txt").is_file())
        # The non-.zip nested archive is discovered by its four-byte ZIP
        # signature, then expanded and removed from the final workspace.
        self.assertFalse((staged / "skin_payload.bin").exists())
        preflight = _preflight_ios_input(staged, self.root)
        self.assertEqual(preflight["unityBundles"], 1)
        self.assertEqual(preflight["opaqueUnityCompanions"], 0)
        self.assertEqual(outer.read_bytes(), original_outer_bytes)

    def test_folder_with_empty_companions_is_staged_without_a_second_copy_pass(self):
        valid_bundle = self.source / "Art" / "hero.unity3d"
        empty_companion = self.source / "AstcInPack" / "empty.unity3d"
        valid_bundle.parent.mkdir(parents=True)
        empty_companion.parent.mkdir(parents=True)
        valid_bundle.write_bytes(b"UnityRaw\\x00valid-bundle")
        empty_companion.write_bytes(b"")

        staged = _expand_nested_skin_archives(self.source, self.staging, lambda message: None)

        self.assertNotEqual(staged, self.source)
        self.assertTrue(empty_companion.exists())
        self.assertFalse((staged / "AstcInPack" / "empty.unity3d").exists())
        preflight = _preflight_ios_input(staged, self.root)
        self.assertEqual(preflight["unityBundles"], 1)

    def test_leaves_source_unchanged_when_no_empty_unity_files_exist(self):
        bundle = self.source / "hero.unity3d"
        bundle.write_bytes(b"UnityFS\\x00valid-bundle")

        messages = []
        staged, removed = _stage_without_empty_unity_companions(
            self.source, self.staging, messages.append
        )

        self.assertEqual(staged, self.source)
        self.assertEqual(removed, 0)
        self.assertEqual(messages, [])
        self.assertFalse(self.staging.exists())


if __name__ == "__main__":
    unittest.main()
