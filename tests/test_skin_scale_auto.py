import sys
import unittest
import tempfile
import zipfile
import base64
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

    def test_zip_auto_detects_one_explicit_skin_id(self):
        with tempfile.TemporaryDirectory() as folder:
            archive_path = Path(folder) / "skin.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("metadata/config.json", '{"skinId": 2261}')
            import json
            result = json.loads(converter_bridge.detect_skin_id(str(archive_path)))
            self.assertEqual(result["skinID"], 2261)
            self.assertTrue(result["verifiedMetadata"])

    def test_zip_auto_detect_rejects_ambiguous_ids(self):
        with tempfile.TemporaryDirectory() as folder:
            archive_path = Path(folder) / "skin.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("metadata/config.json", '{"skinId": 2261, "skin_id": 2262}')
            with self.assertRaisesRegex(ValueError, "Maraming Skin ID"):
                converter_bridge.detect_skin_id(str(archive_path))

    def test_zip_auto_detect_rejects_missing_id(self):
        with tempfile.TemporaryDirectory() as folder:
            archive_path = Path(folder) / "skin.zip"
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("metadata/config.json", '{"hero": "Clint", "id": 2261}')
            with self.assertRaisesRegex(ValueError, "Walang explicit Skin ID"):
                converter_bridge.detect_skin_id(str(archive_path))

    def test_mlbb_document_container_round_trip_and_patch(self):
        xml = (
            '<?xml version="1.0" encoding="utf-8"?>\\r\\n'
            '<root>\\r\\n  <!-- keep this comment -->\\r\\n'
            '  <SSkinScale iSkinID="2045" fScale="1" />\\r\\n</root>\\r\\n'
        ).encode("utf-8")
        entries = [
            ("Other.bytes", b"untouched-data"),
            ("BattleSystemConfig.xml", base64.b64encode(xml)),
            ("Last.bytes", b"tail"),
        ]
        original = converter_bridge._build_mlbb_document(entries)
        parsed = converter_bridge._parse_mlbb_document(original)
        self.assertEqual(parsed, entries)
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "Document.unity3d"
            output = Path(folder) / "out"
            source.write_bytes(original)
            import json
            result = json.loads(converter_bridge._apply_mlbb_document_scale(source, output, 2261, 256))
            self.assertTrue(result["verified"])
            rebuilt = converter_bridge._parse_mlbb_document(Path(result["output"]).read_bytes())
            self.assertEqual(rebuilt[0], entries[0])
            self.assertEqual(rebuilt[2], entries[2])
            config = base64.b64decode(rebuilt[1][1]).decode("utf-8")
            self.assertIn("<!-- keep this comment -->", config)
            self.assertIn('iSkinID="2261" fScale="2.56"', config)


if __name__ == "__main__":
    unittest.main()
