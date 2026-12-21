from __future__ import annotations

import hashlib
import importlib.util
import io
from pathlib import Path
import tempfile
import unittest
import zipfile

SCRIPT = Path(__file__).resolve().parents[1] / "tools" / "prepare_aetherfx_catalog.py"
SPEC = importlib.util.spec_from_file_location("prepare_aetherfx_catalog", SCRIPT)
assert SPEC and SPEC.loader
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def make_apks(path: Path, skin_catalog: dict) -> str:
    inner = io.BytesIO()
    with zipfile.ZipFile(inner, "w", compression=zipfile.ZIP_DEFLATED) as apk:
        apk.writestr(
            "assets/flutter_assets/assets/data/skin_catalog.json",
            __import__("json").dumps(skin_catalog),
        )
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as bundle:
        bundle.writestr("splits/base-master.apk", inner.getvalue())
        bundle.writestr("toc.pb", b"fixture")
    return hashlib.sha256(path.read_bytes()).hexdigest()


class AetherFXPackageCatalogTests(unittest.TestCase):
    def test_extracts_hero_scoped_skin_records_and_preserves_urls(self) -> None:
        fixture = {
            "heroes": [
                {
                    "heroId": 2,
                    "heroName": "Layla",
                    "heroSlug": "layla",
                    "skins": [
                        {
                            "id": 1001,
                            "name": "Blue Spectre",
                            "defSid": 21001,
                            "replaceSid": 22001,
                            "tier": "Epic",
                            "downloadUrl": "https://cdn.example.test/layla.zip",
                        }
                    ],
                },
                {
                    "heroId": 3,
                    "heroName": "Miya",
                    "heroSlug": "miya",
                    "skins": [
                        {
                            "id": 1001,
                            "name": "Honor",
                            "defSid": 31001,
                            "replaceSid": 32001,
                            "skinTag": "honor",
                        }
                    ],
                },
            ]
        }
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "Aether.FX_4.3.apks"
            digest = make_apks(path, fixture)
            catalog = MODULE.build_catalog(path, expected_sha256=digest)

        self.assertEqual(catalog["source"], "Aether.FX_4.3.apks")
        self.assertEqual(catalog["skin_count"], 2)
        by_hero = {row["heroSlug"]: row for row in catalog["skins"]}
        self.assertEqual(by_hero["layla"]["heroName"], "Layla")
        self.assertEqual(by_hero["layla"]["defSid"], 21001)
        self.assertEqual(
            by_hero["layla"]["downloadUrl"],
            "https://cdn.example.test/layla.zip",
        )
        self.assertEqual(by_hero["miya"]["heroId"], "3")

    def test_deduplicates_repeated_records_without_collapsing_same_skin_id_across_heroes(self) -> None:
        repeated = {
            "heroes": [
                {"heroName": "Layla", "heroSlug": "layla", "heroId": 2,
                 "skins": [{"id": 1001, "name": "Blue", "defSid": 101}]},
                {"heroName": "Layla", "heroSlug": "layla", "heroId": 2,
                 "skins": [{"id": 1001, "name": "Blue", "defSid": 101}]},
                {"heroName": "Miya", "heroSlug": "miya", "heroId": 3,
                 "skins": [{"id": 1001, "name": "Blue", "defSid": 201}]},
            ]
        }
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture.apks"
            digest = make_apks(path, repeated)
            catalog = MODULE.build_catalog(path, expected_sha256=digest)
        self.assertEqual(catalog["skin_count"], 2)

    def test_rejects_checksum_mismatch(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture.apks"
            make_apks(path, {"heroes": []})
            with self.assertRaisesRegex(MODULE.AetherFXCatalogError, "checksum mismatch"):
                MODULE.build_catalog(path, expected_sha256="0" * 64)

    def test_rejects_package_without_catalog_records(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture.apks"
            digest = make_apks(path, {"heroes": [{"name": "Hero", "skins": []}]})
            with self.assertRaisesRegex(MODULE.AetherFXCatalogError, "No AetherFX skin catalog"):
                MODULE.build_catalog(path, expected_sha256=digest)

    def test_does_not_mistake_generic_game_skin_tier_records_for_aetherfx_metadata(self) -> None:
        generic_catalog = {
            "heroes": [
                {
                    "heroName": "Layla",
                    "heroSlug": "layla",
                    "skins": [
                        {"id": 1001, "name": "Blue Spectre", "tier": "Epic", "tag": "limited"}
                    ],
                }
            ]
        }
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "generic.apks"
            digest = make_apks(path, generic_catalog)
            with self.assertRaisesRegex(MODULE.AetherFXCatalogError, "No AetherFX skin catalog"):
                MODULE.build_catalog(path, expected_sha256=digest)


if __name__ == "__main__":
    unittest.main()
