from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from converter_bridge import _set_skin_scale_xml


class SkinScaleXMLTests(unittest.TestCase):
    def test_adds_nutcracker_style_entry_for_missing_skin(self):
        source = '<BattleSystemConfig><Other value="keep" /></BattleSystemConfig>'
        updated, added = _set_skin_scale_xml(source, 2261, 256)
        self.assertTrue(added)
        self.assertIn('<SSkinScale iSkinID="2261" fScale="2.56"', updated)
        self.assertIn('Other value="keep"', updated)

    def test_updates_only_matching_skin(self):
        source = (
            '<BattleSystemConfig>'
            '<SSkinScale iSkinID="2261" fScale="1" />'
            '<SSkinScale iSkinID="3001" fScale="1.25" />'
            '</BattleSystemConfig>'
        )
        updated, added = _set_skin_scale_xml(source, 2261, 70)
        self.assertFalse(added)
        self.assertIn('iSkinID="2261" fScale="0.7"', updated)
        self.assertIn('iSkinID="3001" fScale="1.25"', updated)

    def test_256_percent_maps_to_nutcracker_factor(self):
        updated, _ = _set_skin_scale_xml('<BattleSystemConfig />', 2261, 256)
        self.assertIn('fScale="2.56"', updated)

    def test_rejects_out_of_range_scale(self):
        for percent in (9, 501):
            with self.subTest(percent=percent), self.assertRaises(ValueError):
                _set_skin_scale_xml('<BattleSystemConfig />', 2261, percent)

    def test_rejects_duplicate_skin_entries(self):
        source = (
            '<BattleSystemConfig>'
            '<SSkinScale iSkinID="2261" fScale="1" />'
            '<SSkinScale iSkinID="2261" fScale="2" />'
            '</BattleSystemConfig>'
        )
        with self.assertRaisesRegex(ValueError, "duplicate"):
            _set_skin_scale_xml(source, 2261, 150)


if __name__ == "__main__":
    unittest.main()
