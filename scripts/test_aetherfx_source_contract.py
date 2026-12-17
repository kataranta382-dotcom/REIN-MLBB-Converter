from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    view = (ROOT / "ios/Sources/REINAetherFXView.swift").read_text(encoding="utf-8")
    source_model = (ROOT / "ios/Sources/REINJuanchoHeroCatalog.swift").read_text(encoding="utf-8")
    python_swift = (ROOT / "ios/Sources/PythonConverter.swift").read_text(encoding="utf-8")
    project = (ROOT / "project.yml").read_text(encoding="utf-8")
    workflow = (ROOT / ".github/workflows/ios-build.yml").read_text(encoding="utf-8")
    scanner = (ROOT / "python/aetherfx_zip_scanner.py").read_text(encoding="utf-8")
    public_catalog = (ROOT / "ios/Sources/REINAetherFXPublicCatalog.swift").read_text(encoding="utf-8")
    catalog = json.loads((ROOT / "ios/Resources/Catalog/skins.json").read_text(encoding="utf-8"))

    assert "ZIPFoundation" in view
    assert "allowedContentTypes: [.zip, .json]" in view
    assert "PythonConverter.shared.scanAetherFXArchive(in:" in view
    assert "URLSession.shared.download(from:" in view
    assert "COMMUNITY ZIP SOURCES" in view
    assert "AETHERFX PUBLIC ZIP CATALOG" in view
    # Keep the original red/gray AetherFX visual language and visible ID panel.
    assert "private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)" in view
    assert "private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)" in view
    assert 'Label("HERO & SKIN IDS", systemImage: "number")' in view
    assert 'idValueCard("HERO ID", hero.gameHeroID' in view
    assert 'idValueCard("SKIN ID", skin.sourceSkinID' in view
    assert "IMPORT AETHERFX ZIP / MANIFEST" in view
    assert "loadAetherFXPublicCatalog" in view
    assert "downloadAetherFXZIP" in view
    assert "IMPORT AETHERFX ZIP FOR TESTING" in view
    assert "fetchAllPublicZIPs()" in view
    assert "https://t.me/s/aetherfxphchat" in public_catalog
    assert "tgme_widget_message_document_wrap" in public_catalog
    assert "reachedPageLimit" in public_catalog
    assert "franco_auto_aim_hook.zip" in public_catalog
    assert "franco_long_range.zip" in public_catalog
    assert "isExcludedGameplayZIP" in public_catalog
    assert "telesco.pe" in public_catalog and "telegram.org" in public_catalog
    assert "OPEN SKIN ZIP SOURCE" in view
    assert "downloadURL" in view and "defSid" in view and "replaceSid" in view
    assert "let catalogKey: String?" in source_model
    assert "catalogKey: rawID" in source_model
    assert "func applyAetherFXBattleSystemConfig(" in python_swift
    assert "apply_aetherfx_battle_system_config_to_document" in python_swift
    assert 'report["targetEntry"] as? String == "BattleSystemConfig.xml"' in python_swift
    assert "func scanAetherFXArchive(" in python_swift
    assert "Python.import(\"aetherfx_zip_scanner\")" in python_swift
    assert "package: ZIPFoundation" in project
    assert "aetherfx_zip_scanner.py" in project
    assert "aetherfx_mlbb_tables.py" in project
    assert "aetherfx_zip_scanner.py" in workflow
    assert "aetherfx_mlbb_tables.py" in workflow
    assert "mlbbContainersInspected" in python_swift
    assert "containerSummaries" in python_swift
    assert "duplicateIdenticalCount" in python_swift
    assert "duplicateConflicts" in python_swift
    assert 'conversionReady: object["conversionReady"] as? Bool ?? false' in python_swift
    assert "aetherFXBinaryReady" in view
    assert "No default-skin ZIP will be emitted." in view
    assert "verifiedReplacementBindingToken == bindingToken" in view
    assert "verifiedSourceArchivePath == archive.standardizedFileURL.path" in view
    assert "Skin ID Slot:" in view
    assert "Never silently choose the default skin as a replacement target." in view
    assert "duplicateConflicts" in view
    assert "Unity asset bundles were not parsed" in scanner
    assert "mlbbContainersInspected" in scanner
    assert "parse_hero_model_split" in scanner
    assert "no exact model bundle filename match:" in scanner
    assert "hasUnmatchedModelBundleNames" in view
    assert "does not prove the model is absent" in view
    converter_bridge = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
    assert "def _texture_decoder_summary(dispatcher=None)" in converter_bridge
    assert "texture_decoder_summary = _texture_decoder_summary()" in converter_bridge
    assert "high_texture_dispatcher.stats.snapshot()" not in converter_bridge
    preflight_test = (ROOT / "scripts/test_ios_import_preflight.py").read_text(encoding="utf-8")
    # The import pipeline has no fixed Unity-bundle-count ceiling. Keep the
    # independent archive, expanded-size, per-file, per-bundle, and aggregate
    # payload guards, and exercise a package containing 1,000 valid bundles.
    assert "max_unity_bundles" not in converter_bridge
    assert "too many Unity bundles for safe iOS conversion" not in converter_bridge
    for safety_guard in (
        "max_entries = 2000",
        "max_total_uncompressed = 1024 * 1024 * 1024",
        "max_single_file = 256 * 1024 * 1024",
        "max_unity_bundle = 128 * 1024 * 1024",
        "max_unity_total = 512 * 1024 * 1024",
    ):
        assert safety_guard in converter_bridge, f"Missing import safety guard: {safety_guard}"
    assert "for index in range(1000)" in preflight_test
    assert 'assert many_report["unityBundles"] == 1000' in preflight_test
    # The production Document asset must be fetched, copied as an Xcode
    # resource, and checked inside the archived app before IPA packaging.
    assert "path: ios/Resources/Document.unity3d" in project
    assert "Download and verify production Document asset" in workflow
    assert "Validate bundled Document in archived app" in workflow
    assert 'DOCUMENT="$APP/Document.unity3d"' in workflow
    assert "_normalized_asset_relative_path" in converter_bridge
    assert 'remainder[-1].casefold() == "document.unity3d"' in converter_bridge
    # Match the reviewed AetherFX v2.1 companion interaction sequence while
    # keeping the REIN app's own license gate and red/gray theme untouched.
    for feature in (
        "heroesHomePage", "featuredHeroBanner", "heroDetailPage",
        "skinCarouselCard", "selectedSkinSetup", "replacementPicker",
        "featureToggleRow", "Second Form", "Radiant Kit", "Dynamic Portrait",
        "Model Scale", "slideToInjectControl", "preflightProgressSheet",
        "preflightStage", "COMMUNITY ZIP SOURCES",
    ):
        assert feature in view, f"Missing AetherFX video workflow feature: {feature}"
    assert "SLIDE TO SCAN & CONVERT" in view
    assert "convertSourceToIOS()" in view
    assert "PythonConverter.shared.convert(" in view
    assert "AetherFXActivitySheet" in view
    assert "CONVERT AND BUILD iOS ZIP" in view
    assert "PATCH] BLOCKED" in view
    assert "TABLES] PARTIAL" in view
    assert "DEPLOY] BLOCKED" in view
    assert '"defSid"' in scanner and '"replaceSid"' in scanner

    heroes = catalog.get("heroes", [])
    skins = [skin for hero in heroes for skin in hero.get("skins", [])]
    zip_links = [
        skin.get("script") for skin in skins
        if isinstance(skin.get("script"), str)
        and skin["script"].startswith("https://")
        and skin["script"].lower().split("?", 1)[0].endswith(".zip")
    ]
    image_links = [
        skin.get("image") for skin in skins
        if isinstance(skin.get("image"), str) and skin["image"].startswith("https://")
    ]
    assert len(heroes) >= 100, f"Unexpectedly small hero source catalogue: {len(heroes)}"
    assert len(skins) >= 800, f"Unexpectedly small skin source catalogue: {len(skins)}"
    assert len(zip_links) >= 800, f"Unexpectedly small ZIP source catalogue: {len(zip_links)}"
    assert len(image_links) >= 800, f"Unexpectedly small artwork catalogue: {len(image_links)}"

    print(
        "AETHERFX SOURCE CONTRACT PASSED: "
        f"{len(heroes)} community heroes, {len(skins)} community skins, "
        f"{len(zip_links)} community ZIP links, {len(image_links)} artwork URLs; "
        "AetherFX public Telegram feed is separately scanned and gameplay ZIPs are excluded"
    )


if __name__ == "__main__":
    main()
