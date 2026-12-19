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
        self.objects = {}
        self.externals = []

    def save(self, packer="lz4"):
        state = [(obj.type.name, obj.tree) for obj in self.environment.objects]
        return b"UnityFS\x00" + json.dumps(state).encode("utf-8")


class FakeObject:
    def __init__(self, type_name, tree, root, path_id=None):
        self.type = types.SimpleNamespace(name=type_name)
        self.tree = tree
        self.assets_file = root
        self.path_id = path_id

    def read_typetree(self):
        return self.tree

    def save_typetree(self, tree):
        self.tree = tree


class FakeEnvironment:
    def __init__(self, state):
        self.file = None
        self.root = FakeRoot()
        self.objects = [
            FakeObject(type_name, tree, self.root, path_id=index + 1)
            for index, (type_name, tree) in enumerate(state)
        ]
        self.root.environment = self
        self.root.parent = self

        local_path_ids = set()
        def collect_local_pointers(value):
            if isinstance(value, dict):
                file_id = value.get("m_FileID")
                path_id = value.get("m_PathID")
                if isinstance(file_id, int) and isinstance(path_id, int) and file_id == 0 and path_id:
                    local_path_ids.add(path_id)
                for nested in value.values():
                    collect_local_pointers(nested)
            elif isinstance(value, (list, tuple)):
                for nested in value:
                    collect_local_pointers(nested)

        for type_name, tree in state:
            collect_local_pointers(tree)
        self.root.objects = {path_id: object() for path_id in local_path_ids}


def fake_unitypy_load(path):
    payload = Path(path).read_bytes()
    if not payload.startswith(b"UnityFS\x00"):
        raise ValueError("invalid test bundle")
    return FakeEnvironment(json.loads(payload[8:].decode("utf-8")))


