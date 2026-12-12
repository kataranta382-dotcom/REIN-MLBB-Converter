from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Resources/Catalog"
PACKAGES = json.loads((CATALOG / "tin0521_packages.json").read_text(encoding="utf-8"))
ASSETS = json.loads((CATALOG / "tin0521_assets.json").read_text(encoding="utf-8"))
MANIFEST = json.loads((CATALOG / "tin0521_source_manifest.json").read_text(encoding="utf-8"))
HERO_INDEX = json.loads((CATALOG / "missnapokita_masterkit_hero_names.json").read_text(encoding="utf-8"))

def _artwork_key(value: str) -> str:
    return "".join(ch.lower() for ch in value if ch.isalnum())


def has_named_artwork_match(hero: str, skin: str, assets: list[dict]) -> bool:
    hero_key = _artwork_key(hero)
    skin_key = _artwork_key(skin)
    hero_aliases = {hero_key}
    if hero_key == "cecilion":
        hero_aliases.add("cecillion")
    if hero_key == "yisunshin":
        hero_aliases.add("yss")

    skin_aliases = {skin_key}
    if skin_key in {"vessel", "vessels", "soulvessel", "soulvessels"}:
        skin_aliases.update({"vessel", "vessels", "soul"})
    elif skin_key in {"eternal", "ethernal"}:
        skin_aliases.update({"eternal", "ethernal"})
    elif skin_key in {"valen", "valentine", "valentines"}:
        skin_aliases.update({"valen", "valentine", "valentines"})
    elif skin_key in {"spongebob", "sponge"}:
        skin_aliases.update({"sponge", "spongebob"})
    elif skin_key in {"star", "stars"}:
        skin_aliases.update({"star", "stars"})

    for item in assets:
        if item.get("kind") != "skin-artwork":
            continue
        stem = Path(item["fileName"]).stem
        filename_key = _artwork_key(stem)
        if any(alias in filename_key for alias in hero_aliases) and any(
            alias in filename_key for alias in skin_aliases
        ):
            return True
    return False


def validate_source_record(item: dict, *, package: bool) -> None:
    assert item.get("source", "").startswith("tin0521/"), item
    assert item.get("repo") == item["source"].split("/", 1)[1], item
    assert item.get("fileName") == Path(item["path"]).name, item
    assert item.get("id") == f"{item['source']}:{item['path']}", item

    parsed = urlparse(item.get("url", ""))
    assert parsed.scheme == "https", item
    assert parsed.netloc == "raw.githubusercontent.com", item
    path_parts = parsed.path.strip("/").split("/")
    assert path_parts[:2] == ["tin0521", item["repo"]], item
    upstream_path = unquote("/".join(path_parts[3:]))
    assert upstream_path == item["path"], item

    if package:
        assert item.get("kind") == "skin-package", item
        assert item["fileName"].lower().endswith(".zip"), item
        assert item.get("size", 0) > 0, item
        assert item.get("hero") is None or isinstance(item.get("hero"), str), item
        image = item.get("imageURL")
        if image:
            image_parts = urlparse(image)
            assert image_parts.scheme == "https" and image_parts.netloc, item
            image_path = image_parts.path.lower()
            assert "-portrait." not in image_path, item
            assert "default_image" not in image_path and "default-image" not in image_path, item
    else:
        kind = item.get("kind")
        assert kind in {"skin-artwork", "map-artwork", "emote-artwork",
                        "recall-artwork", "trail-artwork",
                        "elimination-artwork", "marksman-artwork",
                        "spawn-artwork", "metadata"}, item
        suffix = Path(item["fileName"]).suffix.lower()
        if kind == "metadata":
            assert suffix == ".json", item
        else:
            assert suffix in {".png", ".jpg", ".jpeg", ".webp"}, item

