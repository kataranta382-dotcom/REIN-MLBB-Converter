from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    catalog = (ROOT / "ios/Sources/REINAetherFXPublicCatalog.swift").read_text(encoding="utf-8")
    view = (ROOT / "ios/Sources/REINAetherFXView.swift").read_text(encoding="utf-8")

    required_catalog_contract = (
        "https://t.me/s/aetherfxphchat",
        "tgme_widget_message_document_wrap",
        "tgme_widget_message_document_title",
        "fetchAllPublicZIPs",
        "maximumPages = 30",
        "makePageURL(before:",
        "data-post",
        "isTelegramFileHost",
        "isExcludedGameplayZIP",
        "franco_auto_aim_hook.zip",
        "franco_long_range.zip",
        "auto_aim",
        "aimbot",
        "long_range",
        "damage_up",
        "telesco.pe",
        "telegram.org",
    )
    for token in required_catalog_contract:
        assert token in catalog, f"Missing public AetherFX feed protection: {token}"

    assert "AETHERFX PUBLIC ZIP CATALOG" in view
    assert "SYNC AETHERFX" in view
    assert "OPEN SOURCE" in view
    assert "DOWNLOAD" in view
    assert "downloadAetherFXZIP" in view
    assert view.count("REINSkinZIPPreflight.inspect(at: temporaryURL)") >= 3
    assert "startPreflight()" in view
    assert "IMPORT AETHERFX ZIP FOR TESTING" in view
    assert "Community ZIP links" in view
    assert "AetherFX public cosmetic ZIPs" in view
    assert "loadBundledAetherFXCatalog()" in view
    assert 'REINProtectedCatalogStore.shared.data(named: "aetherfx_catalog")' in view
    project = (ROOT / "project.yml").read_text(encoding="utf-8")
    assert 'path: ios/Resources/Document.unity3d' in project
    assert '- path: ios/Resources/Catalog' not in project
    assert "downloadCatalogSkin(entry)" in view
    assert "DOWNLOAD SKIN ZIP" in view
    assert "bundledAetherFXCatalogSection" in view
    assert "selectedSkinCard(selectedEntry)" in view
    assert "Search AetherFX hero, skin, tier or tag" in view
    assert "Wala pang official 4.4 catalog metadata." in view
    assert "authorized JSON export" in view
    assert "aetherFXCatalogStorageURL" in view
    assert "persistAetherFXCatalog(importedCatalogPayload)" in view
    assert "try persistAetherFXCatalog(data)" in view
    assert "applicationSupportDirectory" in view

    print("AETHERFX PUBLIC AND BUNDLED ZIP CATALOG CONTRACT PASSED")
    print("Public Telegram feed, pagination, ZIP-only parsing, cheat exclusions, download validation and REIN preflight handoff are present.")


if __name__ == "__main__":
    main()
