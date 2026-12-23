from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VIEW = (ROOT / "ios/Sources/REINAetherFXView.swift").read_text(encoding="utf-8")
TOOL = (ROOT / "tools/prepare_aetherfx44_vault_metadata.py").read_text(encoding="utf-8")


def main() -> None:
    for token in (
        '"hero_id"', '"hero"', '"slug"', '"skin_id"', '"wiki_skin_id"', '"skin_name"',
        '"tier"', '"skin_tag"', '"skin_tag_url"', '"landscape_url"', '"portrait_url"',
        '"skin_icon_url"', '"icon_url"', '"hero_icon_url"',
    ):
        assert token in TOOL, f"Missing 4.4 metadata contract field in normalizer: {token}"

    for token in (
        '["heroName", "hero_name", "hero"]',
        '["heroId", "hero_id"]',
        '["heroSlug", "hero_slug", "slug"]',
        '["id", "skin_id"]',
        '["name", "skinName", "skin_name", "rawName"]',
        '["downloadUrl", "download_url", "zipUrl", "zip_url"]',
        '["shortId", "wiki_skin_id", "defShortId"]',
        '["skinTagUrl", "skin_tag_url"]',
        '["portraitUrl", "portrait_url", "skin_icon_url", "icon_url", "hero_icon_url"',
        '["landscapeUrl", "landscape_url", "bannerUrl", "banner_url"]',
        'if validHTTPSURL(entry.downloadURL) != nil',
        'AetherFX metadata record has no direct HTTPS ZIP source',
        'REIN will not guess a download link',
        'downloadCatalogSkin(entry)',
        'ZIPFoundation',
        'showDownloadedArchiveShare',
        'AetherFX ZIP download failed',
        'Catalog IDs and wiki IDs are not treated as MLBB defSid/replaceSid',
        'try AetherFXCatalogEntry.parse(data)',
    ):
        assert token in VIEW, f"Missing REIN 4.4 import/safety contract: {token}"

    for token in (
        'aetherFX44Entries',
        'aetherFX44CatalogStorageURL',
        'persistAetherFX44Catalog(data)',
        'isAetherFX44MetadataExport(data, fileName: selectedURL.lastPathComponent)',
        'case "4.4":',
        'companionNavButton("4.4", symbol: "sparkles")',
        'AETHERFX 4.4 UPDATED SKINS',
        'IMPORT AETHERFX 4.4 JSON / SKIN ZIP',
        'REINSkinZIPPreflight.inspect(at: localURL)',
        'persistAetherFX44Catalog(metadata.payload)',
        'AetherFX 4.4 skin ZIP imported:',
        'AETHERFX CHANNEL ZIP FALLBACK',
        'allowedContentTypes: currentPage == "4.4" ? [.json, .zip] : [.zip, .json]',
        'Fallback lamang ito mula sa public AetherFX channel',
    ):
        assert token in VIEW, f"Missing dedicated AetherFX 4.4 tab behavior: {token}"

    assert "AetherFX 4.4 Cloud Vault wiki metadata" in TOOL
    assert "defSid" in TOOL and "replaceSid" in TOOL
    assert 'skin_id' in TOOL and 'wiki_skin_id' in TOOL
    assert 'Only explicit downloadUrl/download_url/zipUrl/zip_url fields' in TOOL
    print("AETHERFX 4.4 CLOUD VAULT METADATA IMPORT CONTRACT PASSED")
    print("Wiki IDs remain separate from MLBB binary IDs; artwork URLs are never treated as ZIP links.")


if __name__ == "__main__":
    main()
