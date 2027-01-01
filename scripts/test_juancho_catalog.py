from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Resources/Catalog"


def read_json(name: str):
    return json.loads((CATALOG / name).read_text(encoding="utf-8"))


def valid_https(value: object) -> bool:
    if not isinstance(value, str) or not value.strip():
        return False
    parsed = urlparse(value.strip())
    return parsed.scheme == "https" and bool(parsed.netloc)


def direct_zip(value: object) -> bool:
    if not valid_https(value):
        return False
    parsed = urlparse(str(value).strip())
    return Path(parsed.path).suffix.lower() == ".zip"


def verify_rows(label: str, rows: list[dict], expected: int, minimum_zips: int) -> dict:
    assert len(rows) == expected, f"{label}: expected {expected} rows, got {len(rows)}"
    missing_hero = [i for i, row in enumerate(rows) if not str(row.get("hero") or "").strip()]
    missing_image = [i for i, row in enumerate(rows) if not valid_https(row.get("image"))]
    zip_count = sum(1 for row in rows if direct_zip(row.get("script")))
    assert not missing_hero, f"{label}: rows missing a hero mapping: {missing_hero[:8]}"
    assert not missing_image, f"{label}: rows missing valid HTTPS artwork: {missing_image[:8]}"
    assert zip_count >= minimum_zips, f"{label}: expected at least {minimum_zips} direct ZIP links, got {zip_count}"
    return {"rows": len(rows), "images": len(rows) - len(missing_image), "direct_zips": zip_count}


def main() -> None:
    manifest = read_json("juancho_masterkit_manifest.json")
    assert manifest.get("source_repository") == "https://github.com/missnapokita/masterkiter"

    skins_root = read_json("skins.json")
    heroes = skins_root.get("heroes", [])
    assert len(heroes) == 134, f"Expected 134 Juancho heroes, got {len(heroes)}"

    hero_names = read_json("missnapokita_masterkit_hero_names.json").get("heroes", [])
    indexed_names = {str(hero.get("name", "")).strip() for hero in heroes}
    assert len(hero_names) == 134
    assert indexed_names == set(hero_names), "The hero-name index and Juancho skins catalogue differ."
    assert {"Dori", "Marcel", "Hirara", "Obsidia", "Sora"}.issubset(indexed_names)

    regular_rows = []
    hero_portraits = {}
    for hero in heroes:
        hero_name = str(hero.get("name") or "").strip()
        skins = hero.get("skins", [])
        assert hero_name and skins, f"Juancho hero has no skin rows: {hero_name!r}"
        images = [skin.get("image") for skin in skins if valid_https(skin.get("image"))]
        assert images, f"Juancho hero has no artwork URL: {hero_name}"
        hero_portraits[hero_name] = images[0]
        for skin in skins:
            regular_rows.append({
                "hero": hero_name,
                "image": skin.get("image"),
                "script": skin.get("script"),
                "skin": skin.get("skin_name") or skin.get("name"),
            })

    regular = verify_rows("regular skins", regular_rows, 903, 898)

    upgrades_root = read_json("skin_upgrades.json")
    groups = upgrades_root.get("skin_upgrades", [])
    assert len(groups) == 369, f"Expected 369 Juancho upgrade groups, got {len(groups)}"
    upgrade_rows = []
    for group in groups:
        for target in group.get("targets", []):
            upgrade_rows.append({
                "hero": group.get("hero"),
                "image": target.get("image") or group.get("base_image"),
                "script": target.get("script"),
                "skin": target.get("name") or target.get("id"),
            })
    upgrades = verify_rows("skin upgrades", upgrade_rows, 1234, 990)

    def grouped_rows(filename: str, expected_groups: int, expected_rows: int) -> list[dict]:
        groups = read_json(filename)
        assert len(groups) == expected_groups, f"{filename}: expected {expected_groups} groups, got {len(groups)}"
        rows = []
        for group in groups:
            hero = group.get("hero_name") or group.get("hero") or group.get("name")
            rows.append({
                "hero": hero,
                "image": group.get("image"),
                "script": group.get("script"),
                "skin": group.get("skin_name") or group.get("name") or "Backup",
            })
            for target in group.get("targets", []):
                rows.append({
                    "hero": target.get("hero_name") or hero,
                    "image": target.get("image") or group.get("image"),
                    "script": target.get("script"),
                    "skin": target.get("skin_name") or target.get("name") or target.get("id"),
                })
        assert len(rows) == expected_rows, f"{filename}: expected {expected_rows} rows, got {len(rows)}"
        return rows

    custom = verify_rows(
        "custom/backup skins",
        grouped_rows("juancho_masterkit_custom.json", 65, 207),
        207,
        170,
    )
    meme = verify_rows(
        "meme skins",
        grouped_rows("juancho_masterkit_meme.json", 6, 36),
        36,
        30,
    )

    suggested_rows = read_json("juancho_masterkit_suggested.json")
    suggested = verify_rows(
        "suggested skins",
        [
            {
                "hero": item.get("hero_name") or item.get("hero_id"),
                "image": item.get("image"),
                "script": item.get("script"),
                "skin": item.get("skin_name"),
            }
            for item in suggested_rows
        ],
        7,
        7,
    )

    radiant_rows = read_json("missnapokita_masterkit.json")["sources"]["masterkiter/radiantkits.json"]["data"]
    radiant = verify_rows(
        "Radiant Kits",
        [
            {
                "hero": item.get("upgradable_skin") or "Radiant Kits",
                "image": item.get("image"),
                "script": item.get("script"),
                "skin": item.get("name"),
            }
            for item in radiant_rows
        ],
        9,
        9,
    )

    total_rows = sum(section["rows"] for section in [regular, upgrades, custom, meme, suggested, radiant])
    total_images = sum(section["images"] for section in [regular, upgrades, custom, meme, suggested, radiant])
    total_zips = sum(section["direct_zips"] for section in [regular, upgrades, custom, meme, suggested, radiant])
    assert total_rows == 2396, f"Unexpected Juancho catalogue row total: {total_rows}"
    assert total_images == total_rows, "At least one Juancho skin/package row has no HTTPS artwork URL."

    print(
        "JUANCHO CATALOGUE PASSED: "
        f"{len(heroes)} heroes with portraits; "
        f"{total_rows} hero-mapped skin/package rows; "
        f"{total_images} artwork URLs; {total_zips} direct ZIP links. "
        f"Sections: regular={regular}, upgrades={upgrades}, custom={custom}, "
        f"meme={meme}, suggested={suggested}, radiant={radiant}"
    )


if __name__ == "__main__":
    main()
