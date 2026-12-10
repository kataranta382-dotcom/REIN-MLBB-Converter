from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def main() -> None:
    browser = read("ios/Sources/REINHeroBrowserView.swift")
    manager = read("ios/Sources/REINSkinScaleManagerView.swift")
    app = read("ios/Sources/REINConverterApp.swift")
    bridge = read("python/converter_bridge.py")

    # Both screens must share the same +1000/+2000 script-ID calculation.
    assert "REINScriptSkinID.resolve" in browser
    assert "REINScriptSkinID.resolve" in manager
    assert "Text(\\"+1000 Script Offset\\")" in browser
    assert "Text(\\"+2000 Script Offset\\")" in browser
    assert "Text(\\"+1000 Script Offset\\")" in manager
    assert "Text(\\"+2000 Script Offset\\")" in manager
    assert 'report["preExistingDuplicateIdsPreserved"]' in manager
    assert 'report["deduplicatedExistingIds"]' not in manager

    # Selecting a Skin Browser package must stay in the regular Converter tab.
    start = app.index("private func startSkinBrowserConversion")
    end = app.index("private func startAutomaticConversion", start)
    browser_selection = app[start:end]
    assert 'selectedTab = "Converter"' in browser_selection
    assert 'selectedTab = "SSkinScale"' not in browser_selection

    # Keep the official-ID UI removed; the user chooses only the two script offsets.
    assert not re.search(r'Text\\s*\\(\\s*"[^"]*Official ID', browser)
    assert not re.search(r'Text\\s*\\(\\s*"[^"]*Official ID', manager)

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

    print("SWIFT SOURCE CONTRACT TESTS PASSED")


if __name__ == "__main__":
    main()
