import unittest
import xml.etree.ElementTree as ET

from python.aetherfx_skin_system import (
    AetherFXSkin, AetherFXSkinCatalog, SkinCatalogError,
    apply_battle_system_transform, build_transform_plan,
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
        self.assertEqual(plan.rein_skin_id_slot, "000123")
        with self.assertRaises(SkinCatalogError):
            build_transform_plan(AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="0")

    def test_flags_stems_and_extra_codenames_are_exposed(self):
        plan = build_transform_plan(AetherFXSkin.from_json(SAMPLE))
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
        )
        root = ET.fromstring(output)
        nodes = root.findall("./AModelScale/SSkinScale")
        self.assertEqual(len(nodes), 2)
        selected = [node for node in nodes if node.get("iSkinID") == "42002"]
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
<SSkinScale iSkinID="42002" fScale="0.75" />
<SSkinScale iSkinID="42001" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        output, report = apply_battle_system_transform(xml, AetherFXSkin.from_json(SAMPLE))
        selected = [
            node for node in ET.fromstring(output).findall("./AModelScale/SSkinScale")
            if node.get("iSkinID") == "42002"
        ]
        self.assertEqual(len(selected), 1)
        self.assertEqual(selected[0].get("fScale"), "1.25")
        self.assertFalse(report.ss_skin_scale_added)

    def test_scale_one_is_noop(self):
        xml = "<BattleSystemConfig><AModelScale /></BattleSystemConfig>"
        output, report = apply_battle_system_transform(
            xml, AetherFXSkin.from_json({**SAMPLE, "customScale": 1.0})
        )
        self.assertFalse(report.changed)
        self.assertEqual(ET.tostring(ET.fromstring(xml)), ET.tostring(ET.fromstring(output)))

    def test_missing_or_ambiguous_amodelscale_rejected(self):
        record = AetherFXSkin.from_json(SAMPLE)
        with self.assertRaises(SkinCatalogError):
            apply_battle_system_transform("<Root />", record)
        with self.assertRaises(SkinCatalogError):
            apply_battle_system_transform("<Root><AModelScale/><AModelScale/></Root>", record)

    def test_duplicate_skin_scale_rejected(self):
        xml = """<Root><AModelScale>
<SSkinScale iSkinID="42002" fScale="1.0"/>
<SSkinScale iSkinID="42002" fScale="0.9"/>
</AModelScale></Root>"""
        with self.assertRaisesRegex(SkinCatalogError, "Duplicate SSkinScale"):
            apply_battle_system_transform(xml, AetherFXSkin.from_json(SAMPLE))

    def test_bad_matching_transformation_scale_rejected(self):
        xml = """<Root><AModelScale/>
<STransformationScale sModelName="test_codename" fScale="not-a-number"/>
</Root>"""
        with self.assertRaisesRegex(SkinCatalogError, "Invalid fScale"):
            apply_battle_system_transform(
                xml, AetherFXSkin.from_json(SAMPLE),
                transformation_model_names=["test_codename"],
            )


if __name__ == "__main__":
    unittest.main()
