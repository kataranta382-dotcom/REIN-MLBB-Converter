#!/usr/bin/env python3
"""Offline tests for the REIN Skins 3 live archive verifier."""
from __future__ import annotations
import importlib.util, json, sys, tempfile, urllib.error
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("rein_skins_3_validator", ROOT / "scripts/validate_rein_skins_3_catalog.py")
module = importlib.util.module_from_spec(spec)
assert spec and spec.loader
sys.modules[spec.name] = module
spec.loader.exec_module(module)


class FakeResponse:
    status = 206
    def __init__(self, url: str, body: bytes = b"PK\x03\x04payload"):
        self.url, self.body = url, body
    def __enter__(self): return self
    def __exit__(self, *_args): return False
    def geturl(self): return self.url
    def read(self, _size=-1): return self.body[:4]


def main() -> None:
    original = module.urllib.request.urlopen
    try:
        calls = 0
        def retry_then_ok(request, timeout):
            nonlocal calls
            calls += 1
            if calls == 1:
                raise urllib.error.HTTPError(request.full_url, 503, "temporary", None, None)
            return FakeResponse("https://raw.githubusercontent.com/nutcx/archive.zip")
        module.urllib.request.urlopen = retry_then_ok
        result = module.check_url("https://github.com/nutcx/archive/raw/main/archive.zip")
        assert result[1] and calls == 2, (result, calls)

        module.urllib.request.urlopen = lambda request, timeout: FakeResponse(request.full_url, b"<htm")
        result = module.check_url("https://github.com/nutcx/archive/raw/main/bad.zip")
        assert not result[1] and "not a ZIP" in result[3], result

        def missing(request, timeout):
            raise urllib.error.HTTPError(request.full_url, 404, "missing", None, None)
        module.urllib.request.urlopen = missing
        result = module.check_url("https://github.com/nutcx/archive/raw/main/missing.zip")
        assert not result[1] and result[2] == "404", result
    finally:
        module.urllib.request.urlopen = original

    original_paths = (module.MANIFEST, module.BUNDLED_MANIFEST, module.BUNDLED_CATALOG, module.REPORT)
    original_loader = module.load_catalog
    try:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            module.MANIFEST = root / "root-manifest.json"
            module.BUNDLED_MANIFEST = root / "Catalog" / "rein_skins_3_verified_archives.json"
            module.BUNDLED_CATALOG = root / "Catalog" / "rein_nutcracker_catalog.json"
            module.REPORT = root / "report.json"
            sample_manifest = {"schema_version": 1, "verified_count": 1,
                               "verified_urls": ["https://github.com/example/skin.zip"]}
            sample_report = {"schema_version": 1, "failed_count": 0, "failures": []}
            module.write_results(sample_manifest, sample_report)
            assert json.loads(module.MANIFEST.read_text()) == sample_manifest
            assert json.loads(module.BUNDLED_MANIFEST.read_text()) == sample_manifest
            assert json.loads(module.BUNDLED_CATALOG.read_text()) == original_loader()
            assert json.loads(module.REPORT.read_text()) == sample_report
    finally:
        module.MANIFEST, module.BUNDLED_MANIFEST, module.BUNDLED_CATALOG, module.REPORT = original_paths

    # Known upstream URL errors are normalized to the real raw GitHub paths.
    for old_url, new_url in module.ARCHIVE_URL_REWRITES.items():
        assert module.normalize_archive_url(old_url) == new_url
    rewrite_pairs = list(module.ARCHIVE_URL_REWRITES.items())
    sample_catalog = {
        "heroes": [{
            "heroId": 1,
            "skins": [{
                "backupArchive": rewrite_pairs[0][0],
                "upgrades": [{"archive": rewrite_pairs[1][0]}],
            }],
        }],
    }
    repaired = module.repair_catalog_archive_urls(sample_catalog)
    assert repaired["heroes"][0]["skins"][0]["backupArchive"] == rewrite_pairs[0][1]
    assert repaired["heroes"][0]["skins"][0]["upgrades"][0]["archive"] == rewrite_pairs[1][1]

    # A source-check audit from the identical catalog revision is reused by iOS CI.
    original_state = (
        module.MANIFEST, module.BUNDLED_MANIFEST, module.BUNDLED_CATALOG, module.REPORT,
        module.load_catalog, module.catalog_urls,
    )
    try:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            module.MANIFEST = root / "root-manifest.json"
            module.BUNDLED_MANIFEST = root / "Catalog" / "rein_skins_3_verified_archives.json"
            module.BUNDLED_CATALOG = root / "Catalog" / "rein_nutcracker_catalog.json"
            module.REPORT = root / "report.json"
            module.load_catalog = lambda: {"heroes": [{"heroId": 1, "skins": []}]}
            module.catalog_urls = lambda: {"https://github.com/example/skin.zip"}
            cached_manifest = root / "cached-manifest.json"
            cached_report = root / "cached-report.json"
            cached_manifest.write_text(json.dumps({
                "schema_version": 1, "catalog_url_count": 1, "verified_count": 1,
                "failed_count": 0, "verified_urls": ["https://github.com/example/skin.zip"]
            }))
            cached_report.write_text(json.dumps({
                "schema_version": 1, "catalog_url_count": 1, "failed_count": 0, "failures": []
            }))
            module.use_cached_manifest(str(cached_manifest), str(cached_report))
            assert json.loads(module.BUNDLED_MANIFEST.read_text())["verified_urls"] == [
                "https://github.com/example/skin.zip"
            ]
            assert json.loads(module.BUNDLED_CATALOG.read_text()) == {
                "heroes": [{"heroId": 1, "skins": []}]
            }
    finally:
        (
            module.MANIFEST, module.BUNDLED_MANIFEST, module.BUNDLED_CATALOG, module.REPORT,
            module.load_catalog, module.catalog_urls,
        ) = original_state

    print("NUTCRACKER VERIFIER, JSON CATALOG, CACHE REUSE AND BUNDLED MANIFEST TESTS PASSED")


if __name__ == "__main__":
    main()
