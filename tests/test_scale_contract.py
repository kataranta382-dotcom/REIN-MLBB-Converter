from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
UI = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
BRIDGE = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")


class HeroScaleContractTests(unittest.TestCase):
    def test_full_xyz_percentage_control(self):
        self.assertIn('sectionTitle("FULL XYZ SCALE"', UI)
        self.assertIn('UNIFORM X · Y · Z', UI)
        self.assertIn('@State private var heroScalePercent = 100', UI)
        self.assertIn('ForEach(Array(stride(from: 10, through: 100, by: 10))', UI)
        self.assertIn('heroScale = Double(percent) / 100.0', UI)
        self.assertIn('Text("Selected size: \\(heroScalePercent)%")', UI)
        self.assertNotIn('Slider(value: $heroScale', UI)
        self.assertNotIn('TextField("100", text:', UI)
        self.assertIn('Ground contact and skill persistence still require in-game verification.', UI)
        self.assertLess(UI.index('outputPanel(outputURL)'), UI.index('statusPanel'))

    def test_skin_browser_displays_skin_slot_id(self):
        browser = (ROOT / "ios/Sources/REINHeroBrowserView.swift").read_text(encoding="utf-8")
        self.assertIn('SKIN RECORD ID', browser)
        self.assertIn('\\(skin.id)', browser)

    def test_real_model_preview_is_integrated(self):
        self.assertIn("def export_model_preview_json", BRIDGE)
        self.assertIn("renderer.export(str(renderer_folder))", BRIDGE)
        self.assertIn("REIN3DModelPreviewView", UI)
        self.assertIn("SceneKit", UI)

    def test_detects_renderer_bone_hierarchies_without_fixed_bip001_count(self):
        self.assertIn('obj.type.name != "SkinnedMeshRenderer"', BRIDGE)
        self.assertIn('renderer.get("m_Bones"', BRIDGE)
        self.assertIn('renderer.get("m_RootBone"', BRIDGE)
        self.assertIn('top_ids = {', BRIDGE)
        self.assertIn('transforms[bone_id]["parent_id"] not in bone_ids', BRIDGE)
        self.assertIn('for axis in ("x", "y", "z"):', BRIDGE)
        self.assertIn("renderer_covered = any(", BRIDGE)
        self.assertIn("renderer_contains_rig = any(", BRIDGE)
        self.assertIn("visible", BRIDGE)
        self.assertIn("skinned mesh object at its original size", BRIDGE)
        self.assertIn('_scale_position_about_anchor(', BRIDGE)
        self.assertNotIn('len(rows) >= 8', BRIDGE)
        self.assertNotIn('has_bip001_anchor', BRIDGE)

    def test_output_names_remove_generated_suffixes_and_keep_skin_name(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertEqual(
            module._clean_output_name("Suyou_8392_a7f3_iOS.zip"),
            "Suyou",
        )
        self.assertEqual(
            module._clean_output_name(
                "A1B2C3D4-E5F6-7890-ABCD-1234567890AB_Suyou_8392_iOS.zip"
            ),
            "Suyou",
        )
        self.assertEqual(
            module._clean_output_name("Argus_20261206_001_iOS.zip"),
            "Argus",
        )
        self.assertEqual(
            module._clean_output_name("X.Borg Special Skin.zip"),
            "X.Borg Special Skin",
        )
        self.assertEqual(
            module._clean_output_name("Hero-UUID-12345678-1234-1234-1234-123456789abc.zip"),
            "Hero-UUID",
        )

    def test_renderer_bone_references_scale_non_bip001_rig_roots(self):
        import importlib.util
        import sys
        import tempfile
        from types import SimpleNamespace
        from unittest.mock import patch

        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class FakeObject:
            def __init__(self, path_id, type_name, tree, assets_file):
                self.path_id = path_id
                self.type = SimpleNamespace(name=type_name)
                self.tree = tree
                self.assets_file = assets_file

            def read_typetree(self):
                return self.tree

            def save_typetree(self, tree):
                self.tree = tree

        class FakeFile:
            def __init__(self, parent):
                self.parent = parent

            def save(self, **kwargs):
                return b"fake-unity-bundle"

        class FakeEnvironment:
            def __init__(self):
                self.file = None
                self.objects = []

        env = FakeEnvironment()
        assets_file = FakeFile(env)
        env.objects = [
            FakeObject(1, "GameObject", {"m_Name": "ArmatureRoot"}, assets_file),
            FakeObject(2, "GameObject", {"m_Name": "LowerLeg"}, assets_file),
            FakeObject(3, "GameObject", {"m_Name": "BodyMesh"}, assets_file),
            FakeObject(4, "GameObject", {"m_Name": "Shadow"}, assets_file),
            FakeObject(101, "Transform", {
                "m_GameObject": {"m_PathID": 1}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 1.0, "z": 0.0},
            }, assets_file),
            FakeObject(102, "Transform", {
                "m_GameObject": {"m_PathID": 2}, "m_Father": {"m_PathID": 101},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": -0.5, "z": 0.0},
            }, assets_file),
            FakeObject(103, "Transform", {
                "m_GameObject": {"m_PathID": 3}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 0.0, "z": 0.0},
            }, assets_file),
            FakeObject(104, "Transform", {
                "m_GameObject": {"m_PathID": 4}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": -2.0, "z": 0.0},
            }, assets_file),
            FakeObject(201, "SkinnedMeshRenderer", {
                "m_GameObject": {"m_PathID": 3},
                "m_RootBone": {"m_PathID": 101},
                "m_Bones": [{"m_PathID": 101}, {"m_PathID": 102}],
            }, assets_file),
        ]

        with tempfile.TemporaryDirectory(prefix="rein-bone-detect-") as tmp:
            art_root = (
                Path(tmp) / "com.mobile.legends" / "Documents" / "dragon2017"
                / "Assets" / "Art" / "ios"
            )
            # Deliberately place the model outside h/ to prove rig-based discovery.
            hero_dir = art_root / "n"
            hero_dir.mkdir(parents=True)
            bundle = hero_dir / "hero.unity3d"
            bundle.write_bytes(b"source")
            other_dir = art_root / "effects"
            other_dir.mkdir()
            effect_bundle = other_dir / "effect.unity3d"
            effect_bundle.write_bytes(b"must-not-change")
            loaded_paths = []

            def fake_load(path):
                loaded_paths.append(Path(path))
                if Path(path).name == "hero.unity3d":
                    return env
                # A bundle without a renderer/bone rig must remain untouched.
                return FakeEnvironment()

            fake_unitypy = SimpleNamespace(load=fake_load)
            with patch.dict(sys.modules, {"UnityPy": fake_unitypy}):
                logs = []
                changed = module._apply_hero_scale_to_converted_tree(tmp, 2.0, logs)

            by_id = {obj.path_id: obj for obj in env.objects}
            self.assertEqual(changed, 2)
            self.assertEqual(by_id[101].tree["m_LocalScale"], {"x": 2.0, "y": 2.0, "z": 2.0})
            self.assertEqual(by_id[102].tree["m_LocalScale"], {"x": 1.0, "y": 1.0, "z": 1.0})
            self.assertEqual(by_id[103].tree["m_LocalScale"], {"x": 2.0, "y": 2.0, "z": 2.0})
            self.assertEqual(by_id[104].tree["m_LocalScale"], {"x": 1.0, "y": 1.0, "z": 1.0})
            self.assertEqual(bundle.read_bytes(), b"fake-unity-bundle")
            self.assertEqual(loaded_paths, [bundle])
            self.assertEqual(effect_bundle.read_bytes(), b"must-not-change")
            self.assertTrue(any("animated roots retain the requested" in line for line in logs))
            self.assertTrue(any("detected 2 unique bone Transform(s)" in line for line in logs))


    def test_animation_clip_root_scale_curves_are_multiplied(self):
        import importlib.util
        from types import SimpleNamespace

        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class FakeClip:
            def __init__(self, tree):
                self.type = SimpleNamespace(name="AnimationClip")
                self.tree = tree

            def read_typetree(self):
                return self.tree

            def save_typetree(self, tree):
                self.tree = tree

        clip = FakeClip({
            "m_FloatCurves": [
                {
                    "attribute": "m_LocalScale.x",
                    "path": "Armature/Bip001",
                    "curve": {"m_Curve": [
                        {"value": 1.0, "inSlope": 0.5, "outSlope": -0.5},
                        {"value": 1.25, "inSlope": 0.0, "outSlope": 0.0},
                    ]},
                },
                {
                    "attribute": "m_LocalScale.y",
                    "path": "Armature/Accessory",
                    "curve": {"m_Curve": [{"value": 1.0}]},
                },
                {
                    "attribute": "m_LocalPosition.x",
                    "path": "Armature/Bip001",
                    "curve": {"m_Curve": [{"value": 2.0}]},
                },
            ],
            "m_EditorCurves": [
                {
                    "attribute": "m_LocalScale.z",
                    "path": "Bip001",
                    "curve": {"m_Curve": [{"value": 1.0, "inSlope": 1.0}]},
                }
            ],
        })
        logs = []
        changed = module._scale_animation_clip_curves(
            [clip], {"Bip001"}, 2.5, logs, "hero.unity3d"
        )

        self.assertEqual(changed, 2)
        runtime_keys = clip.tree["m_FloatCurves"][0]["curve"]["m_Curve"]
        self.assertEqual(runtime_keys[0]["value"], 2.5)
        self.assertEqual(runtime_keys[0]["inSlope"], 1.25)
        self.assertEqual(runtime_keys[0]["outSlope"], -1.25)
        self.assertEqual(runtime_keys[1]["value"], 3.125)
        self.assertEqual(
            clip.tree["m_FloatCurves"][1]["curve"]["m_Curve"][0]["value"], 1.0
        )
        self.assertEqual(
            clip.tree["m_FloatCurves"][2]["curve"]["m_Curve"][0]["value"], 2.0
        )
        self.assertEqual(
            clip.tree["m_EditorCurves"][0]["curve"]["m_Curve"][0]["value"], 2.5
        )
        self.assertTrue(any("AnimationClip scale curve" in line for line in logs))

    def test_animation_only_scale_changes_count_as_applied(self):
        # AnimationClip-only edits must not be discarded by run_conversion's
        # zero-scaled-root success guard.
        self.assertIn(
            "scaled_total += changed if changed else 1",
            BRIDGE,
        )
        self.assertIn("if changed or animation_curve_count:", BRIDGE)

    def test_failed_animation_clip_save_is_not_counted_as_scaled(self):
        import importlib.util
        from types import SimpleNamespace

        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class FailingClip:
            type = SimpleNamespace(name="AnimationClip")

            def read_typetree(self):
                return {
                    "m_FloatCurves": [{
                        "attribute": "m_LocalScale.x",
                        "path": "Armature/Bip001",
                        "curve": {"m_Curve": [{"value": 1.0}]},
                    }]
                }

            def save_typetree(self, _tree):
                raise RuntimeError("simulated UnityPy serialization failure")

        logs = []
        changed = module._scale_animation_clip_curves(
            [FailingClip()], {"Bip001"}, 0.5, logs, "hero.unity3d"
        )
        self.assertEqual(changed, 0)
        self.assertTrue(any("could not save AnimationClip" in line for line in logs))

    def test_auto_detects_complete_rootbone_descendant_hierarchy(self):
        self.assertIn("children_by_parent = defaultdict(list)", BRIDGE)
        self.assertIn("pending = [root_id]", BRIDGE)
        self.assertIn("detected_bone_ids.update(bone_ids)", BRIDGE)
        self.assertIn("detected {len(detected_bone_ids)} unique bone", BRIDGE)
        self.assertIn("animated roots retain the requested", BRIDGE)

    def test_ground_anchor_stays_fixed_when_scaling(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        anchor = {"x": 0.0, "y": -1.25, "z": 0.0}
        foot = dict(anchor)
        scaled_foot = module._scale_position_about_anchor(foot, anchor, 5.0)
        self.assertEqual(scaled_foot, foot)

        head = {"x": 0.0, "y": 1.75, "z": 0.0}
        scaled_head = module._scale_position_about_anchor(head, anchor, 5.0)
        self.assertAlmostEqual(scaled_head["y"], 13.75)

        small_head = module._scale_position_about_anchor(head, anchor, 0.1)
        self.assertAlmostEqual(small_head["y"], -0.95)

    def test_scaler_only_accepts_character_art_bundles(self):
        self.assertIn('parts[index:index + 3] == ("assets", "art", "ios")', BRIDGE)
        self.assertIn('and is_hero_art_bundle(path)', BRIDGE)
        self.assertIn('inside Assets/Art/ios', BRIDGE)

    def test_auto_detects_rigs_without_requiring_the_h_folder(self):
        self.assertIn('root.rglob("*")', BRIDGE)
        self.assertIn('path.suffix.lower() == ".unity3d"', BRIDGE)
        self.assertIn('renderer.get("m_Bones"', BRIDGE)
        self.assertIn('renderer.get("m_RootBone"', BRIDGE)
        self.assertIn('excluded_path_tokens', BRIDGE)
        self.assertNotIn('canonical Assets/Art/ios/h folder', BRIDGE)
        self.assertNotIn('hero_folder.rglob("*.unity3d")', BRIDGE)

    def test_conversion_refuses_to_report_success_when_no_unity_bundles_were_converted(self):
        self.assertIn('reported_bundle_count = int(getattr(converter.stats, "bundles", 0))', BRIDGE)
        self.assertIn('converted_bundle_count <= 0 or reported_bundle_count <= 0', BRIDGE)
        self.assertIn('no confirmed converted unity bundles', BRIDGE.lower())

    def test_skin_browser_only_offers_direct_archives(self):
        browser = (ROOT / "ios/Sources/REINHeroBrowserView.swift").read_text(encoding="utf-8")
        downloads = (ROOT / "ios/Sources/REINSkinDownloadsView.swift").read_text(encoding="utf-8")
        self.assertNotIn("www.google.com/search", browser)
        self.assertNotIn("UIApplication.shared.open(package.url)", browser)
        self.assertIn('guard ext == "zip" || ext == "unity3d"', browser)
        self.assertIn('.disabled(package?.isDirect != true)', browser)
        self.assertNotIn("UIApplication.shared.open(url)", downloads)
        self.assertIn("isDirectArchiveURL(item.url)", downloads)

    def test_skin_catalog_falls_back_to_hero_portrait_artwork(self):
        downloads = (ROOT / "ios/Sources/REINSkinDownloadsView.swift").read_text(encoding="utf-8")
        self.assertIn("@State private var liveHeroes: [REINLiveSkinCatalog.Hero] = []", downloads)
        self.assertIn("liveHeroes = heroes", downloads)
        self.assertIn("exactSkin?.imageURL ?? hero.portraitURL", downloads)
        self.assertIn("package.imageURL ?? live?.imageURL ?? artworkURL(for: package)", downloads)
    def test_skin_to_skin_replacement_uses_catalog_and_auto_download(self):
        downloads = (ROOT / "ios/Sources/REINSkinDownloadsView.swift").read_text(encoding="utf-8")
        app = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
        view = downloads[downloads.index("struct REINSkinToSkinView: View"):]
        self.assertIn("REINSkinCatalogData.entries", view)
        self.assertIn("entry.fromSkin", view)
        self.assertIn("URLSession.shared.downloadTask", view)
        self.assertIn("onConvert(baseSkinURL, destination, title)", view)
        self.assertIn("@State private var baseSkinURL: URL?", view)
        self.assertIn(".fileImporter(isPresented: $showingBaseImporter", view)
        self.assertIn("entry.fromSkin != nil && baseSkinURL == nil", view)
        self.assertIn("Download complete:", view)
        self.assertIn("artworkURL(for: entry)", view)
        self.assertIn("liveHeroes: [REINLiveSkinCatalog.Hero]", view)
        self.assertIn("startAutomaticSkinReplacement(baseURL, replacementURL: replacementURL, title: title)", app)

    def test_backend_accepts_requested_range(self):
        self.assertIn("not 0.01 <= hero_scale <= 10.0", BRIDGE)
        self.assertIn("Uniform XYZ scale must be between 1% and 1000%.", BRIDGE)
        self.assertIn("no unambiguous renderer-linked rig roots", BRIDGE)


    def test_bip001_ancestor_and_attached_skinned_mesh_are_scaled(self):
        import importlib.util
        import sys
        import tempfile
        from types import SimpleNamespace
        from unittest.mock import patch

        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class FakeObject:
            def __init__(self, path_id, type_name, tree, assets_file):
                self.path_id = path_id
                self.type = SimpleNamespace(name=type_name)
                self.tree = tree
                self.assets_file = assets_file

            def read_typetree(self):
                return self.tree

            def save_typetree(self, tree):
                self.tree = tree

        class FakeFile:
            def __init__(self, parent):
                self.parent = parent

            def save(self, **kwargs):
                return b"scaled-bip001-bundle"

        class FakeEnvironment:
            def __init__(self):
                self.file = None
                self.objects = []

        env = FakeEnvironment()
        assets_file = FakeFile(env)
        env.objects = [
            FakeObject(1, "GameObject", {"m_Name": "Bip001"}, assets_file),
            FakeObject(2, "GameObject", {"m_Name": "Bip001 Pelvis"}, assets_file),
            FakeObject(3, "GameObject", {"m_Name": "Spine"}, assets_file),
            FakeObject(4, "GameObject", {"m_Name": "HeroBodyMesh"}, assets_file),
            FakeObject(5, "GameObject", {"m_Name": "Shadow"}, assets_file),
            FakeObject(101, "Transform", {
                "m_GameObject": {"m_PathID": 1}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 0.0, "z": 0.0},
            }, assets_file),
            FakeObject(102, "Transform", {
                "m_GameObject": {"m_PathID": 2}, "m_Father": {"m_PathID": 101},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 0.5, "z": 0.0},
            }, assets_file),
            FakeObject(103, "Transform", {
                "m_GameObject": {"m_PathID": 3}, "m_Father": {"m_PathID": 102},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 0.5, "z": 0.0},
            }, assets_file),
            FakeObject(104, "Transform", {
                "m_GameObject": {"m_PathID": 4}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": 0.0, "z": 0.0},
            }, assets_file),
            FakeObject(105, "Transform", {
                "m_GameObject": {"m_PathID": 5}, "m_Father": {"m_PathID": 999},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
                "m_LocalPosition": {"x": 0.0, "y": -2.0, "z": 0.0},
            }, assets_file),
            FakeObject(201, "SkinnedMeshRenderer", {
                "m_GameObject": {"m_PathID": 4},
                "m_RootBone": {"m_PathID": 102},
                "m_Bones": [{"m_PathID": 102}, {"m_PathID": 103}],
            }, assets_file),
        ]

        with tempfile.TemporaryDirectory(prefix="rein-bip001-detect-") as tmp:
            bundle_dir = Path(tmp) / "com.mobile.legends" / "Documents" / "dragon2017" / "Assets" / "Art" / "ios" / "hero"
            bundle_dir.mkdir(parents=True)
            bundle = bundle_dir / "hero.unity3d"
            bundle.write_bytes(b"source")
            fake_unitypy = SimpleNamespace(load=lambda _path: env)
            with patch.dict(sys.modules, {"UnityPy": fake_unitypy}):
                logs = []
                changed = module._apply_hero_scale_to_converted_tree(tmp, 1.5, logs)

            by_id = {obj.path_id: obj for obj in env.objects}
            self.assertEqual(changed, 2)
            self.assertEqual(by_id[101].tree["m_LocalScale"], {"x": 1.5, "y": 1.5, "z": 1.5})
            self.assertEqual(by_id[104].tree["m_LocalScale"], {"x": 1.5, "y": 1.5, "z": 1.5})
            self.assertEqual(by_id[102].tree["m_LocalScale"], {"x": 1.0, "y": 1.0, "z": 1.0})
            self.assertEqual(by_id[103].tree["m_LocalScale"], {"x": 1.0, "y": 1.0, "z": 1.0})
            self.assertEqual(by_id[105].tree["m_LocalScale"], {"x": 1.0, "y": 1.0, "z": 1.0})
            self.assertEqual(bundle.read_bytes(), b"scaled-bip001-bundle")
            self.assertTrue(any("Bip001" in line or "unique bone" in line for line in logs))


    def test_common_ancestor_collapses_fragmented_bone_roots(self):
        import importlib.util

        spec = importlib.util.spec_from_file_location(
            "converter_bridge", ROOT / "python/converter_bridge.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        transforms = {
            10: {"parent_id": 0},
            11: {"parent_id": 10},
            12: {"parent_id": 10},
            13: {"parent_id": 11},
            14: {"parent_id": 12},
        }
        self.assertEqual(
            module._common_transform_ancestor({11, 12, 13, 14}, transforms),
            10,
        )

    def test_animation_pass_includes_bundles_without_renderers(self):
        self.assertIn("all_rig_root_names = set()", BRIDGE)
        self.assertIn("AnimationClips may live in separate Art/ios bundles", BRIDGE)
        self.assertIn("for bundle_path in candidate_bundles:", BRIDGE)
        self.assertIn("return scaled_total + animation_bundle_count", BRIDGE)
        self.assertIn("rig hierarchy: collapsed", BRIDGE)


if __name__ == "__main__":
    unittest.main()