class VerdeStyleSkinReplacementTests(unittest.TestCase):
    def test_unityfs_header_preflight_rejects_truncated_declared_payload(self):
        import struct

        with tempfile.TemporaryDirectory() as directory:
            bundle = Path(directory) / "truncated.unity3d"
            header = (
                b"UnityFS\x00"
                + struct.pack(">I", 6)
                + b"player\x00engine\x00"
                + (4096).to_bytes(8, "big")
            )
            bundle.write_bytes(header)
            with self.assertRaisesRegex(bridge.SkinReplacementError, "header declares 4096 bytes"):
                bridge._validate_unityfs_declared_size(bundle)

    def test_unityfs_header_preflight_allows_trailing_companion_bytes(self):
        import struct

        with tempfile.TemporaryDirectory() as directory:
            bundle = Path(directory) / "with-trailing-bytes.unity3d"
            header = (
                b"UnityFS\x00"
                + struct.pack(">I", 6)
                + b"player\x00engine\x00"
            )
            declared_size = len(header) + 8
            bundle.write_bytes(header + declared_size.to_bytes(8, "big") + b"trailing")
            bridge._validate_unityfs_declared_size(bundle)

    def test_json_bridge_forwards_audio_selection_and_reports_counts(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "replacement.zip"
            base_audio = "Documents/dragon2017/assets/Audio/ios/voice.bnk"
            donor_audio = "Documents/dragon2017/assets/Audio/android/voice.bnk"
            donor_payload = b"\x00VERDE_STYLE_AUDIO_TEST\xff"
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_audio, b"base")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_audio, donor_payload)

            response = json.loads(bridge.merge_skin_packages_json(
                str(base), str(donor), str(output),
                False, False, True,
            ))
            self.assertTrue(response["ok"])
            self.assertEqual(response["counts"]["audio"], 1)
            self.assertEqual(response["replacedAudioFiles"], 1)
            self.assertTrue(response["audioMapping"][0]["bytePreserved"])
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_audio), donor_payload)

    def test_skin_browser_metadata_is_bound_to_donor_and_target_hero(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            metadata = root / "donor.zip.rein-skin.json"
            base_names = ["Assets/Art/ios/c/hero_lapu_lapu_skin04_add.unity3d"]
            donor_names = ["Assets/Art/ios/c/hero_lapu_lapu_skin06_add.unity3d"]
            metadata.write_text(json.dumps({
                "hero": "Lapu Lapu",
                "hero_id": 123,
                "skin": "Special Skin",
                "skin_id": "1123",
                "script_id": 9001,
                "archive_name": "special.zip",
                "repository": "catalog/repo",
            }), encoding="utf-8")

            identity = bridge._load_donor_catalog_identity(
                str(metadata), base_names, donor_names
            )
            self.assertEqual(identity["heroKey"], "lapulapu")
            self.assertEqual(identity["heroID"], 123)
            self.assertEqual(identity["skinID"], "1123")
            self.assertEqual(identity["scriptID"], 9001)

            with self.assertRaisesRegex(bridge.SkinReplacementError, "selected target ZIP does not contain that hero"):
                bridge._load_donor_catalog_identity(
                    str(metadata),
                    ["Assets/Art/ios/c/hero_gusion_skin04_add.unity3d"],
                    donor_names,
                )

    def test_skin_browser_metadata_accepts_default_skin_target_model(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            metadata = root / "donor.zip.rein-skin.json"
            metadata.write_text(json.dumps({
                "hero": "Gusion",
                "hero_id": 31,
                "skin": "Epic Skin",
                "skin_id": "1079",
                "script_id": 501,
            }), encoding="utf-8")

            identity = bridge._load_donor_catalog_identity(
                str(metadata),
                ["Assets/Art/ios/c/hero_gusion_skin.unity3d"],
                ["Assets/Art/ios/c/hero_gusion_skin06_add.unity3d"],
            )
            self.assertEqual(identity["heroKey"], "gusion")
            self.assertEqual(identity["heroID"], 31)

    def test_missing_optional_groups_warn_and_preserve_base_fallbacks(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "replacement.zip"

            art = "Documents/dragon2017/assets/Art/ios/hero_gusion_skin04_add.unity3d"
            ui = "Documents/dragon2017/assets/UI/ios/Hero107910_add.unity3d"
            audio = "Documents/dragon2017/assets/Audio/ios/gusion_voice.bnk"

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(art, b"base-model")
                archive.writestr(ui, b"base-ui")
                archive.writestr(audio, b"base-audio")
            with zipfile.ZipFile(donor, "w") as archive:
                # Exact same model slot avoids a UnityPy edit in this test fixture.
                archive.writestr(art, b"donor-model")

            report = bridge.merge_skin_packages(
                str(base), str(donor), str(output),
                include_art=True, include_ui=True, include_audio=True,
            )
            self.assertTrue(report["ok"])
            self.assertEqual(report["completeness"]["status"], "passed_with_warnings")
            self.assertEqual(report["completeness"]["requiredModelBundles"], 1)
            self.assertEqual(report["completeness"]["optionalUiBundles"], 0)
            self.assertEqual(report["completeness"]["optionalAudioBNKs"], 0)
            self.assertTrue(any("UI icon/portrait" in warning for warning in report["validationWarnings"]))
            self.assertTrue(any("Audio BNK" in warning for warning in report["validationWarnings"]))

            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(art), b"donor-model")
                self.assertEqual(archive.read(ui), b"base-ui")
                self.assertEqual(archive.read(audio), b"base-audio")

            diagnostics = (root / "conversion_diagnostics.log").read_text(encoding="utf-8")
            diagnostic_lines = diagnostics.splitlines()
            self.assertGreaterEqual(len(diagnostic_lines), 4)
            self.assertTrue(all("SKIN_REPLACEMENT:" in line for line in diagnostic_lines))
            self.assertIn("Replacement validation passed_with_warnings", diagnostics)
            self.assertIn("Optional UI icon/portrait bundles were not supplied", diagnostics)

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

    def test_android_skin_number_and_hero_show_slots_are_canonicalized(self):
        self.assertEqual(
            bridge._canonical_art_bundle_name("Assets/Art/android/h/hero_gusion_skin06_add.unity3d"),
            "hero_gusion_skin.unity3d",
        )
        self.assertEqual(
            bridge._canonical_art_bundle_name("Assets/Art/android/h/heroshow_ip08_add.unity3d"),
            "heroshow_ip_add.unity3d",
        )
        rewritten, count = bridge._rewrite_strings(
            {
                "m_Name": "hero_gusion_skin06_add",
                "m_Container": "assets/art/android/h/hero_gusion_skin06_add.prefab",
                "m_Effect": "next_gusion_skill_skin06_add",
            },
            "hero_gusion_skin06_add",
            "hero_gusion_skin04_add",
            "06",
        )
        self.assertGreater(count, 0)
        self.assertEqual(rewritten["m_Name"], "hero_gusion_skin04_add")
        self.assertEqual(
            rewritten["m_Container"],
            "assets/art/android/h/hero_gusion_skin04_add.prefab",
        )
        self.assertEqual(rewritten["m_Effect"], "next_gusion_skill_skin04_add")

        show, show_count = bridge._rewrite_strings(
            {
                "m_Name": "heroshow_ip08_add",
                "m_Container": "assets/art/android/heroshow_ip08_add.prefab",
            },
            "heroshow_ip08_add",
            "heroshow_ip04_add",
            None,
        )
        self.assertGreater(show_count, 0)
        self.assertEqual(show["m_Name"], "heroshow_ip04_add")
        self.assertEqual(
            show["m_Container"],
            "assets/art/android/heroshow_ip04_add.prefab",
        )

    def test_android_merge_retargets_gusion_skin_slot_and_keeps_new_dependencies(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "gusion-venom.zip"
            donor = root / "gusion-k.zip"
            output = root / "gusion-replaced.zip"

            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android"
            target_skin = f"{prefix}/h/hero_gusion_skin04_add.unity3d"
            target_show = f"{prefix}/h/heroshow_ip04_add.unity3d"
            common_bundle = f"{prefix}/h/hero_gusion_common.unity3d"
            source_skin = f"{prefix}/h/hero_gusion_skin06_add.unity3d"
            source_show = f"{prefix}/h/heroshow_ip08_add.unity3d"
            dependency = f"{prefix}/zzp1_n/gusion_k_skill_dependency.unity3d"

            skin_bundle = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
                ("MonoBehaviour", {"m_EffectName": "next_gusion_skill_skin06_add"}),
            ]
            show_bundle = [
                ("AssetBundle", {
                    "m_Name": "heroshow_ip08_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/heroshow_ip08_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "heroshow_ip08_add"}),
            ]
            common_reference_bundle = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_common.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/heroshow_ip08_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_common"}),
                ("MonoBehaviour", {"m_ShowPath": "heroshow_ip08_add"}),
            ]
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(target_skin, b"old-gusion-venom-skin")
                archive.writestr(target_show, b"old-gusion-venom-show")
                archive.writestr(common_bundle, b"old-common-bundle")
                archive.writestr(f"{prefix}/h/keep_base.unity3d", b"keep-base")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(
                    source_skin,
                    b"UnityFS\x00" + json.dumps(skin_bundle).encode("utf-8"),
                )
                archive.writestr(
                    source_show,
                    b"UnityFS\x00" + json.dumps(show_bundle).encode("utf-8"),
                )
                archive.writestr(
                    common_bundle,
                    b"UnityFS\x00" + json.dumps(common_reference_bundle).encode("utf-8"),
                )
                archive.writestr(dependency, b"donor-dependency")

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False,
                )

            self.assertTrue(report["ok"])
            self.assertEqual(report["replacedBundles"], 3)
            self.assertEqual(report["addedBundleCount"], 1)
            self.assertEqual(len(report["internalEdits"]), 3)
            self.assertTrue(all(item["unityAssetRetargeted"] for item in report["mapping"]))
            with zipfile.ZipFile(output) as archive:
                skin_state = json.loads(archive.read(target_skin)[8:].decode("utf-8"))
                show_state = json.loads(archive.read(target_show)[8:].decode("utf-8"))
                common_state = json.loads(archive.read(common_bundle)[8:].decode("utf-8"))
                skin_trees = [tree for _kind, tree in skin_state]
                show_trees = [tree for _kind, tree in show_state]
                common_trees = [tree for _kind, tree in common_state]
                self.assertEqual(skin_trees[0]["m_Name"], "hero_gusion_skin04_add.unity3d")
                self.assertIn("hero_gusion_skin04_add.prefab", skin_trees[0]["m_Container"][0]["first"])
                self.assertEqual(skin_trees[1]["m_Name"], "hero_gusion_skin04_add")
                self.assertEqual(skin_trees[2]["m_EffectName"], "next_gusion_skill_skin04_add")
                self.assertEqual(show_trees[0]["m_Name"], "heroshow_ip04_add.unity3d")
                self.assertIn("heroshow_ip04_add.prefab", show_trees[0]["m_Container"][0]["first"])
                self.assertEqual(show_trees[1]["m_Name"], "heroshow_ip04_add")
                self.assertIn("heroshow_ip04_add.prefab", common_trees[0]["m_Container"][0]["first"])
                self.assertEqual(common_trees[2]["m_ShowPath"], "heroshow_ip04_add")
                self.assertEqual(archive.read(dependency), b"donor-dependency")
                self.assertEqual(archive.read(f"{prefix}/h/keep_base.unity3d"), b"keep-base")
                self.assertIsNone(archive.testzip())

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
            self.assertGreaterEqual(report["changedObjects"], 3)
            trees = [(obj.type.name, obj.tree) for obj in final_env.objects]
            bundle = next(tree for kind, tree in trees if kind == "AssetBundle")
            game_objects = [tree for kind, tree in trees if kind == "GameObject"]
            behaviour = next(tree for kind, tree in trees if kind == "MonoBehaviour")
            self.assertIn("hero_mike_high_add.unity3d", bundle["m_Name"])
            self.assertIn("hero_mike_high_add.prefab", bundle["m_Container"][0]["first"])
            self.assertEqual(game_objects[0]["m_Name"], "hero_mike_high_add")
            # Only the exact top-level model identity moves. Other nested
            # GameObjects are not blindly renamed because some belong to the rig.
            self.assertEqual(game_objects[1]["m_Name"], "hero_mike_skin09_add")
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
            self.assertTrue(report["mapping"][0]["unityAssetRetargeted"])
            with zipfile.ZipFile(output) as archive:
                self.assertTrue(archive.read(target).startswith(b"UnityFS\x00"))
                self.assertEqual(
                    archive.read("Documents/dragon2017/Assets/Audio/ios/original.bnk"),
                    b"preserve-me",
                )
                self.assertIsNone(archive.testzip())


    def test_skin_alias_retargets_related_effect_names_but_not_other_heroes(self):
        tree = {
            "m_Name": "next_gusion_skill_skin06_add",
            "m_OtherHero": "next_miya_skill_skin06_add",
        }
        rewritten, count = bridge._rewrite_strings(
            tree,
            "hero_gusion_skin06_add",
            "hero_gusion_skin04_add",
            "06",
        )
        self.assertGreater(count, 0)
        self.assertEqual(rewritten["m_Name"], "next_gusion_skill_skin04_add")
        self.assertEqual(rewritten["m_OtherHero"], "next_miya_skill_skin06_add")

    def test_new_android_dependency_retargets_gusion_skill_effect_references(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "venom.zip"
            donor = root / "k.zip"
            output = root / "merged.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android"
            base_skin = f"{prefix}/h/hero_gusion_skin04_add.unity3d"
            donor_skin = f"{prefix}/h/hero_gusion_skin06_add.unity3d"
            dependency = f"{prefix}/zzp1_n/gusion_k_skill_dependency.unity3d"

            donor_skin_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]
            dependency_objects = [
                ("AssetBundle", {
                    "m_Name": "gusion_k_skill_dependency.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/next_gusion_skill_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "next_gusion_skill_skin06_add"}),
                ("MonoBehaviour", {
                    "m_Name": "GusionSkill",
                    "m_EffectName": "next_gusion_skill_skin06_add",
                }),
            ]
            def unityfs(objects):
                return b"UnityFS\x00" + json.dumps(objects).encode("utf-8")

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_skin, b"base-slot")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_skin, unityfs(donor_skin_objects))
                archive.writestr(dependency, unityfs(dependency_objects))

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False,
                )
                with zipfile.ZipFile(output) as archive:
                    payload = archive.read(dependency)
                    check_file = root / "dependency-check.unity3d"
                    check_file.write_bytes(payload)
                    check_env = fake_unitypy_load(check_file)
                    effect_names = [
                        obj.tree.get("m_Name")
                        for obj in check_env.objects
                        if obj.tree.get("m_Name")
                    ]
                    effect_value = next(
                        obj.tree["m_EffectName"]
                        for obj in check_env.objects
                        if "m_EffectName" in obj.tree
                    )

            self.assertEqual(report["retargetedDependencyCount"], 1)
            self.assertEqual(report["unscannedDependencyCount"], 0)
            dependency_report = next(
                item for item in report["addedBundleMapping"]
                if item["replacement"] == dependency
            )
            self.assertTrue(dependency_report["unityAssetRetargeted"])
            self.assertIn("next_gusion_skill_skin04_add", effect_names)
            self.assertEqual(effect_value, "next_gusion_skill_skin04_add")


    def test_android_ui_icon_bundle_matches_by_assetbundle_container_hero_identity(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base-ui.zip"
            donor = root / "donor-ui.zip"
            output = root / "ui-replaced.zip"
            base_bundle = "com.mobile.legends/Documents/dragon2017/assets/UI/android/Hero10794_add.unity3d"
            donor_bundle = "com.mobile.legends/Documents/dragon2017/assets/UI/android/Hero107910_add.unity3d"

            def ui_bundle(skin_bundle_name, skin_prefab, hero_prefab, gameobject_name):
                return b"UnityFS\x00" + json.dumps([
                    ("AssetBundle", {
                        "m_Name": skin_bundle_name + ".unity3d",
                        "m_AssetBundleName": "assets/res_version/android/ui/android/" + skin_bundle_name + ".unity3d",
                        "m_Container": [
                            {"first": "assets/ui/prefabs/img/" + skin_prefab + ".prefab",
                             "second": {"asset": {"m_FileID": 0, "m_PathID": 101}}},
                            {"first": "assets/ui/prefabs/tempprefabs/heroskin/" + hero_prefab + ".prefab",
                             "second": {"asset": {"m_FileID": 0, "m_PathID": 102}}},
                        ],
                        "m_Dependencies": ["assets/res_version/android/art/android/shadervariants_add.unity3d"],
                    }),
                    ("GameObject", {"m_Name": gameobject_name}),
                    ("GameObject", {"m_Name": hero_prefab}),
                ]).encode("utf-8")

            base_payload = ui_bundle("Hero10794_add", "hero10794_add", "hero791_add", "Hero10794_add")
            donor_payload = ui_bundle("Hero107910_add", "hero107910_add", "hero791_add", "Hero107910_add")
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_bundle, base_payload)
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_bundle, donor_payload)

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=False, include_ui=True,
                )
                with zipfile.ZipFile(output) as archive:
                    output_payload = archive.read(base_bundle)
                    check_path = root / "ui-icon-check.unity3d"
                    check_path.write_bytes(output_payload)
                    check_env = fake_unitypy_load(check_path)
                    bundle_tree = next(
                        obj.tree for obj in check_env.objects if obj.type.name == "AssetBundle"
                    )
                    gameobject_names = [
                        obj.tree.get("m_Name")
                        for obj in check_env.objects
                        if obj.type.name == "GameObject"
                    ]

            self.assertTrue(report["ok"])
            self.assertEqual(report["replacedBundles"], 1)
            self.assertEqual(report["addedBundleCount"], 0)
            self.assertEqual(report["mapping"][0]["matchReason"],
                             "assetbundle-container-heroskin-prefab")
            self.assertTrue(report["mapping"][0]["unityAssetRetargeted"])
            # The skin-specific UI prefab is retained at the donor's matching
            # container slot; the common hero identity remains in entry two.
            self.assertEqual(
                bundle_tree["m_Container"][0]["first"],
                "assets/ui/prefabs/img/Hero10794_add.prefab",
            )
            self.assertIn(
                "hero791_add.prefab",
                bundle_tree["m_Container"][1]["first"].casefold(),
            )
            self.assertEqual(gameobject_names[0], "Hero10794_add")
            self.assertEqual(bundle_tree["m_AssetBundleName"],
                             "assets/res_version/android/ui/android/Hero10794_add.unity3d")


    def test_verde_style_retarget_preserves_bones_avatars_and_animation_clips(self):
        aliases = [("hero_gusion_skin06_add", "hero_gusion_skin04_add")]

        rig_game_object = {
            "m_Name": "hero_gusion_skin06_add",
            "m_BoneName": "hero_gusion_skin06_root",
        }
        preserved, preserved_count = bridge._rewrite_unity_object_typetree(
            rig_game_object,
            "GameObject",
            aliases,
            object_path_id=701,
            rig_gameobject_path_ids={701},
        )
        self.assertEqual(preserved_count, 0)
        self.assertEqual(preserved["m_Name"], "hero_gusion_skin06_add")
        self.assertEqual(preserved["m_BoneName"], "hero_gusion_skin06_root")

        animation_clip = {
            "m_Name": "hero_gusion_skin06_skill01",
            "m_ClipBindingConstant": {
                "genericBindings": [{"path": "hero_gusion_skin06_root"}]
            },
        }
        clip_after, clip_count = bridge._rewrite_unity_object_typetree(
            animation_clip, "AnimationClip", aliases
        )
        self.assertEqual(clip_count, 0)
        self.assertEqual(clip_after, animation_clip)

        avatar = {"m_Name": "hero_gusion_skin06_avatar"}
        avatar_after, avatar_count = bridge._rewrite_unity_object_typetree(
            avatar, "Avatar", aliases
        )
        self.assertEqual(avatar_count, 0)
        self.assertEqual(avatar_after["m_Name"], "hero_gusion_skin06_avatar")

        root_model = {"m_Name": "hero_gusion_skin06_add"}
        root_after, root_count = bridge._rewrite_unity_object_typetree(
            root_model, "GameObject", aliases, object_path_id=702,
            rig_gameobject_path_ids=set()
        )
        self.assertGreater(root_count, 0)
        self.assertEqual(root_after["m_Name"], "hero_gusion_skin04_add")

    def test_duplicate_effect_internal_names_are_uniquified_from_container_paths(self):
        root = FakeRoot()
        bundle = FakeObject("AssetBundle", {
            "m_Container": [
                {
                    "first": "assets/art/android/zzp1_n/next_gusion_basic_skin04_add.prefab",
                    "second": {"asset": {"m_FileID": 0, "m_PathID": 2}},
                },
                {
                    "first": "assets/art/android/zzp1_n/next_gusion_ultimate_skin04_add.prefab",
                    "second": {"asset": {"m_FileID": 0, "m_PathID": 3}},
                },
            ]
        }, root, path_id=1)
        # Two copied effect files can carry the same internal root name.
        # Their distinct container paths must give each root its own identity.
        basic = FakeObject("GameObject", {"m_Name": "next_gusion_basic_skin04_add"}, root, path_id=2)
        ultimate = FakeObject("GameObject", {"m_Name": "next_gusion_basic_skin04_add"}, root, path_id=3)

        changed = bridge._align_assetbundle_container_root_names(
            [bundle, basic, ultimate], set(), apply=True
        )

        self.assertEqual(changed, 1)
        self.assertEqual(basic.tree["m_Name"], "next_gusion_basic_skin04_add")
        self.assertEqual(ultimate.tree["m_Name"], "next_gusion_ultimate_skin04_add")
        self.assertNotEqual(basic.tree["m_Name"], ultimate.tree["m_Name"])

    def test_one_gameobject_cannot_back_two_differently_named_container_roots(self):
        root = FakeRoot()
        bundle = FakeObject("AssetBundle", {
            "m_Container": [
                {
                    "first": "assets/art/android/zzp1_n/next_gusion_basic_skin04_add.prefab",
                    "second": {"asset": {"m_FileID": 0, "m_PathID": 2}},
                },
                {
                    "first": "assets/art/android/zzp1_n/next_gusion_ultimate_skin04_add.prefab",
                    "second": {"asset": {"m_FileID": 0, "m_PathID": 2}},
                },
            ]
        }, root, path_id=1)
        shared = FakeObject("GameObject", {"m_Name": "next_gusion_basic_skin04_add"}, root, path_id=2)

        with self.assertRaisesRegex(bridge.SkinReplacementError, "multiple internal names"):
            bridge._align_assetbundle_container_root_names(
                [bundle, shared], set(), apply=True
            )
        self.assertEqual(shared.tree["m_Name"], "next_gusion_basic_skin04_add")

    def test_verde_style_effect_internal_names_are_retargeted_but_rig_fields_are_not(self):
        aliases = [("hero_gusion_skin06_add", "hero_gusion_skin04_add")]
        effect = {
            "m_Name": "next_gusion_skill_skin06_add",
            "m_EffectName": "next_gusion_skill_skin06_add",
            "m_SkeletonName": "hero_gusion_skin06_root",
            "m_AnimationClip": "hero_gusion_skin06_attack",
        }
        updated, count = bridge._rewrite_unity_object_typetree(
            effect, "MonoBehaviour", aliases
        )
        self.assertGreater(count, 0)
        self.assertEqual(updated["m_Name"], "next_gusion_skill_skin04_add")
        self.assertEqual(updated["m_EffectName"], "next_gusion_skill_skin04_add")
        self.assertEqual(updated["m_SkeletonName"], "hero_gusion_skin06_root")
        self.assertEqual(updated["m_AnimationClip"], "hero_gusion_skin06_attack")

    def test_verde_style_external_cab_paths_change_without_reordering_file_ids(self):
        external_a = types.SimpleNamespace(
            path="archive:/CAB-123/hero_gusion_skin06_add.unity3d",
            guid=b"a" * 16,
            type=0,
        )
        external_b = types.SimpleNamespace(
            path="archive:/CAB-456/shared_common.unity3d",
            guid=b"b" * 16,
            type=0,
        )
        assets_file = types.SimpleNamespace(externals=[external_a, external_b])

        changed = bridge._retarget_external_table(
            assets_file,
            [("hero_gusion_skin06_add", "hero_gusion_skin04_add")],
        )

        self.assertGreater(changed, 0)
        self.assertIn("hero_gusion_skin04_add", external_a.path)
        self.assertEqual(external_b.path, "archive:/CAB-456/shared_common.unity3d")
        self.assertIs(assets_file.externals[0], external_a)
        self.assertIs(assets_file.externals[1], external_b)


    def test_android_skin_dependency_path_is_retargeted_to_target_slot(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "output.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android"
            base_skin = f"{prefix}/h/hero_gusion_skin04_add.unity3d"
            donor_skin = f"{prefix}/h/hero_gusion_skin06_add.unity3d"
            donor_dependency = (
                f"{prefix}/zzp1_n/next_gusion_skill_skin06_add.unity3d"
            )
            target_dependency = (
                f"{prefix}/zzp1_n/next_gusion_skill_skin04_add.unity3d"
            )

            main_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]
            dependency_objects = [
                ("AssetBundle", {
                    "m_Name": "next_gusion_skill_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/next_gusion_skill_skin06_add.prefab",
                        "second": {"asset": {"m_FileID": 0, "m_PathID": 2}},
                    }],
                }),
                # Intentionally stale internal name: Verde 2.0.24 corrects the
                # container root to the final asset filename.
                ("GameObject", {"m_Name": "old_gusion_effect_root"}),
                ("MonoBehaviour", {
                    "m_EffectName": "next_gusion_skill_skin06_add"
                }),
            ]

            def unityfs(objects):
                return b"UnityFS\x00" + json.dumps(objects).encode("utf-8")

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_skin, b"base-skin-slot")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_skin, unityfs(main_objects))
                archive.writestr(donor_dependency, unityfs(dependency_objects))

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False,
                )

            self.assertTrue(report["ok"])
            self.assertEqual(report["addedBundleCount"], 1)
            dependency_report = report["addedBundleMapping"][0]
            self.assertEqual(dependency_report["base"], target_dependency)
            self.assertTrue(dependency_report["unityAssetRetargeted"])

            with zipfile.ZipFile(output) as archive:
                self.assertIn(target_dependency, archive.namelist())
                self.assertNotIn(donor_dependency, archive.namelist())
                payload = archive.read(target_dependency)
                self.assertTrue(payload.startswith(b"UnityFS\x00"))
                check_path = root / "dependency-check.unity3d"
                check_path.write_bytes(payload)
                check_env = fake_unitypy_load(check_path)
                assetbundle = next(
                    obj.tree for obj in check_env.objects
                    if obj.type.name == "AssetBundle"
                )
                game_object = next(
                    obj.tree for obj in check_env.objects
                    if obj.type.name == "GameObject"
                )
                behaviour = next(
                    obj.tree for obj in check_env.objects
                    if obj.type.name == "MonoBehaviour"
                )
                self.assertEqual(
                    assetbundle["m_Name"], "next_gusion_skill_skin04_add.unity3d"
                )
                self.assertIn(
                    "next_gusion_skill_skin04_add.prefab",
                    assetbundle["m_Container"][0]["first"],
                )
                self.assertEqual(
                    game_object["m_Name"], "next_gusion_skill_skin04_add"
                )
                self.assertEqual(
                    behaviour["m_EffectName"], "next_gusion_skill_skin04_add"
                )
                self.assertIsNone(archive.testzip())



    def test_android_audio_skin_path_is_retargeted_to_base_slot_and_payload_is_unchanged(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "output.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets"
            base_skin = f"{prefix}/Art/android/h/hero_gusion_skin04_add.unity3d"
            donor_skin = f"{prefix}/Art/android/h/hero_gusion_skin06_add.unity3d"
            base_audio = f"{prefix}/Audio/android/hero_gusion_skin04_voice.bnk"
            donor_audio = f"{prefix}/Audio/android/hero_gusion_skin06_voice.bnk"
            skin_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]

            def unityfs(objects):
                return b"UnityFS\x00" + json.dumps(objects).encode("utf-8")

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_skin, b"base-skin")
                archive.writestr(base_audio, b"original-bnk")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_skin, unityfs(skin_objects))
                archive.writestr(donor_audio, b"donor-bnk-payload")

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False, include_audio=True,
                )

            self.assertTrue(report["ok"])
            self.assertEqual(report["audioMapping"][0]["base"], base_audio)
            self.assertEqual(report["retargetedAudioPaths"], [
                {"from": donor_audio, "to": base_audio}
            ])
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_audio), b"donor-bnk-payload")
                self.assertNotIn(donor_audio, archive.namelist())

    def test_rejects_identical_base_and_donor_archives(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "same-base.zip"
            donor = root / "same-donor.zip"
            output = root / "must-not-be-created.zip"
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(
                    "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_gusion_skin04_add.unity3d",
                    b"same-package",
                )
            donor.write_bytes(base.read_bytes())

            with self.assertRaisesRegex(bridge.SkinReplacementError, "identical"):
                bridge.merge_skin_packages(str(base), str(donor), str(output))
            self.assertFalse(output.exists())

    def test_android_skin_replacement_rejects_dependency_only_donor_without_mapped_hero_model(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "gusion-target.zip"
            donor = root / "gusion-donor.zip"
            output = root / "must-not-succeed.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android"

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(
                    f"{prefix}/h/hero_gusion_skin04_add.unity3d",
                    b"target-model",
                )
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(
                    f"{prefix}/zzp1_n/gusion_k_skill_dependency.unity3d",
                    b"dependency-only-donor",
                )

            with self.assertRaisesRegex(bridge.SkinReplacementError, "no mapped Art bundle"):
                bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False,
                )
            self.assertFalse(output.exists())

    def test_skin_replacement_rejects_explicitly_different_hero_families(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "output.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android/h"
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(f"{prefix}/hero_miya_skin04_add.unity3d", b"base")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(f"{prefix}/hero_gusion_skin06_add.unity3d", b"donor")

            with self.assertRaisesRegex(bridge.SkinReplacementError, "different heroes"):
                bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False,
                )

    def test_opaque_dependency_is_rejected_when_its_skin_slot_path_must_change(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "output.zip"
            prefix = "com.mobile.legends/Documents/dragon2017/assets/Art/android"
            base_skin = f"{prefix}/h/hero_gusion_skin04_add.unity3d"
            donor_skin = f"{prefix}/h/hero_gusion_skin06_add.unity3d"
            donor_dependency = f"{prefix}/zzp1_n/next_gusion_skill_skin06_add.unity3d"
            skin_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/android/h/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_skin, b"base-skin")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(
                    donor_skin,
                    b"UnityFS\x00" + json.dumps(skin_objects).encode("utf-8"),
                )
                archive.writestr(donor_dependency, b"opaque-not-unityfs")

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                with self.assertRaisesRegex(bridge.SkinReplacementError, "readable UnityFS"):
                    bridge.merge_skin_packages(
                        str(base), str(donor), str(output),
                        include_art=True, include_ui=False,
                    )


    def test_default_skin_target_keeps_model_and_leaves_default_effects_in_base(self):
        import shutil
        from unittest.mock import patch

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "replacement.zip"
            base_model = "Assets/Art/ios/c/hero_gusion_skin.unity3d"
            base_effect = "Assets/Art/ios/e/next_gusion_skill.unity3d"
            donor_model = "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d"
            donor_effect = "Assets/Art/ios/e/next_gusion_skill_skin06_add.unity3d"
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_model, b"base-model")
                archive.writestr(base_effect, b"base-default-effect")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_model, b"donor-model")
                archive.writestr(donor_effect, b"donor-owned-skin-effect")

            def fake_retarget(source, destination, *args, **kwargs):
                shutil.copyfile(source, destination)
                return {
                    "retargeted": True,
                    "changedStrings": 1,
                    "changedObjects": 1,
                    "splitReferences": [],
                    "splitReferencesScanned": True,
                }

            with patch.object(bridge, "_retarget_unity_bundle", side_effect=fake_retarget):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False, include_audio=False,
                )

            self.assertTrue(report["skinReplacementPlan"]["skinSlot"]["targetIsDefault"])
            self.assertTrue(report["skinReplacementPlan"]["skinSlot"]["defaultTargetModelOnly"])
            self.assertEqual(report["replacedBundles"], 1)
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_model), b"donor-model")
                self.assertEqual(archive.read(base_effect), b"base-default-effect")

    def test_restore_zip_is_an_exact_copy_of_original_base_package(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "base.zip"
            donor = root / "donor.zip"
            output = root / "replacement.zip"
            original_payload = b"original-base-payload"
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr("Assets/Audio/ios/voice.bnk", original_payload)
                archive.writestr("Assets/Art/ios/base.unity3d", b"base-art")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr("Assets/Audio/ios/voice.bnk", b"donor-audio")

            report = bridge.merge_skin_packages(
                str(base), str(donor), str(output),
                include_art=False, include_ui=False, include_audio=True,
            )
            restore_path = Path(report["restoreOutput"])
            self.assertTrue(restore_path.is_file())
            with zipfile.ZipFile(base) as original, zipfile.ZipFile(restore_path) as restore:
                self.assertEqual(original.read("Assets/Audio/ios/voice.bnk"), restore.read("Assets/Audio/ios/voice.bnk"))
                self.assertEqual(original.read("Assets/Art/ios/base.unity3d"), restore.read("Assets/Art/ios/base.unity3d"))
                self.assertIsNone(restore.testzip())



    def test_ios_numbered_skin_slot_maps_and_keeps_retargeted_split_dependencies(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "ios-target-skin04.zip"
            donor = root / "ios-donor-skin06.zip"
            output = root / "ios-replaced.zip"

            base_model = "Assets/Art/ios/c/hero_gusion_skin04_add.unity3d"
            base_effect = "Assets/Art/ios/h/next_gusion_skill_skin04_add.unity3d"
            donor_model = "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d"
            donor_effect = "Assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d"
            donor_split = "Assets/Art/ios/zzp1_n/gusion_skill_dependency.unity3d"

            def unityfs(objects):
                return b"UnityFS\x00" + json.dumps(objects).encode("utf-8")

            model_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/ios/c/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]
            wrapper_objects = [
                ("AssetBundle", {
                    "m_Name": "next_gusion_skill_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/ios/zzp1_n/gusion_skill_dependency.unity3d"
                    }, {
                        "first": "assets/art/ios/h/next_gusion_skill_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "next_gusion_skill_skin06_add"}),
                ("MonoBehaviour", {
                    "m_Name": "GusionSkillEffect",
                    "m_EffectName": "next_gusion_skill_skin06_add",
                }),
            ]
            split_objects = [
                ("AssetBundle", {
                    "m_Name": "gusion_skill_dependency.unity3d",
                    "m_Container": [{
                        "first": "assets/art/ios/zzp1_n/next_gusion_skill_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "next_gusion_skill_skin06_add"}),
                ("MonoBehaviour", {
                    "m_Name": "GusionSkillEffectDependency",
                    "m_EffectName": "next_gusion_skill_skin06_add",
                }),
            ]

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_model, b"base-model")
                archive.writestr(base_effect, b"base-effect")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_model, unityfs(model_objects))
                archive.writestr(donor_effect, unityfs(wrapper_objects))
                archive.writestr(donor_split, unityfs(split_objects))

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False, include_audio=False,
                )

            self.assertTrue(report["ok"])
            self.assertEqual(report["replacedBundles"], 2)
            self.assertEqual(report["addedBundleCount"], 1)
            plan = report["skinReplacementPlan"]
            self.assertEqual(plan["skinSlot"]["hero"], "gusion")
            self.assertEqual(plan["skinSlot"]["sourceSkinSlot"], "06")
            self.assertEqual(plan["skinSlot"]["targetSkinSlot"], "04")
            self.assertEqual(plan["wrapperSplit"]["wrapperCount"], 1)
            self.assertEqual(len(plan["wrapperSplit"]["resolvedReferences"]), 1)
            self.assertEqual(plan["wrapperSplit"]["unresolvedReferences"], [])

            with zipfile.ZipFile(output) as archive:
                self.assertIsNone(archive.testzip())
                replaced_effect = root / "replaced-effect.unity3d"
                replaced_split = root / "replaced-split.unity3d"
                replaced_effect.write_bytes(archive.read(base_effect))
                replaced_split.write_bytes(archive.read(donor_split))
                effect_env = fake_unitypy_load(replaced_effect)
                split_env = fake_unitypy_load(replaced_split)

                effect_names = [obj.tree.get("m_Name", "") for obj in effect_env.objects]
                effect_values = [
                    obj.tree.get("m_EffectName")
                    for obj in effect_env.objects
                    if "m_EffectName" in obj.tree
                ]
                split_names = [obj.tree.get("m_Name", "") for obj in split_env.objects]
                split_values = [
                    obj.tree.get("m_EffectName")
                    for obj in split_env.objects
                    if "m_EffectName" in obj.tree
                ]

                self.assertIn("next_gusion_skill_skin04_add", effect_names)
                self.assertEqual(effect_values, ["next_gusion_skill_skin04_add"])
                self.assertIn("next_gusion_skill_skin04_add", split_names)
                self.assertEqual(split_values, ["next_gusion_skill_skin04_add"])



    def test_legacy_clint_effect_internal_names_are_retargeted_without_touching_other_heroes(self):
        clint_tree = {
            "m_Name": "newcowboy_skill01_add",
            "m_EffectName": "newcowboy_skill01_add",
        }
        aliases = [("hero_clint_skin06_add", "hero_clint_skin04_add")]
        rewritten, count = bridge._rewrite_unity_object_typetree(
            clint_tree, "MonoBehaviour", aliases
        )
        self.assertGreater(count, 0)
        self.assertEqual(rewritten["m_Name"], "clint_skill01_add")
        self.assertEqual(rewritten["m_EffectName"], "clint_skill01_add")

        gusion_tree = {"m_Name": "newcowboy_skill01_add"}
        rewritten, count = bridge._rewrite_unity_object_typetree(
            gusion_tree, "MonoBehaviour",
            [("hero_gusion_skin06_add", "hero_gusion_skin04_add")],
        )
        self.assertEqual(count, 0)
        self.assertEqual(rewritten["m_Name"], "newcowboy_skill01_add")



    def test_ios_skin_portrait_bundle_uses_unique_assetbundle_hero_identity(self):
        import shutil

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "ios-target.zip"
            donor = root / "ios-donor.zip"
            output = root / "ios-portrait-replaced.zip"
            base_model = "Assets/Art/ios/c/hero_gusion_skin04_add.unity3d"
            donor_model = "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d"
            base_portrait = "Assets/UI/ios/Hero107910_add.unity3d"
            donor_portrait = "Assets/UI/ios/Hero107911_add.unity3d"

            def unityfs(objects):
                return b"UnityFS\\x00" + json.dumps(objects).encode("utf-8")

            model_objects = [
                ("AssetBundle", {
                    "m_Name": "hero_gusion_skin06_add.unity3d",
                    "m_Container": [{
                        "first": "assets/art/ios/c/hero_gusion_skin06_add.prefab"
                    }],
                }),
                ("GameObject", {"m_Name": "hero_gusion_skin06_add"}),
            ]
            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_model, unityfs(model_objects))
                archive.writestr(base_portrait, unityfs(model_objects))
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_model, unityfs(model_objects))
                archive.writestr(donor_portrait, unityfs(model_objects))

            def fake_retarget(source, destination, *args, **kwargs):
                shutil.copyfile(source, destination)
                return {
                    "retargeted": True,
                    "changedStrings": 1,
                    "changedObjects": 1,
                    "splitReferences": [],
                    "splitReferencesScanned": True,
                }

            def fake_hero_index(archive, info):
                return {"gusion"}

            fake_module = types.SimpleNamespace(load=fake_unitypy_load)
            with patch.dict(sys.modules, {"UnityPy": fake_module}), \
                 patch.object(bridge, "_zip_assetbundle_container_hero_keys", side_effect=fake_hero_index), \
                 patch.object(bridge, "_retarget_unity_bundle", side_effect=fake_retarget):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=True, include_audio=False,
                )

            self.assertTrue(report["ok"])
            ui_mapping = next(
                row for row in report["mapping"]
                if row["replacement"] == donor_portrait
            )
            self.assertEqual(ui_mapping["base"], base_portrait)
            self.assertEqual(ui_mapping["matchReason"], "assetbundle-container-heroskin-prefab")
            with zipfile.ZipFile(output) as archive:
                self.assertIsNotNone(archive.getinfo(base_portrait))
                self.assertIsNone(archive.testzip())



    def test_ios_skin_specific_bnk_name_retargets_to_owned_target_slot_byte_preserved(self):
        import shutil

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / "ios-target.zip"
            donor = root / "ios-donor.zip"
            output = root / "ios-audio-replaced.zip"
            base_model = "Documents/dragon2017/assets/Art/ios/c/hero_gusion_skin04_add.unity3d"
            donor_model = "Documents/dragon2017/assets/Art/ios/c/hero_gusion_skin06_add.unity3d"
            base_audio = "Documents/dragon2017/assets/Audio/ios/hero_gusion_skin04_voice.bnk"
            donor_audio = "Documents/dragon2017/assets/Audio/ios/hero_gusion_skin06_voice.bnk"
            donor_payload = b"\x00VERDE_STYLE_GUSION_AUDIO\xff"

            with zipfile.ZipFile(base, "w") as archive:
                archive.writestr(base_model, b"UnityFS\\x00base")
                archive.writestr(base_audio, b"base-audio")
            with zipfile.ZipFile(donor, "w") as archive:
                archive.writestr(donor_model, b"UnityFS\\x00donor")
                archive.writestr(donor_audio, donor_payload)

            def fake_retarget(source, destination, *args, **kwargs):
                shutil.copyfile(source, destination)
                return {
                    "retargeted": True,
                    "changedStrings": 1,
                    "changedObjects": 1,
                    "splitReferences": [],
                    "splitReferencesScanned": True,
                }

            with patch.object(bridge, "_retarget_unity_bundle", side_effect=fake_retarget):
                report = bridge.merge_skin_packages(
                    str(base), str(donor), str(output),
                    include_art=True, include_ui=False, include_audio=True,
                )

            self.assertTrue(report["ok"])
            self.assertEqual(report["counts"]["audio"], 1)
            self.assertEqual(report["replacedAudioFiles"], 1)
            self.assertEqual(report["retargetedAudioPaths"], [
                {"from": donor_audio, "to": base_audio}
            ])
            self.assertTrue(report["audioMapping"][0]["bytePreserved"])
            with zipfile.ZipFile(output) as archive:
                self.assertEqual(archive.read(base_audio), donor_payload)
                self.assertNotIn(donor_audio, archive.namelist())
                self.assertIsNone(archive.testzip())


if __name__ == "__main__":
    unittest.main()
