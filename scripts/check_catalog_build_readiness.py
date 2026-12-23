from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "ios/Resources/Catalog/tin0521_source_manifest.json"
PACKAGES_PATH = ROOT / "ios/Resources/Catalog/tin0521_packages.json"
LINK_REPORT_PATH = ROOT / "tin0521_link_validation.json"


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    package_index = json.loads(PACKAGES_PATH.read_text(encoding="utf-8"))
    readiness = manifest.get("readiness") or {}
    rows = package_index.get("entries") or []
    package_count = int(manifest.get("package_count") or 0)

    ids = [row.get("id") for row in rows]
    urls = [row.get("url") for row in rows]
    heroes = [row.get("hero") for row in rows]
    invalid_urls = [
        url for url in urls
        if not isinstance(url, str)
        or urlparse(url).scheme != "https"
        or urlparse(url).netloc != "raw.githubusercontent.com"
    ]
    checks = {
        "package_index_matches_manifest": (
            package_count > 0
            and len(rows) == package_count
            and int(package_index.get("schema_version") or 0) == 1
        ),
        "package_ids_are_present_and_unique": (
            all(isinstance(value, str) and value for value in ids)
            and len(set(ids)) == len(ids)
        ),
        "package_urls_are_present_and_unique": (
            all(isinstance(value, str) and value for value in urls)
            and len({value.lower() for value in urls}) == len(urls)
        ),
        "package_urls_use_expected_https_source": not invalid_urls,
        "all_packages_have_hero_mapping": (
            int(readiness.get("hero_mapped_packages") or 0) == package_count
            and len(heroes) == package_count
            and all(isinstance(hero, str) and hero.strip() for hero in heroes)
        ),
        "no_unresolved_hero_packages": (
            int(readiness.get("unresolved_hero_packages") or 0) == 0
        ),
        "source_repository_manifest_is_complete": (
            int(manifest.get("repo_count") or 0) == 38
            and len(manifest.get("repositories") or []) == 38
        ),
    }
    failed = [name for name, passed in checks.items() if not passed]
    if failed:
        print("IOS BUILD BLOCKED: local catalogue integrity checks failed.")
        print("Failed requirements: " + ", ".join(failed))
        if invalid_urls:
            print(f"Invalid package source URLs: {len(invalid_urls)}")
        raise SystemExit(1)

    metadata_matches = int(readiness.get("masterkit_skin_metadata_matches") or 0)
    artwork_matches = int(readiness.get("exact_source_artwork_matches") or 0)
    metadata_missing = max(0, package_count - metadata_matches)
    artwork_missing = max(0, package_count - artwork_matches)

    print(
        f"IOS BUILD-READY: {package_count} package records are present, "
        "uniquely identified, use the expected HTTPS source, and have hero mappings."
    )
    print(
        "External URL reachability is informational and audited separately; "
        "temporary upstream timeouts do not block IPA compilation."
    )
    if LINK_REPORT_PATH.is_file():
        try:
            report = json.loads(LINK_REPORT_PATH.read_text(encoding="utf-8"))
            print(
                "Most recent optional live-link audit: "
                f"{int(report.get('catalog_link_count') or 0)} URLs checked, "
                f"{int(report.get('catalog_link_failures') or 0)} failed/unchecked; "
                f"{int(report.get('tin0521_zip_signatures_verified') or 0)} Tin0521 "
                "ZIP signatures verified."
            )
        except (OSError, ValueError, TypeError):
            print("Optional live-link audit report is unreadable; local build checks remain valid.")
    print(
        "CATALOGUE QUALITY GAPS (not represented as complete): "
        f"{metadata_missing} packages lack unique MasterKit metadata; "
        f"{artwork_missing} packages lack exact verified artwork."
    )


if __name__ == "__main__":
    main()
