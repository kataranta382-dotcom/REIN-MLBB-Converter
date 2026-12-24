from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    source = (ROOT / "ios/Sources/REINNIXVaultView.swift").read_text(encoding="utf-8")
    required = (
        'request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")',
        'forHTTPHeaderField: "User-Agent"',
        "guard let http = response as? HTTPURLResponse",
        "GitHub HTTP \\(http.statusCode)",
        "let finalURL = http.url ?? url",
        'finalURL.scheme?.lowercased() == "https"',
        'finalHost.hasSuffix(".githubusercontent.com")',
        "0x50, 0x4B, 0x03, 0x04",
        "0x50, 0x4B, 0x05, 0x06",
        "Documents/REINDownloads/NIXVault/",
        "normalizedPackageURL",
        "raw.githubusercontent.com",
        'path[2] == "blob" || path[2] == "raw"',
        "REINSkinZIPPreflight.inspect(at: temporaryURL)",
        "ZIPFoundation",
    )
    for token in required:
        assert token in source, f"Missing NIX download reliability contract: {token}"

    assert "server returned an invalid response" not in source
    assert "REINNIXCustomizationView(effectsOnly: true)" in source, "NIX Vault must expose its Effects and Preparation catalog section"
    customization = (ROOT / "ios/Sources/REINNIXCustomizationView.swift").read_text(encoding="utf-8")
    required_customization = (
        "flutter_assets/assets/data/radiant_kit.json",
        "flutter_assets/assets/data/graffiti.json",
        "flutter_assets/assets/data/flying_vehicle.json",
        "flutter_assets/assets/data/mlbb/preparation_en_US.json",
        "flutter_assets/assets/data/loading_intro.json",
        "flutter_assets/assets/data/custom_bg_sounds.json",
        "let allPreparationRows = prepRows + communityPrep",
        'entries["Sacred Statues"] = uniqueEntries(rowsTagged("statue")',
        'entries["Respawn"] = uniqueEntries(rowsTagged("respawn")',
        '"Background Sounds",',
        '"Templates & Restore",',
        '"Other Bundled"',
        "normalizedGitHubDownloadURL",
        "raw.githubusercontent.com",
        "release-assets.githubusercontent.com",
        "DOWNLOAD SOURCE LINKED",
        "CATALOG ENTRY • NO VERIFIED DOWNLOAD LINK",
        "UNAVAILABLE",
        "flutter_assets/assets/data/emote_templates/bounce.zip",
        "flutter_assets/assets/data/bgm_templates/bgm_maincity.2021.bnk",
    )
    for token in required_customization:
        assert token in customization, f"Missing NIX customization contract: {token}"
    assert "flutter_assets/data/" not in customization, "NIX asset path is missing the extracted assets/ directory"
    assert 'Image(systemName: "photo")' not in customization, "No-artwork items should render as text, not an empty image tile"
    assert "private func bundledEntry(" in customization, "Bundled Download buttons must be gated by an existing file"
    assert "resourceURL(path) != nil" in customization, "Bundled entries must verify their resource path before enabling Download"
    supplemental = (ROOT / "ios/Sources/REINNIXSupplementalCatalog.swift").read_text(encoding="utf-8")
    assert 'NIXVault/NIXVaultData/flutter_assets/assets/data/mlbb' in supplemental, "Supplemental NIX catalogs must use the extracted asset root"
    artwork = (ROOT / "ios/Sources/REINNIXArtworkSupport.swift").read_text(encoding="utf-8")
    assert "NIXVault/NIXVaultData/flutter_assets/assets/data/loading_intro.json" in artwork, "Loading Intro artwork lookup must use the extracted asset root"

    extra_packs = (ROOT / "ios/Sources/REINNIXExtraPacksView.swift").read_text(encoding="utf-8")
    vault = (ROOT / "ios/Sources/REINNIXVaultView.swift").read_text(encoding="utf-8")
    assert "Text(pack.name)" in extra_packs and "DOWNLOAD" in extra_packs
    assert "NIXArtworkThumbnail(" not in extra_packs
    assert 'Image(systemName: "photo")' not in extra_packs
    assert 'Text("Effects").tag("Effects")' in vault
    assert 'Text("Skins").tag("Downloads")' in vault and 'Text("Repos").tag("Repositories")' in vault
    assert 'Text("Packs").tag("Extra Packs")' in vault and 'Text("Effects").tag("Effects")' in vault
    assert "REINNIXCustomizationView(effectsOnly: true)" in vault
    print("NIX VAULT DOWNLOAD AND RESOURCE CONTRACT PASSED")
    print("HTTP diagnostics, GitHub URL normalization, ZIP signatures/CRC, complete NIX categories, extracted paths and text-only no-artwork cards are present.")


if __name__ == "__main__":
    main()
