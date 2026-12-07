from __future__ import annotations

import json
import sys
import tempfile
import types
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

# Source-check CI does not install the private UnityPy runtime. Stub only the
# imported symbols needed to load the pure manifest/path helpers.
try:
    from UnityPy.classes.math import ColorRGBA  # noqa: F401
    from UnityPy.enums import TextureFormat  # noqa: F401
except ModuleNotFoundError:
    unitypy = types.ModuleType("UnityPy")
    unitypy.__path__ = []
    classes = types.ModuleType("UnityPy.classes")
    classes.__path__ = []
    math_module = types.ModuleType("UnityPy.classes.math")

    class ColorRGBA:
        def __init__(self, *values):
            self.values = values

    enums = types.ModuleType("UnityPy.enums")

    class TextureFormat:
        RGBA32 = 4

    sys.modules.setdefault("UnityPy", unitypy)
    sys.modules.setdefault("UnityPy.classes", classes)
    sys.modules.setdefault("UnityPy.classes.math", math_module)
    sys.modules.setdefault("UnityPy.enums", enums)
    math_module.ColorRGBA = ColorRGBA
    enums.TextureFormat = TextureFormat

from mlbb_ios_converter import (
    ConversionError,
    Converter,
    expand_nested_zip_archives,
    _normalized_manifest_key,
    iter_typetree_external_pointers,
    load_game_file_manifest,
    repair_assetbundle_internal_names,
    rewrite_manifest_strings,
)


