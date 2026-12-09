import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
import converter_bridge


class SkinScaleAutoDetectTests(unittest.TestCase):
    def test_explicit_skin_id_attribute(self):
        self.assertEqual(converter_bridge._skin_ids_in_text('<SSkinScale iSkinID="2261" fScale="2.56"/>'), {2261})

    def test_json_skin_id(self):
        self.assertEqual(converter_bridge._skin_ids_in_text('{"skinId": 9876}'), {9876})

    def test_unlabelled_numbers_are_ignored(self):
        self.assertEqual(converter_bridge._skin_ids_in_text('hero=2261; scale=2.56; id=42'), set())

    def test_multiple_ids_are_reported_as_ambiguous_by_set(self):
        self.assertEqual(converter_bridge._skin_ids_in_text('skin_id=2261; skinID: 2262'), {2261, 2262})

    def test_scale_xml_writes_multiplier(self):
        xml, added = converter_bridge._set_skin_scale_xml('<BattleSystemConfig/>', 2261, 256)
        self.assertTrue(added)
        self.assertIn('iSkinID="2261"', xml)
        self.assertIn('fScale="2.56"', xml)

    def test_scale_xml_updates_existing_entry(self):
        xml, added = converter_bridge._set_skin_scale_xml(
            '<BattleSystemConfig><SSkinScale iSkinID="2261" fScale="1"/></BattleSystemConfig>',
            2261, 70
        )
        self.assertFalse(added)
        self.assertIn('fScale="0.7"', xml)

    def test_scale_xml_rejects_duplicate_entries(self):
        with self.assertRaises(ValueError):
            converter_bridge._set_skin_scale_xml(
                '<BattleSystemConfig><SSkinScale iSkinID="2261"/><SSkinScale iSkinID="2261"/></BattleSystemConfig>',
                2261, 100
            )

    def test_scale_xml_rejects_out_of_range(self):
        with self.assertRaises(ValueError):
            converter_bridge._set_skin_scale_xml('<BattleSystemConfig/>', 2261, 501)


if __name__ == "__main__":
    unittest.main()
