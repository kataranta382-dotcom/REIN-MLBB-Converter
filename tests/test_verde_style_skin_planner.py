from __future__ import annotations

import unittest

from python.verde_style_skin_planner import (
    build_skin_replacement_plan,
    collect_split_reference_tokens,
    is_wrapper_path,
    rewrite_legacy_effect_name,
)


class VerdeStyleSkinPlannerTests(unittest.TestCase):
    def test_owned_skin_slot_plan_maps_donor_slot_to_target_slot(self):
        base = [
            "Assets/Art/android/c/hero_gusion_skin04_add.unity3d",
            "Assets/Art/android/h/next_gusion_skill_skin04_add.unity3d",
        ]
        donor = [
            "Assets/Art/android/c/hero_gusion_skin06_add.unity3d",
            "Assets/Art/android/h/next_gusion_skill_skin06_add.unity3d",
        ]
        plan = build_skin_replacement_plan(base, donor, {base[0]: donor[0], base[1]: donor[1]})
        slot = plan["skinSlot"]
        self.assertEqual((slot["hero"], slot["sourceSkinSlot"], slot["targetSkinSlot"]), ("gusion", "06", "04"))
        self.assertFalse(slot["targetIsDefault"])
        self.assertEqual(len(plan["resourceRedirects"]), 2)

    def test_skin_browser_catalog_identity_selects_hero_from_multi_hero_packages(self):
        base = [
            "Assets/Art/ios/c/hero_gusion_skin04_add.unity3d",
            "Assets/Art/ios/c/hero_miya_skin03_add.unity3d",
        ]
        donor = [
            "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d",
            "Assets/Art/ios/c/hero_miya_skin05_add.unity3d",
        ]
        mapping = {base[0]: donor[0], base[1]: donor[1]}
        plan = build_skin_replacement_plan(
            base, donor, mapping,
            catalog_identity={
                "hero": "Gusion", "heroKey": "gusion",
                "heroID": 31, "skin": "Epic Skin",
                "skinID": "1079", "scriptID": 501,
            },
        )
        self.assertEqual(plan["skinSlot"]["hero"], "gusion")
        self.assertEqual(plan["skinSlot"]["sourceSkinSlot"], "06")
        self.assertEqual(plan["skinSlot"]["targetSkinSlot"], "04")
        self.assertEqual(plan["catalogIdentity"]["heroID"], 31)
        self.assertEqual(plan["catalogIdentity"]["skinID"], "1079")

    def test_skin_browser_catalog_identity_rejects_unmatched_hero(self):
        base = ["Assets/Art/ios/c/hero_gusion_skin04_add.unity3d"]
        donor = ["Assets/Art/ios/c/hero_gusion_skin06_add.unity3d"]
        with self.assertRaisesRegex(ValueError, "does not identify one matching hero"):
            build_skin_replacement_plan(
                base, donor, {base[0]: donor[0]},
                catalog_identity={"heroKey": "miya"},
            )

    def test_default_skin_is_identified_as_model_only_target(self):
        base = ["Assets/Art/ios/c/hero_gusion_skin.unity3d"]
        donor = [
            "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d",
            "Assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d",
        ]
        plan = build_skin_replacement_plan(base, donor, {base[0]: donor[0]})
        self.assertTrue(plan["skinSlot"]["targetIsDefault"])
        self.assertIsNone(plan["skinSlot"]["targetSkinSlot"])
        self.assertEqual(plan["skinSlot"]["hero"], "gusion")

    def test_mapped_model_selects_hero_from_full_packages(self):
        base = [
            "Assets/Art/ios/c/hero_gusion_skin04_add.unity3d",
            "Assets/Art/ios/c/hero_miya_skin03_add.unity3d",
        ]
        donor = [
            "Assets/Art/ios/c/hero_gusion_skin06_add.unity3d",
            "Assets/Art/ios/c/hero_miya_skin05_add.unity3d",
        ]
        plan = build_skin_replacement_plan(base, donor, {base[0]: donor[0]})
        self.assertEqual(plan["skinSlot"]["hero"], "gusion")
        self.assertEqual(plan["skinSlot"]["sourceSkinSlot"], "06")
        self.assertEqual(plan["skinSlot"]["targetSkinSlot"], "04")

    def test_wrapper_split_references_resolve_to_selected_packages(self):
        base_split = "Assets/Art/ios/zzp2_h/zzp2_h_shared.unity3d"
        donor_split = "Assets/Art/ios/zzp1_h/zzp1_h_gusion.unity3d"
        wrapper = "Assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d"
        self.assertTrue(is_wrapper_path(wrapper))
        plan = build_skin_replacement_plan(
            [base_split], [wrapper, donor_split], {},
            internal_reports=[{"replacement": wrapper, "splitReferences": ["zzp1_h_gusion", "zzp2_h_shared"]}],
        )
        split = plan["wrapperSplit"]
        self.assertEqual(split["wrapperCount"], 1)
        self.assertEqual(split["splitCount"], 1)
        self.assertEqual(len(split["resolvedReferences"]), 2)
        self.assertEqual(split["unresolvedReferences"], [])

    def test_unresolved_split_reference_is_not_guessed(self):
        wrapper = "Assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d"
        plan = build_skin_replacement_plan(
            [], [wrapper], {},
            internal_reports=[{"replacement": wrapper, "splitReferences": ["zzp1_h_missing"]}],
        )
        self.assertEqual(plan["wrapperSplit"]["unresolvedReferences"], [
            {"wrapper": wrapper, "reference": "zzp1_h_missing"}
        ])
        self.assertTrue(plan["wrapperSplit"]["warnings"])

    def test_clint_legacy_alias_is_limited_to_clint_targets(self):
        value, count = rewrite_legacy_effect_name("newcowboy_skill01_add", "hero_clint_skin04_add")
        self.assertEqual((value, count), ("clint_skill01_add", 1))
        value, count = rewrite_legacy_effect_name("newcowboy_skill01_add", "hero_gusion_skin04_add")
        self.assertEqual((value, count), ("newcowboy_skill01_add", 0))

    def test_split_references_are_extracted_from_nested_typetree(self):
        tree = {
            "m_Container": [{"first": "Assets/Art/ios/zzp1_c/zzp1_c_gusion.unity3d"}],
            "effect": ["zzp2_h_effects", "ordinary.bundle"],
        }
        self.assertEqual(collect_split_reference_tokens(tree), ["zzp1_c", "zzp2_h_effects"])



    def test_ambiguous_split_directory_is_not_resolved_to_first_bundle(self):
        wrapper = "Assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d"
        split_one = "Assets/Art/ios/zzp1_h/zzp1_h_gusion_effect_a.unity3d"
        split_two = "Assets/Art/ios/zzp1_h/zzp1_h_gusion_effect_b.unity3d"
        plan = build_skin_replacement_plan(
            [], [wrapper, split_one, split_two], {},
            internal_reports=[{"replacement": wrapper, "splitReferences": ["zzp1_h"]}],
        )
        split = plan["wrapperSplit"]
        self.assertEqual(split["resolvedReferences"], [])
        self.assertEqual(split["unresolvedReferences"], [
            {"wrapper": wrapper, "reference": "zzp1_h"}
        ])
        self.assertTrue(split["warnings"])


if __name__ == "__main__":
    unittest.main()
