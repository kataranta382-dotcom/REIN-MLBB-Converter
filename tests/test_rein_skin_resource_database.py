from __future__ import annotations

import json
import unittest

from python.rein_skin_resource_database import (
    DATABASE_FORMAT,
    SCHEMA_VERSION,
    SkinResourceDatabaseError,
    build_resource_database,
    encode_resource_database,
    resource_database_summary,
    validate_resource_database,
)


class ReinSkinResourceDatabaseTests(unittest.TestCase):
    def setUp(self):
        self.base = [
            {"path": "Documents/dragon2017/assets/Art/ios/c/hero_gusion_skin04_add.unity3d", "size": 120, "crc32": 1234},
            {"path": "Documents/dragon2017/assets/Art/ios/h/next_gusion_skill_skin04_add.unity3d", "size": 80, "crc32": "00ab12ef"},
            {"path": "Documents/dragon2017/assets/Art/ios/c/hero_gusion_skin.unity3d", "size": 90, "crc32": "01020304"},
            {"path": "Documents/dragon2017/assets/Art/ios/zzp1_c/zzp1_c_gusion.unity3d", "size": 22, "crc32": "ffff0001"},
        ]
        self.donor = [
            {"path": "Documents/dragon2017/assets/Art/ios/c/hero_gusion_skin06_add.unity3d", "size": 130, "crc32": "00000006"},
            {"path": "Documents/dragon2017/assets/Art/ios/h/next_gusion_skill_skin06_add.unity3d", "size": 85, "crc32": "00000007"},
            {"path": "Documents/dragon2017/assets/Art/ios/zzp2_h/zzp2_h_gusion.unity3d", "size": 25, "crc32": "00000008"},
        ]

    def test_builds_gameres_iosnames_and_skintags_indexes(self):
        database = build_resource_database(
            self.base,
            self.donor,
            platform="ios",
            catalog_rows=[{
                "skinId": "1261",
                "heroSlug": "gusion",
                "skinName": "Cosmic Gleam",
                "rarity": "Legend",
                "category": "Limited",
                "heroName": "Gusion",
                "heroRole": "assassin",
                "image": "https://example.invalid/cosmic-gleam.png",
                "tags": [
                    {"id": "collector", "name": "Collector", "icon": "https://example.invalid/collector.png", "file": "Collector Skin Tag.png"},
                    {"id": "limited", "name": "Limited", "icon": "", "file": ""},
                ],
            }],
        )
        self.assertEqual(database["format"], DATABASE_FORMAT)
        self.assertEqual(database["schemaVersion"], SCHEMA_VERSION)
        self.assertEqual(database["platform"], "ios")
        self.assertIn("gusion:04", database["gameRes"]["bySkin"])
        self.assertIn("gusion:06", database["gameRes"]["bySkin"])
        self.assertEqual(database["gameRes"]["bases"]["gusion"], [self.base[2]["path"]])
        self.assertEqual(database["stats"]["splitBundleCount"], 2)
        self.assertEqual(database["skinTags"]["taxonomy"], ["Elite", "Epic", "Legend", "Starlight", "Special", "Collector"])
        self.assertEqual(database["skinTags"]["bySkin"]["1261"]["rarity"], "Legend")
        self.assertEqual(database["skinNames"]["bySkin"]["1261"]["name"], "Cosmic Gleam")
        self.assertEqual(database["skinNames"]["bySkin"]["1261"]["heroName"], "Gusion")
        self.assertEqual(database["skinTags"]["bySkin"]["1261"]["tagDetails"][0]["icon"], "https://example.invalid/collector.png")
        self.assertEqual(database["skinTags"]["bySkin"]["1261"]["tagDetails"][0]["file"], "Collector Skin Tag.png")
        self.assertEqual(database["iosNames"]["entries"][self.base[0]["path"].casefold()][0]["origin"], "base")
        self.assertEqual(len(database["integrity"]["digest"]), 64)

    def test_validates_plan_redirects_and_split_targets(self):
        database = build_resource_database(self.base, self.donor, platform="ios")
        plan = {
            "resourceRedirects": [
                {
                    "from": self.donor[0]["path"],
                    "to": self.base[0]["path"],
                    "group": "art",
                }
            ],
            "wrapperSplit": {
                "resolvedReferences": [{
                    "resolvedTo": self.donor[2]["path"],
                }],
                "unresolvedReferences": [{"reference": "game-owned-split"}],
            },
        }
        validation = validate_resource_database(database, plan)
        self.assertTrue(validation["ok"])
        self.assertEqual(validation["validatedRedirectCount"], 1)
        self.assertEqual(validation["unresolvedSplitReferenceCount"], 1)
        summary = resource_database_summary(database, validation)
        self.assertEqual(summary["entryCount"], 7)
        self.assertTrue(summary["validation"]["ok"])

    def test_reports_missing_redirect_endpoints_without_guessing(self):
        database = build_resource_database(self.base, self.donor, platform="ios")
        validation = validate_resource_database(database, {
            "resourceRedirects": [{"from": "missing-donor.unity3d", "to": "missing-base.unity3d"}],
            "wrapperSplit": {"resolvedReferences": [], "unresolvedReferences": []},
        })
        self.assertFalse(validation["ok"])
        self.assertEqual(validation["missingSources"], ["missing-donor.unity3d"])
        self.assertEqual(validation["missingTargets"], ["missing-base.unity3d"])

    def test_accepts_catalog_ids_and_merges_catalog_tags(self):
        database = build_resource_database(
            self.base,
            self.donor,
            platform="ios",
            catalog_rows=[
                {"id": "gusion_001", "hero": "Gusion", "skinName": "Cosmic Gleam", "tags": ["Limited"]},
                {"id": "gusion_001", "hero": "Gusion", "rarity": "Legend", "tags": ["Collector"]},
            ],
        )
        tags = database["skinTags"]["bySkin"]["gusion_001"]
        self.assertEqual(tags["hero"], "gusion")
        self.assertEqual(tags["name"], "Cosmic Gleam")
        self.assertEqual(tags["rarity"], "Legend")
        self.assertEqual(tags["tags"], ["Collector", "Limited"])
        self.assertEqual(database["skinNames"]["bySkin"]["gusion_001"]["name"], "Cosmic Gleam")

    def test_rejects_traversal_and_unsupported_platform(self):
        with self.assertRaises(SkinResourceDatabaseError):
            build_resource_database(["../outside.unity3d"], self.donor)
        with self.assertRaises(SkinResourceDatabaseError):
            build_resource_database(self.base, self.donor, platform="windows")

    def test_deterministic_serialization_is_valid_json(self):
        database = build_resource_database(self.base, self.donor, platform="ios")
        first = encode_resource_database(database)
        second = encode_resource_database(database)
        self.assertEqual(first, second)
        self.assertEqual(json.loads(first)["schemaVersion"], SCHEMA_VERSION)


if __name__ == "__main__":
    unittest.main()
