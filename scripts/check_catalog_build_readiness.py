from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "ios/Resources/Catalog/tin0521_source_manifest.json"

def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    readiness = manifest.get("readiness") or {}
    package_count = int(manifest.get("package_count") or 0)

    checks = {
        "catalog_ready": manifest.get("catalog_ready") is True,
        "all_packages_have_hero_mapping": int(readiness.get("hero_mapped_packages") or 0) == package_count,
        "all_packages_have_skin_metadata": int(readiness.get("masterkit_skin_metadata_matches") or 0) >= package_count,
        "all_packages_have_exact_artwork": int(readiness.get("exact_source_artwork_matches") or 0) >= package_count,
        "all_zip_signatures_verified": int(readiness.get("zip_signatures_verified") or 0) >= package_count,
        "no_unresolved_hero_packages": int(readiness.get("unresolved_hero_packages") or 0) == 0,
    }
    failed = [name for name, passed in checks.items() if not passed]
    if failed:
        print("CATALOG NOT BUILD-READY. IPA archive is blocked.")
        print("Failed requirements: " + ", ".join(failed))
        print(readiness.get("reason") or "Complete package metadata, exact artwork, hero/slot mapping and ZIP signature validation first.")
        raise SystemExit(1)

    print(f"CATALOG BUILD-READY: all {package_count} packages passed completeness checks.")

if __name__ == "__main__":
    main()
