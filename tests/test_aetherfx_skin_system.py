import unittest
import xml.etree.ElementTree as ET

from python.aetherfx_skin_system import (
    AetherFXSkin, AetherFXSkinCatalog, SkinCatalogError,
    apply_battle_system_transform, build_transform_plan,
)
from python.converter_bridge import (
    _apply_mlbb_document_entry_transform,
    apply_aetherfx_battle_system_config_to_document,
)

SAMPLE = {
    "id": 17, "shortId": "017", "tag": "limited", "name": "Test Skin",
    "rawName": "Test Skin Raw", "slug": "test-skin", "isDefault": False,
    "secondFormEnabled": True, "radiantKitEnabled": True,
    "dynamicPortraitEnabled": True, "customScale": 1.25, "heroId": 42,
    "heroName": "Test Hero", "roleId": 3, "roleName": "Mage",
    "defSid": 42001, "defShortId": "042001", "codename": "test_codename",
    "defModelStem": "hero_test_default", "skinModelStem": "hero_test_skin",
    "defPortraitStem": "portrait_default", "portraitStem": "portrait_skin",
    "replaceSid": 42002, "replaceShortId": "042002",
    "replaceTag": "collector", "replaceName": "Replacement Name",
    "replaceModelStem": "hero_test_replace",
    "replacePortraitStem": "portrait_replace",
    "extraCodenames": ["skill_one", "", "effect_two", "skill_one"],
    "tier": "Collector", "skinTag": "special",
    "skinTagUrl": "https://example.com/skin-tag",
    "landscapeUrl": "https://example.com/landscape.png",
    "portraitUrl": "https://example.com/portrait.png",
    "iconUrl": "https://example.com/icon.png", "futureFlag": {"kept": True},
}


