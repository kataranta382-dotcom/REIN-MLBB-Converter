#!/usr/bin/env python3
"""Build the complete, checksum-verified NIX Vault resource tree from the extracted split archive."""
from __future__ import annotations

import gzip
import hashlib
import json
import pathlib
import shutil
import stat
import sys
import zipfile

SOURCE_PREFIXES = {
    "base/assets/flutter_assets/assets/": "flutter_assets",
    "base/assets/restoration/": "restoration",
    "base/assets/flyingvehicle/": "flyingvehicle",
    "base/com/nixhub/guide/": "guide",
}
MAX_FILES = 2_500
MAX_TOTAL_BYTES = 100 * 1024 * 1024
EXPECTED_COUNTS = {
    "skins": 1554, "scripts": 973, "repositories": 6,
    "skins_en_US": 1202, "heroes_en_US": 133, "preparation": 618,
    "radiant_kit": 16, "graffiti": 71, "flying_vehicles": 3,
    "visual_files": 133, "background_lobby_sounds": 9,
    "loading_screen_entries": 487, "menu_definitions": 7,
}
REQUIRED_JSON = (
    "catalog.json", "skins_index.json", "latest_skins_fallback.json",
    "visual_tags.json", "graffiti.json", "radiant_kit.json",
    "flying_vehicle.json", "remote_config.json", "loading_intro.json",
    "custom_bg_sounds.json", "menus.json",
    "mlbb/skins_en_US.json", "mlbb/heroes_en_US.json",
    "mlbb/script_skin_index.json", "mlbb/hero_asset_manifest.json",
    "mlbb/hero_visual_data.json", "mlbb/preparation_en_US.json",
    "mlbb/library_v2.json", "mlbb/draft_v2.json",
)


