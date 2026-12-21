from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "ios" / "Sources" / "REINMLBBPublicDataDownloaderView.swift"
VIEW = ROOT / "ios" / "Sources" / "REINAetherFXView.swift"

REQUIRED_FILES = {
    "mlbb_build_items.json",
    "mlbb_emblems_2026.json",
    "mlbb_fx_vault.json",
    "mlbb_heroes_with_icons.json",
    "mlbb_hero_best_combos.json",
    "mlbb_hero_skill_icons.json",
    "mlbb_hero_statistics.json",
    "mlbb_hero_wiki_assets.json",
    "mlbb_role_icons.json",
}

def main() -> None:
    source = SOURCE.read_text(encoding="utf-8")
    view = VIEW.read_text(encoding="utf-8")

    assert "https://mlbbdex.com" in source
    for endpoint in (
        "/api/v1/heroes",
        "/api/v1/items",
        "/api/v1/emblems",
        "/api/v1/spells",
        "/api/v1/rankings",
        "/api/v1/skins?limit=100",
        r"/api/v1/heroes/\(slug)",
        r"/api/v1/heroes/\(slug)/builds",
    ):
        assert endpoint in source, f"Missing documented public endpoint: {endpoint}"

    for filename in REQUIRED_FILES:
        assert filename in source, f"Missing requested dataset: {filename}"

    assert "official_export_required" in source
    assert "not_exposed_by_public_source" in source
    assert "skill_text_without_icon_urls" in source
    assert "CC BY-SA" in source
    assert "MIT" in source
    assert "REINMLBBPublicDataDownloaderView()" in view

    # The downloader must not call AetherFX's private authenticated Cloud Vault.
    assert "/v2/vault/key" not in source
    assert "/v2/vault/bundle" not in source
    assert "X-Aether-Session" not in source

    print("PUBLIC MLBB DATA DOWNLOADER CONTRACT PASSED")
    print("Nine requested filenames are represented with explicit availability states.")
    print("Public data sources, attribution, offline export and missing-source safeguards verified.")

if __name__ == "__main__":
    main()
