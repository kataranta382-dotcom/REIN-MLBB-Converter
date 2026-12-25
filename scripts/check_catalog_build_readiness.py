from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "ios/Resources/Catalog/tin0521_source_manifest.json"
LINK_REPORT_PATH = ROOT / "tin0521_link_validation.json"


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    readiness = manifest.get("readiness") or {}
    package_count = int(manifest.get("package_count") or 0)
    link_report = (
        json.loads(LINK_REPORT_PATH.read_text(encoding="utf-8"))
        if LINK_REPORT_PATH.is_file()
        else {}
    )
    live_zip_verified = int(
        link_report.get("tin0521_zip_signatures_verified") or 0
    )
    live_zip_confirmed_failures = int(
        link_report.get("tin0521_zip_signatures_failed") or 0
    )
    live_zip_unverified = int(
        link_report.get("tin0521_zip_signatures_unverified") or 0
    )
    live_zip_package_count = int(
        link_report.get("tin0521_package_count") or 0
    )
    accounted_results = (
        live_zip_verified + live_zip_confirmed_failures + live_zip_unverified
    )

    # Static catalogue contracts establish URL shape, package identity, and
    # hero mapping. The live network audit is supplementary: confirmed missing
    # objects/non-ZIP payloads block, while timeouts, throttling, and upstream
    # outages remain explicitly unverified and do not masquerade as bad ZIPs.
    checks = {
        "all_packages_have_hero_mapping": (
            int(readiness.get("hero_mapped_packages") or 0) == package_count
        ),
        "live_tin0521_zip_audit_present": LINK_REPORT_PATH.is_file(),
        "live_tin0521_zip_audit_matches_catalog": (
            live_zip_package_count == package_count
        ),
        "live_tin0521_results_accounted_for": accounted_results == package_count,
        "no_confirmed_broken_zip_packages": live_zip_confirmed_failures == 0,
        "no_unresolved_hero_packages": (
            int(readiness.get("unresolved_hero_packages") or 0) == 0
        ),
    }
    failed = [name for name, passed in checks.items() if not passed]
    if failed:
        print("IOS BUILD BLOCKED: required package identity/hero/ZIP integrity checks failed.")
        print("Failed requirements: " + ", ".join(failed))
        print(
            "Live Tin0521 ZIP audit: "
            f"{live_zip_verified}/{package_count} verified; "
            f"{live_zip_confirmed_failures} confirmed failures; "
            f"{live_zip_unverified} unverified; "
            f"{live_zip_package_count} packages audited."
        )
        raise SystemExit(1)

    metadata_matches = int(readiness.get("masterkit_skin_metadata_matches") or 0)
    artwork_matches = int(readiness.get("exact_source_artwork_matches") or 0)
    metadata_missing = max(0, package_count - metadata_matches)
    artwork_missing = max(0, package_count - artwork_matches)
    print(
        f"IOS BUILD-READY: {package_count} packages have valid catalogue identities "
        "and hero mappings; no confirmed broken ZIP links were found."
    )
    print(
        f"LIVE LINK AUDIT: {live_zip_verified} verified, "
        f"{live_zip_unverified} temporarily unverified, "
        f"{live_zip_confirmed_failures} confirmed failures."
    )
    if live_zip_unverified:
        print(
            "WARNING: Some live URLs could not be checked because of network "
            "timeouts/rate limits/upstream instability. They remain in the catalogue "
            "and are not reported as broken."
        )
    print(
        "CATALOGUE QUALITY GAPS (not represented as complete): "
        f"{metadata_missing} packages lack unique MasterKit metadata; "
        f"{artwork_missing} packages lack exact verified artwork."
    )


if __name__ == "__main__":
    main()