class AetherFXSkinSystemTests(unittest.TestCase):
    def test_round_trip_retains_fields_and_unknown_fields(self):
        record = AetherFXSkin.from_json(SAMPLE)
        serialized = record.to_json()
        for key, value in SAMPLE.items():
            if key == "extraCodenames":
                self.assertEqual(serialized[key], ["skill_one", "effect_two", "skill_one"])
            else:
                self.assertEqual(serialized[key], value)


    def test_native_apk_manifest_maps_metadata_and_keeps_skin_ids_hero_scoped(self):
        manifest = {
            "schema_version": 4,
            "skin_tags": {
                "Elite": {"tag": "Elite", "file": "Elite Skin Tag.png", "url": "https://example.com/elite.png"},
                "Epic": {"tag": "Epic", "file": "Epic Skin Tag.png", "url": "https://example.com/epic.png"},
            },
            "heroes": [
                {
                    "hero": "Saber", "slug": "saber", "hero_id": 103,
                    "role": "Assassin", "wiki_title": "Saber",
                    "portrait_url": "https://example.com/saber.png",
                    "skins": [{
                        "skin_id": 1035, "wiki_skin_id": "035",
                        "skin_name": "Fullmetal Ronin", "is_default": False,
                        "tier": "Common", "skin_tag": "Elite",
                        "skin_tag_file": "Elite Skin Tag.png",
                        "skin_tag_url": "https://example.com/elite.png",
                        "landscape_file": "Saber (Fullmetal Ronin).jpg",
                        "landscape_url": "https://example.com/saber-skin.jpg",
                        "portrait_file": "Hero1035-portrait.png",
                        "portrait_url": "https://example.com/saber-skin-portrait.png",
                        "icon_file": "Hero1035-icon.png",
                        "icon_url": "https://example.com/saber-skin-icon.png",
                        "skin_icon_url": "https://example.com/saber-skin-icon.png",
                    }],
                },
                {
                    "hero": "Paquito", "slug": "paquito", "hero_id": 112,
                    "role": "Fighter",
                    "skins": [{
                        "skin_id": 1035, "wiki_skin_id": "1035",
                        "skin_name": "Fulgent Punch", "is_default": False,
                        "tier": "Exquisite", "skin_tag": "Epic",
                        "skin_tag_file": "Epic Skin Tag.png",
                        "skin_tag_url": "https://example.com/epic.png",
                        "landscape_file": "Paquito (Fulgent Punch).jpg",
                        "landscape_url": "https://example.com/paquito-skin.jpg",
                        "portrait_file": "Hero112-portrait.png",
                        "portrait_url": "https://example.com/paquito-skin-portrait.png",
                        "icon_file": "Hero112-icon.png",
                        "icon_url": "https://example.com/paquito-skin-icon.png",
                        "skin_icon_url": "https://example.com/paquito-skin-icon.png",
                    }],
                },
                {
                    "hero": "Dori", "slug": "dori", "role": "Support",
                    "skins": [{
                        "skin_id": 1341, "wiki_skin_id": "1341",
                        "skin_name": "Dori", "is_default": True,
                        "tier": "Default", "skin_tag": "DEFAULT",
                        "skin_tag_file": "", "skin_tag_url": "",
                        "landscape_file": "Hirara lore 1.jpg",
                        "landscape_url": "https://example.com/dori.jpg",
                        "portrait_file": "Hero1341-portrait.png",
                        "portrait_url": "https://example.com/dori-portrait.png",
                        "icon_file": "Hero1341-icon.png",
                        "icon_url": "https://example.com/dori-icon.png",
                        "skin_icon_url": "https://example.com/dori-icon.png",
                    }],
                },
            ],
        }
        catalog = AetherFXSkinCatalog.from_json(manifest)
        self.assertEqual(len(catalog.skins), 3)
        saber = catalog.get_for_hero("saber", 1035)
        paquito = catalog.get_for_hero("paquito", 1035)
        dori = catalog.get_for_hero("dori", 1341)
        self.assertEqual(saber.name, "Fullmetal Ronin")
        self.assertEqual(paquito.name, "Fulgent Punch")
        self.assertEqual(saber.skinTag, "Elite")
        self.assertEqual(saber.tier, "Common")
        self.assertEqual(saber.landscapeUrl, "https://example.com/saber-skin.jpg")
        self.assertEqual(saber.heroPortraitUrl, "https://example.com/saber.png")
        self.assertEqual(saber.heroId, 103)
        self.assertEqual(dori.heroId, 0)
        self.assertEqual(dori.heroSlug, "dori")
        self.assertEqual(catalog.skin_tags["Elite"]["file"], "Elite Skin Tag.png")
        # Manifest skin IDs are not silently treated as AetherFX replaceSid/defSid.
        with self.assertRaises(SkinCatalogError):
            build_transform_plan(saber)

    def test_tags_and_tier_are_separate_filter_dimensions(self):
        catalog = AetherFXSkinCatalog.from_json({"data": [SAMPLE]})
        self.assertEqual(len(catalog.filter_by("tag", "limited")), 1)
        self.assertEqual(len(catalog.filter_by("skinTag", "special")), 1)
        self.assertEqual(len(catalog.filter_by("replaceTag", "collector")), 1)
        self.assertEqual(len(catalog.filter_by("tier", "Collector")), 1)
        self.assertEqual(len(catalog.filter_by("tag", "special")), 0)
        with self.assertRaises(SkinCatalogError):
            catalog.filter_by("skinTagUrl", "special")

    def test_replace_sid_wins_and_default_sid_is_fallback(self):
        record = AetherFXSkin.from_json(SAMPLE)
        self.assertEqual(record.effective_replacement_sid, 42002)
        self.assertEqual(record.effective_replacement_short_id, "042002")
        fallback = AetherFXSkin.from_json({**SAMPLE, "replaceSid": 0, "replaceShortId": "ignored"})
        self.assertEqual(fallback.effective_replacement_sid, 42001)
        self.assertEqual(fallback.effective_replacement_short_id, "042001")

    def test_rein_slot_is_independent_and_preserves_leading_zeroes(self):
        plan = build_transform_plan(AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="000123")
        self.assertEqual(plan.target_skin_id, 42002)
        self.assertEqual(plan.target_short_id, "042002")
        self.assertEqual(plan.rein_skin_id_slot, "000123")
        with self.assertRaises(SkinCatalogError):
            build_transform_plan(AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="0")
        self.assertEqual(
            build_transform_plan(AetherFXSkin.from_json(SAMPLE)).target_skin_id,
            42002,
        )

    def test_flags_stems_and_extra_codenames_are_exposed(self):
        plan = build_transform_plan(AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="000123")
        self.assertTrue(plan.second_form_enabled)
        self.assertTrue(plan.radiant_kit_enabled)
        self.assertTrue(plan.dynamic_portrait_enabled)
        self.assertEqual(plan.model_stems, (
            "hero_test_default", "hero_test_skin", "hero_test_replace", "test_codename"
        ))
        self.assertEqual(plan.extra_codenames, ("skill_one", "effect_two", "skill_one"))

    def test_duplicate_identity_rejected_but_hero_scoped_ids_allowed(self):
        other_hero = {**SAMPLE, "heroId": 43}
        self.assertEqual(len(AetherFXSkinCatalog.from_json([SAMPLE, other_hero]).skins), 2)
        with self.assertRaises(SkinCatalogError):
            AetherFXSkinCatalog.from_json([SAMPLE, SAMPLE])

    def test_custom_scale_matches_aetherfx_clamp(self):
        self.assertEqual(AetherFXSkin.from_json({**SAMPLE, "customScale": 9}).customScale, 1.8)
        self.assertEqual(AetherFXSkin.from_json({**SAMPLE, "customScale": 0.1}).customScale, 0.5)
        self.assertEqual(AetherFXSkin.from_json({**SAMPLE, "customScale": float("nan")}).customScale, 1.0)

    def test_skin_and_transformation_scale_edits(self):
        xml = """<BattleSystemConfig>
<AModelScale><SSkinScale iSkinID="100" fScale="0.8" /></AModelScale>
<STransformationScale sModelName="Hero_Test_Default" fScale="1.2" />
<STransformationScale sModelName="other_model" fScale="1.5" />
</BattleSystemConfig>"""
        output, report = apply_battle_system_transform(
            xml, AetherFXSkin.from_json(SAMPLE),
            transformation_model_names=["hero_test_default"],
            rein_skin_id_slot="000123",
        )
        root = ET.fromstring(output)
        nodes = root.findall("./AModelScale/SSkinScale")
        self.assertEqual(len(nodes), 2)
        selected = [node for node in nodes if node.get("iSkinID") == "000123"]
        self.assertEqual(len(selected), 1)
        self.assertEqual(selected[0].get("fScale"), "1.25")
        transforms = root.findall("STransformationScale")
        self.assertEqual(transforms[0].get("fScale"), "1.5")
        self.assertEqual(transforms[1].get("fScale"), "1.5")
        self.assertTrue(report.changed)
        self.assertTrue(report.ss_skin_scale_added)
        self.assertEqual(report.transformation_entries_updated, 1)

    def test_existing_skin_scale_updated_without_duplicate(self):
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="000123" fScale="0.75" />
<SSkinScale iSkinID="42001" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        output, report = apply_battle_system_transform(
            xml, AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="000123"
        )
        selected = [
            node for node in ET.fromstring(output).findall("./AModelScale/SSkinScale")
            if node.get("iSkinID") == "000123"
        ]
        self.assertEqual(len(selected), 1)
        self.assertEqual(selected[0].get("fScale"), "1.25")
        self.assertFalse(report.ss_skin_scale_added)

    def test_scale_one_is_noop(self):
        xml = "<BattleSystemConfig><AModelScale /></BattleSystemConfig>"
        output, report = apply_battle_system_transform(
            xml, AetherFXSkin.from_json({**SAMPLE, "customScale": 1.0}),
            rein_skin_id_slot="42002",
        )
        self.assertFalse(report.changed)
        self.assertEqual(ET.tostring(ET.fromstring(xml)), ET.tostring(ET.fromstring(output)))

    def test_missing_or_ambiguous_amodelscale_rejected(self):
        record = AetherFXSkin.from_json(SAMPLE)
        with self.assertRaises(SkinCatalogError):
            apply_battle_system_transform("<Root />", record, rein_skin_id_slot="42002")
        with self.assertRaises(SkinCatalogError):
            apply_battle_system_transform("<Root><AModelScale/><AModelScale/></Root>", record, rein_skin_id_slot="42002")

    def test_duplicate_skin_scale_rejected(self):
        xml = """<Root><AModelScale>
<SSkinScale iSkinID="42002" fScale="1.0"/>
<SSkinScale iSkinID="42002" fScale="0.9"/>
</AModelScale></Root>"""
        with self.assertRaisesRegex(SkinCatalogError, "Duplicate SSkinScale"):
            apply_battle_system_transform(
                xml, AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="42002"
            )

    def test_bad_matching_transformation_scale_rejected(self):
        xml = """<Root><AModelScale/>
<STransformationScale sModelName="test_codename" fScale="not-a-number"/>
</Root>"""
        with self.assertRaisesRegex(SkinCatalogError, "Invalid fScale"):
            apply_battle_system_transform(
                xml, AetherFXSkin.from_json(SAMPLE),
                transformation_model_names=["test_codename"],
                rein_skin_id_slot="42002",
            )


