from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "tools" / "prepare_aetherfx44_vault_metadata.py"
SPEC = importlib.util.spec_from_file_location("prepare_aetherfx44_vault_metadata", SCRIPT)
assert SPEC and SPEC.loader
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class AetherFX44VaultMetadataTests(unittest.TestCase):
    def setUp(self) -> None:
        self.fixture = {
            "heroes": [{
                "hero_id": 2,
                "hero": "Layla",
                "slug": "layla",
                "skins": [
                    {
                        "skin_id": 1001,
                        "wiki_skin_id": "11001",
                        "skin_name": "Blue Spectre",
                        "tier": "Epic",
                        "skin_tag": "Limited",
                        "skin_tag_url": "https://cdn.example.test/layla/tag.png",
                        "portrait_url": "https://cdn.example.test/layla/portrait.jpg",
                        "landscape_url": "https://cdn.example.test/layla/landscape.jpg",
                        "skin_icon_url": "https://cdn.example.test/layla/icon.png",
                    },
                    {
                        "skin_id": 1002,
                        "wiki_skin_id": "11002",
                        "skin_name": "Starlight",
                        "tier": "Special",
                        "download_url": "https://cdn.example.test/layla/starlight.zip",
                    },
                ],
            }]
        }

    def test_maps_native_44_wiki_metadata_fields(self) -> None:
        out = MODULE.normalize_metadata(json.dumps(self.fixture).encode())
        self.assertEqual(out["source"], "AetherFX 4.4 Cloud Vault wiki metadata export")
        self.assertEqual(out["skin_count"], 2)
        hero = out["heroes"][0]
        self.assertEqual((hero["heroName"], hero["heroId"], hero["heroSlug"]), ("Layla", "2", "layla"))
        first = hero["skins"][0]
        self.assertEqual((first["id"], first["name"], first["shortId"]), ("1001", "Blue Spectre", "11001"))
        self.assertEqual(first["skinTag"], "Limited")
        self.assertEqual(first["skinTagUrl"], "https://cdn.example.test/layla/tag.png")
        self.assertEqual(first["portraitUrl"], "https://cdn.example.test/layla/portrait.jpg")
        self.assertEqual(first["landscapeUrl"], "https://cdn.example.test/layla/landscape.jpg")
        self.assertEqual(first["iconUrl"], "https://cdn.example.test/layla/icon.png")
        self.assertNotIn("defSid", first)
        self.assertNotIn("replaceSid", first)

    def test_image_urls_are_never_promoted_to_zip_urls(self) -> None:
        out = MODULE.normalize_metadata(json.dumps(self.fixture).encode())
        first = out["heroes"][0]["skins"][0]
        self.assertNotIn("downloadUrl", first)
        self.assertNotIn("zipUrl", first)
        self.assertEqual(out["explicit_https_download_source_count"], 1)
        self.assertEqual(out["metadata_only_skin_count"], 1)

    def test_accepts_icon_url_alias_when_skin_icon_url_is_absent(self) -> None:
        fixture = {"heroes": [{
            "hero": "Miya", "slug": "miya",
            "skins": [{
                "skin_id": 2001, "skin_name": "Honor",
                "icon_url": "https://cdn.example.test/miya/honor-icon.png",
            }],
        }]}
        out = MODULE.normalize_metadata(json.dumps(fixture).encode())
        skin = out["heroes"][0]["skins"][0]
        self.assertEqual(skin["iconUrl"], "https://cdn.example.test/miya/honor-icon.png")
        self.assertEqual(out["metadata_only_skin_count"], 1)

    def test_preserves_hero_icon_url_alias(self) -> None:
        fixture = {"heroes": [{
            "hero": "Miya", "slug": "miya",
            "skins": [{
                "skin_id": 2001, "skin_name": "Honor",
                "hero_icon_url": "https://cdn.example.test/miya/hero.png",
            }],
        }]}
        out = MODULE.normalize_metadata(json.dumps(fixture).encode())
        skin = out["heroes"][0]["skins"][0]
        self.assertEqual(skin["heroIconUrl"], "https://cdn.example.test/miya/hero.png")

    def test_only_explicit_https_download_fields_are_counted(self) -> None:
        fixture = {"heroes": [{
            "hero": "Miya", "slug": "miya",
            "skins": [{
                "skin_id": 2001, "skin_name": "Honor",
                "download_url": "http://cdn.example.test/honor.zip",
                "landscape_url": "https://cdn.example.test/honor.zip",
            }],
        }]}
        out = MODULE.normalize_metadata(json.dumps(fixture).encode())
        self.assertEqual(out["explicit_https_download_source_count"], 0)
        self.assertEqual(out["metadata_only_skin_count"], 1)

    def test_keeps_explicit_binary_ids_without_inventing_them(self) -> None:
        self.fixture["heroes"][0]["skins"][0]["defSid"] = 21001
        out = MODULE.normalize_metadata(json.dumps(self.fixture).encode())
        first = out["heroes"][0]["skins"][0]
        self.assertEqual(first["defSid"], 21001)
        self.assertNotIn("replaceSid", first)

    def test_rejects_unexpected_payload_shape(self) -> None:
        with self.assertRaisesRegex(MODULE.AetherFX44MetadataError, "heroes"):
            MODULE.normalize_metadata(b'{"skins": []}')

    def test_rejects_empty_skin_catalog(self) -> None:
        with self.assertRaisesRegex(MODULE.AetherFX44MetadataError, "no skin records"):
            MODULE.normalize_metadata(b'{"heroes": [{"hero": "Layla", "skins": []}]}')

    def test_rejects_duplicate_hero_slugs(self) -> None:
        fixture = {
            "heroes": [
                {"hero": "Layla", "slug": "layla", "skins": [{"skin_id": 1, "skin_name": "A"}]},
                {"hero": "Layla 2", "slug": "LAYLA", "skins": [{"skin_id": 2, "skin_name": "B"}]},
            ]
        }
        with self.assertRaisesRegex(MODULE.AetherFX44MetadataError, "Duplicate hero slug"):
            MODULE.normalize_metadata(json.dumps(fixture).encode())


if __name__ == "__main__":
    unittest.main()
