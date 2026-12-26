#!/usr/bin/env python3
"""Validate the NutCracker catalog and REIN Skins 3 UI/slot wiring."""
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
    assert 'case "REIN Skins 3":' in app and "REINNutcrackerSkinsView()" in app
    assert '.init(title: "Skins 3", route: "REIN Skins 3"' in nav
    assert 'rein_skins_3_catalog_part_%02d' in view
    assert "REINSkinZIPPreflight.inspect(at:" in view
    assert "ios/Resources/Catalog" in project and "ios/Sources" in project
    print(f"REIN SKINS 3 PASSED: {len(heroes)} heroes, {skin_count} skins, {mappings} mappings, {len(archives)} archive URLs; UI checks passed.")


if __name__ == "__main__":
    main()
