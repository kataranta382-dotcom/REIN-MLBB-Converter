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

    # Four newest heroes were absent from the archived NutCracker 1.8.2 roster.
    supplemental = json.loads((CAT / "rein_nutcracker_supplemental_heroes.json").read_text())
    supplemental_ids = [hero["heroId"] for hero in supplemental["heroes"]]
    supplemental_by_id = {hero["heroId"]: hero for hero in supplemental["heroes"]}
    assert len(supplemental_ids) == 4 and len(set(supplemental_ids)) == 4
    assert set(supplemental_by_id) == {130, 132, 133, 134}
    assert 131 in seen, "Sora (hero ID 131) must remain in the archived roster"
    assert len(seen | set(supplemental_by_id)) == 134, "NutCracker must resolve exactly 134 distinct heroes"
    assert any(skin["skinId"] == 1301 and skin["name"] == "Sovereign of Dark's End"
               for skin in supplemental_by_id[130]["skins"])
    assert any(skin["skinId"] == 1321 and skin["name"] == "Soul Photographer"
               for skin in supplemental_by_id[132]["skins"])
    assert any(skin["skinId"] == 1331 and skin["name"] == "Fallen Scarlet"
               for skin in supplemental_by_id[133]["skins"])
    assert supplemental_by_id[134]["skins"] == []

    # The overlay catalog contains explicit replacement mappings, not arbitrary skin downloads.
    upgrade_catalog = json.loads((CAT / "skin_upgrades.json").read_text())
    assert len(upgrade_catalog["skin_upgrades"]) == 369
    overlay_links = [
        target["script"]
        for group in upgrade_catalog["skin_upgrades"] if group.get("enabled", True)
        for target in group.get("targets", [])
        if target.get("enabled", True) and target.get("type") == "upgrade" and target.get("script")
    ]
    assert len(overlay_links) == 683
    assert all(urlparse(url).scheme == "https" and urlparse(url).path.lower().endswith(".zip")
               for url in overlay_links)

    # Read app sources before the merger assertions below.
    app = (ROOT / "ios/Sources/REINConverterApp.swift").read_text()
    nav = (ROOT / "ios/Sources/REINJuanchoExperienceViews.swift").read_text()
    view = (ROOT / "ios/Sources/REINNutcrackerSkinsView.swift").read_text()
    project = (ROOT / "project.yml").read_text()
    detector = (ROOT / "ios/Sources/REINDefaultSkinIDDetector.swift").read_text()

    skin_library = json.loads((CAT / "skins.json").read_text())
    assert len(skin_library["heroes"]) == 131
    library_script_count = sum(
        1 for hero in skin_library["heroes"] for skin in hero.get("skins", [])
        if skin.get("enabled", True) and skin.get("script")
    )
    assert library_script_count == 899
    assert "REINSkins3CatalogMerger.mergingSkinLibrary" in view
    assert 'loadCatalogResource("skins")' in view

    # NutCracker custom skin catalog: every custom parent and target is retained;
    # only targets with direct HTTPS ZIP links are downloadable.
    custom = json.loads((CAT / "custom.json").read_text())
    assert len(custom) == 65
    custom_targets = [target for entry in custom for target in entry.get("targets", [])]
    assert len(custom_targets) == 142
    custom_zip_targets = [
        target for target in custom_targets
        if target.get("enabled", True) and target.get("script")
        and urlparse(target["script"]).scheme == "https"
        and urlparse(target["script"]).hostname in {"github.com", "raw.githubusercontent.com", "codeload.github.com"}
        and urlparse(target["script"]).path.lower().endswith(".zip")
    ]
    assert len(custom_zip_targets) == 141
    assert "REINSkins3CatalogMerger.mergingCustomSkins" in view
    assert 'loadCatalogResource("custom")' in view
    assert 'type: "Custom"' in view
    assert '$0.archive.caseInsensitiveCompare(archive) == .orderedSame' in view
    assert 'case "popolkupa": return "Popol and Kupa"' in view
    assert 'case "xborg": return "X.Borg"' in view

    suggested = json.loads((CAT / "missnapokita_hero_suggested.json").read_text())
    assert len(suggested) == 8
    unreleased = json.loads((CAT / "unreleased.json").read_text())
    assert len(unreleased["items"]) == 11
    selena_aspirant = [
        item for item in unreleased["items"]
        if item.get("hero") == "Selena" and item.get("name") == "Silverbolt Raiko"
    ]
    assert len(selena_aspirant) == 1
    assert selena_aspirant[0].get("enabled") is True
    assert urlparse(selena_aspirant[0].get("script", "")).path.lower().endswith(".zip")
    assert urlparse(selena_aspirant[0].get("image", "")).scheme == "https"
    obsidia_aspirant = [
        item for item in unreleased["items"]
        if item.get("hero") == "Obsidia" and item.get("name") == "Imperatrix Arashi"
    ]
    assert len(obsidia_aspirant) == 1
    assert obsidia_aspirant[0].get("enabled") is True
    assert urlparse(obsidia_aspirant[0].get("script", "")).path.lower().endswith(".zip")
    assert urlparse(obsidia_aspirant[0].get("image", "")).scheme == "https"

    obsidia = next(hero for hero in skin_library["heroes"] if hero["name"].lower() == "obsidia")
    obsidia_skins = {skin.get("skin_name", "").lower() for skin in obsidia["skins"] if skin.get("enabled", True)}
    assert {"backup", "impeatrix arashi", "magitech wraith"}.issubset(obsidia_skins)

    assert 'case "NutCracker":' in app and "REINNutcrackerSkinsView()" in app
    assert 'case "REIN Skins 3":' not in app
    assert '.init(title: "NutCracker", route: "NutCracker"' in nav
    assert 'REINProtectedCatalogStore.shared.data(named: "rein_nutcracker_catalog")' in view
    assert 'REINProtectedCatalogStore.shared.data(named: "rein_skins_3_verified_archives")' in view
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
    assert "REINSkins3CatalogMerger.mergingUpgradeGroups" in view
    assert "REINSkins3CatalogMerger.mergingSuggestions" in view
    assert 'loadCatalogResource("skin_upgrades")' in view
    assert 'REINProtectedCatalogStore.shared.data(named: "missnapokita_hero_suggested")' in view
    assert 'loadCatalogResource("unreleased")' in view
    assert "target.type?.lowercased() == \"upgrade\"" in view
    assert 'return "Imperatrix Arashi"' in view
    assert '"obsidia|sovereignofdarksend": 1301' in detector
    assert '"sora|shiftingcloud": 1311' in detector
    assert '"marcel|soulphotographer": 1321' in detector
    assert '"hirara|fallenscarlet": 1331' in detector
    assert 'if heroID == 134 { return "Dori" }' in detector
    assert "skinID(from: group.baseImage)" in view
    assert "$0.skinId > 0 && normalize($0.name) == normalizedBase" in view
    assert 'REINDefaultSkinIDDetector.heroName(forNutcrackerHeroID: hero.heroId)' in view
    assert 'value / 10 == heroID, value % 10 == 1' in (ROOT / "ios/Sources/REINDefaultSkinIDDetector.swift").read_text()
    assert 'Text("\\(hero.skins.filter { $0.skinId > 0 }.count) SKINS")' in view
    assert "hero.skins.filter { $0.skinId > 0 }.sorted" in view
    assert "HERO ID" not in view
    assert 'String(h.heroId).contains(q)' not in view
    assert 'if let id = hero.gameHeroID.flatMap(Int.init) { names[id] = hero.name }' in view
    assert "ZIP LINKS" in view
    assert "ZIP LINK FOUND • HTTP RESPONSE AND ZIP SIGNATURE CHECKED ON DOWNLOAD" in view
    assert "guard REINSkins3Slots.archiveURL(slot.url.absoluteString) != nil" in view
    assert ".disabled(!isVerified(selectedReplacement)" not in view
    assert ".disabled(!isVerified(backupSlot)" not in view
    assert "private var skinTypes: [String]" in view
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
    assert "ios/Sources" in project
    assert "Catalog JSON, compressed NutCracker indexes, and NIX Vault metadata" in project
    assert "- path: ios/Resources/Catalog" not in project, "catalog resource directory must not be a bundled XcodeGen input"
    assert 'path: ios/Resources/Document.unity3d' in project
    assert 'path: ios/Resources/Catalog\n' not in project
    validator = (ROOT / "scripts/validate_rein_skins_3_catalog.py").read_text()
    build = (ROOT / "codemagic.yaml").read_text()
    assert 'BUNDLED_MANIFEST = CATALOG_DIR / "rein_skins_3_verified_archives.json"' in validator
    assert 'BUNDLED_CATALOG = CATALOG_DIR / "rein_nutcracker_catalog.json"' in validator
    assert "BUNDLED_CATALOG.write_text(" in validator
    assert "validate_rein_skins_3_catalog.py" in build
    assert 'data(named: "rein_skins_3_verified_archives")' in view
    assert "REINNIXCustomizationView(effectsOnly: true)" in app
    print(f"REIN SKINS 3 PASSED: {len(heroes)} NutCracker heroes + 4 supplemental heroes, {skin_count} archived skins, {mappings} archived mappings, 683 active overlay ZIP links; protected verification manifest wired.")


if __name__ == "__main__":
    main()
