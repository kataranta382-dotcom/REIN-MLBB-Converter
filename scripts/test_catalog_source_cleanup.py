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

    # MLBBDex is permitted only for public numeric ID references and the
    # UI attribution strings. It must not become a package/artwork source.
    source_files = list((ROOT / "ios/Sources").glob("*.swift"))
    id_lookup_path = ROOT / "ios/Sources/REINMLBBIDCatalog.swift"
    browser_path = ROOT / "ios/Sources/REINHeroBrowserView.swift"
    nix_vault_path = ROOT / "ios/Sources/REINNIXVaultView.swift"
    public_data_path = ROOT / "ios/Sources/REINMLBBPublicDataDownloaderView.swift"
    project_text = "\\n".join(
        path.read_text(encoding="utf-8")
        for path in source_files
        if path not in {id_lookup_path, browser_path, nix_vault_path, public_data_path}
    )
    nix_vault_text = nix_vault_path.read_text(encoding="utf-8") if nix_vault_path.exists() else ""
    id_lookup_text = id_lookup_path.read_text(encoding="utf-8") if id_lookup_path.exists() else ""
    browser_text = browser_path.read_text(encoding="utf-8") if browser_path.exists() else ""
    public_data_text = public_data_path.read_text(encoding="utf-8") if public_data_path.exists() else ""
    readme_text = (ROOT / "README.md").read_text(encoding="utf-8")
    assert "mlbbdex" not in project_text.lower(), "MLBBDex must not return as a general skin/package source"
    assert "https://mlbbdex.com" in public_data_text.lower(), (
        "The explicitly requested public reference-data downloader must use the documented MLBBDex API."
    )
    assert "/api/v1/items" in public_data_text and "/api/v1/heroes" in public_data_text
    assert "downloadURL" not in public_data_text and "download_url" not in public_data_text, (
        "MLBBDex metadata URLs must not be treated as downloadable skin ZIP URLs."
    )
    assert "/v2/vault/key" not in public_data_text and "/v2/vault/bundle" not in public_data_text, (
        "The public data downloader must not call AetherFX's authenticated Cloud Vault."
    )
    assert "mlbbdex" not in nix_vault_text.lower(), (
        "NIX Vault must not use MLBBDex as an artwork or package source."
    )
    assert "https://mlbbdex.com/api/v1/heroes/" in id_lookup_text.lower(), "ID-only lookup endpoint is missing"
    assert "decodeSkinRecords" in id_lookup_text, "Public skin ID parsing is missing"
    assert "artwork" not in id_lookup_text.lower() and "image" not in id_lookup_text.lower(), (
        "The public ID lookup must not become an artwork source."
    )
    assert "mlbbdex" not in browser_text.lower() or browser_text.count("MLBBDex") == 2, (
        "Only the exact-match skin ID label and source attribution may mention MLBBDex in the browser."
    )
    assert "MLBBDex exact skin-name matches" in browser_text
    assert "Sources: Rone Arena API • MLBBDex • Mobile Legends Wiki (CC BY-SA)" in browser_text
    assert "REINLiveSkinCatalog" not in project_text + id_lookup_text + browser_text, "Retired live skin catalogue remains referenced"
    assert "MLBBDex supplies its numbered skin catalogue" in readme_text
    assert "Public website Skin IDs are reference metadata only" in readme_text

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
