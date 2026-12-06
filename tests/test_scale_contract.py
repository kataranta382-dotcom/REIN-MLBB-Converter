from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
UI = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
BRIDGE = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")


class HeroScaleContractTests(unittest.TestCase):
    def test_full_xyz_percentage_control(self):
        self.assertIn('sectionTitle("FULL XYZ SCALE"', UI)
        self.assertIn('UNIFORM X · Y · Z', UI)
        self.assertIn('Slider(value: $heroScale, in: 0.1...5.0, step: 0.01)', UI)
        self.assertIn('String(format: "%.0f%%", heroScale * 100)', UI)
        self.assertIn('Label("RESET 100%"', UI)
        self.assertIn('Ground contact and skill persistence require in-game verification.', UI)

    def test_preview_is_excluded(self):
        self.assertNotIn("3D Preview", UI)
        self.assertNotIn("Live 3D Preview", UI)

    def test_detects_renderer_bone_hierarchies_without_fixed_bip001_count(self):
        self.assertIn('obj.type.name != "SkinnedMeshRenderer"', BRIDGE)
        self.assertIn('renderer.get("m_Bones"', BRIDGE)
        self.assertIn('renderer.get("m_RootBone"', BRIDGE)
        self.assertIn('top_ids = {', BRIDGE)
        self.assertIn('transforms[bone_id]["parent_id"] not in bone_ids', BRIDGE)
        self.assertIn('for axis in ("x", "y", "z"):', BRIDGE)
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

    def test_scans_all_unity_bundles_for_rig_signature(self):
        self.assertIn('root.rglob("*.unity3d")', BRIDGE)
        self.assertNotIn('if "hero" not in identity and "skin" not in identity:', BRIDGE)

    def test_backend_accepts_requested_range(self):
        self.assertIn("not 0.10 <= hero_scale <= 5.0", BRIDGE)
        self.assertIn("Uniform XYZ scale must be between 10% and 500%.", BRIDGE)
        self.assertIn("no unambiguous renderer-linked rig roots", BRIDGE)


if __name__ == "__main__":
    unittest.main()
