from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
PROJECT = (ROOT / "project.yml").read_text(encoding="utf-8")
PREPARE = (ROOT / "scripts/prepare_runtime.sh").read_text(encoding="utf-8")


class RuntimeBridgeStagingTests(unittest.TestCase):
    def test_build_stages_current_conversion_and_skin_replacement_bridges(self):
        for bridge in ("converter_bridge.py", "skin_replacement_bridge.py", "3105_batch_bridge.py"):
            self.assertIn(f'$SRCROOT/python/{bridge}', PROJECT)
            self.assertIn(f'$ROOT/python/{bridge}', PREPARE)

    def test_verified_mlbb_filename_manifest_is_bundled_into_runtime(self):
        self.assertIn(
            '$SRCROOT/python/mlbb_game_file_manifest.json',
            PROJECT,
        )
        self.assertIn(
            '$ROOT/python/mlbb_game_file_manifest.json',
            PREPARE,
        )


if __name__ == "__main__":
    unittest.main()
