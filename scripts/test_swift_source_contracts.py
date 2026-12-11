from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def main() -> None:
    browser = read("ios/Sources/REINHeroBrowserView.swift")
    slots = read("ios/Sources/REINSkinDownloadsView.swift")
    manager = read("ios/Sources/REINSkinScaleManagerView.swift")
    auto_id = read("ios/Sources/REINAutoSkinIDView.swift")
    app = read("ios/Sources/REINConverterApp.swift")
    bridge = read("python/converter_bridge.py")

    # Both screens must share the same +1000/+2000 script-ID calculation.
    assert "REINScriptSkinID.resolve" in browser
    assert "REINScriptSkinID.resolve" in manager
    for source in (browser, manager):
        assert 'Text("+1000 Script Offset")' in source
        assert 'Text("+2000 Script Offset")' in source
    for source in (browser, manager, auto_id):
        assert 'Text("Official ID' not in source
    assert 'report["preExistingDuplicateIdsPreserved"]' in manager
    assert 'report["deduplicatedExistingIds"]' not in manager

    # Skin Browser and Skin Slots must pass a verified game Skin ID Slot,
    # not a catalogue/package reference, through the selected script offset.
    assert "REINScriptSkinID.resolve(sourceID: selectedSkinIDSlot, offset: scriptOffset)" in slots
    assert "REINLiveSkinCatalog.fetchSkinDetails(for: hero)" in slots
    assert "BASE SLOT ID:" in slots
    assert "SSkinScale iSkinID (+\\(scriptOffset))" in slots
    assert "SOURCE SKIN ID:" not in slots
    assert "REINScriptSkinID.resolve" in browser
    assert "baseSkinID: baseSkinID" in browser
    assert "scriptOffset: scriptOffset" in browser

    # The base Document is bundled, loaded automatically, and mapped before
    # the selected-skin ZIP repack operation.
    assert "prepareBundledDocumentIfNeeded()" in app
    assert 'Bundle.main.url(forResource: "Document", withExtension: "unity3d")' in app
    assert "REINScriptSkinID.resolve(sourceID: baseSkinID, offset: offset)" in app
    assert 'case "SSkinScale":\n            documentSkinScalePanel' in app
    assert "selectedSkinIDSlotName" in app
    assert "selectedSkinIDScriptOffset" in app

    # Selecting a Skin Browser package must stay in the regular Converter tab.
    start = app.index("private func startSkinSlotConversion")
    end = app.index("private func startAutomaticConversion", start)
    browser_selection = app[start:end]
    assert 'selectedTab = "SSkinScale"' in browser_selection
    assert 'detectedSkinID = numericID' in browser_selection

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

    # The scale editor restores and writes the canonical Document filename.
    scale_manager = read("ios/Sources/REINSkinScaleManagerView.swift")
    assert 'appendingPathComponent("Document.unity3d")' in scale_manager
    assert 'Document_SkinScale_Updated.unity3d' not in scale_manager
    assert 'Bundle.main.url(forResource: "Document", withExtension: "unity3d")' in scale_manager
    assert 'Text("+1000 Script Offset")' in scale_manager
    assert 'Text("+2000 Script Offset")' in scale_manager

    print("SWIFT SOURCE CONTRACT TESTS PASSED")


if __name__ == "__main__":
    main()
