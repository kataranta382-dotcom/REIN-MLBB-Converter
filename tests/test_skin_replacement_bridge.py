import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from python.skin_replacement_bridge import (
    SkinReplacementError,
    detect_skin_package_platform,
    merge_skin_packages,
    _canonical_hero_role_bundle_key,
    _rewrite_unity_object_typetree,
    _scan_unity_split_references,
)
from tools.prepare_nix_catalog import extract_embedded_http_urls


class SkinReplacementBridgeTests(unittest.TestCase):
    def test_nix_embedded_url_scanner_preserves_https_hosts(self):
        payload = (
            b"\x00asset=https://cdn.example.net/Heroes/Splash/Aamon.png "
            b"and https://api.example.net/v1/catalog\x00"
        )
        urls = extract_embedded_http_urls(payload)
        self.assertIn("https://cdn.example.net/Heroes/Splash/Aamon.png", urls)
        self.assertIn("https://api.example.net/v1/catalog", urls)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.base = self.root / "base.zip"
        self.replacement = self.root / "replacement.zip"
        self.output = self.root / "result.zip"

    def tearDown(self):
        self.temp.cleanup()

    def make_archives(self, base_entries, replacement_entries):
        with zipfile.ZipFile(self.base, "w") as archive:
            for name, data in base_entries.items():
                archive.writestr(name, data)
        with zipfile.ZipFile(self.replacement, "w") as archive:
            for name, data in replacement_entries.items():
                archive.writestr(name, data)

    def test_split_reference_scan_releases_unitypy_graph_on_success_and_failure(self):
        import sys
        from types import SimpleNamespace

        bundle = self.root / "wrapper.unity3d"
        bundle.write_bytes(b"UnityFS\\x00")

        fake_object = SimpleNamespace(
            type=SimpleNamespace(name="AssetBundle"),
            assets_file=None,
            read_typetree=lambda: {"m_Name": "wrapper"},
        )
        fake_environment = SimpleNamespace(objects=[fake_object])
        fake_unitypy = SimpleNamespace(load=lambda _path: fake_environment)

        with patch.dict(sys.modules, {"UnityPy": fake_unitypy}), patch("gc.collect") as collect:
            self.assertEqual(_scan_unity_split_references(bundle), [])
        collect.assert_called()

        def fail_load(_path):
            raise RuntimeError("simulated UnityPy scan failure")

        failing_unitypy = SimpleNamespace(load=fail_load)
        with patch.dict(sys.modules, {"UnityPy": failing_unitypy}), patch("gc.collect") as collect:
            with self.assertRaisesRegex(SkinReplacementError, "Wrapper split scan failed"):
                _scan_unity_split_references(bundle)
        collect.assert_called()

    def test_replaces_every_matching_art_and_ui_bundle_and_preserves_other_files(self):
        self.make_archives(
            {
                "Documents/dragon2017/assets/Art/ios/hero.unity3d": b"old-model",
                "Documents/dragon2017/assets/Art/ios/effect.unity3d": b"old-effect",
                "Documents/dragon2017/assets/UI/ios/portrait.unity3d": b"old-portrait",
                "Documents/dragon2017/assets/Audio-iOS-BNK/music.bnk": b"keep-audio",
                "Documents/dragon2017/config.json": b"keep-config",
            },
            {
                "Assets/Art/iOS/hero.unity3d": b"new-model",
                "Assets/Art/iOS/effect.unity3d": b"new-effect",
                "Assets/UI/iOS/portrait.unity3d": b"new-portrait",
            },
        )

        result = merge_skin_packages(str(self.base), str(self.replacement), str(self.output))

        self.assertTrue(result["ok"])
        self.assertEqual(result["replacedBundles"], 3)
        self.assertEqual(result["counts"], {"art": 2, "ui": 1})
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(archive.read("Documents/dragon2017/assets/Art/ios/hero.unity3d"), b"new-model")
            self.assertEqual(archive.read("Documents/dragon2017/assets/Art/ios/effect.unity3d"), b"new-effect")
            self.assertEqual(archive.read("Documents/dragon2017/assets/UI/ios/portrait.unity3d"), b"new-portrait")
            self.assertEqual(archive.read("Documents/dragon2017/assets/Audio-iOS-BNK/music.bnk"), b"keep-audio")
            self.assertEqual(archive.read("Documents/dragon2017/config.json"), b"keep-config")
            self.assertIsNone(archive.testzip())

    def test_refuses_ambiguous_basename_instead_of_guessing(self):
        self.make_archives(
            {
                "Assets/Art/iOS/A/hero.unity3d": b"base-a",
                "Assets/Art/iOS/B/hero.unity3d": b"base-b",
            },
            {"Assets/Art/iOS/hero.unity3d": b"replacement"},
        )
        with self.assertRaisesRegex(SkinReplacementError, "ambiguous"):
            merge_skin_packages(str(self.base), str(self.replacement), str(self.output))
        self.assertFalse(self.output.exists())


    def test_bundle_matching_uses_archive_paths_not_file_size(self):
        large_donor = b"replacement-payload" * 180000
        self.make_archives(
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": b"tiny-base"},
            {"assets/Art/ios/hero.unity3d": large_donor},
        )
        result = merge_skin_packages(
            str(self.base), str(self.replacement), str(self.output),
            include_art=True, include_ui=False,
        )
        self.assertEqual(result["replacedBundles"], 1)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero.unity3d"),
                large_donor,
            )

    def test_detects_ios_ready_package_with_mobile_legends_documents_root(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr(
                "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d",
                b"ios",
            )
        result = detect_skin_package_platform(str(self.replacement))
        self.assertEqual(result["platform"], "ios")

    def test_detects_android_replacement_with_package_root(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr(
                "com.mobile.legends/Documents/dragon2017/assets/Art/android/hero.unity3d",
                b"android",
            )
        result = detect_skin_package_platform(str(self.replacement))
        self.assertEqual(result["platform"], "android")

    def test_refuses_unknown_replacement_platform_instead_of_guessing(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr("assets/Art/hero.unity3d", b"unknown")
        with self.assertRaisesRegex(SkinReplacementError, "Hindi matukoy"):
            detect_skin_package_platform(str(self.replacement))

    def test_exact_path_large_bundle_is_streamed_without_unitypy_retarget_limit(self):
        from unittest.mock import patch
        payload = b"large-exact-path-payload" * 100
        self.make_archives(
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": b"base"},
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": payload},
        )
        with patch("python.skin_replacement_bridge.MAX_UNITY_BUNDLE_BYTES", 8):
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )
        self.assertEqual(result["replacedBundles"], 1)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero.unity3d"),
                payload,
            )

    def test_numbered_donor_bundle_runs_internal_retarget_and_preserves_target_path(self):
        payload = b"UnityFS\x00donor-bundle-payload"
        self.make_archives(
            {
                "Documents/dragon2017/assets/Art/ios/hero_mike_skin.unity3d": b"base-model",
            },
            {
                "assets/Art/ios/hero_mike_skin09_add.unity3d": payload,
            },
        )

        def fake_internal_retarget(source_path, output_path, source_stem, target_stem,
                                   alias_pairs=None, allow_no_changes=False):
            output_path.write_bytes(b"retargeted:" + source_path.read_bytes())
            return {
                "changedStrings": 3,
                "changedObjects": 2,
                "assetBundleObjects": 1,
                "namedObjectsUpdated": 1,
                "retargeted": True,
                "splitReferences": [],
                "splitReferencesScanned": True,
            }

        with patch(
            "python.skin_replacement_bridge._retarget_unity_bundle",
            side_effect=fake_internal_retarget,
        ) as unity_editor, patch(
            "python.skin_replacement_bridge._zip_assetbundle_container_hero_keys",
            side_effect=AssertionError("this exact Art mapping does not require UI container fallback"),
        ) as container_reader:
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )

        self.assertEqual(result["replacementMode"], "unity-internal-retarget")
        self.assertTrue(result["bundlePayloadModified"])
        self.assertTrue(result["bundlePayloadInspected"])
        self.assertEqual(result["internalRetargetedBundleCount"], 1)
        self.assertEqual(result["internalInspectedBundleCount"], 1)
        self.assertTrue(unity_editor.called)
        self.assertFalse(container_reader.called)
        self.assertEqual(result["mapping"][0]["base"],
                         "Documents/dragon2017/assets/Art/ios/hero_mike_skin.unity3d")
        self.assertEqual(result["mapping"][0]["replacement"],
                         "assets/Art/ios/hero_mike_skin09_add.unity3d")
        self.assertTrue(result["mapping"][0]["renamed"])
        self.assertTrue(result["mapping"][0]["internalRetargeted"])
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero_mike_skin.unity3d"),
                b"retargeted:" + payload,
            )
            self.assertNotIn("assets/Art/ios/hero_mike_skin09_add.unity3d", archive.namelist())

    def test_internal_name_retarget_updates_effect_family_but_preserves_rig_names(self):
        aliases = [("hero_mike_skin09_add", "hero_mike2_skin")]
        effect = {
            "effectPath": "Art/ios/next_mike_skill1_skin09_add.unity3d",
            "display": "unchanged label",
        }
        updated, changed = _rewrite_unity_object_typetree(
            effect, "MonoBehaviour", aliases
        )
        self.assertGreater(changed, 0)
        self.assertEqual(updated["effectPath"], "Art/ios/next_mike2_skill1.unity3d")
        self.assertEqual(updated["display"], "unchanged label")

        root, root_changes = _rewrite_unity_object_typetree(
            {"m_Name": "hero_mike_skin09_add"}, "GameObject", aliases, 7, set()
        )
        self.assertEqual(root["m_Name"], "hero_mike2_skin")
        self.assertEqual(root_changes, 1)

        freya_aliases = [("hero_freya_skin09_add", "hero_freya2_skin01_add")]
        skill_root, skill_root_changes = _rewrite_unity_object_typetree(
            {"m_Name": "Freya_Skill1"}, "GameObject", freya_aliases, 9, set()
        )
        # Unexported nested GameObject names are hierarchy identities. Only
        # the AssetBundle.m_Container-exported skill root is retargeted.
        self.assertEqual(skill_root["m_Name"], "Freya_Skill1")
        self.assertEqual(skill_root_changes, 0)

        rig, rig_changes = _rewrite_unity_object_typetree(
            {"m_Name": "hero_mike_skin09_add"}, "GameObject", aliases, 8, {8}
        )
        self.assertEqual(rig["m_Name"], "hero_mike_skin09_add")
        self.assertEqual(rig_changes, 0)

        animation, animation_changes = _rewrite_unity_object_typetree(
            {"m_Name": "hero_mike_skin09_add"}, "AnimationClip", aliases
        )
        self.assertEqual(animation["m_Name"], "hero_mike_skin09_add")
        self.assertEqual(animation_changes, 0)


    def test_cross_hero_role_keys_match_model_high_add_and_skill_slot_variants(self):
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "Documents/dragon2017/assets/Art/ios/hero_freya2_skin01_add.unity3d"
            ),
            "art:hero_skin",
        )
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "assets/Art/ios/hero_freya_skin09_add.unity3d"
            ),
            "art:hero_skin",
        )
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "Documents/dragon2017/assets/Art/ios/hero_freya2_high_add.unity3d"
            ),
            "art:hero_high_add",
        )
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "assets/Art/ios/hero_freya_skin09_high_add.unity3d"
            ),
            "art:hero_high_add",
        )
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "Documents/dragon2017/assets/Art/ios/next_freya2_skill1_skin01_add.unity3d"
            ),
            "art:next_skill1",
        )
        self.assertEqual(
            _canonical_hero_role_bundle_key(
                "assets/Art/ios/next_freya_skill1_skin09_add.unity3d"
            ),
            "art:next_skill1",
        )

    def test_freya_to_freya2_cross_hero_alias_maps_model_and_skill_bundles(self):
        self.make_archives(
            {
                "Documents/dragon2017/assets/Art/ios/hero_freya2_skin01_add.unity3d": b"base-model",
                "Documents/dragon2017/assets/Art/ios/hero_freya2_high_add.unity3d": b"base-high",
                "Documents/dragon2017/assets/Art/ios/next_freya2_skill1_skin01_add.unity3d": b"base-skill",
                "Documents/dragon2017/assets/UI/ios/Freya2/portrait.png": b"base-portrait",
            },
            {
                "assets/Art/ios/hero_freya_skin09_add.unity3d": b"UnityFS\x00donor-model",
                "assets/Art/ios/hero_freya_skin09_high_add.unity3d": b"UnityFS\x00donor-high",
                "assets/Art/ios/next_freya_skill1_skin09_add.unity3d": b"UnityFS\x00donor-skill",
                "assets/UI/ios/Freya/portrait.png": b"donor-portrait",
            },
        )

        def fake_internal_retarget(source_path, output_path, source_stem, target_stem,
                                   alias_pairs=None, allow_no_changes=False):
            output_path.write_bytes(b"internal:" + source_path.read_bytes())
            return {
                "changedStrings": 2,
                "changedObjects": 2,
                "assetBundleObjects": 1,
                "namedObjectsUpdated": 1,
                "retargeted": True,
                "splitReferences": [],
                "splitReferencesScanned": True,
            }

        with patch(
            "python.skin_replacement_bridge._retarget_unity_bundle",
            side_effect=fake_internal_retarget,
        ) as unity_editor:
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=True,
            )

        self.assertEqual(result["replacementMode"], "unity-internal-retarget")
        self.assertEqual(result["internalInspectedBundleCount"], 3)
        self.assertEqual(result["internalRetargetedBundleCount"], 3)
        self.assertEqual(result["renamedPackagePathCount"], 1)
        self.assertEqual(result["heroFamilyAlias"], {"from": "freya", "to": "freya2"})
        self.assertTrue(unity_editor.called)
        alias_pairs = {
            (item["from"], item["to"])
            for item in result["internalAliasPairs"]
        }
        self.assertIn(("hero_freya_skin09_add", "hero_freya2_skin01_add"), alias_pairs)
        self.assertIn(("hero_freya_skin09_high_add", "hero_freya2_high_add"), alias_pairs)
        self.assertIn(("next_freya_skill1_skin09_add", "next_freya2_skill1_skin01_add"), alias_pairs)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero_freya2_skin01_add.unity3d"),
                b"internal:UnityFS\x00donor-model",
            )
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero_freya2_high_add.unity3d"),
                b"internal:UnityFS\x00donor-high",
            )
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/next_freya2_skill1_skin01_add.unity3d"),
                b"internal:UnityFS\x00donor-skill",
            )
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/UI/ios/Freya2/portrait.png"),
                b"donor-portrait",
            )

    def test_android_cross_hero_alias_maps_model_and_skill_bundles(self):
        self.make_archives(
            {
                "Art/android/h/hero_freya2_skin04_add.unity3d": b"base-model",
                "Art/android/n/next_freya2_skill1_skin04_add.unity3d": b"base-skill",
            },
            {
                "Art/android/h/hero_freya_skin09_add.unity3d": b"UnityFS\x00donor-model",
                "Art/android/n/next_freya_skill1_skin09_add.unity3d": b"UnityFS\x00donor-skill",
            },
        )

        def fake_internal_retarget(source_path, output_path, source_stem, target_stem,
                                   alias_pairs=None, allow_no_changes=False):
            output_path.write_bytes(b"android-internal:" + source_path.read_bytes())
            return {
                "changedStrings": 2,
                "changedObjects": 2,
                "assetBundleObjects": 1,
                "namedObjectsUpdated": 1,
                "retargeted": True,
                "splitReferences": [],
                "splitReferencesScanned": True,
            }

        with patch(
            "python.skin_replacement_bridge._retarget_unity_bundle",
            side_effect=fake_internal_retarget,
        ) as unity_editor:
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )

        self.assertEqual(result["replacementMode"], "unity-internal-retarget")
        self.assertEqual(result["heroFamilyAlias"], {"from": "freya", "to": "freya2"})
        self.assertEqual(result["internalInspectedBundleCount"], 2)
        self.assertEqual(result["internalRetargetedBundleCount"], 2)
        self.assertTrue(unity_editor.called)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Art/android/h/hero_freya2_skin04_add.unity3d"),
                b"android-internal:UnityFS\x00donor-model",
            )
            self.assertEqual(
                archive.read("Art/android/n/next_freya2_skill1_skin04_add.unity3d"),
                b"android-internal:UnityFS\x00donor-skill",
            )
            self.assertNotIn("Art/android/h/hero_freya_skin09_add.unity3d", archive.namelist())

    def test_freya_internal_effect_reference_changes_to_freya2_without_touching_animation(self):
        aliases = [("hero_freya_skin09_add", "hero_freya2_skin01_add")]
        effect = {
            "effectPath": "Art/ios/next_freya_skill1_skin09_add.unity3d",
            "display": "unchanged display label",
        }
        updated, changed = _rewrite_unity_object_typetree(effect, "MonoBehaviour", aliases)
        self.assertGreater(changed, 0)
        self.assertEqual(updated["effectPath"], "Art/ios/next_freya2_skill1_skin01_add.unity3d")
        self.assertEqual(updated["display"], "unchanged display label")

        animation, animation_changes = _rewrite_unity_object_typetree(
            {"m_Name": "Freya_Skill1_Animation"}, "AnimationClip", aliases
        )
        self.assertEqual(animation["m_Name"], "Freya_Skill1_Animation")
        self.assertEqual(animation_changes, 0)

    def test_same_stem_bundle_still_runs_internal_container_root_audit(self):
        payload = b"UnityFS\x00same-stem-bundle"
        path = "Documents/dragon2017/assets/Art/ios/hero_freya_skin01_add.unity3d"
        self.make_archives(
            {path: b"base-model"},
            {"assets/Art/ios/hero_freya_skin01_add.unity3d": payload},
        )

        def fake_internal_audit(source_path, output_path, source_stem, target_stem,
                                alias_pairs=None, allow_no_changes=False):
            output_path.write_bytes(source_path.read_bytes())
            return {
                "changedStrings": 0,
                "changedObjects": 0,
                "assetBundleObjects": 1,
                "namedObjectsUpdated": 0,
                "retargeted": False,
                "splitReferences": [],
                "splitReferencesScanned": True,
            }

        with patch(
            "python.skin_replacement_bridge._retarget_unity_bundle",
            side_effect=fake_internal_audit,
        ) as unity_audit:
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )

        self.assertTrue(unity_audit.called)
        self.assertTrue(result["bundlePayloadInspected"])
        self.assertFalse(result["bundlePayloadModified"])
        self.assertEqual(result["internalInspectedBundleCount"], 1)
        self.assertEqual(result["internalRetargetedBundleCount"], 0)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(archive.read(path), payload)

    def test_opaque_bundle_with_required_hero_alias_fails_closed(self):
        self.make_archives(
            {
                "Documents/dragon2017/assets/Art/ios/hero_mike_skin.unity3d": b"base-model",
            },
            {
                "assets/Art/ios/hero_mike_skin09_add.unity3d": b"opaque-donor-not-unityfs",
            },
        )
        with self.assertRaises(SkinReplacementError):
            merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )
        self.assertFalse(self.output.exists())

    def test_art_only_does_not_require_ui_mapping(self):
        self.make_archives(
            {"Assets/Art/iOS/model.unity3d": b"old"},
            {
                "Assets/Art/iOS/model.unity3d": b"new",
                "Assets/UI/iOS/icon.unity3d": b"unused",
            },
        )
        result = merge_skin_packages(
            str(self.base), str(self.replacement), str(self.output),
            include_art=True, include_ui=False,
        )
        self.assertEqual(result["replacedBundles"], 1)
        self.assertEqual(result["counts"], {"art": 1, "ui": 0})


if __name__ == "__main__":
    unittest.main()