def main() -> None:
    assert PACKAGES.get("schema_version") == 1
    assert ASSETS.get("schema_version") == 1
    assert MANIFEST.get("schema_version") == 1
    hero_names = HERO_INDEX.get("heroes", [])
    hero_keys = { "".join(ch.lower() for ch in name if ch.isalnum()) for name in hero_names }
    assert len(hero_names) >= 100

    package_rows = PACKAGES.get("entries", [])
    asset_rows = ASSETS.get("entries", [])
    sources = MANIFEST.get("repositories", [])

    assert MANIFEST.get("repo_count") == 38
    assert len(sources) == 38
    assert len({row["source"] for row in sources}) == 38
    assert len(package_rows) == 3191
    assert len(asset_rows) == 1390
    assert MANIFEST.get("package_count") == len(package_rows)
    assert MANIFEST.get("asset_count") == len(asset_rows)

    package_ids = set()
    package_urls = set()
    for item in package_rows:
        validate_source_record(item, package=True)
        assert item["id"] not in package_ids, item["id"]
        assert item["url"].lower() not in package_urls, item["url"]
        package_ids.add(item["id"])
        package_urls.add(item["url"].lower())

    # These ten filenames encode a source slot followed by an exact target
    # label; the split below is backed by the package filename + catalog label,
    # not a guessed Default or hero-only fallback.
    source_slot_examples = {
        "badang_zodiac_sagittarious.zip": ("Zodiac", "Sagittarious"),
        "lunox_zodiac_legend.zip": ("Zodiac", "Legend"),
        "selena_zodiac_thunder.zip": ("Zodiac", "Thunder"),
        "erithel_zodiac_ducati.zip": ("Zodiac", "Ducati"),
        "lancelot_zodiac_backup.zip": ("Zodiac", "Backup"),
        "lancelot_zodiac_swordmaster.zip": ("Zodiac", "Swordmaster"),
        "clint_season_soul.zip": ("Season", "Soul"),
        "fanny_season_legend.zip": ("Season", "Legend"),
        "lancelot_zodiac_valen.zip": ("Zodiac", "Valen"),
        "yss_season_coll.zip": ("Season", "Coll"),
    }
    package_by_filename = {row["fileName"]: row for row in package_rows}
    for filename, expected_pair in source_slot_examples.items():
        item = package_by_filename[filename]
        assert (item.get("fromSkin"), item["skin"]) == expected_pair, filename

    asset_ids = set()
    for item in asset_rows:
        validate_source_record(item, package=False)
        assert item["id"] not in asset_ids, item["id"]
        asset_ids.add(item["id"])

    source_names = {row["source"] for row in sources}
    assert {row["source"] for row in package_rows} <= source_names
    assert {row["source"] for row in asset_rows} <= source_names

    by_source = {row["name"]: row for row in sources}
    assert by_source["january"]["empty"] is True
    assert by_source["map"]["packageCount"] == 0
    assert by_source["emote"]["packageCount"] == 0
    assert by_source["recallimg"]["packageCount"] == 0
    assert by_source["elimination"]["packageCount"] == 0
    assert by_source["server"]["metadataCount"] == 1
    assert by_source["update"]["metadataCount"] == 4
    assert by_source["link"]["metadataCount"] == 1

    mapped_heroes = sum(bool(row.get("hero")) for row in package_rows)
    assert mapped_heroes >= 3100, f"Too few hero names mapped: {mapped_heroes}"
    masterkit = json.loads((CATALOG / "missnapokita_masterkit.json").read_text(encoding="utf-8"))
    masterkit_heroes = masterkit["sources"]["masterkiter/skins.json"]["data"]["heroes"]
    masterkit_by_id = {
        skin["id"]: (hero["name"], skin)
        for hero in masterkit_heroes
        for skin in hero.get("skins", [])
        if skin.get("id")
    }
    catalogue_metadata = [row for row in package_rows if row.get("catalogRef")]
    catalogue_artwork = [row for row in package_rows if row.get("imageURL")]
    assert len(catalogue_metadata) == MANIFEST["readiness"]["masterkit_skin_metadata_matches"]
    assert len(catalogue_artwork) == MANIFEST["readiness"]["exact_source_artwork_matches"]
    assert all(row.get("artworkMatchMethod") for row in catalogue_artwork)
    for row in catalogue_metadata:
        assert row["catalogRef"] in masterkit_by_id, row
        metadata_hero, metadata_skin = masterkit_by_id[row["catalogRef"]]
        assert metadata_hero == row["hero"], row
        assert (metadata_skin.get("skin_name") or "") == row.get("catalogSkinName", ""), row
        assert row.get("catalogMatchMethod") in {"exact_skin_name", "exact_skin_tag"}, row

    EXPECTED_TIN0521_SPECIAL_MAPPINGS = {
        "basic_basic_street.zip": ("Ling", "Street Punk", "ling_006"),
        "linh_basic_street.zip": ("Ling", "Street Punk", "ling_006"),
        "exorcist.zip": ("Yu Zhong", "Exorcist Yu Zhong", "yu_zhong_004"),
        "gon.zip": ("Dyrroth", "Gon", "dyrroth_006"),
        "hisoka.zip": ("Cecilion", "Hisoka", "cecilion_007"),
        "killua.zip": ("Harith", "Killua", "harith_005"),
        "kurapika.zip": ("Julian", "Kurapika of Kurta", "julian_005"),
    }
    for filename, expected in EXPECTED_TIN0521_SPECIAL_MAPPINGS.items():
        row = package_by_filename[filename]
        assert (row["hero"], row["skin"], row.get("catalogRef")) == expected, filename
        assert row.get("heroMappingEvidence"), filename
        image = row.get("imageURL")
        if image:
            assert image.startswith("https://"), filename
            image_path = urlparse(image).path.lower()
            assert "-portrait." not in image_path, filename
            assert "default_image" not in image_path and "default-image" not in image_path, filename

    valid_artwork = [
        row for row in package_rows
        if row.get("imageURL") and row["imageURL"].startswith("https://")
        and "-portrait." not in urlparse(row["imageURL"]).path.lower()
        and "default_image" not in urlparse(row["imageURL"]).path.lower()
        and "default-image" not in urlparse(row["imageURL"]).path.lower()
    ]
    assert MANIFEST["readiness"]["hero_mapped_packages"] == len(package_rows)
    assert MANIFEST["readiness"]["unresolved_hero_packages"] == 0
    assert len(catalogue_metadata) == MANIFEST["readiness"]["masterkit_skin_metadata_matches"]
    assert len(valid_artwork) == MANIFEST["readiness"]["exact_source_artwork_matches"]
    assert MANIFEST["readiness"]["metadata_unmatched_packages"] == len(package_rows) - len(catalogue_metadata)
    assert MANIFEST["readiness"]["artwork_unmatched_packages"] == len(package_rows) - len(valid_artwork)
    assert MANIFEST["readiness"]["masterkit_skin_metadata_matches"] > 0
    assert MANIFEST["readiness"]["exact_source_artwork_matches"] > 0

    unknown_hero_names = sorted({
        row["hero"] for row in package_rows
        if row.get("hero") and "".join(ch.lower() for ch in row["hero"] if ch.isalnum()) not in hero_keys
    })
    assert not unknown_hero_names, f"Mapped package heroes missing from masterkit index: {unknown_hero_names}"

    source_catalog = (
        ROOT / "ios/Sources/REINMissnapokitaRepositoryCatalog.swift"
    ).read_text(encoding="utf-8")
    assert 'forResource: "tin0521_packages"' in source_catalog
    assert 'forResource: "tin0521_assets"' in source_catalog
    assert "tin0521ArtworkURL(for: hero, skin: rawSkin, assets: tinArtworkRows)" in source_catalog
    assert 'forResource: "missnapokita_repository_packages"' in source_catalog

    # Named artwork must be available for deterministic hero/skin matching.
    # Timestamp-only artwork intentionally remains unassigned.
    asset_filenames = {row["fileName"].casefold() for row in asset_rows}
    expected_named_art = {
        "benedetta_vessels.png",
        "clint_vessels.png",
        "fredrinn_stars.png",
        "lancelot valentine.jpg",
    }
    assert expected_named_art <= asset_filenames
    artwork_examples = [
        ("Benedetta", "SoulVessel"),
        ("Cecilion", "SoulVessel"),
        ("Cyclops", "Spongebob"),
        ("Floryn", "Eternal"),
        ("Lancelot", "Valen"),
        ("Layla", "Legend"),
        ("Nolan", "Epic"),
    ]
    for hero, skin in artwork_examples:
        assert has_named_artwork_match(hero, skin, asset_rows), (hero, skin)
    assert not has_named_artwork_match("Aamon", "Collector", asset_rows)
    print(
        "TIN0521 CATALOG PASSED: "
        f"{len(package_rows)} ZIP packages, {len(asset_rows)} separate assets, "
        f"{len(sources)} repositories, {mapped_heroes} hero-mapped packages."
    )

if __name__ == "__main__":
    main()
