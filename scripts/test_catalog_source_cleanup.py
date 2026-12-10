from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OLD_SKIN_UPGRADE = re.compile(
    r"github\.com/azizboy2007/SKIN-UPGRADE(?:/|$)",
    re.IGNORECASE,
)

def main() -> None:
    upgrades_path = ROOT / "ios/Resources/Catalog/skin_upgrades.json"
    upgrades = json.loads(upgrades_path.read_text(encoding="utf-8"))

    old_links = []
    for group in upgrades.get("skin_upgrades", []):
        for target in group.get("targets", []):
            url = target.get("script") or ""
            if OLD_SKIN_UPGRADE.search(url):
                old_links.append((group.get("id"), target.get("id")))
        backup = group.get("backup_script") or ""
        if OLD_SKIN_UPGRADE.search(backup):
            old_links.append((group.get("id"), "backup_script"))

    assert not old_links, f"Retired SKIN-UPGRADE links remain: {old_links[:10]}"
    # Empty groups may already exist intentionally (for example, a disabled placeholder).
    # This test validates that retired source URLs are gone and the curated feeds remain.

    static_catalog = (ROOT / "ios/Sources/REINSkinCatalogData.swift").read_text(encoding="utf-8")
    community_catalog = (ROOT / "ios/Sources/REINCommunityPackageCatalog.swift").read_text(encoding="utf-8")
    assert "injctr/TR4IL" not in static_catalog
    assert "injctr/TR4IL" not in community_catalog

    source_counts = {}
    for line in community_catalog.splitlines():
        match = re.search(r'source:\s*"([^"]+)"', line)
        if match:
            source_counts[match.group(1)] = source_counts.get(match.group(1), 0) + 1

    assert source_counts.get("missnapokita/bagong-custom-skins") == 16
    assert source_counts.get("missnapokita/vulcan-skins") == 18
    assert source_counts.get("missnapokita/maps") == 4, (
        "Map-pack entries must remain separate and untouched."
    )

    print("CATALOG SOURCE CLEANUP TESTS PASSED")

if __name__ == "__main__":
    main()
