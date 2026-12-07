from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
PROJECT = (ROOT / "project.yml").read_text(encoding="utf-8")
PREPARE = (ROOT / "scripts/prepare_runtime.sh").read_text(encoding="utf-8")


class RuntimeBridgeStagingTests(unittest.TestCase):
    def test_build_stages_current_conversion_engine_and_bridges(self):
        for bridge in ("converter_bridge.py", "mlbb_ios_converter.py", "skin_replacement_bridge.py", "3105_batch_bridge.py"):
            self.assertIn(f'$SRCROOT/python/{bridge}', PROJECT)
            self.assertIn(f'$ROOT/python/{bridge}', PREPARE)

    def test_restored_conversion_engine_exposes_converter_class(self):
        engine = (ROOT / "python/mlbb_ios_converter.py").read_text(encoding="utf-8")
        self.assertIn("class Converter:", engine)
        self.assertIn("def convert(self)", engine)


if __name__ == "__main__":
    unittest.main()
