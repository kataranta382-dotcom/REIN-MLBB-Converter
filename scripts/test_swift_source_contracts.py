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
        "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/Document.unity3d"
    )
    assert expected_document in bridge
    assert expected_document in app

    # Audio-iOS-BNK folder casing is intentionally exact: lowercase "ios".
    assert "Audio-ios-BNK" in bridge
    assert "Audio-iOS-BNK" not in bridge
    assert "Audio-IOS-BNK" not in bridge

    # Canonical folder casing and Audio's single-level pass-through folder.
    assert '"iOS"' in bridge
    assert '"ios" if category == "Document" else "iOS"' in bridge
    assert '"Audio-ios-BNK"' in bridge
    assert '"Audio", "Audio-ios-BNK"' not in bridge
    writer = read("ios/Sources/REIN3105PatchWriter.swift")
    assert 'case "audio-ios-bnk":' in writer
    assert 'case "audio":' in writer

    print("SWIFT SOURCE CONTRACT TESTS PASSED")


if __name__ == "__main__":
    main()
