from __future__ import annotations

import json
import sys
import tempfile
import types
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from python import skin_replacement_bridge as bridge


class FakeRoot:
    def __init__(self):
        self.parent = None
        self.environment = None

    def save(self, packer="lz4"):
        state = [(obj.type.name, obj.tree) for obj in self.environment.objects]
        return b"UnityFS\x00" + json.dumps(state).encode("utf-8")


class FakeObject:
    def __init__(self, type_name, tree, root):
        self.type = types.SimpleNamespace(name=type_name)
        self.tree = tree
        self.assets_file = root

    def read_typetree(self):
        return self.tree

    def save_typetree(self, tree):
        self.tree = tree


class FakeEnvironment:
    def __init__(self, state):
        self.file = None
        self.root = FakeRoot()
        self.objects = [
            FakeObject(type_name, tree, self.root)
            for type_name, tree in state
        ]
        self.root.environment = self
        self.root.parent = self


def fake_unitypy_load(path):
    payload = Path(path).read_bytes()
    if not payload.startswith(b"UnityFS\x00"):
        raise ValueError("invalid test bundle")
    return FakeEnvironment(json.loads(payload[8:].decode("utf-8")))


class SkinReplacementUABETests(unittest.TestCase):
    def test_audio_bnk_passes_through_unchanged_to_base_ios_path(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "android-converted.zip"
            output = root / "replacement.zip"
            base_audio = "Documents/dragon2017/assets/Audio/ios/hero_voice.bnk"
            donor_audio = "Documents/dragon2017/assets/Audio/android/hero_voice.bnk"
            donor_payload = bytes(range(256)) * 19
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_audio, b"base-audio")
                archive.writestr("Documents/dragon2017/assets/Art/ios/base.unity3d", b"base-art")
                archive.writestr("Documents/dragon2017/assets/Keep/unchanged.dat", b"keep")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_audio, donor_payload)

            report = bridge.merge_skin_packages(
                str(base), str(donor), str(output),
                include_art=False, include_ui=False, include_audio=True,
            )
            self.assertTrue(report["ok"])
            self.assertEqual(report["counts"]["audio"], 1)
            self.assertEqual(report["replacedAudioFiles"], 1)
            self.assertTrue(report["audioMapping"][0]["bytePreserved"])
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_audio), donor_payload)
                self.assertEqual(archive.read("Documents/dragon2017/assets/Art/ios/base.unity3d"), b"base-art")
                self.assertEqual(archive.read("Documents/dragon2017/assets/Keep/unchanged.dat"), b"keep")

    def test_audio_android_bnk_folder_maps_to_ios_audio_slot(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "android.zip"
            output = root / "replacement.zip"
            base_audio = "Documents/dragon2017/assets/Audio/ios/hero_voice.bnk"
            donor_audio = (
                "com.mobile.legends/Documents/dragon2017/assets/"
                "Audio-Android-BNK/hero_voice.bnk"
            )
            payload = bytes(range(256)) * 37
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_audio, b"base-audio")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_audio, payload)

            report = bridge.merge_skin_packages(
                str(base), str(donor), str(output),
                include_art=False, include_ui=False, include_audio=True,
            )
            self.assertEqual(report["replacedAudioFiles"], 1)
            self.assertTrue(report["audioMapping"][0]["bytePreserved"])
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_audio), payload)
                self.assertIsNone(archive.testzip())

    def test_new_donor_bnk_is_added_under_canonical_ios_audio_path_unchanged(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "android.zip"
            output = root / "replacement.zip"
            existing_audio = "Documents/dragon2017/assets/Audio/ios/hero_voice.bnk"
            added_audio = "Documents/dragon2017/assets/Audio/ios/hero_skin_extra.bnk"
            donor_audio = (
                "com.mobile.legends/Documents/dragon2017/assets/"
                "Audio/android/hero_skin_extra.bnk"
            )
            payload = bytes(range(256)) * 113
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(existing_audio, b"existing-voice")
                archive.writestr(
                    "Documents/dragon2017/assets/Art/ios/base.unity3d",
                    b"base-art",
                )
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_audio, payload)

            report = bridge.merge_skin_packages(
                str(base), str(donor), str(output),
                include_art=False, include_ui=False, include_audio=True,
            )
            self.assertEqual(report["replacedAudioFiles"], 1)
            self.assertEqual(report["addedAudioFiles"], 1)
            self.assertTrue(report["audioMapping"][0]["bytePreserved"])
            self.assertTrue(report["audioMapping"][0]["added"])
            self.assertEqual(report["audioMapping"][0]["base"], added_audio)
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(existing_audio), b"existing-voice")
                self.assertEqual(archive.read(added_audio), payload)
                self.assertIsNone(archive.testzip())

    def test_canonical_bundle_name_patterns(self):
        self.assertEqual(
            bridge._canonical_art_bundle_name(
                "Assets/Art/ios/h/hero_mike_skin09_add.unity3d"
            ),
            "hero_mike_skin.unity3d",
        )
        self.assertEqual(
            bridge._canonical_art_bundle_name(
                "Assets/Art/ios/h/hero_mike_skin09_high_add.unity3d"
            ),
            "hero_mike_high_add.unity3d",
        )
        self.assertEqual(
            bridge._canonical_art_bundle_name(
                "Assets/Art/ios/n/next_mike_attack_fire_skin09_add.unity3d"
            ),
            "next_mike_attack_fire.unity3d",
        )

    def test_typetree_rewrite_mutates_nested_containers_in_place(self):
        nested_list = ["hero_mike_skin09_add", {"effect": "next_mike_attack_fire_skin09_add"}]
        tree = {"m_Name": "hero_mike_skin09_high_add", "children": nested_list}

        rewritten, count = bridge._rewrite_strings(
            tree, "hero_mike_skin09_high_add", "hero_mike_high_add", "09"
        )

        self.assertIs(rewritten, tree)
        self.assertIs(rewritten["children"], nested_list)
        self.assertGreater(count, 0)
        self.assertEqual(tree["m_Name"], "hero_mike_high_add")
        self.assertEqual(nested_list[0], "hero_mike_skin")
        self.assertEqual(nested_list[1]["effect"], "next_mike_attack_fire")

    def test_assetbundle_gameobject_and_effect_typetrees_are_retargeted(self):
        state = [
            ("AssetBundle", {
                "m_Name": "assets/res_version/ios/art/hero_mike_skin09_high_add.unity3d",
                "m_Container": [{
                    "first": "assets/art/prefabs/hero/79_mike/hero_mike_skin09_high_add.prefab"
                }],
            }),
            ("GameObject", {"m_Name": "hero_mike_skin09_high_add"}),
            ("GameObject", {"m_Name": "hero_mike_skin09_add"}),
            ("MonoBehaviour", {
                "m_EffectName": "next_mike_attack_fire_skin09_add",
                "m_OtherSkin": "hero_mike_skin10_add",
            }),
        ]
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "donor.unity3d"
            output = Path(directory) / "retargeted.unity3d"
            source.write_bytes(b"UnityFS\x00" + json.dumps(state).encode("utf-8"))
            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge._retarget_unity_bundle(
                    source,
                    output,
                    "hero_mike_skin09_high_add",
                    "hero_mike_high_add",
                )
                final_env = fake_unitypy_load(output)

            self.assertTrue(report["retargeted"])
            self.assertEqual(report["skinToken"], "skin09")
            self.assertGreaterEqual(report["changedObjects"], 4)
            trees = [(obj.type.name, obj.tree) for obj in final_env.objects]
            bundle = next(tree for kind, tree in trees if kind == "AssetBundle")
            game_objects = [tree for kind, tree in trees if kind == "GameObject"]
            behaviour = next(tree for kind, tree in trees if kind == "MonoBehaviour")
            self.assertIn("hero_mike_high_add.unity3d", bundle["m_Name"])
            self.assertIn("hero_mike_high_add.prefab", bundle["m_Container"][0]["first"])
            self.assertEqual(game_objects[0]["m_Name"], "hero_mike_high_add")
            self.assertEqual(game_objects[1]["m_Name"], "hero_mike_skin")
            self.assertEqual(behaviour["m_EffectName"], "next_mike_attack_fire")
            self.assertEqual(behaviour["m_OtherSkin"], "hero_mike_skin10_add")

    def test_full_merge_uses_canonical_target_and_preserves_audio(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "output.zip"
            target = "Documents/dragon2017/Assets/Art/ios/h/hero_mike_high_add.unity3d"
            source = "Assets/Art/ios/h/hero_mike_skin09_high_add.unity3d"
            test_bundle = [
                ("AssetBundle", {"m_Name": "hero_mike_skin09_high_add.unity3d"}),
                ("GameObject", {"m_Name": "hero_mike_skin09_high_add"}),
            ]
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(target, b"original")
                archive.writestr(
                    "Documents/dragon2017/Assets/Audio/ios/original.bnk",
                    b"preserve-me",
                )
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(
                    source,
                    b"UnityFS\x00" + json.dumps(test_bundle).encode("utf-8"),
                )
            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output), True, False
                )
            self.assertTrue(report["ok"])
            self.assertTrue(report["mapping"][0]["uabeRetargeted"])
            with zipfile.ZipFile(output) as archive:
                self.assertTrue(archive.read(target).startswith(b"UnityFS\x00"))
                self.assertEqual(
                    archive.read("Documents/dragon2017/Assets/Audio/ios/original.bnk"),
                    b"preserve-me",
                )
                self.assertIsNone(archive.testzip())


if __name__ == "__main__":
    unittest.main()
