from __future__ import annotations

import json
import pathlib
import tempfile
import unittest
import zipfile

from tools.prepare_nix_catalog_zip import (
    EXPECTED_GIT_BLOB_SHA1,
    extract_catalog,
)


class NIXCatalogZipTests(unittest.TestCase):
    def create_fixture(self, root: pathlib.Path) -> pathlib.Path:
        path = root / "catalog.zip"
        with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            skins = {
                "schema_version": 1,
                "skins": [
                    {"id": str(i), "hero": f"Hero {i % 133}", "name": f"Skin {i}"}
                    for i in range(1554)
                ],
            }
            scripts = {
                "schema_version": 1,
                "repositories": {f"repo{i}": f"https://github.com/example/repo{i}" for i in range(6)},
                "records": [
                    {
                        "role": "skin",
                        "repository": f"repo{i % 6}",
                        "hero": f"Hero {i % 133}",
                        "skin": f"Skin {i}",
                        "script_id": i + 1,
                        "archive_name": f"skin-{i}.zip",
                        "download_url": f"https://github.com/example/repo{i % 6}/skin-{i}.zip",
                    }
                    for i in range(973)
                ],
            }
            payloads = {
                "skins_index.json": skins,
                "mlbb/script_skin_index.json": scripts,
                "mlbb/skins_en_US.json": [],
                "mlbb/heroes_en_US.json": [],
                "mlbb/hero_asset_manifest.json": {},
                "latest_skins_fallback.json": [],
                "remote_config.json": {},
                "loading_intro.json": [],
            }
            for name, value in payloads.items():
                archive.writestr(name, json.dumps(value))
            for i in range(133):
                archive.writestr(f"visual/hero-{i}.json", json.dumps({"hero": i}))
        return path

    def test_extracts_verified_shapes_and_creates_swift_compatibility_indexes(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = pathlib.Path(temporary)
            source = self.create_fixture(root)
            manifest = extract_catalog(source, root / "output", verify_source=False)
            destination = root / "output" / "NIXLatest"

            self.assertEqual(manifest["skin_records"], 1554)
            self.assertEqual(manifest["script_mappings"], 973)
            self.assertEqual(manifest["repositories"], 6)
            self.assertEqual(manifest["visual_files"], 133)
            self.assertTrue((destination / "nix_skins_index.json").is_file())
            self.assertTrue((destination / "nix_script_skin_index.json").is_file())
            self.assertTrue((destination / "visual/hero-132.json").is_file())
            self.assertEqual(len(json.loads((destination / "nix_skins_index.json").read_text())["skins"]), 1554)
            self.assertEqual(len(json.loads((destination / "nix_script_skin_index.json").read_text())["records"]), 973)

    def test_rejects_archive_with_wrong_source_digest(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = pathlib.Path(temporary)
            source = self.create_fixture(root)
            with self.assertRaisesRegex(ValueError, "source revision mismatch"):
                extract_catalog(source, root / "output", verify_source=True)

    def test_expected_source_revision_is_pinned(self):
        self.assertEqual(EXPECTED_GIT_BLOB_SHA1, "498ceccb1cc5c05deb99bc0f71d16c5bc7ea6858")


if __name__ == "__main__":
    unittest.main()
