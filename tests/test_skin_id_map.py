from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from github_mlbb_catalog import load_skin_id_map, lookup_skin_id


class SkinIDMapTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mapping = load_skin_id_map()

    def test_map_contains_verified_suyou_sasuke_id(self):
        self.assertEqual(self.mapping["suyou|sasuke"], 1263)

    def test_map_contains_verified_lukas_naruto_id(self):
        self.assertEqual(self.mapping["lukas|naruto"], 1273)

    def test_exact_archive_name_resolves_skin_id(self):
        self.assertEqual(lookup_skin_id("Lukas Naruto.zip", None, self.mapping), 1273)

    def test_unknown_skin_does_not_guess_an_id(self):
        self.assertIsNone(lookup_skin_id("Unknown Hero Unknown Skin.zip", None, self.mapping))


if __name__ == "__main__":
    unittest.main()
