from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
UI = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
BRIDGE = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")


class HeroScaleContractTests(unittest.TestCase):
    def test_height_only_percentage_control(self):
        self.assertIn('sectionTitle("HEIGHT SCALE"', UI)
        self.assertIn('Slider(value: $heroScale, in: 0.1...5.0, step: 0.01)', UI)
        self.assertIn('String(format: "%.0f%%", heroScale * 100)', UI)
        self.assertIn('Label("RESET 100%"', UI)
        self.assertNotIn("widthScale", UI)
        self.assertNotIn('sectionTitle("WIDTH', UI)

    def test_preview_is_excluded(self):
        self.assertNotIn("3D Preview", UI)
        self.assertNotIn("Live 3D Preview", UI)

    def test_detects_bip001_rig_cohort_not_only_root(self):
        self.assertIn('obj.type.name != "GameObject"', BRIDGE)
        self.assertIn('obj.type.name != "Transform"', BRIDGE)
        self.assertIn('name == "bip001" or name.startswith("bip001 ")', BRIDGE)
        self.assertIn('len(rows) >= 8', BRIDGE)
        self.assertIn('scale_value["y"] = current_y * float(factor)', BRIDGE)
        self.assertIn('preserve X/Z', BRIDGE)
        self.assertNotIn('for axis in ("x", "y", "z"):', BRIDGE)
        self.assertNotIn('if parent_id != 0:\n                continue', BRIDGE)

    def test_scans_all_unity_bundles_for_rig_signature(self):
        self.assertIn('root.rglob("*.unity3d")', BRIDGE)
        self.assertNotIn('if "hero" not in identity and "skin" not in identity:', BRIDGE)

    def test_backend_accepts_requested_range(self):
        self.assertIn("not 0.10 <= hero_scale <= 5.0", BRIDGE)
        self.assertIn("Height scale must be between 10% and 500%.", BRIDGE)
        self.assertIn("no unambiguous Bip001 rig cohort was detected", BRIDGE)


if __name__ == "__main__":
    unittest.main()
