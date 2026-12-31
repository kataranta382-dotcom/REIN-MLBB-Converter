#!/usr/bin/env python3
"""Regression checks for the original NutCracker mapping database and artwork."""
from __future__ import annotations

import json
import zlib
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CAT = ROOT / "ios" / "Resources" / "Catalog"


def main() -> None:
    parts = [CAT / f"rein_skins_3_catalog_part_{i:02d}.bin" for i in range(1, 11)]
    assert all(path.is_file() for path in parts), "NutCracker archived catalog chunks are missing"
    root = json.loads(zlib.decompress(b"".join(path.read_bytes() for path in parts)).decode("utf-8"))
    heroes = root["heroes"]
    assert len(heroes) == 130
    assert sum(len(hero["skins"]) for hero in heroes) == 1170

    archives: set[str] = set()
    mapping_count = 0
    for hero in heroes:
        keys = {(skin["skinId"], skin["category"]) for skin in hero["skins"]}
        assert len(keys) == len(hero["skins"])
        for skin in hero["skins"]:
            assert skin["skinId"] > 0 and skin["name"].strip()
            for raw in [
                skin.get("backupArchive", ""),
                *[upgrade.get("archive", "") for upgrade in skin.get("upgrades", [])],
            ]:
                if not raw:
                    continue
                parsed = urlparse(raw)
                assert parsed.scheme == "https"
                assert parsed.hostname in {"github.com", "raw.githubusercontent.com", "codeload.github.com"}
                assert parsed.path.lower().endswith(".zip")
                archives.add(raw)
            for upgrade in skin.get("upgrades", []):
                mapping_count += 1
                assert (upgrade["targetSkinId"], upgrade["targetCategory"]) in keys
    assert mapping_count == 2093, mapping_count
    assert len(archives) == 2200, len(archives)

    # This is the exact case reported by the user and shown in the old working UI.
    ling = next(hero for hero in heroes if hero["heroId"] == 84)
    night_shade = next(skin for skin in ling["skins"] if skin["skinId"] == 1844 and skin["name"] == "Night Shade")
    assert len(night_shade["upgrades"]) == 3, len(night_shade["upgrades"])
    assert night_shade["portrait"].startswith("https://")
    skin_keys = {(skin["skinId"], skin["category"]): skin for skin in ling["skins"]}
    target_skins = [
        skin_keys[(upgrade["targetSkinId"], upgrade["targetCategory"])]
        for upgrade in night_shade["upgrades"]
    ]
    assert len({(skin["skinId"], skin["category"]) for skin in target_skins}) == 3
    assert all(skin["portrait"].startswith("https://") for skin in target_skins)

    # The former app merges the archived mappings with the explicit REIN
    # original-skin -> replacement ZIP catalog. For Ling Night Shade this
    # contributes three additional replacement archives, for six total.
    upgrade_catalog = json.loads((CAT / "skin_upgrades.json").read_text(encoding="utf-8"))
    night_group = next(
        group for group in upgrade_catalog["skin_upgrades"]
        if group["hero"] == "Ling" and group["base_name"] == "Night Shade"
    )
    overlay_targets = [
        target for target in night_group.get("targets", [])
        if target.get("enabled", True) and target.get("type") == "upgrade"
        and target.get("script")
    ]
    assert len(overlay_targets) == 3, len(overlay_targets)

    def normalize(value: str) -> str:
        return "".join(char for char in value.lower() if char.isalnum())

    merged = {
        (upgrade["targetSkinId"], upgrade["targetCategory"], upgrade["archive"].lower())
        for upgrade in night_shade["upgrades"]
    }
    synthetic_category = 0
    overlay_artwork = []
    for target in overlay_targets:
        match = next(
            (skin for skin in ling["skins"] if normalize(skin["name"]) == normalize(target["name"])),
            None,
        )
        if match is None:
            target_id, target_category = 0, 20_000 + synthetic_category
            synthetic_category += 1
        else:
            target_id, target_category = match["skinId"], match["category"]
        merged.add((target_id, target_category, target["script"].lower()))
        overlay_artwork.append(target["image"])
    assert len(merged) == 6, len(merged)
    assert all(url.startswith("https://") for url in overlay_artwork)

    supplemental = json.loads((CAT / "rein_nutcracker_supplemental_heroes.json").read_text(encoding="utf-8"))
    supplemental_ids = [hero["heroId"] for hero in supplemental["heroes"]]
    assert set(supplemental_ids) == {130, 132, 133, 134}
    assert 131 in {hero["heroId"] for hero in heroes}
    assert len({hero["heroId"] for hero in heroes} | set(supplemental_ids)) == 134

    current_catalog = json.loads((CAT / "nutcracker_catalog.json").read_text(encoding="utf-8"))
    assert current_catalog["hero_count"] == 134 and len(current_catalog["entries"]) == 1756

    view = (ROOT / "ios" / "Sources" / "REINNutcrackerSkinsView.swift").read_text(encoding="utf-8")
    app = (ROOT / "ios" / "Sources" / "REINConverterApp.swift").read_text(encoding="utf-8")
    assert "REINSkins3Slots.forOriginal(skin, hero: hero)" in view
    assert "$0.skinId == upgrade.targetSkinId && $0.category == upgrade.targetCategory" in view
    assert "target?.portrait" in view
    assert "loadArchivedCatalog()" in view
    assert "REINNutcrackerSkinsView()" in app
    assert "forNutcrackerHeroID" in (ROOT / "ios" / "Sources" / "REINDefaultSkinIDDetector.swift").read_text(encoding="utf-8")

    print(json.dumps({
        "status": "passed",
        "base_heroes": len(heroes),
        "supplemental_heroes": len(supplemental_ids),
        "archived_skins": sum(len(hero["skins"]) for hero in heroes),
        "archived_replacement_mappings": mapping_count,
        "unique_archives": len(archives),
        "ling_night_shade_replacements": len(merged),
        "ling_night_shade_target_artwork": sum(bool(skin["portrait"]) for skin in target_skins),
    }, indent=2))


if __name__ == "__main__":
    main()
