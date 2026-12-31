#!/usr/bin/env python3
"""Validate the bundled 134-hero NutCracker catalogue and special packages."""
from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios" / "Resources" / "Catalog" / "nutcracker_catalog.json"
MASTERKIT_HERO_NAMES = ROOT / "ios" / "Resources" / "Catalog" / "missnapokita_masterkit_hero_names.json"
SKIN_CATALOG = ROOT / "ios" / "Resources" / "Catalog" / "skins.json"


def main() -> None:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    heroes = catalog["heroes"]
    roster = [hero["name"] for hero in heroes]
    masterkit_roster = json.loads(MASTERKIT_HERO_NAMES.read_text(encoding="utf-8"))["heroes"]
    assert len(masterkit_roster) == 131 and "Khalea" in masterkit_roster, (
        "The historical MasterKit catalog must remain at 131 names and keep the source spelling Khalea."
    )
    entries = catalog["entries"]

    assert len(roster) == 134, f"Expected 134 NutCracker hero names, got {len(roster)}"
    assert len(set(name.casefold() for name in roster)) == 134, "Hero names must be unique."
    assert catalog["hero_count"] == 134
    assert len(heroes) == 134
    assert catalog["package_count"] == len(entries) == 1756

    hero_names = set(roster)
    assert all(entry["hero"] in hero_names for entry in entries)
    for entry in entries:
        assert entry["from_skin"].strip()
        assert entry["replacement_skin"].strip()
        assert entry["file_name"].lower().endswith(".zip")
        parsed = urlparse(entry["url"])
        assert parsed.scheme == "https" and parsed.netloc
        assert parsed.path.lower().endswith(".zip")
        allowed_host = parsed.hostname == "raw.githubusercontent.com" or (
            parsed.hostname == "github.com"
            and parsed.path.startswith("/Mr-Nutcracker/ntx/releases/download/")
        )
        assert allowed_host, f"Unexpected NutCracker download host/path: {entry['url']}"

    package_counts = {
        hero["name"]: sum(entry["hero"] == hero["name"] for entry in entries)
        for hero in heroes
    }
    assert all(hero["package_count"] == package_counts[hero["name"]] for hero in heroes)
    assert sum(count > 0 for count in package_counts.values()) == 128

    expected_missing = {"Chip", "Diggie", "Dori", "Hirara", "Marcel", "Natalia"}
    assert {name for name, count in package_counts.items() if count == 0} == expected_missing

    # Ling's Night Shade is tagged Dragon Tamer. The Hero catalog maps that
    # collection tag to Epic, which must expose all six Epic Slot packages.
    skins_catalog = json.loads(SKIN_CATALOG.read_text(encoding="utf-8"))
    ling_record = next(hero for hero in skins_catalog["heroes"] if hero["name"] == "Ling")
    night_shade = next(skin for skin in ling_record["skins"] if skin.get("skin_name") == "Night Shade")
    tag_ids = {tag.get("id") for tag in night_shade.get("tags", [])}
    assert "dragon_tamer" in tag_ids
    ling_epic_slot = [
        item for item in entries
        if item["hero"] == "Ling" and item["base_slot"] == "Epic"
    ]
    assert len(ling_epic_slot) == 6, "Ling Night Shade must expose all six Dragon Tamer/Epic-slot choices."
    assert "Dragon Tamer Backup" in {item["replacement_skin"] for item in ling_epic_slot}

    alpha = [
        item for item in entries
        if item["hero"] == "Alpha"
        and item["from_skin"] == "Blade of Enmity"
        and item["replacement_skin"] == "Revenant of Roses"
    ]
    assert alpha, "Alpha's Blade of Enmity -> Revenant of Roses mapping must be retained."

    selena_aspirant = [item for item in entries if item["hero"] == "Selena" and "Aspirant" in item["replacement_skin"]]
    assert len(selena_aspirant) == 3, "Selena Aspirant must include Basic, Default and S.T.U.N. replacement ZIPs."

    bruno_collector = [item for item in entries if item["hero"] == "Bruno" and "Collector" in item["replacement_skin"]]
    assert len(bruno_collector) == 1 and bruno_collector[0].get("unfinished") is True

    obsidia_aspirant = [item for item in entries if item["hero"] == "Obsidia" and "Aspirant" in item["replacement_skin"]]
    assert len(obsidia_aspirant) == 1

    print(json.dumps({
        "status": "passed",
        "hero_count": len(heroes),
        "package_count": len(entries),
        "heroes_with_packages": sum(count > 0 for count in package_counts.values()),
        "heroes_without_source_package": sorted(expected_missing),
        "selena_aspirant_variants": len(selena_aspirant),
        "bruno_collector_unfinished": True,
        "obsidia_aspirant": True,
    }, indent=2))


if __name__ == "__main__":
    main()
