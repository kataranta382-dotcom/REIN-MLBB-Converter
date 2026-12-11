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
    live_zip_signatures = int(
        link_report.get("tin0521_zip_signatures_verified") or 0
    )
    live_zip_failures = int(
        link_report.get("tin0521_zip_signatures_failed") or 0
    )
    live_zip_package_count = int(
        link_report.get("tin0521_package_count") or 0
    )

    checks = {
        "catalog_ready": manifest.get("catalog_ready") is True,
        "all_packages_have_hero_mapping": int(readiness.get("hero_mapped_packages") or 0) == package_count,
        "all_packages_have_skin_metadata": int(readiness.get("masterkit_skin_metadata_matches") or 0) >= package_count,
        "all_packages_have_exact_artwork": int(readiness.get("exact_source_artwork_matches") or 0) >= package_count,
        "live_tin0521_zip_audit_present": LINK_REPORT_PATH.is_file(),
        "live_tin0521_zip_audit_matches_catalog": live_zip_package_count == package_count,
        "all_zip_signatures_verified": (
            live_zip_signatures >= package_count and live_zip_failures == 0
        ),
        "no_unresolved_hero_packages": int(readiness.get("unresolved_hero_packages") or 0) == 0,
    }
    failed = [name for name, passed in checks.items() if not passed]
    if failed:
        print("CATALOG NOT BUILD-READY. IPA archive is blocked.")
        print("Failed requirements: " + ", ".join(failed))
        print(readiness.get("reason") or "Complete package metadata, exact artwork, hero/slot mapping and ZIP signature validation first.")
        print(
            "Live Tin0521 ZIP audit: "
            f"{live_zip_signatures}/{package_count} signatures verified; "
            f"{live_zip_failures} failed; "
            f"{live_zip_package_count} packages audited."
        )
        raise SystemExit(1)

    print(f"CATALOG BUILD-READY: all {package_count} packages passed completeness checks.")

if __name__ == "__main__":
    main()