class MLBBManifestTests(unittest.TestCase):
    def test_manifest_key_normalizes_slashes_without_erasing_traversal(self):
        self.assertEqual(_normalized_manifest_key(r".\Art\Effect\FX.unity3d"), "art/effect/fx.unity3d")
        self.assertEqual(_normalized_manifest_key("../outside.bin"), "../outside.bin")

    def test_exact_mapping_rewrites_nested_strings_only(self):
        source = {
            "m_Name": "Old_FX.unity3d",
            "m_Path": "Art/Effect/Old_FX.unity3d",
            "unrelated": "Old_FX_backup.unity3d",
        }
        result, changed = rewrite_manifest_strings(
            source,
            {
                "old_fx.unity3d": "New_FX.unity3d",
            },
        )
        self.assertTrue(changed)
        self.assertEqual(result["m_Name"], "New_FX.unity3d")
        self.assertEqual(result["m_Path"], "Art/Effect/New_FX.unity3d")
        self.assertEqual(result["unrelated"], "Old_FX_backup.unity3d")

    def test_manifest_loads_verified_mappings_and_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "mlbb_game_file_manifest.json"
            path.write_text(
                json.dumps({
                    "schemaVersion": 1,
                    "gameVersion": "verified-build",
                    "effectNameMappings": {
                        "packed/001": "Assets/Art/Effect/Canonical.unity3d"
                    },
                }),
                encoding="utf-8",
            )
            mappings, version = load_game_file_manifest(Path(tmp))
        self.assertEqual(version, "verified-build")
        self.assertEqual(
            mappings["packed/001"],
            "Assets/Art/Effect/Canonical.unity3d",
        )

    def test_manifest_rejects_path_traversal(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "mlbb_game_file_manifest.json"
            path.write_text(
                json.dumps({
                    "schemaVersion": 1,
                    "effectNameMappings": {"packed/001": "../outside.unity3d"},
                }),
                encoding="utf-8",
            )
            with self.assertRaises(ConversionError):
                load_game_file_manifest(Path(tmp))

    def test_manifest_rejects_duplicate_case_insensitive_keys(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "mlbb_game_file_manifest.json"
            path.write_text(
                json.dumps({
                    "schemaVersion": 1,
                    "effectNameMappings": {
                        "Packed/001": "Assets/Art/One.unity3d",
                        "packed/001": "Assets/Art/Two.unity3d",
                    },
                }),
                encoding="utf-8",
            )
            with self.assertRaises(ConversionError):
                load_game_file_manifest(Path(tmp))

    def test_nested_skin_zip_is_expanded_before_bundle_discovery(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            nested = root / "packages" / "skin_pack.zip"
            nested.parent.mkdir(parents=True)
            with zipfile.ZipFile(nested, "w") as archive:
                archive.writestr(
                    "com.mobile.legends/files/dragon2017/Assets/Art/android/hero.unity3d",
                    b"UnityFS converted source",
                )

            messages = []
            count = expand_nested_zip_archives(root, messages.append)
            expected = (
                root / "packages/com.mobile.legends/files/dragon2017/"
                "Assets/Art/android/hero.unity3d"
            )
            self.assertEqual(count, 1)
            self.assertTrue(expected.is_file())
            self.assertFalse(nested.exists())
            self.assertTrue(any("Expanded nested ZIP" in message for message in messages))

    def test_nested_zip_conflict_fails_without_overwriting_existing_asset(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "Assets/Art/android/hero.unity3d"
            target.parent.mkdir(parents=True)
            target.write_bytes(b"existing asset")
            nested = root / "skin_pack.zip"
            with zipfile.ZipFile(nested, "w") as archive:
                archive.writestr("Assets/Art/android/hero.unity3d", b"different asset")

            with self.assertRaisesRegex(ConversionError, "conflicting replacement"):
                expand_nested_zip_archives(root, lambda message: None)
            self.assertEqual(target.read_bytes(), b"existing asset")
            self.assertTrue(nested.is_file())

    def test_hidden_unity_bundle_is_renamed_only_with_exact_mapping(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "packed" / "001.bin"
            source.parent.mkdir()
            source.write_bytes(b"UnityFS" + b"\x00" * 32)
            converter = Converter.__new__(Converter)
            converter.effect_name_mappings = {
                "packed/001.bin": "Assets/Art/Effect/Canonical.unity3d"
            }
            messages = []
            converter.log = messages.append
            converter._normalize_hidden_unity_filenames(root)
            target = root / "Assets" / "Art" / "Effect" / "Canonical.unity3d"
            self.assertTrue(target.is_file())
            self.assertFalse(source.exists())
            self.assertTrue(any("Recovered packed Unity bundle filename" in item for item in messages))

    def test_hidden_unity_bundle_without_mapping_fails_without_renaming(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "packed" / "001.bin"
            source.parent.mkdir()
            source.write_bytes(b"UnityFS" + b"\x00" * 32)
            converter = Converter.__new__(Converter)
            converter.effect_name_mappings = {}
            converter.log = lambda message: None
            with self.assertRaises(ConversionError):
                converter._normalize_hidden_unity_filenames(root)
            self.assertTrue(source.is_file())

    def test_assetbundle_internal_name_matches_output_filename_and_preserves_bones(self):
        class FakeObject:
            def __init__(self, type_name, tree):
                self.type = types.SimpleNamespace(name=type_name)
                self.tree = dict(tree)

            def read_typetree(self):
                return dict(self.tree)

            def save_typetree(self, tree):
                self.tree = dict(tree)

        class FakeEnvironment:
            def __init__(self, objects):
                self.objects = objects

        bundle = FakeObject("AssetBundle", {"m_Name": "Old_Argus_Effect"})
        bone = FakeObject("GameObject", {"m_Name": "Bip001"})
        env = FakeEnvironment([bundle, bone])
        used = set()
        messages = []

        changed = repair_assetbundle_internal_names(
            env, "Art/Effect/Argus_Hidan_01.unity3d", used, messages.append
        )

        self.assertEqual(changed, 1)
        self.assertEqual(bundle.tree["m_Name"], "Argus_Hidan_01")
        self.assertEqual(bone.tree["m_Name"], "Bip001")
        self.assertIn("argus_hidan_01", used)
        self.assertTrue(any("Repaired Unity AssetBundle internal name" in m for m in messages))

    def test_assetbundle_internal_name_normalizes_windows_path_separators(self):
        class FakeObject:
            type = types.SimpleNamespace(name="AssetBundle")
            def __init__(self): self.tree = {"m_Name": "Old"}
            def read_typetree(self): return dict(self.tree)
            def save_typetree(self, tree): self.tree = dict(tree)
        env = types.SimpleNamespace(objects=[FakeObject()])
        repair_assetbundle_internal_names(env, r"Art\Effect\NewName.unity3d", set())
        self.assertEqual(env.objects[0].tree["m_Name"], "NewName")

    def test_duplicate_assetbundle_internal_names_get_unique_suffix(self):
        class FakeObject:
            def __init__(self, name):
                self.type = types.SimpleNamespace(name="AssetBundle")
                self.tree = {"m_Name": name}

            def read_typetree(self):
                return dict(self.tree)

            def save_typetree(self, tree):
                self.tree = dict(tree)

        class FakeEnvironment:
            def __init__(self, obj):
                self.objects = [obj]

        used = set()
        first = FakeObject("Effect")
        second = FakeObject("Effect")

        repair_assetbundle_internal_names(
            FakeEnvironment(first), "Art/Effect/Effect.unity3d", used
        )
        repair_assetbundle_internal_names(
            FakeEnvironment(second), "Art/Other/Effect.unity3d", used
        )

        self.assertEqual(first.tree["m_Name"], "Effect")
        self.assertEqual(second.tree["m_Name"], "Effect__duplicate_2")
        self.assertEqual(len(used), 2)

    def test_dependency_pointer_iterator_finds_nested_external_references(self):
        tree = {
            "component": {
                "m_FileID": 2,
                "m_PathID": 123,
            },
            "array": [
                {"m_FileID": 0, "m_PathID": 7},
                {"m_FileID": 4, "m_PathID": 999},
            ],
        }
        self.assertEqual(
            list(iter_typetree_external_pointers(tree)),
            [(2, 123), (0, 7), (4, 999)],
        )


if __name__ == "__main__":
    unittest.main()
