from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def main() -> None:
    browser = read("ios/Sources/REINHeroBrowserView.swift")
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

    # Selecting a Skin Browser package must stay in the regular Converter tab.
    start = app.index("private func startSkinBrowserConversion")
    end = app.index("private func startAutomaticConversion", start)
    browser_selection = app[start:end]
    assert 'selectedTab = "Converter"' in browser_selection
    assert 'selectedTab = "SSkinScale"' not in browser_selection

    # Selected-skin packaging must use the exact iOS Document destination.
    expected_document = (
        "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
    )
    assert expected_document in app
    assert '"assets"' in bridge
    assert '"Document", "ios"' in bridge
    assert 'remainder[-1] = "Document.unity3d"' in bridge

    # All asset categories use lowercase assets/<Category>/ios.
    assert '"assets"' in bridge
    assert 'category, "ios", *remainder' in bridge
    assert 'remainder[-1] = "Document.unity3d"' in bridge
    assert 'PurePosixPath("Audio-ios-BNK")' not in bridge
    writer = read("ios/Sources/REIN3105PatchWriter.swift")
    assert 'case "assets": canonical[index] = "assets"' in writer
    assert 'case "audio": canonical[index] = "Audio"' in writer
    assert 'replacementFilename = "Document.unity3d"' in writer
    assert 'canonical[index] = "Audio-ios-BNK"' not in writer

    print("SWIFT SOURCE CONTRACT TESTS PASSED")


if __name__ == "__main__":
    main()