class AetherFXDocumentEntryRepackTests(unittest.TestCase):
    def test_single_entry_transform_streams_original_and_preserves_other_payloads(self):
        import struct
        import tempfile
        from pathlib import Path

        entries = [
            ("HeroCostume.bytes", b"hero-costume-opaque-original"),
            ("BattleSystemConfig.xml", b"encoded-config-original"),
            ("Trigger.bytes", b"trigger-original"),
        ]
        directory = bytearray(b"MLBB" + struct.pack("<I", len(entries)))
        offset = 0
        for name, payload in entries:
            encoded = name.encode("utf-8")
            directory.extend(struct.pack("<I", len(encoded)))
            directory.extend(encoded)
            directory.extend(struct.pack("<II", len(payload), offset))
            offset += len(payload)
        original = bytes(directory) + b"".join(payload for _, payload in entries)

        with tempfile.TemporaryDirectory(prefix="rein-document-entry-") as temp:
            root = Path(temp)
            source = root / "source" / "Document.unity3d"
            output = root / "output"
            source.parent.mkdir()
            source.write_bytes(original)

            result = _apply_mlbb_document_entry_transform(
                source,
                output,
                "BattleSystemConfig.xml",
                lambda payload: payload + b"-edited",
            )
            written = output / "Document.unity3d"
            self.assertTrue(result["verified"])
            self.assertEqual(result["targetEntry"], "BattleSystemConfig.xml")
            self.assertEqual(result["preservedUntouchedEntries"], 2)
            self.assertEqual(source.read_bytes(), original)

            with written.open("rb") as stream:
                parsed, payload_start, _ = __import__(
                    "python.converter_bridge", fromlist=["_read_mlbb_document_directory"]
                )._read_mlbb_document_directory(stream)
                output_payloads = {}
                for item in parsed:
                    stream.seek(payload_start + item["offset"])
                    output_payloads[item["name"]] = stream.read(item["size"])

            self.assertEqual(
                output_payloads["BattleSystemConfig.xml"],
                b"encoded-config-original-edited",
            )
            self.assertEqual(
                output_payloads["HeroCostume.bytes"],
                b"hero-costume-opaque-original",
            )
            self.assertEqual(output_payloads["Trigger.bytes"], b"trigger-original")


    def test_aetherfx_battle_config_uses_selected_slot_and_leaves_other_entries_unchanged(self):
        import base64
        import json
        import struct
        import tempfile
        from pathlib import Path
        from python.converter_bridge import _read_mlbb_document_directory

        config_xml = (
            '<BattleSystemConfig><AModelScale>'
            '<SSkinScale iSkinID="100" fScale="0.8" />'
            '</AModelScale>'
            '<STransformationScale sModelName="keep_me" fScale="1.2" />'
            '</BattleSystemConfig>'
        )
        entries = [
            ("HeroCostume.bytes", b"hero-costume-opaque-original"),
            ("BattleSystemConfig.xml", base64.b64encode(config_xml.encode("utf-8"))),
            ("Trigger.bytes", b"trigger-original"),
        ]
        directory = bytearray(b"MLBB" + struct.pack("<I", len(entries)))
        offset = 0
        for name, payload in entries:
            encoded = name.encode("utf-8")
            directory.extend(struct.pack("<I", len(encoded)))
            directory.extend(encoded)
            directory.extend(struct.pack("<II", len(payload), offset))
            offset += len(payload)
        original = bytes(directory) + b"".join(payload for _, payload in entries)

        with tempfile.TemporaryDirectory(prefix="aetherfx-battle-config-") as temp:
            root = Path(temp)
            source = root / "source" / "Document.unity3d"
            source.parent.mkdir()
            source.write_bytes(original)

            result = json.loads(apply_aetherfx_battle_system_config_to_document(
                str(source),
                str(root / "output"),
                json.dumps(SAMPLE),
                "000123",
            ))
            self.assertTrue(result["verified"])
            self.assertEqual(result["targetEntry"], "BattleSystemConfig.xml")
            self.assertEqual(result["skinIDSlot"], "000123")
            self.assertTrue(result["scaleChanged"])
            self.assertEqual(result["transformationScaleEntriesModified"], 0)
            self.assertFalse(result["heroCostumeModified"])
            self.assertFalse(result["triggerModified"])
            self.assertEqual(source.read_bytes(), original)

            with (root / "output" / "Document.unity3d").open("rb") as stream:
                parsed, payload_start, _ = _read_mlbb_document_directory(stream)
                saved = {}
                for item in parsed:
                    stream.seek(payload_start + item["offset"])
                    saved[item["name"]] = stream.read(item["size"])

            self.assertEqual(saved["HeroCostume.bytes"], b"hero-costume-opaque-original")
            self.assertEqual(saved["Trigger.bytes"], b"trigger-original")
            saved_xml = base64.b64decode(saved["BattleSystemConfig.xml"]).decode("utf-8")
            saved_root = ET.fromstring(saved_xml)
            scales = saved_root.findall("./AModelScale/SSkinScale")
            self.assertEqual(
                [(node.get("iSkinID"), node.get("fScale")) for node in scales],
                [("100", "0.8"), ("000123", "1.25")],
            )
            # The AetherFX path must not edit transformation scaling.
            self.assertEqual(
                saved_root.find("STransformationScale").get("fScale"),
                "1.2",
            )

    def test_single_entry_transform_rejects_missing_or_ambiguous_payload(self):
        import struct
        import tempfile
        from pathlib import Path

        payload = b"only-entry"
        name = b"BattleSystemConfig.xml"
        document = (
            b"MLBB" + struct.pack("<I", 1)
            + struct.pack("<I", len(name)) + name
            + struct.pack("<II", len(payload), 0) + payload
        )
        with tempfile.TemporaryDirectory(prefix="rein-document-entry-negative-") as temp:
            root = Path(temp)
            source = root / "Document.unity3d"
            source.write_bytes(document)
            with self.assertRaisesRegex(ValueError, "found: 0"):
                _apply_mlbb_document_entry_transform(
                    source, root / "out-missing", "HeroCostume.bytes", lambda value: value
                )




if __name__ == "__main__":
    unittest.main()
