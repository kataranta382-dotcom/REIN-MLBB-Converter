#!/usr/bin/env python3
"""Validate the NutCracker catalog, tab wiring, and original-to-replacement ZIP slots."""
from __future__ import annotations
import json, zlib
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CAT = ROOT / "ios/Resources/Catalog"


def main() -> None:
    parts = [CAT / f"rein_skins_3_catalog_part_{i:02d}.bin" for i in range(1, 11)]
    assert all(p.is_file() for p in parts), "compressed catalog resource missing"
    root = json.loads(zlib.decompress(b"".join(p.read_bytes() for p in parts)).decode("utf-8"))
    heroes = root["heroes"]
    assert len(heroes) == 130
    skin_count = sum(len(h["skins"]) for h in heroes)
    assert skin_count == 1170, skin_count
    seen, archives, mappings = set(), set(), 0
    for hero in heroes:
        hid = hero["heroId"]
        assert isinstance(hid, int) and hid not in seen
        seen.add(hid)
        keys = {(s["skinId"], s["category"]) for s in hero["skins"]}
        assert len(keys) == len(hero["skins"])
        for skin in hero["skins"]:
            assert skin["skinId"] > 0 and skin["name"].strip()
            for raw in [skin.get("backupArchive", ""), *[u.get("archive", "") for u in skin.get("upgrades", [])]]:
                if not raw:
                    continue
                p = urlparse(raw)
                assert p.scheme == "https" and p.hostname in {"github.com", "raw.githubusercontent.com", "codeload.github.com"}
                assert p.path.lower().endswith(".zip")
                archives.add(raw)
            for upgrade in skin.get("upgrades", []):
                mappings += 1
                assert (upgrade["targetSkinId"], upgrade["targetCategory"]) in keys, (hid, skin["name"], upgrade)
    assert mappings == 2093, mappings
    assert len(archives) == 2200, len(archives)

    app = (ROOT / "ios/Sources/REINConverterApp.swift").read_text()
    nav = (ROOT / "ios/Sources/REINJuanchoExperienceViews.swift").read_text()
    view = (ROOT / "ios/Sources/REINNutcrackerSkinsView.swift").read_text()
    project = (ROOT / "project.yml").read_text()
    assert 'case "NutCracker":' in app and "REINNutcrackerSkinsView()" in app
    assert 'case "REIN Skins 3":' not in app
    assert '.init(title: "NutCracker", route: "NutCracker"' in nav
    assert 'forResource: "rein_nutcracker_catalog"' in view
    assert "rein_skins_3_catalog_part_%02d" not in view
    assert "REIN SKINS 3" not in view
    assert "REINSkinZIPPreflight.inspect(at:" in view
    # Replacement choices must come only from the selected ORIGINAL skin's upgrades.
    assert "static func forOriginal(_ source:" in view
    assert "source.upgrades.compactMap" in view
    assert "$0.skinId == upgrade.targetSkinId && $0.category == upgrade.targetCategory" in view
    assert "REINSkins3Slots.forOriginal(skin, hero: hero)" in view
    assert "DOWNLOAD ZIP" in view
    assert 'Text("\\(slots) REPLACEMENT ZIP LINKS")' in view
    assert 'REINDefaultSkinIDDetector.heroName(forNutcrackerHeroID: hero.heroId)' in view
    assert 'value / 10 == heroID, value % 10 == 1' in (ROOT / "ios/Sources/REINDefaultSkinIDDetector.swift").read_text()
    assert "private enum REINSkins3SupplementalCatalog" in view
    assert "heroId: 131" in view and "heroId: 132" in view and "heroId: 133" in view and "heroId: 134" in view
    # The live NutCracker tab must merge every regular-skin source, not just the
    # small base archive (which is why the old implementation showed only a few skins).
    for merger in (
        "REINSkins3CatalogMerger.mergingUpgradeGroups",
        "REINSkins3CatalogMerger.mergingSkinLibrary",
        "REINSkins3CatalogMerger.mergingCustomSkins",
        "REINSkins3CatalogMerger.mergingSuggestions",
    ):
        assert merger in view
    assert "REINSkins3SupplementalCatalog.heroes" in view
    assert "mergedCatalog.heroes.count == 134" in view
    assert 'Text("\\(hero.skins.filter { $0.skinId > 0 }.count) SKINS")' in view
    supplemental = json.loads((CAT / "rein_nutcracker_supplemental_heroes.json").read_text())
    assert any(h["heroId"] == 130 for h in supplemental["heroes"])
    assert "HERO ID" not in view
    assert 'String(h.heroId).contains(q)' not in view
    assert 'if let id = hero.gameHeroID.flatMap(Int.init) { names[id] = hero.name }' in view
    assert "ZIP LINKS" in view
    assert "ZIP LINK FOUND • HTTP RESPONSE AND ZIP SIGNATURE CHECKED ON DOWNLOAD" in view
    assert "guard REINSkins3Slots.archiveURL(slot.url.absoluteString) != nil" in view
    assert ".disabled(!isVerified(selectedReplacement)" not in view
    assert ".disabled(!isVerified(backupSlot)" not in view
    assert "private var skinTypes: [String]" in view
    assert 'Text("LEGEND SKINS")' in view
    assert "REINNutcrackerLegendSkinsView()" in view
    assert "REINJuanchoHeroCatalog.fetchHeroes()" in view
    assert 'skin.type.localizedCaseInsensitiveCompare("Legend")' in view
    assert "REINSkinZIPPreflight.inspect(at: temporaryURL)" in view
    assert 'appendingPathComponent("Legend", isDirectory: true)' in view
    assert "ForEach(visibleSkins)" in view
    root_view = view.split("struct REINNutcrackerSkinsView", 1)[1].split("private func stat", 1)[0]
    root_content = root_view.split(".sheet(item: $selectedHero)", 1)[0]
    assert "NavigationView {" not in root_content, "NutCracker root must not nest NavigationView"
    assert "ScrollView {" not in root_content, "NutCracker root must use the app shell ScrollView"
    assert ".frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)" in root_content
    active_content_start = app.index("private var activeTabContent")
    route_start = app.index('case "NutCracker":', active_content_start)
    route_end = app.index('case "Effects":', route_start)
    assert ".frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)" in app[route_start:route_end]
    assert "CATALOG ERROR" in root_view and "NO MATCHING HEROES" in root_view
    assert "No replacement ZIP mapping is listed for this original skin." in view
    assert "forSkin(" not in view
    assert "ios/Resources/Catalog" in project and "ios/Sources" in project
    validator = (ROOT / "scripts/validate_rein_skins_3_catalog.py").read_text()
    build = (ROOT / "codemagic.yaml").read_text()
    assert 'BUNDLED_MANIFEST = CATALOG_DIR / "rein_skins_3_verified_archives.json"' in validator
    assert 'BUNDLED_CATALOG = CATALOG_DIR / "rein_nutcracker_catalog.json"' in validator
    assert "BUNDLED_CATALOG.write_text(" in validator
    assert "validate_rein_skins_3_catalog.py" in build
    assert 'forResource: "rein_skins_3_verified_archives", withExtension: "json"' in view
    assert "REINNIXCustomizationView(effectsOnly: true)" in app
    print(f"REIN SKINS 3 PASSED: {len(heroes)} heroes, {skin_count} skins, {mappings} mappings, {len(archives)} archive URLs; bundled verification manifest wired.")


if __name__ == "__main__":
    main()
