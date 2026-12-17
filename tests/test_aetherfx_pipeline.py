import unittest

from python.aetherfx_skin_system import AetherFXSkin, SkinCatalogError
from python.aetherfx_pipeline import (
    REQUIRED_BINARY_STAGES,
    build_aetherfx_pipeline_plan,
    require_binary_ready,
)

SAMPLE = {
    "id": 17, "shortId": "017", "name": "Test Skin", "heroId": 42,
    "heroName": "Test Hero", "defSid": 42001, "defShortId": "042001",
    "replaceSid": 42002, "replaceShortId": "042002",
    "defModelStem": "hero_default", "skinModelStem": "hero_skin",
    "replaceModelStem": "hero_replace", "defPortraitStem": "portrait_default",
    "portraitStem": "portrait_skin", "replacePortraitStem": "portrait_replace",
    "extraCodenames": ["skill_one", "effect_two"],
    "secondFormEnabled": True, "radiantKitEnabled": True,
    "dynamicPortraitEnabled": True,
}


class AetherFXPipelinePlanTests(unittest.TestCase):
    def test_plan_keeps_rein_slot_separate_and_includes_all_asset_stages(self):
        plan = build_aetherfx_pipeline_plan(
            AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="000123"
        )
        self.assertEqual(plan.rein_skin_id_slot, "000123")
        self.assertEqual(plan.source_default_sid, 42001)
        self.assertEqual(plan.target_skin_id, 42002)
        self.assertEqual(
            tuple(operation.stage for operation in plan.operations),
            REQUIRED_BINARY_STAGES,
        )
        self.assertTrue(all(operation.enabled for operation in plan.operations))
        self.assertFalse(plan.binary_ready)

    def test_disabled_flags_disable_only_their_corresponding_asset_stage(self):
        record = AetherFXSkin.from_json({
            **SAMPLE, "secondFormEnabled": False,
            "radiantKitEnabled": False, "dynamicPortraitEnabled": False,
        })
        plan = build_aetherfx_pipeline_plan(record, rein_skin_id_slot="000123")
        by_stage = {operation.stage: operation.enabled for operation in plan.operations}
        self.assertFalse(by_stage["second_form_asset_switch"])
        self.assertFalse(by_stage["radiant_kit_asset_switch"])
        self.assertFalse(by_stage["dynamic_portrait_asset_switch"])
        self.assertTrue(by_stage["hero_costume"])

    def test_wiki_id_without_defsid_is_not_accepted_as_binary_mapping(self):
        record = AetherFXSkin.from_json({
            "id": 1035, "heroId": 103, "name": "Skin", "replaceSid": 42002,
        })
        with self.assertRaisesRegex(SkinCatalogError, "positive defSid"):
            build_aetherfx_pipeline_plan(record)

    def test_binary_apply_fails_closed_until_verified_adapter_exists(self):
        plan = build_aetherfx_pipeline_plan(AetherFXSkin.from_json(SAMPLE), rein_skin_id_slot="000123")
        with self.assertRaisesRegex(RuntimeError, "Binary application is disabled"):
            require_binary_ready(plan, adapter=None)


if __name__ == "__main__":
    unittest.main()
