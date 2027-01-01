from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def main() -> None:
    browser = read("ios/Sources/REINHeroBrowserView.swift")
    public_id_catalog = read("ios/Sources/REINMLBBIDCatalog.swift")
    slots = read("ios/Sources/REINSkinDownloadsView.swift")
    assert '@State private var showDownloadCompletedAlert = false' in slots
    assert '.alert("Download Complete", isPresented: $showDownloadCompletedAlert)' in slots
    manager = read("ios/Sources/REINSkinScaleManagerView.swift")
    official_skin_ids = read("ios/Sources/REINOfficialSkinIDCatalog.swift")
    auto_id = read("ios/Sources/REINAutoSkinIDView.swift")
    assert "Package source:" not in auto_id
    app = read("ios/Sources/REINConverterApp.swift")
    assert "@State private var conversionStartedAt: Date?" in app
    assert "@State private var lastConversionSeconds: Int?" in app
    assert "Text(conversionStartedAt, style: .timer)" in app
    assert 'Text("LAST CONVERSION: \\(lastConversionSeconds)s")' in app
    assert "private func stopPreflightMonitorAfterValidationFailure()" in app
    assert "CANCEL CONVERSION" in app
    assert "requestConversionCancellation()" in app
    assert "PythonConverter.shared.requestCancellation()" in app
    assert "case .cancelled = conversionError" in app
    assert 'progressMessage.hasPrefix("ZIP structure checked")' in app
    assert 'progressMessage = "Preparing input ZIP..."' in app
    assert 'progressMessage = "ZIP structure checked. Preparing Unity conversion..."' in app
    zip_preflight = read("ios/Sources/REINSkinZIPPreflight.swift")
    assert "archive.extract(entry)" not in zip_preflight
    assert "stopPreflightMonitorAfterValidationFailure()" in app
    conversion_start = app.index("let conversionStartDate = conversionStartedAt ?? Date()")
    conversion_state = app.index("conversionStartedAt = conversionStartDate", conversion_start)
    conversion_engine = app.index("PythonConverter.shared.convert(", conversion_start)
    assert conversion_start < conversion_state < conversion_engine
    conversion_finish = app.index("lastConversionSeconds = elapsedSeconds", conversion_engine)
    conversion_timer_reset = app.index("conversionStartedAt = nil", conversion_finish)
    conversion_busy_reset = app.index("isConverting = false", conversion_timer_reset)
    assert conversion_finish < conversion_timer_reset < conversion_busy_reset
    assert 'CONVERSION FINISHED elapsed=\\(elapsedSeconds)s' in app
    assert 'if isConverting && (selectedTab != "More" || selectedMoreTool != "Converter")' in app
    assert "private var conversionProgressShortcut: some View" in app
    assert 'selectedMoreTool = "Converter"' in app
    assert "Opens the Converter screen without stopping the current conversion." in app
    converter_worker = read("ios/Sources/PythonConverter.swift")
    assert "private final class PythonThreadExecutor" in converter_worker
    assert "private let queue = PythonThreadExecutor()" in converter_worker
    assert "func requestCancellation() -> Bool" in converter_worker
    assert '".rein_cancel_requested"' in converter_worker
    assert "cancellationMarker.path" in converter_worker
    assert "createdPatchURLs" not in app
    # Android input is converted once to a durable workspace. ZIP and .3105
    # are separate exports from that same workspace.
    assert "convertedRootURL != nil" in app
    assert "deferZIPExport: true" in app
    assert app.count("deferZIPExport: true") >= 3
    assert "createZIP: !deferZIPExport" in app
    assert "PythonConverter.shared.createZIP(from: root, outputURL: zipURL)" in app
    assert "create3105PatchExport()" in app
    assert "private func create3105PatchExport()" in app
    assert "convertedRootURL != nil && outputURL != nil" not in app
    converter_worker = read("ios/Sources/PythonConverter.swift")
    assert "func createZIP(" in converter_worker
    assert "from convertedRoot: URL" in converter_worker
    assert "bridge.create_output_zip" in converter_worker
    assert "createZIP: Bool = true" in converter_worker
    bridge = read("python/converter_bridge.py")
    assert "create_zip: bool = True" in bridge
    assert "ConvertOptions(create_zip=bool(create_zip)" in bridge
    assert "def create_output_zip(converted_root_path: str, output_zip_path: str)" in bridge
    assert "def _texture_decoder_summary(dispatcher=None)" in bridge
    assert 'cancel_file_path: str = ""' in bridge
    assert "def check_cancelled()" in bridge
    assert "logger=conversion_log" in bridge
    assert '"cancelled": True' in bridge
    assert "existing_output_children" in bridge
    assert 'child.name in {"conversion_diagnostics.log", ".rein_cancel_requested"}' in bridge
    assert 'texture_decoder_summary = _texture_decoder_summary()' in bridge
    assert "high_texture_dispatcher.stats" not in bridge
    custom_skins = read("ios/Sources/REINCustomSkinsView.swift")
    skin_lab = read("ios/Sources/REINSkinLabView.swift")
    map_converter = read("python/mlbb_ios_converter.py")
    nix_vault = read("ios/Sources/REINNIXVaultView.swift")
    replacement_ui = read("ios/Sources/REINSkinLabPackageReplacementView.swift")
    replacement_bridge = read("python/skin_replacement_bridge.py")

    # NIX catalogs must display artwork, not only skin names.
    assert "AsyncImage(url: url)" in nix_vault
    assert "matchingSkin(for: record)?.image" in nix_vault
    assert "artworkImage(skin.image, dimension: 66)" in nix_vault
    assert 'label: "ARTWORK IMAGES"' in nix_vault
    assert "not automatically imported or applied" in nix_vault
    nix_catalog_builder = read("tools/prepare_nix_catalog.py")
    assert "def extract_complete_assets" in nix_catalog_builder
    assert "assets/restoration/" in nix_catalog_builder
    assert "assets/flyingvehicle/" in nix_catalog_builder
    assert "com/nixhub/guide/" in nix_catalog_builder
    assert "nix_vault_manifest.json" in nix_catalog_builder
    assert "preparation_en_US.json" in nix_catalog_builder
    assert "EXPECTED_SHA256" in nix_catalog_builder
    assert "def extract_embedded_http_urls" in nix_catalog_builder
    assert "MLBBDex" not in nix_catalog_builder
    nix_customization = read("ios/Sources/REINNIXCustomizationView.swift")
    assert "NIX CUSTOMIZATION & PREPARATION" in nix_customization
    expected_nix_categories = [
        '"Battle Emotes"', '"Recall"', '"Respawn"', '"Elimination"',
        '"Notification"', '"Trail"', '"Flying Vehicles"', '"Graffiti"',
        '"Radiant Kits"', '"Sacred Statues"', '"Preparation"', '"Loading Intro"',
        '"Battle Effects"', '"Borders"',
    ]
    # Categories are a computed property (including the effects-only view),
    # not the older private let categories array this contract used to expect.
    category_start = nix_customization.index("private var categories: [String] {")
    category_end = nix_customization.index("private let red =", category_start)
    category_block = nix_customization[category_start:category_end]
    assert all(category in category_block for category in expected_nix_categories)
    assert 'if effectsOnly { return ["Recall", "Battle Emotes", "Elimination", "Graffiti", "Notification", "Trail", "Respawn", "Battle Effects", "Borders", "Preparation", "Loading Intro"] }' in category_block
    assert '["github.com", "raw.githubusercontent.com", "codeload.github.com"]' in nix_customization
    assert '"raw.githubusercontent.com", "release-assets.githubusercontent.com"' in nix_customization
    assert 'where (parent["enabled"] as? Bool) ?? true' in nix_customization
    assert 'where (replacement["enabled"] as? Bool) ?? true' in nix_customization
    # These NIX catalog sections are backed by independent entry arrays,
    # not one obsolete combined category-list literal.
    for section in ("Background Sounds", "Templates & Restore", "Other Bundled"):
        assert f'entries["{section}"]' in nix_customization
    assert "SAVE" in nix_customization
    assert '.alert(completionAlertTitle, isPresented: $showCompletionAlert)' in nix_customization
    assert 'completionAlertTitle = "Download Complete"' in nix_customization
    assert 'completionAlertTitle = "Saved Successfully"' in nix_customization
    assert "showCompletionAlert = true" in nix_customization
    assert "REINSkinZIPPreflight.inspect(at: temporaryURL)" in nix_customization
    assert "Documents/REINDownloads/NIXVault" in nix_customization
    assert "loading_intro.json" in nix_customization
    assert '"Backgrounds"' in nix_customization
    assert "downloadExternal(_ entry: NIXCustomizationEntry)" in nix_customization
    nutcracker = read("ios/Sources/REINNutcrackerSkinsView.swift")
    assert "private var catalogArchiveURLs: Set<String>" in nutcracker
    assert 'stat(catalogArchiveURLs.count, "ZIP LINKS")' in nutcracker
    assert 'Text("\\(slots) REPLACEMENT ZIP LINKS")' in nutcracker
    assert "private var skinTypes: [String]" in nutcracker
    assert "ForEach(visibleSkins)" in nutcracker
    assert "DOWNLOAD ZIP" in nutcracker
    assert 'REINDefaultSkinIDDetector.heroName(forNutcrackerHeroID: hero.heroId)' in nutcracker
    assert "HERO ID" not in nutcracker
    assert 'Text("\\(hero.skins.filter { $0.skinId > 0 }.count) SKINS")' in nutcracker
    assert 'Text("LEGEND SKINS")' in nutcracker
    assert "REINNutcrackerLegendSkinsView()" in nutcracker
    for merger in (
        "REINSkins3CatalogMerger.mergingUpgradeGroups",
        "REINSkins3CatalogMerger.mergingSkinLibrary",
        "REINSkins3CatalogMerger.mergingCustomSkins",
        "REINSkins3CatalogMerger.mergingSuggestions",
    ):
        assert merger in nutcracker
    assert "REINSkins3SupplementalCatalog.heroes" in nutcracker
    assert "guard REINSkins3Slots.archiveURL(slot.url.absoluteString) != nil" in nutcracker
    assert ".disabled(!isVerified(selectedReplacement)" not in nutcracker
    assert ".disabled(!isVerified(backupSlot)" not in nutcracker
    nutcracker_root = nutcracker.split("struct REINNutcrackerSkinsView", 1)[1].split("private func stat", 1)[0]
    nutcracker_content = nutcracker_root.split(".sheet(item: $selectedHero)", 1)[0]
    assert "NavigationView {" not in nutcracker_content
    assert "ScrollView {" not in nutcracker_content
    assert ".frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)" in nutcracker_content

    assert "struct NIXCustomizationGroup" in nix_customization
    assert "originalGroupID" in nix_customization
    assert "private var visibleGroups" in nix_customization
    assert "groupCard(_ group: NIXCustomizationGroup)" in nix_customization
    assert ".sheet(item: $selectedEffectGroup)" in nix_customization
    assert "originalGroupID: linked.originalGroupID" in nix_customization
    assert 'repositoryEffects["Graffiti"] ?? []' in nix_customization
    effects_catalog = read("ios/Sources/REINSkinDownloadsView.swift")
    assert "effectOriginalName(for item: SkinDownload)" in effects_catalog
    assert 'normalizedArtworkKey(effectOriginalName(for: item))' in effects_catalog
    assert "DIRECT GITHUB ZIP" in nix_customization
    assert "not automatically imported or applied" in nix_vault
    # The NIX Vault screen is intentionally skin-only; the separate
    # customization/preparation module remains in the repository but is not
    # presented as a NIX skin-download section.
    assert "REINNIXCustomizationView()" not in nix_vault
    # Replacement must detect iOS-ready ZIPs before deciding whether to convert.
    replacement_engine = read("ios/Sources/REINSkinReplacementEngine.swift")
    assert "REINSkinReplacementEngine.shared.detectPlatform(of: baseZIP)" in replacement_ui
    assert "REINSkinReplacementEngine.shared.detectPlatform(of: replacementZIP)" in replacement_ui
    assert "REINSkinReplacementEngine.shared.replace(" in replacement_ui
    assert "PythonConverter.shared.replaceSkinPackage(" not in replacement_ui
    assert "final class REINSkinReplacementEngine" in replacement_engine
    assert "func detectPlatform(" in replacement_engine
    assert "func replace(" in replacement_engine
    assert "try validateZIP(base)" in replacement_engine
    assert "try validateZIP(donor)" in replacement_engine
    assert "PythonConverter.shared.replaceSkinPackage(" in replacement_engine
    assert 'guard basePlatform == "android" || basePlatform == "ios"' in replacement_ui
    assert 'if basePlatform == "android"' in replacement_ui
    assert 'platform: "android-base"' in replacement_ui
    assert 'if platform == "android-base"' in replacement_ui
    # Android ZIPs must be merged first, then the merged package is converted
    # automatically to iOS; do not regress to the old manual second step.
    assert "mergeAndroidThenConvertToIOS(" in replacement_ui
    assert "Inspecting Unity bundles and retargeting model/effect names, skill references and dependencies..." in replacement_ui
    assert "Inspecting Unity bundles and retargeting internal model/effect names, skill references and package paths..." in replacement_ui
    assert "Android target and donor assets replaced and checked. Converting the merged package to iOS..." in replacement_ui
    assert "input: mergedZIP" in replacement_ui
    assert "finishReplacement(" in replacement_ui
    assert "failReplacement(" in replacement_ui
    assert 'guard basePlatform == replacementPlatform' not in replacement_ui
    assert 'if basePlatform == "ios" && replacementPlatform == "android"' in replacement_ui
    assert 'platform: "ios-target-android-donor"' in replacement_ui
    assert 'else if basePlatform == "android" && replacementPlatform == "android"' in replacement_ui
    assert 'else if basePlatform == "ios" && replacementPlatform == "ios"' in replacement_ui
    assert 'if platform == "ios"' in replacement_ui
    assert "def detect_skin_package_platform_json" in replacement_bridge
    assert "def _preflight_replacement_archive" in replacement_bridge
    assert "MAX_UNITY_BUNDLE_BYTES" in replacement_bridge
    replacement_merge_start = replacement_bridge.index("def merge_skin_packages(")
    replacement_merge_end = replacement_bridge.index("\ndef merge_skin_packages_json", replacement_merge_start)
    replacement_merge_source = replacement_bridge[replacement_merge_start:replacement_merge_end]
    assert '"replacementMode": (' in replacement_merge_source
    assert '"unity-internal-retarget"' in replacement_merge_source
    assert '"path-map-only"' in replacement_merge_source
    assert '"uninspectedUnityBundleCount": len(uninspected_unity_bundles)' in replacement_merge_source
    assert '"bundlePayloadInspected": any(bool(item.get("inspected")) for item in internal_reports)' in replacement_merge_source
    assert "_retarget_unity_bundle(" in replacement_merge_source
    assert "prepared[target.casefold()] = prepare_internal_bundle(target, source, False)" in replacement_merge_source
    assert "_align_assetbundle_container_root_names(" in replacement_bridge
    assert "_canonical_hero_role_bundle_key(" in replacement_bridge
    assert '"heroFamilyAlias":' in replacement_merge_source
    python_converter = read("ios/Sources/PythonConverter.swift")
    automatic_replacement_ui = read("ios/Sources/REINAutomaticSkinReplacementView.swift")
    assert 'bundlePayloadInspected: object["bundlePayloadInspected"] as? Bool ?? false' in python_converter
    assert 'internalInspectedBundleCount: object["internalInspectedBundleCount"] as? Int ?? 0' in python_converter
    assert 'uninspectedUnityBundleCount: object["uninspectedUnityBundleCount"] as? Int ?? 0' in python_converter
    assert 'detail += " • UnityFS internal retargeting and read-back validation"' not in automatic_replacement_ui
    assert 'report.internalRetargetedBundleCount' in automatic_replacement_ui
    assert 'report.uninspectedUnityBundleCount' in automatic_replacement_ui
    assert '"renamedPackagePathCount": len(global_path_mapping)' in replacement_merge_source
    assert "_zip_assetbundle_container_hero_keys(" not in replacement_merge_source
    assert ".sheet(item: $activeSheet)" in replacement_ui
    # The ZIP picker is a dedicated UIKit document picker presented as a sheet.
    # Assert the real selection callback and app-owned copy path, not the retired
    # SwiftUI fileImporter API.
    assert ".sheet(item: $activeSheet)" in replacement_ui
    assert "SkinReplacementDocumentPicker(target: target)" in replacement_ui
    assert "UIDocumentPickerViewController(" in replacement_ui
    assert "forOpeningContentTypes: [UTType.zip]" in replacement_ui
    assert "asCopy: true" in replacement_ui
    assert "picker.delegate = context.coordinator" in replacement_ui
    assert "picker.allowsMultipleSelection = false" in replacement_ui
    assert "documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL])" in replacement_ui
    assert "onPick(.success(urls))" in replacement_ui
    assert "documentPickerWasCancelled(_ controller: UIDocumentPickerViewController)" in replacement_ui
    assert "onPick(.success([]))" in replacement_ui
    assert "Result<[URL], Error>" in replacement_ui
    assert "guard let source = selectedURLs.first else { return }" in replacement_ui
    assert "openZIPPicker(for: .base)" in replacement_ui
    assert "openZIPPicker(for: .replacement)" in replacement_ui
    assert "pickerTarget = target" in replacement_ui
    assert "copyIntoImports(source)" in replacement_ui
    assert "startAccessingSecurityScopedResource()" in replacement_ui
    assert "NSFileCoordinator().coordinate(readingItemAt: source" in replacement_ui
    assert "Invalid ZIP archive" in replacement_ui
    assert "activeSheet = .picker(target)" in replacement_ui
    assert "activeSheet = .share(" in replacement_ui
    assert ".fileImporter(" not in replacement_ui
    assert "showZIPImporter" not in replacement_ui
    assert "allowedContentTypes: [.item]" not in replacement_ui
    assert "IMPORT SKIN  •  REPLACEMENT WORKSPACE" in replacement_ui
    assert 'title: "TARGET SKIN SLOT"' in replacement_ui
    assert 'title: "IMPORT SKIN"' in replacement_ui
    assert ".ultraThinMaterial" in replacement_ui
    assert ".ultraThinMaterial" in read("ios/Sources/REINJuanchoExperienceViews.swift")
    assert "native iOS Art/UI files" in replacement_ui
    assert "iko-convert muna ito sa iOS" in replacement_ui
    assert "Image(systemName: icon)" in replacement_ui
    assert "RECENT DOWNLOADED SKIN ZIPS" in replacement_ui
    assert "convertAndroidFirst" not in replacement_ui
    assert "reinSkinReplacementConvertAndroidFirst" not in replacement_ui
    assert "REPLACE SKIN → iOS ZIP" in replacement_ui
    assert 'Text("USE ZIP")' in replacement_ui
    assert "if recentSkinDownloads.isEmpty" in replacement_ui
    assert "try handle.read(upToCount: 4)" in replacement_ui
    assert "REINSkinZIPPreflight.inspect(at: destination)" in replacement_ui
    assert "fileCount: preflight.fileCount" in replacement_ui
    assert "expandedBytes: preflight.expandedBytes" in replacement_ui
    assert "DispatchQueue.global(qos: .userInitiated).async" in replacement_ui
    assert "isImportingZIP = true" in replacement_ui
    assert ".disabled(isProcessing || isImportingZIP)" in replacement_ui
    assert "ScrollView {" not in replacement_ui
    assert "size <= 1024 * 1024 * 1024" in replacement_ui
    assert "Preparing the original restore ZIP without blocking the screen..." not in replacement_ui
    assert "continueReplacementAfterRestore(" not in replacement_ui
    assert "Preparing the temporary replacement workspace..." in replacement_ui
    assert "continueReplacement(" in replacement_ui
    assert "restoreZIP" not in replacement_ui
    assert "DispatchQueue.global(qos: .utility).async" in replacement_ui
    assert 'documentTypes: ["public.zip-archive"]' not in replacement_ui

    # Juancho-inspired primary navigation replaces the old horizontal tool tabs.
    # Advanced converter screens remain reachable through More.
    toolkit_ui = read("ios/Sources/REINJuanchoExperienceViews.swift")
    assert "REINJuanchoBottomNavigation(selected: selectedTab)" in app
    assert 'case "For You":\n            REINJuanchoForYouView { tool in' in app
    assert 'Text("YOUR MLBB\\nWORKSTATION")' in toolkit_ui
    assert 'Text("QUICK ACCESS")' in toolkit_ui
    assert 'route: "Converter"' in toolkit_ui
    assert 'route: "Skin Browser"' in toolkit_ui
    assert 'route: "Skin-to-Skin"' not in toolkit_ui
    assert 'route: "Batch Patch"' in toolkit_ui
    assert 'route: "SSkinScale"' not in toolkit_ui
    assert 'route: "Tools"' in toolkit_ui
    assert 'case "Skin Browser":' in app
    skin_browser_start = app.index('case "Skin Browser":')
    skin_browser_end = app.index('case "Converter":', skin_browser_start)
    skin_browser_source = app[skin_browser_start:skin_browser_end]
    skin_downloads = read("ios/Sources/REINSkinDownloadsView.swift")
    assert "REINSkinDownloadsView(" in skin_browser_source
    assert "downloadOnly: true" in skin_browser_source
    assert 'categoryChoices: ["All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Most Popular", "Unreleased", "Radiant Kits", "Vulcan Skins"]' in skin_browser_source
    assert 'allowedCategories: ["Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Most Popular", "Unreleased", "Radiant Kits", "Vulcan Skins"]' in skin_browser_source
    assert "REINExternalCatalogData.entries" in skin_downloads
    assert '["Most Popular", "Unreleased"].contains($0.category)' in skin_downloads
    assert "startSelectedSkinConversion(" not in skin_browser_source
    assert '.appendingPathComponent("REINDownloads", isDirectory: true)' in read("ios/Sources/REINHeroSkinBrowserView.swift")
    hero_skin_browser = read("ios/Sources/REINHeroSkinBrowserView.swift")
    assert "LazyVStack" in hero_skin_browser
    assert "selectedRole" in hero_skin_browser
    assert "selectedTier" in hero_skin_browser
    assert "skin.type.localizedCaseInsensitiveCompare(selectedTier)" in hero_skin_browser
    assert "DOWNLOAD ZIP" in hero_skin_browser
    assert "NO AUTO-IMPORT" in hero_skin_browser
    assert "onImportSkin" not in hero_skin_browser
    assert "hero.skins.count" in hero_skin_browser
    assert 'Text("CATALOG KEY' in hero_skin_browser
    assert 'Text("SKIN ID' in hero_skin_browser
    assert "ZIP FILE" in hero_skin_browser
    assert "ASSET FILE" in hero_skin_browser
    assert "REINZIPAssetIndex.addAssetNames(at: temporaryURL)" in hero_skin_browser
    assert "onImportSkin" not in hero_skin_browser
    assert "skin.assetNames" in hero_skin_browser
    assert "loadZIPAssetIndex()" in read("ios/Sources/REINJuanchoHeroCatalog.swift")
    assert 'selectedMoreTool = "Ryuza Official"' in skin_browser_source
    assert 'case "Ryuza Official":' in skin_browser_source
    ryuza_start = skin_browser_source.index('case "Ryuza Official":')
    ryuza_end = skin_browser_source.index('case "NIX Vault":', ryuza_start)
    ryuza_source = skin_browser_source[ryuza_start:ryuza_end]
    assert "REINRyuzaOfficialCatalogView { _, _ in }" in ryuza_source
    assert "startSelectedSkinConversion(" not in ryuza_source
    assert "REINRyuzaOfficialCatalogView" in skin_browser_source
    assert 'selectedTab = "More"' not in skin_browser_source
    assert "scriptOffset: skinBrowserScriptOffset" in skin_browser_source
    assert 'case "Skin Lab":' in app
    assert "onConvertSkin: { replacementURL, title, sourceSkinID, scriptOffset, selectedSkinName in" in app
    assert "sourceSkinID: sourceSkinID" in app
    assert "scriptOffset: scriptOffset" in app
    assert "onConvertSkin(url, title, sourceSkinID, scriptOffset, selectedSkinName)" in skin_lab
    assert "let onConvertSkin: (URL, String, String, Int, String) -> Void" in skin_lab
    assert "var scriptOffset: Int? = nil" in slots
    assert 'catalogBadge("SLOT ID \\(sourceID)")' in slots
    assert 'catalogBadge("+\\(scriptOffset) → \\(mappedID)")' in slots
    assert "SLOT ID UNVERIFIED" in slots
    assert 'skinSwapSelection: (hero: String, sourceSlot: String, replacementSkin: String, sourceSkinID: String?)? = nil' in slots
    assert 'skinSwapPrefillHero = skinSwapSelection.hero' in slots
    assert 'skinSwapPrefillSourceSkinID = skinSwapSelection.sourceSkinID ?? ""' in slots
    assert 'private func applyPendingSkinSwapPrefill()' in slots
    assert 'private func applyPendingReplacementPair()' in slots
    assert 'artworkKey($0.skin) == artworkKey(skinSwapPrefillReplacement)' in slots
    assert 'selectedSkinIDSlot = skinSwapPrefillSourceSkinID' in slots
    assert 'private var scriptOffset = 1000' in slots
    assert "onDownloadedWithSkinID: onImportSkin" not in toolkit_ui
    assert "onDownloaded: { _, _ in }" not in toolkit_ui
    assert "downloadOnly: true" not in toolkit_ui
    assert 'Text("Skin Library")' not in toolkit_ui
    assert "onImportSkin" not in toolkit_ui
    assert 'case "Heroes":\n            REINHeroBrowserView { sourceURL, title, sourceSkinID, scriptOffset in' in app
    assert "REINHeroDetailSheet(hero: hero, onImportSkin: onImportSkin)" in browser
    assert "onImportSkin(destination, importTitle, sourceSlotID, scriptOffset)" in browser
    assert "SCRIPT OFFSET MAPPING" in browser
    assert "SLOT ID UNVERIFIED" in browser
    assert "REINScriptSkinID.resolve(sourceID: sourceSlotID, offset: scriptOffset)" in browser
    assert "No import was started." not in browser
    assert "UIApplication.shared.open(url)" not in slots
    assert 'case "Effects":' in app
    assert 'case "Fields":' in app
    assert 'case "More":\n            moreSection' in app
    assert "ELIMINATION EFFECT" in slots
    assert "TRAIL EFFECT" in slots
    assert 'Text(detectedHeroID.map { "HERO ID: \\($0)" } ?? "HERO ID: — (NOT VERIFIED)")' in app
    assert "SOURCE SKIN ID SLOT:" in app
    assert '@AppStorage("reinSavedSSkinScaleSkinID")' in app
    assert '@AppStorage("reinSavedSSkinScalePercent")' in app
    assert "hasHeroSizeEntries" in app
    assert "skinScaleEntriesJSON: savedHeroSizeEntriesJSON" in app
    assert "skinScalePercent: isSelectedSkinFlow ? savedSSkinScalePercent" in app
    assert "SSkinScale uses only that slot plus the selected offset." in app
    assert "catalogSlotIDText" in app
    assert 'let defaultSlots: Set<String> = ["default", "normal", "nor"]' in app
    assert "if sourceSlot.isEmpty || !defaultSlots.contains(sourceSlot.lowercased())" in app
    assert "skinIDSlot = catalogSlotIDText ?? String(detection.skinID)" in app
    assert '.init(title: "For You", route: "For You", symbol: "sparkles")' in toolkit_ui
    assert '.init(title: "Heroes", route: "Heroes", symbol: "person.3.fill")' in toolkit_ui
    assert '.init(title: "Effects", route: "Effects", symbol: "wand.and.stars")' in toolkit_ui
    assert '.init(title: "Fields", route: "Fields", symbol: "map.fill")' in toolkit_ui
    assert '.init(title: "More", route: "More", symbol: "square.grid.2x2.fill")' in toolkit_ui
    assert 'Text("QUICK ACCESS")' in toolkit_ui
    assert "All Juancho Skins" not in toolkit_ui
    assert 'case "SSkinScale":\n            documentSkinScalePanel' not in app
    assert "REINSkinScaleManagerView()" in app
    assert "onSelectSkin" not in browser
    assert "onSelectSkin" not in browser
    assert "catalogSlotVerified" not in app
    assert "DOWNLOAD & IMPORT" in browser
    assert "TARGET SKIN ID:" in browser
    assert "onImportSkin(destination, importTitle, sourceSkinID(for: package))" not in browser
    assert "REFERENCE SKIN ID" not in browser
    assert "MANUAL ENTRY REQUIRED" not in browser
    assert "OFFICIAL SKINS" in browser
    assert "DIRECT ZIP LINKS" in browser
    assert "SKIN PACKAGES" in browser
    assert "packageCountsBySlot[slot] ?? 0" in browser
    python_converter = (ROOT / "ios/Sources/PythonConverter.swift").read_text(encoding="utf-8")
    assert "Bundle.main.resourceURL!" not in python_converter
    assert "Bundle.main.privateFrameworksURL!" not in python_converter
    assert "ConversionProgressLogReader" in python_converter
    assert "read(upToCount: 64 * 1024)" in python_converter
    assert "String(\n                        contentsOf: logFile" not in python_converter
    assert "let bridge = try preparePythonBridge()" in python_converter
    assert "_ = try self.preparePythonBridge()" in python_converter
    assert 'Python.import("skin_replacement_bridge")' in python_converter
    assert "let logFile = outputDirectory" in python_converter
    assert "progressReader.latestProgress(from: logFile)" in python_converter
    assert "let logURL = target.appendingPathComponent(\"conversion_diagnostics.log\")" in python_converter
    assert "FileHandle(forWritingTo: logURL)" in python_converter
    assert "handle.write(contentsOf: line)" in python_converter
    assert "appendScaleDiagnostic" in python_converter
    assert "appendConversionDiagnostic" in app
    assert "CONVERSION STARTED input=" in app
    assert "try? started.write(to: diagnosticsFile" not in app
    assert "@State private var lastDownloadedPackageID: String?" in browser
    assert "referenceSkinID(for: package)" not in browser
    assert "selectedScriptOffset" not in browser
    assert "@State private var scriptOffset = 1000" in browser
    assert "onSelectSkin" not in browser
    assert "SCRIPT OFFSET MAPPING" in browser
    # Custom Skins is a catalog/download surface only. It must not auto-import
    # or hand a downloaded ZIP to the converter. Numeric Skin ID Slot and
    # +1000/+2000 selection stay in the converter's explicit manual workflow.
    custom_slot_manager = read("ios/Sources/REINCustomSkinSlotsManager.swift")
    masterkit_catalog = read("ios/Sources/REINJuanchoMasterKitCatalog.swift")
    assert "REINJuanchoMasterKitCatalog.entries" in custom_skins
    assert "let masterkitEntries = REINJuanchoMasterKitCatalog.entries.map { item in" in custom_skins
    assert "cachedEntries" in custom_skins
    assert "rebuildEntryCache()" in custom_skins
    assert "displayedEntryLimit = 60" in custom_skins
    assert "LOAD MORE" in custom_skins
    assert ".task(id: normalizedKey(entry.hero) + \"|\" + normalizedKey(entry.skin))" in custom_skins
    assert "loadTargetSkinArtwork(for: entry)" in custom_skins
    assert '"moscov": "moskov"' in custom_skins
    assert '"guin": "guinevere"' in custom_skins
    assert "liveSkinArtworkByKey[targetKey]" in custom_skins
    assert "liveSkinArtworkByTier[targetKey]" in custom_skins
    assert "liveSkinArtworkByTier[tierKey] == nil" in custom_skins
    assert "url.lastPathComponent.removingPercentEncoding" in custom_skins
    assert "REINExternalCatalogData.entries" not in custom_skins
    assert "REINMissnapokitaRepositoryCatalog.entries" not in custom_skins
    assert "REINCommunityPackageCatalog.entries" not in custom_skins
    assert "let combined = masterkitEntries + savedSlotEntries" in custom_skins
    assert '"All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins"' in custom_skins
    assert 'private let moreCategories = ["Skin Upgrades", "Backup Slots", "Radiant Kits", "My Slots"]' in custom_skins
    assert "private func downloadZIP(_ entry: REINVaultEntry)" in custom_skins
    assert 'case "Skin Upgrades": return "UPGRADES"' in custom_skins
    assert "fromSkin: item.fromSkin" in custom_skins
    assert '("SKINS", "Skins")' in custom_skins
    assert "private var visibleEntries: [REINVaultEntry]" in custom_skins
    assert "private func directZIPURL(for entry: REINVaultEntry) -> URL?" in custom_skins
    assert 'hasDirectZIP ? "DOWNLOAD ZIP" : "ZIP UNAVAILABLE"' in custom_skins
    assert ".disabled(!hasDirectZIP || downloadingID != nil)" in custom_skins
    assert 'private let primaryFilters: [(title: String, category: String)]' in custom_skins
    assert 'Text("REIN SKIN VAULT")' in custom_skins
    assert 'Text("JUANCHO MASTERKIT • SKIN PACKAGES")' in custom_skins
    assert 'Text("COMMUNITY SKIN PACKAGES")' not in custom_skins
    assert 'Text("JUANCHO MASTERKIT • COMMUNITY SKINS")' not in custom_skins
    assert "Text(entry.source)" not in custom_skins
    assert "private var categoryFilters: some View" in custom_skins
    assert "Menu {" in custom_skins
    assert "AsyncImage(url: imageURL)" in custom_skins
    assert "Text(packageFilename(for: entry))" in custom_skins
    assert "packageFilename(for: entry)" in custom_skins
    assert "heroArtworkByKey[normalizedKey(entry.hero)]" in custom_skins
    assert "REINJuanchoHeroCatalog.fetchHeroes()" in custom_skins
    assert "ZIP files are saved to Documents/CustomSkins." in custom_skins
    assert '"rein.customSkins.editableSlots.v1"' in custom_skins
    assert "REINCustomSkinSlotsManager()" in custom_skins
    assert '"EDIT SLOTS"' in custom_skins
    assert '"DOWNLOAD ZIP"' in custom_skins
    assert "downloadZIP(entry)" in custom_skins
    assert "onConvert" not in custom_skins
    assert "startSelectedSkinConversion" not in custom_skins
    assert "DOWNLOAD & CONVERT" not in custom_skins
    assert "URLSession.shared.download(from: remoteURL)" in custom_skins
    assert "1024 * 1024 * 1024" in custom_skins
    assert "signature[signature.startIndex] == 0x50" in custom_skins
    assert "Never delete an earlier package" in custom_skins
    assert "try manager.removeItem(at: destination)" not in custom_skins
    assert "juancho_masterkit_custom" in masterkit_catalog
    assert "juancho_masterkit_meme" in masterkit_catalog
    assert "juancho_masterkit_suggested" in masterkit_catalog
    assert "catalog entry ID is separate" in custom_slot_manager
    assert "rein.customSkins.editableSlots.v1" in custom_slot_manager

    # Maps, recalls and emotes are generic asset conversions: do not send them
    # through hero Skin ID detection or the SSkinScale document path.
    assert "let onConvertSkin: (URL, String, String, Int, String) -> Void" in skin_lab
    assert "onConvertAsset: (URL, String) -> Void" in skin_lab
    assert 'initialCategory: "Maps"' in skin_lab
    assert 'initialCategory: "Emotes"' in skin_lab
    assert 'initialCategory: "Recalls"' in skin_lab
    assert skin_lab.count("onConvertAsset(url, title)") == 3
    assert "startGenericAssetConversion(assetURL, title: title)" in app
    generic_start = app.index("private func startGenericAssetConversion(")
    generic_end = app.index("private func startSelectedSkinConversion(", generic_start)
    generic_source = app[generic_start:generic_end]
    assert "skinArchiveURL = nil" in generic_source
    # Generic assets convert first; the .3105 export is selected only on the completion screen.
    assert "deferZIPExport: true" in generic_source
    assert '["smooth", "medium", "high", "ultra"]' in slots
    assert "1024 * 1024 * 1024" in browser

    # ZIP extraction is bounded before CRC scanning or writing files to disk.
    extract_start = map_converter.index("def safe_extract_zip(")
    extract_end = map_converter.index("def safe_extract_rar(", extract_start)
    extract_source = map_converter[extract_start:extract_end]
    assert "max_entries = 2000" in extract_source
    assert "max_total_uncompressed = 1024 * 1024 * 1024" in extract_source
    assert "max_single_entry = 256 * 1024 * 1024" in extract_source
    # Avoid a second full decompression pass: CRC is checked by ZipExtFile
    # while each entry is streamed to EOF during secure extraction.
    assert "archive.testzip()" not in extract_source
    assert "ZipExtFile verifies each member's CRC as its stream reaches EOF." in extract_source
    assert 'with archive.open(info) as src, target.open("wb") as dst:' in extract_source

    assert "private func downloadPackage(_ package: PackageCandidate)" in browser
    assert 'let fromSkin: String?' in browser
    assert "var pairLabel: String" in browser
    assert 'return skin' in browser
    assert "UNSPECIFIED" not in browser
    pair_start = browser.index("private func pairMetadata(")
    pair_end = browser.index("private func slotCategory", pair_start)
    pair_source = browser[pair_start:pair_end]
    assert "REINSkinPackageMapping.pair(" in pair_source
    assert "Array(sourceTokens.prefix(heroTokens.count)).elementsEqual(heroTokens)" not in pair_source
    assert "Text(package.fileName)" in browser
    assert "REFERENCE SKIN ID" not in browser
    assert "MANUAL ENTRY REQUIRED" not in browser
    assert '"Default", "Basic", "Elite", "Special", "Epic"' in browser
    assert '"Collector", "Legend", "Starlight", "Season", "Zodiac"' in browser
    assert '"DOWNLOAD & IMPORT"' in browser
    assert '"RESOLVE LINK & IMPORT"' in browser
    assert '"DOWNLOAD ZIP • SLOT ID UNVERIFIED"' in browser
    assert '"DOWNLOAD LINK • SLOT ID UNVERIFIED"' in browser
    assert "referenceSkinID(for: package)" not in browser
    assert "onSelectSkin" not in browser
    download_start = browser.index("private func downloadPackage(_ package: PackageCandidate)")
    download_end = browser.index("private func finishDownloadedPackage", download_start)
    assert "dismiss()" not in browser[download_start:download_end]
    assert "finishDownloadedPackage(destination, package: package)" in browser
    assert "SIMILAR PACKAGE — NOT CONVERTIBLE" not in browser
    assert "skinMatchScore" not in browser
    assert "packageLink(for:" not in browser
    assert "downloadAndConvert" not in browser
    assert "REINScriptSkinID.resolve" in browser
    assert 'url.pathExtension.lowercased() == "zip"' in browser
    assert "private func referenceSkinID(for package: PackageCandidate)" not in browser
    artwork_start = browser.index("private func artworkURL(for package: PackageCandidate)")
    artwork_end = browser.index("private func downloadPackage", artwork_start)
    artwork_source = browser[artwork_start:artwork_end]
    assert "guard let imageURL = package.imageURL" in artwork_source
    assert "let imageURL = package.imageURL" in artwork_source
    assert "return imageURL" in artwork_source
    assert "REINExternalArtworkSources" not in artwork_source
    assert "skinArtworkByName[targetKey]" not in artwork_source
    assert "skinArtworkByType[targetKey]" not in artwork_source
    assert "REINJuanchoHeroCatalog.fetchSkinDetails(for: hero)" in browser
    assert "let imageURL = skin.imageURL" in browser
    assert "REINLiveSkinCatalog" not in browser
    assert "verifiedSkinIDsByName" not in browser
    assert 'entry.source.localizedCaseInsensitiveContains("missnapokita/masterkiter")' in browser
    assert 'url.pathExtension.lowercased() == "zip"' in browser

    # Skin Browser continues verified slot resolution; Hero Size is integrated in Converter.
    assert "private var selectedSSkinScaleID: String?" in app
    assert 'TextField("Enter Skin ID Slot (example: 098)", text: $skinIDSlot)' in app
    assert 'Text("No offset").tag(0)' in app
    assert 'Text("+1000 Script Offset").tag(1000)' in app
    assert 'Text("+2000 Script Offset").tag(2000)' in app
    assert "@State private var skinIDOffset = 1000" in app
    assert "sourceSkinID: String? = nil" in app
    assert "skinIDSlot = catalogSlotIDText ?? \"\"" in app
    assert "PythonConverter.shared.detectSkinID(in: sourceURL, contextTitle: title)" in app
    assert "selectedSkinIDOverride" in app
    assert "beginVerifiedConversion()" in app
    assert 'selectedTab = "Converter"' in app
    assert "skinID: isSelectedSkinFlow" in app
    assert "savedSSkinScaleDocumentURL" in app
    assert "prepareBundledDocumentIfNeeded()" in app
    assert 'Bundle.main.url(forResource: "Document", withExtension: "unity3d")' in app
    assert 'case "SSkinScale":\n            documentSkinScalePanel' not in app
    assert "REINSkinScaleManagerView()" in app

    apply_start = app.index("private func applyDocumentSkinScale()")
    apply_end = app.index("private func outputToggle", apply_start)
    apply_source = app[apply_start:apply_end]
    assert "selectedSSkinScaleID" in apply_source
    assert "PythonConverter.shared.applySkinScale(" in apply_source
    assert "applySkinScaleToSelectedSkinArchive" not in apply_source
    assert "skinArchiveURL" not in apply_source
    assert 'com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d' in app

    # Conversion is initiated only by the explicit Skin Lab action.
    # A Skin Browser download must never dispatch into this conversion path.
    skin_lab_start = app.index("onConvertSkin: { replacementURL, title, sourceSkinID, scriptOffset, selectedSkinName in")
    skin_lab_end = app.index("onConvertAsset:", skin_lab_start)
    skin_lab_action = app[skin_lab_start:skin_lab_end]
    assert "startSelectedSkinConversion(" in skin_lab_action
    conversion_start = app.index("private func startSelectedSkinConversion(")
    conversion_end = app.index("private func convert(", conversion_start)
    selected_conversion_source = app[conversion_start:conversion_end]
    assert "createZIPOutput = true" in selected_conversion_source
    assert "skinPackageImportReady = true" in selected_conversion_source
    replacement_start = app.index("private func replacementAssets(in root: URL)")
    replacement_end = app.index("private func convert()", replacement_start)
    replacement_source = app[replacement_start:replacement_end]
    assert 'item.pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame' in replacement_source
    conversion_start = app.index("private func convert(\n        sourceURL:")
    conversion_source = app[conversion_start:]
    assert "convertedRootURL = sourceRoot" in conversion_source
    assert "replacementAssets(in: root)" in app
    writer3105 = read("ios/Sources/REIN3105PatchWriter.swift")
    writer5013 = read("ios/Sources/REIN5013PatchWriter.swift")
    assert "byte-identical aliases" in writer3105
    assert 'filename.caseInsensitiveCompare("Document.unity3d") == .orderedSame' in writer3105
    assert 'SourceDocument.unity3d", "Documents/dragon2017/assets/Document/ios/SourceDocument.unity3d"' in read("scripts/test_3105_writer.swift")
    assert "Conflicting files target the same .3105 path" in writer3105
    assert "Conflicting files target the same .5013 path" in writer5013
    assert 'sectionTitle("CONVERSION COMPLETE", icon: "checkmark.seal.fill")' in app
    # Completion offers exactly the two deferred exports from one workspace.
    assert 'exportOption(title: "ZIP"' in app
    assert 'exportOption(title: ".3105 PATCH"' in app
    assert 'title: "iOS assets ZIP"' not in app
    assert 'title: "3105 workspace"' not in app
    assert 'title: ".3105 patch"' not in app
    assert 'title: "Both"' not in app
    assert "Creating ZIP from the converted files. Unity conversion will not run again." in app
    assert "Creating and verifying the .3105 patch from converted files" in app
    assert "TIMING Swift ZIP metadata preflight started" in app
    assert "TIMING Swift ZIP metadata preflight:" in app
    assert 'Text("CREATE 5013"' not in app
    assert '["audio", "audio-ios", "audio-ios-bnk"]' in replacement_source
    assert "Identical canonical duplicate collapse" in read("scripts/test_3105_writer.swift")
    assert "Identical canonical duplicate collapse" in read("scripts/test_5013_writer.swift")
    # The canonical Document path now belongs to the Python batch repacker,
    # not to the SwiftUI Convert function.
    assert '"Document", "ios", "Document.unity3d"' in bridge
    document_scale_test = read("scripts/test_document_skin_scale.py")
    assert '"com.mobile.legends/Documents/dragon2017/assets/"' in document_scale_test
    assert '"Document/ios/Document.unity3d"' in document_scale_test

    # Hero Size entries are catalog-resolved, editable, and applied by normal Convert.
    assert "REINScriptSkinID.resolve" in manager
    assert 'Text("+1000").tag(1000)' in manager
    assert 'Text("+2000").tag(2000)' in manager
    assert "APPLIED HERO SCALES" in manager
    assert "ADD / UPDATE HERO SIZE" in manager
    assert "reinSSkinScaleEntries.v1" in manager
    assert "ForEach(skinChoices)" in manager
    assert "selectedBaseSkinID" in manager
    assert "Text(\"BASE  \(baseID)\")" in manager
    assert "choice.plus1000" in manager
    assert "choice.plus2000" in manager
    assert "MANUAL BASE ID (FALLBACK)" in manager
    assert '"Valkyrie", rarity: "Default", baseID: "221"' in official_skin_ids
    assert '"Galactic Vanquisher", rarity: "Legend", baseID: "2210"' in official_skin_ids
    assert '"Blaze of Dawn / Ardent Blaze", rarity: "M8", baseID: "2212"' in official_skin_ids
    assert "baseIDFromImageURL" in official_skin_ids
    assert "validatedBaseID" in official_skin_ids
    assert 'Text("Official ID' not in manager
    assert "_integrate_skin_scale_document_batch" in bridge
    assert "skin_scale_entries_json" in bridge
    assert "preExistingDuplicateIdsPreserved" in bridge

    # The final release-branch push starts one IPA build after source checks pass.
    # Keep workflow_dispatch available for intentional manual rebuilds.
    ios_build_workflow = read(".github/workflows/ios-build.yml")
    assert "verify_pre_audited_shader_manifest.py" in ios_build_workflow
    assert "audit_private_runtime_shaders.py" not in ios_build_workflow
    source_workflow = read(".github/workflows/source-checks.yml")
    trigger_header = ios_build_workflow.split("permissions:", 1)[0]
    assert "workflow_dispatch:" in trigger_header
    assert "pull_request:" not in trigger_header
    # A single final push may be used to start the consolidated IPA build when
    # the connector cannot dispatch workflows directly. If enabled, it must be
    # restricted to this release-candidate branch only.
    if "push:" in trigger_header:
        assert "- feature/nix-vault-more-tab-20261218" in trigger_header
    assert ios_build_workflow.index("scripts/validate_skin_catalog_links.py") < ios_build_workflow.index("scripts/check_catalog_build_readiness.py")
    readiness_source = read("scripts/check_catalog_build_readiness.py")
    assert 'LINK_REPORT_PATH = ROOT / "tin0521_link_validation.json"' in readiness_source
    assert '"live_tin0521_zip_audit_present"' in readiness_source
    validator_source = read("scripts/validate_skin_catalog_links.py")
    assert 'TIN0521_PACKAGES = Path("ios/Resources/Catalog/tin0521_packages.json")' in validator_source
    assert '"tin0521_zip_signatures_verified": required_passed' in validator_source
    assert '"tin0521_zip_signatures_failed": required_failed' in validator_source
    assert 'link_report.get("tin0521_zip_signatures_verified")' in readiness_source
    assert 'link_report.get("tin0521_zip_signatures_failed")' in readiness_source
    assert "pull_request:" in source_workflow
    assert "integration/build-1304-full-feature-set" in source_workflow
    assert "dispatch-ios-build-when-catalog-ready" not in source_workflow
    assert 'gh workflow run ios-build.yml --ref "$GITHUB_REF_NAME"' not in source_workflow
    assert "cancel-in-progress: true" in ios_build_workflow
    assert "cancel-in-progress: true" in source_workflow
    assert "rein-converter-ios-${{ github.ref }}" in ios_build_workflow
    assert "rein-converter-checks-${{ github.head_ref || github.ref_name }}" in source_workflow
    py_compile_start = source_workflow.index("python -m py_compile \\")
    py_compile_end = source_workflow.index('echo "COMPLETE PRIVATE RUNTIME', py_compile_start)
    assert "high_texture_decoder.py" not in source_workflow[py_compile_start:py_compile_end]
    assert "workflow_dispatch:" in trigger_header

    # 3105 batch output names remove generated source prefixes and suffix noise.
    swift_batch = read("ios/Sources/PythonConverter.swift")
    assert 'let rawBaseName = input.deletingPathExtension().lastPathComponent' in swift_batch
    assert 'of: #"^\\d+(?:sk\\d+)?[\\s._-]*"#' in swift_batch
    assert '"\\(baseName).3105"' in swift_batch

    # Selected-skin packaging must use the exact iOS Document destination.
    expected_document = (
        "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
    )
    assert expected_document in app
    assert '"assets"' in bridge
    assert '"Document", "ios"' in bridge
    assert 'remainder[-1] = "Document.unity3d"' in bridge
    assert 'target = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"' in bridge
    assert 'accumulated_folder / "Document.unity3d"' in bridge
    assert '_canonical_selected_skin_archive_path(normalized)' in bridge

    preflight_start = bridge.index("def _preflight_ios_input(")
    preflight_end = bridge.index("def _ensure_user_shader_folder(", preflight_start)
    preflight_source = bridge[preflight_start:preflight_end]
    assert "max_total_uncompressed = 1024 * 1024 * 1024" in preflight_source
    assert "max_unity_bundle = 128 * 1024 * 1024" in preflight_source
    assert "max_unity_total = 512 * 1024 * 1024" in preflight_source
    # Input preflight remains an optional diagnostic helper, but normal conversion
    # must not perform a full ZIP CRC decompression pass before extracting files.
    import ast
    preflight_tree = ast.parse(preflight_source)
    assert not any(
        isinstance(node, ast.Call)
        and isinstance(node.func, ast.Attribute)
        and node.func.attr == "testzip"
        for node in ast.walk(preflight_tree)
    ), "Input preflight/nested extraction must not call testzip() as a separate pass."
    assert "UnityFS" in preflight_source
    assert "opaqueUnityCompanions" in preflight_source
    assert "only opaque/non-Unity" in preflight_source
    assert "supported UnityFS/UnityWeb/UnityRaw" in preflight_source
    assert "def _expand_nested_skin_archives(" in preflight_source
    run_conversion_start = bridge.index("def run_conversion(")
    run_conversion_end = bridge.index("def analyze_hero_size(", run_conversion_start)
    run_conversion_source = bridge[run_conversion_start:run_conversion_end]
    # Normal ZIP conversion bypasses nested-archive scans and staging entirely.
    assert "_expand_nested_skin_archives(" not in run_conversion_source
    assert "_zip_has_nested_archives(" not in run_conversion_source
    assert "prepared_archive_temp" not in run_conversion_source
    assert "converter_input = Path(input_path)" in run_conversion_source
    assert "prepared_temp = None" in run_conversion_source
    assert "prepared_temp.cleanup()" in run_conversion_source
    assert "_expand_multi_skin_archives(" in run_conversion_source
    assert "ZIP pre-scan disabled: selected package passed directly to one-pass extraction." in run_conversion_source
    assert "PROGRESS 3%: Input accepted; one-pass extraction starts in converter." in run_conversion_source
    assert "converter = _SpaceSavingConverter(Path(converter_input)" in run_conversion_source
    assert "_preflight_ios_input(converter_input, parent)" not in run_conversion_source
    assert "_stage_without_empty_unity_companions(" not in run_conversion_source
    assert "Unity asset discovery will happen during conversion." not in run_conversion_source
    assert "def _preflight_ios_input(" in bridge
    assert "width > 4096 or height > 4096" in bridge
    assert "max_uncompressed_bytes = 1024 * 1024 * 1024" in bridge

    # All asset categories use lowercase assets/<Category>/ios.
    assert '"assets"' in bridge
    assert 'category, "ios", *remainder' in bridge
    assert 'remainder[-1] = "Document.unity3d"' in bridge
    assert 'PurePosixPath("Audio-ios-BNK")' not in bridge
    writer = read("ios/Sources/REIN3105PatchWriter.swift")
    assert 'case "assets": canonical[index] = "assets"' in writer
    writer5013 = read("ios/Sources/REIN5013PatchWriter.swift")
    assert 'case "assets": canonical[index] = "assets"' in writer5013
    assert 'case "ios": canonical[index] = "ios"' in writer5013
    assert 'canonical.insert("ios", at: next)' in writer5013
    assert 'case "audio": canonical[index] = "Audio"' in writer
    assert 'replacementFilename = "Document.unity3d"' in writer
    assert 'canonical[index] = "Audio-ios-BNK"' not in writer

    # BNK and other standalone audio files are byte-for-byte pass-through data.
    assert 'target_root = Path(output_dir) / "Audio" / "ios"' in bridge
    assert '".bnk"' in bridge
    assert 'shutil.copyfileobj(stream, output, length=1024 * 1024)' in bridge
    assert "Audio/ios" in bridge
    audio_tests = read("scripts/test_audio_asset_preservation.py")
    assert 'output / "Audio" / "ios"' in audio_tests
    assert 'assert bnk.read_bytes() == expected' in audio_tests
    writer_tests = read("scripts/test_3105_writer.swift")
    assert 'Audio/ios/SFX/voice_extra.bnk' in writer_tests
    assert 'assets/Audio/ios/SFX/voice_extra.bnk' in writer_tests

    # Built-in Document is sourced by ConverterView; Hero Size manager is editor-only.
    scale_manager = read("ios/Sources/REINSkinScaleManagerView.swift")
    assert 'Bundle.main.url(forResource: "Document", withExtension: "unity3d")' in app
    assert "REINSkinScaleManagerView()" in app
    assert "ADD / UPDATE HERO SIZE" in scale_manager
    assert 'Text("+1000").tag(1000)' in scale_manager
    assert 'Text("+2000").tag(2000)' in scale_manager
    assert "reinSSkinScaleEntries.v1" in scale_manager
    assert "_integrate_skin_scale_document_batch" in bridge

    # Hero and skin package/artwork metadata remains bundled from Juancho;
    # read-only website ID references are separately resolved and cached.
    juancho_catalog = read("ios/Sources/REINJuanchoHeroCatalog.swift")
    assert 'forResource: "skins"' in juancho_catalog
    assert juancho_catalog.index('forResource: "skins"') < juancho_catalog.index('forResource: "missnapokita_masterkit"')
    assert 'forResource: "missnapokita_masterkit"' in juancho_catalog
    assert '"masterkiter/skins.json"' in juancho_catalog
    assert "fetchAllHeroSkinDetails" in juancho_catalog
    assert "fetchSkinDetails(for hero: Hero)" in juancho_catalog
    assert "URLSession.shared" not in juancho_catalog
    artwork_sources = read("ios/Sources/REINExternalArtworkSources.swift")
    assert "REINJuanchoMasterKitCatalog.entries" in artwork_sources
    assert "REINMissnapokitaRepositoryCatalog.entries" not in artwork_sources
    assert "REINMissnapokitaCatalog.entries" not in artwork_sources
    assert "REINMissnapokitaHeroCatalog.entries" not in artwork_sources
    assert 'URLSession.shared' not in artwork_sources
    assert "guard let tier = tierName(in: skinKey)" in artwork_sources
    assert "REINJuanchoMasterKitCatalog.entries.first(where:" in artwork_sources
    assert "normalize($0.hero) == heroKey && normalize($0.skin) == skinKey" in artwork_sources
    assert "guard unique.count == 1 else { return nil }" in artwork_sources
    assert "skinArtwork(hero: String, skin: String)" in artwork_sources
    downloads = read("ios/Sources/REINSkinDownloadsView.swift")
    mapping_source = read("ios/Sources/REINCommunityPackageCatalog.swift")
    assert "enum REINSkinPackageMapping" in mapping_source
    assert 'of: #"(?i)[\\s_-]+to[\\s_-]+"#' in mapping_source
    assert "REINSkinPackageMapping.pair(" in downloads
    assert "var onDownloadedWithSkinID: ((URL, String, String?) -> Void)? = nil" in downloads
    assert "liveSkinIDByName" in downloads
    assert "liveSkinIDByTier" in downloads
    assert "unverifiedSkinNameKeys" in downloads
    assert "unverifiedSkinTierKeys" in downloads
    assert "!unverifiedSkinNameKeys.contains(key)" in downloads
    assert "!unverifiedSkinTierKeys.contains(key)" in downloads
    assert "sourceSkinID(for: item)" in downloads
    assert "conversionSkinID: String? = nil" in downloads
    assert "onDownloadedWithSkinID(finalDestination, conversionTitle ?? title, conversionSkinID)" in downloads
    assert "conversionTitle: String? = nil" in downloads
    assert "onDownloaded(finalDestination, conversionTitle ?? title)" in downloads
    assert "conversionTitle: conversionTitle" in downloads
    assert "catalogSnapshot" in downloads
    assert "rebuildCatalogSnapshot()" in downloads
    assert "liveArtworkByKey[heroKey + \"|\" + skinKey]" in downloads
    assert "let bundledMatch: URL? = nil" in downloads
    assert "REINExternalArtworkSources.skinArtwork" not in downloads
    assert "REINLiveSkinCatalog" not in downloads
    assert "api.jikan.moe" not in downloads
    assert '$0.source.localizedCaseInsensitiveContains("missnapokita/masterkiter")' in downloads
    assert '$0.source.localizedCaseInsensitiveContains("tin0521/")' in downloads
    assert "let targetSkin = inferredPair?.to ?? package.skin" in downloads
    skin_card_start = downloads.index("private func skinCard(")
    skin_card_end = downloads.index("private func ", skin_card_start + 1)
    skin_card_source = downloads[skin_card_start:skin_card_end]
    assert 'item.source?.localizedCaseInsensitiveContains("missnapokita/masterkiter") == true' in skin_card_source
    assert "remotePreview(imageURL, category: item.category)" in skin_card_source
    assert "Text(item.version)" not in downloads
    assert "source repositories are shown on each card" not in downloads
    assert "liveArtworkByTier" in downloads
    assert "tierArtworkCandidates" in downloads
    assert "distinctURLs.count == 1" in downloads
    assert "indexedJuanchoImage" in downloads
    assert "REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()" in downloads
    assert "REINLiveSkinCatalog" not in downloads
    assert "@State private var displayedItemLimit = 36" in downloads
    assert "displayedItemLimit + 36" in downloads
    assert "sourceURL.lastPathComponent.removingPercentEncoding" in downloads
    assert "LOAD MORE" in downloads
    assert "ZIP FILE" in downloads
    assert "packageFilename(for: item)" in downloads
    assert "fileName: packageFilename" in downloads
    assert "fetchAllHeroSkinDetails()" in downloads
    assert "liveHeroArtwork" in downloads
    masterkit = read("ios/Sources/REINJuanchoMasterKitCatalog.swift")
    assert 'object("most_popular")' not in masterkit
    assert 'object("juancho_masterkit_custom")' in masterkit
    assert 'object("juancho_masterkit_meme")' in masterkit
    assert 'object("juancho_masterkit_suggested")' in masterkit
    assert 'source: "REIN popular list • most_popular.json"' not in masterkit
    assert 'category: "Suggested Skins"' in masterkit

    hero_browser = read("ios/Sources/REINHeroBrowserView.swift")
    # Hero index, hero detail and matching package artwork use Juancho-only data.
    assert "REINJuanchoHeroCatalog.fetchHeroes()" in hero_browser
    assert "REINJuanchoHeroCatalog.fetchSkinDetails(for: hero)" in hero_browser
    # Public website IDs are reference metadata only and remain separate from
    # the verified source Skin ID Slot and script-offset conversion path.
    assert "https://arena.fastapicloud.dev/api/heroes?size=200&index=1&lang=en" in public_id_catalog
    assert "https://mlbbdex.com/api/v1/heroes/" in public_id_catalog
    assert "guard !localSkinNames.isEmpty else { return [:] }" in public_id_catalog
    assert "matches.count == 1 && unique.count == 1" in public_id_catalog
    assert "cacheLifetime: TimeInterval = 24 * 60 * 60" in public_id_catalog
    assert "REINScriptSkinID" not in public_id_catalog
    assert "skinIDSlot" not in public_id_catalog
    assert "sourceSkinID:" not in public_id_catalog
    assert "REINMLBBIDCatalog.fetchMetadata(" in hero_browser
    assert "localSkinNames: hero.skins.map(\\.name)" in hero_browser
    assert "WEBSITE SKIN ID:" in hero_browser
    assert "HERO ID • RONE ARENA" in hero_browser
    assert "Reference IDs only. These website numbers do NOT auto-fill Skin ID Slot" in hero_browser
    assert "REINLiveSkinCatalog" not in hero_browser
    assert "REINExternalArtworkSources" not in hero_browser
    assert "let allEntries = REINJuanchoMasterKitCatalog.entries" in hero_browser
    assert 'entry.source.localizedCaseInsensitiveContains("missnapokita/masterkiter")' in hero_browser
    assert 'entry.source.localizedCaseInsensitiveContains("tin0521/")' in hero_browser
    assert "private func buildPackageEntries()" in hero_browser
    assert "private var packageEntries: [PackageCandidate] { packageSnapshot }" in hero_browser
    assert "rebuildPackageSnapshot()" in hero_browser
    assert "packageCountsBySlot[slot] ?? 0" in hero_browser
    assert "LazyVStack(spacing: 8)" in hero_browser
    assert "displayedPackageLimit = 40" in hero_browser
    assert "ForEach(displayedPackages)" in hero_browser
    assert "verifiedSkinIDsByName" not in hero_browser
    assert "let imageURL = package.imageURL" in hero_browser
    assert "let juanchoArtwork = juanchoHeroArtworkURL(for: hero.name)" in hero_browser
    assert "MANUAL ENTRY REQUIRED" not in hero_browser
    assert "liveHeroPortrait(hero)" in hero_browser
    assert "let imageURL = skin.imageURL" in hero_browser
    assert "let url: URL?" in hero_browser
    assert "let directZIP = candidateURL.flatMap" in hero_browser
    assert "ZIP UNAVAILABLE" not in hero_browser
    assert "NO MATCHING ZIP" not in hero_browser
    assert "CHECK SOURCE LINKS" in hero_browser
    assert "firstZIPLink(in: pageData, relativeTo:" in hero_browser
    assert "openURL(" not in hero_browser
    assert ".disabled(downloadingPackageID != nil || (!package.isDirect && package.sourceURL == nil))" in hero_browser
    assert "sourceSkinID(for package: PackageCandidate)" in hero_browser
    assert "categoryIDs.count == 1" in hero_browser
    assert "exactMatches.allSatisfy({ $0.sourceSkinID != nil })" in hero_browser
    assert "categoryMatches.allSatisfy({ $0.sourceSkinID != nil })" in hero_browser
    assert "distinctURLs.count == 1" in hero_browser
    assert "let onImportSkin: (URL, String, String, Int) -> Void" in hero_browser
    assert "onImportSkin(destination, importTitle, sourceSlotID, scriptOffset)" in hero_browser
    assert "No import was started." not in hero_browser
    assert "downloadPackageResource(package, from: packageURL, resolveDownloadPage: true)" in hero_browser
    assert "uniquely verified" in hero_browser
    assert "is already saved in Documents/REINDownloads" not in hero_browser
    assert "var suffix = 2" not in hero_browser
    assert "The downloaded ZIP is empty or exceeds the 1 GiB safety limit." in hero_browser
    assert 'REINHeroBrowserView { sourceURL, title, sourceSkinID, scriptOffset in' in app
    assert "normalizedName($0.fromSkin ?? \"\")" not in hero_browser

    replacement_view = read("ios/Sources/REINAutomaticSkinReplacementView.swift")
    package_replacement_view = read("ios/Sources/REINSkinLabPackageReplacementView.swift")
    converter_source = read("ios/Sources/PythonConverter.swift")
    replacement_engine = read("python/skin_replacement_bridge.py")
    planner_source = read("python/verde_style_skin_planner.py")
    downloads_view = read("ios/Sources/REINSkinDownloadsView.swift")
    assert "SHARE RESTORE ZIP" not in replacement_view
    assert "restoreZIP" not in replacement_view
    assert "restoreOutput" not in converter_source
    assert "restore_path" not in replacement_engine
    assert "restoreOutput" not in replacement_engine
    assert "shutil.copy2(base_path, restore_path)" not in replacement_engine
    assert "restoreZIP" not in package_replacement_view
    assert "continueReplacementAfterRestore" not in package_replacement_view
    assert "targetIsDefault" in converter_source
    assert "wrapperSplit" in converter_source
    assert '"skinReplacementPlan": final_skin_plan' in replacement_engine
    assert "build_skin_replacement_plan" in replacement_engine
    assert "collect_split_reference_tokens" in replacement_engine
    assert "rewrite_legacy_effect_name" in replacement_engine
    assert "protected" in planner_source.lower()
    assert "private var availableTiers" in downloads_view
    assert "private var selectedTier" in downloads_view
    assert "tierFiltered" in downloads_view
    assert "private var eligibleSkinIDSlots" in downloads_view
    assert "ForEach(eligibleSkinIDSlots)" in downloads_view
    assert "private func slotMatches(_ pair: SkinSlotPackage)" in downloads_view
    assert "REINOfficialSkinIDCatalog.validatedBaseID(sourceID, forHeroName: pair.hero) == sourceID" in downloads_view
    assert "let sourceIDMatches: Bool" in downloads_view
    assert "sourceTier: item.fromSkinTier" in downloads_view
    assert "catalogSkinID: verifiedBaseSkinID" in read("ios/Sources/REINJuanchoMasterKitCatalog.swift")
    assert "curatedSourceTier" in read("ios/Sources/REINJuanchoMasterKitCatalog.swift")
    assert "selectedSkinIDSlot = \"\"" in downloads_view
    assert "Hindi gagamitin ang Default ID." in downloads_view
    assert 'progressMessage = "Preparing input ZIP..."' in app
    assert "stopPreflightMonitorAfterValidationFailure" in app

    print("SWIFT SOURCE CONTRACT TESTS PASSED")


if __name__ == "__main__":
    main()