def load_json(path: pathlib.Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError(f"Invalid NIX JSON resource {path}: {exc}") from exc


def validate_catalog(data_root: pathlib.Path, copied: list[dict]) -> tuple[dict, int]:
    for relative in REQUIRED_JSON:
        target = data_root / relative
        if not target.is_file():
            raise ValueError(f"Missing required NIX data resource: {relative}")
        load_json(target)

    skin_index = load_json(data_root / "skins_index.json")
    script_index = load_json(data_root / "mlbb/script_skin_index.json")
    skin_names = load_json(data_root / "mlbb/skins_en_US.json")
    hero_names = load_json(data_root / "mlbb/heroes_en_US.json")
    prep = load_json(data_root / "mlbb/preparation_en_US.json")
    radiant = load_json(data_root / "radiant_kit.json")
    graffiti = load_json(data_root / "graffiti.json")
    vehicles = load_json(data_root / "flying_vehicle.json")
    sounds = load_json(data_root / "custom_bg_sounds.json")
    loading = load_json(data_root / "loading_intro.json")
    menus = load_json(data_root / "menus.json")
    library = load_json(data_root / "mlbb/library_v2.json")
    draft = load_json(data_root / "mlbb/draft_v2.json")
    visual_files = list((data_root / "visual").glob("*.json"))

    counts = {
        "skins": len(skin_index.get("skins", [])),
        "scripts": len(script_index.get("records", [])),
        "repositories": len(script_index.get("repositories", {})),
        "skins_en_US": len(skin_names) if isinstance(skin_names, list) else -1,
        "heroes_en_US": len(hero_names) if isinstance(hero_names, list) else -1,
        "preparation": len(prep) if isinstance(prep, list) else -1,
        "radiant_kit": len(radiant.get("data", [])),
        "radiant_unavailable_records": len(radiant.get("unavailable", [])),
        "graffiti": len(graffiti.get("data", [])),
        "graffiti_unavailable_records": len(graffiti.get("unavailable", [])),
        "flying_vehicles": len((vehicles.get("data") or [{}])[0].get("targets", [])),
        "visual_files": len(visual_files),
        "background_lobby_sounds": len(sounds.get("data", [])),
        "loading_screen_entries": len(loading) if isinstance(loading, list) else -1,
        "menu_definitions": len(menus) if isinstance(menus, list) else -1,
        "library_heroes": len(library.get("heroes", {})),
        "draft_heroes": len(draft.get("heroes", {})),
    }
    for key, expected in EXPECTED_COUNTS.items():
        if counts[key] != expected:
            raise ValueError(f"NIX {key} count mismatch: expected {expected}, got {counts[key]}")
    if library.get("kind") != "library" or draft.get("kind") != "draft":
        raise ValueError("library_v2.json or draft_v2.json has an unexpected kind/schema")
    if not isinstance(library.get("heroes"), dict) or not isinstance(draft.get("heroes"), dict):
        raise ValueError("library_v2.json and draft_v2.json must contain hero dictionaries")

    for stem in ("library_v2", "draft_v2"):
        plain = data_root / "mlbb" / f"{stem}.json"
        compressed = data_root / "mlbb" / f"{stem}.json.gz"
        if not compressed.is_file():
            raise ValueError(f"Missing compressed source copy: {compressed.name}")
        try:
            unpacked = gzip.decompress(compressed.read_bytes())
        except OSError as exc:
            raise ValueError(f"Invalid GZIP file {compressed}: {exc}") from exc
        if unpacked != plain.read_bytes():
            raise ValueError(f"Decompressed {compressed.name} does not match {plain.name}")
        json.loads(unpacked.decode("utf-8"))

    zip_sources = [item for item in copied if item["source"].lower().endswith(".zip")]
    if len(zip_sources) != 21:
        raise ValueError(f"NIX nested ZIP count mismatch: expected 21, got {len(zip_sources)}")
    counts.update({
        "emote_template_archives": sum("emote_templates/" in item["source"] and item["source"].endswith(".zip") for item in copied),
        "restoration_archives": sum("restoration_protection/" in item["source"] and item["source"].endswith(".zip") for item in copied),
        "flying_vehicle_archives": sum("assets/flyingvehicle/" in item["source"] and item["source"].endswith(".zip") for item in copied),
        "guide_archives": sum("com/nixhub/guide/" in item["source"] and item["source"].endswith(".zip") for item in copied),
        "outer_restoration_archives": sum("assets/restoration/" in item["source"] and item["source"].endswith(".zip") for item in copied),
    })
    if counts["emote_template_archives"] != 4 or counts["restoration_archives"] != 2:
        raise ValueError("NIX emote-template or restoration-protection ZIP count mismatch")
    if counts["flying_vehicle_archives"] != 3 or counts["guide_archives"] != 9:
        raise ValueError("NIX flying-vehicle or guide ZIP count mismatch")
    if counts["outer_restoration_archives"] != 3:
        raise ValueError("NIX outer restoration ZIP count mismatch")
    return counts, len(zip_sources)


def extract_and_validate(zip_path: pathlib.Path, nixvault_root: pathlib.Path, *, strict: bool = True) -> dict:
    nixvault_root.mkdir(parents=True, exist_ok=True)
    copied: list[dict] = []
    seen: set[str] = set()
    total_bytes = 0
    flutter_file_count = 0

    with zipfile.ZipFile(zip_path) as archive:
        members = [
            item for item in archive.infolist()
            if not item.is_dir() and any(item.filename.startswith(prefix) for prefix in SOURCE_PREFIXES)
        ]
        if not members:
            raise ValueError("No NIX asset resources were found in the extracted split archive")
        if len(members) > MAX_FILES:
            raise ValueError(f"NIX extracted ZIP has too many resource files: {len(members)}")

        for item in members:
            prefix = next(prefix for prefix in SOURCE_PREFIXES if item.filename.startswith(prefix))
            folder = SOURCE_PREFIXES[prefix]
            relative = item.filename[len(prefix):]
            parts = pathlib.PurePosixPath(relative).parts
            if not relative or relative.startswith("/") or ".." in parts or "\\" in relative:
                raise ValueError(f"Unsafe NIX asset path: {item.filename}")
            if stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError(f"Symbolic links are not allowed in NIX assets: {item.filename}")
            target_relative = pathlib.PurePosixPath("NIXVaultData", folder, *parts).as_posix()
            if target_relative in seen:
                raise ValueError(f"Duplicate NIX resource path: {target_relative}")
            seen.add(target_relative)
            total_bytes += item.file_size
            if total_bytes > MAX_TOTAL_BYTES:
                raise ValueError(f"NIX resource tree exceeds {MAX_TOTAL_BYTES} bytes")
            payload = archive.read(item)
            target = nixvault_root.joinpath(*pathlib.PurePosixPath(target_relative).parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(payload)
            if folder == "flutter_assets":
                flutter_file_count += 1
            copied.append({
                "path": target_relative,
                "source": prefix.removeprefix("base/") + relative,
                "size": len(payload),
                "sha256": hashlib.sha256(payload).hexdigest(),
            })

    if strict:
        counts, zip_count = validate_catalog(
            nixvault_root / "NIXVaultData" / "flutter_assets" / "data", copied
        )
    else:
        counts = {}
        zip_count = sum(item["source"].lower().endswith(".zip") for item in copied)

    catalog_dir = nixvault_root.parent / "Catalog"
    catalog_dir.mkdir(parents=True, exist_ok=True)
    index_sources = (
        (nixvault_root / "NIXVaultData/flutter_assets/data/skins_index.json", catalog_dir / "nix_skins_index.json"),
        (nixvault_root / "NIXVaultData/flutter_assets/data/mlbb/script_skin_index.json", catalog_dir / "nix_script_skin_index.json"),
    )
    for source, target in index_sources:
        if source.is_file():
            shutil.copyfile(source, target)
        elif strict:
            raise ValueError(f"Missing Swift NIX index source: {source}")

    archive_digest = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    manifest = {
        "schema_version": 1,
        "source": "NIX Vault 1.20.9 extracted APK split archive",
        "resource_prefixes": list(SOURCE_PREFIXES.keys()),
        "file_count": len(copied),
        "total_bytes": total_bytes,
        "zip_archive_count": zip_count,
        "catalog_counts": counts,
        "supplemental_extracted_zip": {
            "sha256": archive_digest,
            "asset_name": "NIX_Vault_1.20.9_Extracted.zip",
            "flutter_asset_file_count": flutter_file_count,
        },
        "files": copied,
    }
    (nixvault_root / "nix_vault_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    overlay = {
        "sha256": archive_digest,
        "file_count": len(copied),
        "flutter_asset_file_count": flutter_file_count,
        "other_asset_file_count": len(copied) - flutter_file_count,
        "total_bytes": total_bytes,
        "zip_archive_count": zip_count,
        "counts": counts,
    }
    (nixvault_root / "nix_extracted_overlay_manifest.json").write_text(
        json.dumps(overlay, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return overlay


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: merge_nix_extracted_assets.py EXTRACTED.zip NIXVAULT_DIRECTORY")
    try:
        result = extract_and_validate(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))
    except (OSError, zipfile.BadZipFile, ValueError, KeyError, json.JSONDecodeError) as exc:
        raise SystemExit(f"NIX extracted resource build failed: {exc}") from exc
    print(
        f"NIX EXTRACTED RESOURCES VERIFIED: {result['file_count']} files, "
        f"{result['total_bytes']} bytes, {result['zip_archive_count']} ZIP archives; "
        f"Flutter={result['flutter_asset_file_count']}, skins={result['counts']['skins']}, "
        f"scripts={result['counts']['scripts']}, visual={result['counts']['visual_files']}, "
        f"library heroes={result['counts']['library_heroes']}, draft heroes={result['counts']['draft_heroes']}."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
