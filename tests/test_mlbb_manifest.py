from __future__ import annotations

import json
import sys
import tempfile
import types
import unittest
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
    _normalized_manifest_key,
    iter_typetree_external_pointers,
    load_game_file_manifest,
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
