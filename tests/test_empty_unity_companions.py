import tempfile
import unittest
from pathlib import Path

from python.converter_bridge import (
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

    def test_removes_empty_companion_from_owned_temporary_staging_without_copy(self):
        temporary_source = self.root / "rein_skin_archive_fixture" / "expanded_skin_tree"
        valid_bundle = temporary_source / "Art" / "hero.unity3d"
        empty_companion = temporary_source / "AstcInPack" / "UI" / "android" / "empty.unity3d"
        valid_bundle.parent.mkdir(parents=True)
        empty_companion.parent.mkdir(parents=True)
        valid_bundle.write_bytes(b"UnityFS\\x00valid-bundle")
        empty_companion.write_bytes(b"")

        messages = []
        staged, removed = _stage_without_empty_unity_companions(
            temporary_source,
            self.staging,
            messages.append,
            source_is_temporary=True,
        )

        self.assertEqual(staged, temporary_source)
        self.assertEqual(removed, 1)
        self.assertTrue(valid_bundle.is_file())
        self.assertFalse(empty_companion.exists())
        self.assertFalse(self.staging.exists(), "Temporary input must not be copied a second time.")
        self.assertTrue(any("REIN-owned temporary staging" in item for item in messages))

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
