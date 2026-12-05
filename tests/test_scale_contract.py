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

    def test_mesh_follows_height_and_depth_is_preserved(self):
        self.assertIn('("hero", "skin", "skill", "effect")', BRIDGE)
        self.assertIn('for axis in ("x", "y"):', BRIDGE)
        self.assertNotIn('for axis in ("x", "y", "z"):', BRIDGE)

    def test_backend_accepts_requested_range(self):
        self.assertIn("not 0.10 <= hero_scale <= 5.0", BRIDGE)
        self.assertIn("Height scale must be between 10% and 500%.", BRIDGE)


if __name__ == "__main__":
    unittest.main()
