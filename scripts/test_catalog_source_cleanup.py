from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OLD_SKIN_UPGRADE = re.compile(
    r"(?:github\.com|raw\.githubusercontent\.com)/azizboy2007/SKIN-UPGRADE(?:/|$)",
    re.IGNORECASE,
)

def main() -> None:
    catalog_dir = ROOT / "ios/Resources/Catalog"
    old_source_urls = []
    retired_trail_urls = []

    def walk(value, location: str) -> None:
        if isinstance(value, dict):
            for key, child in value.items():
                walk(child, f"{location}.{key}")
        elif isinstance(value, list):
            for index, child in enumerate(value):
                walk(child, f"{location}[{index}]")
        elif isinstance(value, str):
            if OLD_SKIN_UPGRADE.search(value):
                old_source_urls.append(location)
            if re.search(r"injctr/TR4IL", value, re.IGNORECASE):
                retired_trail_urls.append(location)

    for path in sorted(catalog_dir.glob("*.json")):
        parsed = json.loads(path.read_text(encoding="utf-8"))
        walk(parsed, path.name)

    for path in sorted((ROOT / "ios/Sources").glob("*.swift")):
        source = path.read_text(encoding="utf-8")
        assert "injctr/TR4IL" not in source, f"Retired TR4IL source remains in {path.name}"
        assert not OLD_SKIN_UPGRADE.search(source), f"Retired SKIN-UPGRADE URL remains in {path.name}"

    assert not old_source_urls, f"Retired SKIN-UPGRADE links remain: {old_source_urls[:10]}"
    assert not retired_trail_urls, f"Retired TR4IL links remain: {retired_trail_urls[:10]}"

    # MLBBDex must not return as a hero, skin, artwork or fallback source.
    source_files = list((ROOT / "ios/Sources").glob("*.swift"))
    project_text = "\\n".join(path.read_text(encoding="utf-8") for path in source_files)
    readme_text = (ROOT / "README.md").read_text(encoding="utf-8")
    assert "mlbbdex" not in project_text.lower(), "MLBBDex source/API reference remains in iOS sources"
    assert "mlbbdex" not in readme_text.lower(), "MLBBDex source remains in README"
    assert "REINLiveSkinCatalog" not in project_text, "Retired live skin catalogue remains referenced"

    community_catalog = (
        ROOT / "ios/Sources/REINCommunityPackageCatalog.swift"
    ).read_text(encoding="utf-8")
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
