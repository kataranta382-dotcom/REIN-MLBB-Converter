#!/usr/bin/env python3
"""Extract and verify the complete NIX customization resource set from its .apks release."""
from __future__ import annotations

import hashlib
import io
import json
import pathlib
import re
import sys
import zipfile

EXPECTED_SHA256 = "b1e29bcf2a726481ae389ff82ff3a55c0379c438b7e6f674233e2530d5bbe1cc"
SKIN_PATH = "assets/flutter_assets/assets/data/skins_index.json"
SCRIPT_PATH = "assets/flutter_assets/assets/data/mlbb/script_skin_index.json"
URL_PATTERN = re.compile(rb"""https?://[^\x00\s"'<>]{5,300}""", re.IGNORECASE)


ARTWORK_FIELDS = (
    "image",
    "image_url",
    "imageURL",
    "imageUrl",
    "artwork",
    "portrait",
    "portrait_url",
    "preview",
    "preview_url",
    "thumbnail",
    "thumbnail_url",
    "thumbnailURL",
    "icon",
    "icon_url",
)


def _artwork_url(value) -> str | None:
    if isinstance(value, str):
        candidate = value.strip()
        return candidate or None
    if isinstance(value, dict):
        for key in ("url", "src", "image", "thumbnail", "href"):
            candidate = _artwork_url(value.get(key))
            if candidate:
                return candidate
    return None


def normalize_skin_artwork(records: list) -> int:
    """Normalize legacy artwork field names into the image key used by iOS."""
    artwork_count = 0
    for record in records:
        if not isinstance(record, dict):
            continue
        image = _artwork_url(record.get("image"))
        if not image:
            for key in ARTWORK_FIELDS[1:]:
                image = _artwork_url(record.get(key))
                if image:
                    break
        if image:
            record["image"] = image
            artwork_count += 1
    return artwork_count


def extract_embedded_http_urls(payload: bytes) -> set[str]:
    """Extract URL strings from bundled binary/config assets without fetching them."""
    return {
        match.decode("utf-8", errors="ignore").rstrip(".,);]")
        for match in URL_PATTERN.findall(payload)
    }


ASSET_PREFIXES = (
    "assets/flutter_assets/assets/",
    "assets/restoration/",
    "assets/flyingvehicle/",
    "com/nixhub/guide/",
)


def _json_from_zip(archive: zipfile.ZipFile, path: str):
    try:
        return json.loads(archive.read(path).decode("utf-8"))
    except KeyError as exc:
        raise SystemExit(f"Missing NIX catalog resource: {path}") from exc
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise SystemExit(f"Invalid JSON resource {path}: {exc}") from exc


def _write_json(path: pathlib.Path, payload) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def extract_complete_assets(apk: zipfile.ZipFile, output: pathlib.Path) -> dict:
    """Copy all customization/data trees and standalone recovery/vehicle/guide archives."""
    destination_root = output / "NIXVaultData"
    if destination_root.exists():
        import shutil
        shutil.rmtree(destination_root)
    destination_root.mkdir(parents=True, exist_ok=True)

    copied = []
    folder_by_prefix = {
        "assets/flutter_assets/assets/": "flutter_assets",
        "assets/restoration/": "restoration",
        "assets/flyingvehicle/": "flyingvehicle",
        "com/nixhub/guide/": "guide",
    }
    for member in apk.namelist():
        normalized = member.replace("\\", "/")
        prefix = next((value for value in ASSET_PREFIXES if normalized.startswith(value)), None)
        if prefix is None or normalized.endswith("/"):
            continue
        relative = normalized[len(prefix):]
        if not relative or relative.startswith("../"):
            raise SystemExit(f"Unsafe NIX asset path: {member}")
        payload = apk.read(member)
        target = destination_root / folder_by_prefix[prefix] / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
        copied.append({
            "path": str(target.relative_to(output)).replace("\\", "/"),
            "source": normalized,
            "size": len(payload),
            "sha256": hashlib.sha256(payload).hexdigest(),
        })

    def read_json(relative: str):
        source = "assets/flutter_assets/assets/" + relative
        return _json_from_zip(apk, source)

    radiant = read_json("data/radiant_kit.json")
    graffiti = read_json("data/graffiti.json")
    vehicles = read_json("data/flying_vehicle.json")
    preparation = read_json("data/mlbb/preparation_en_US.json")
    sounds = read_json("data/custom_bg_sounds.json")
    loading_screens = read_json("data/loading_intro.json")
    menus = read_json("data/menus.json")

    radiant_rows = radiant.get("data", [])
    graffiti_rows = graffiti.get("data", [])
    vehicle_rows = (vehicles.get("data") or [{}])[0].get("targets", [])
    preparation_rows = preparation if isinstance(preparation, list) else []
    sound_rows = sounds.get("data", [])
    loading_screen_rows = loading_screens if isinstance(loading_screens, list) else []

    if len(radiant_rows) != 16:
        raise SystemExit(f"Radiant kit count mismatch: expected 16, got {len(radiant_rows)}")
    if len(graffiti_rows) != 71:
        raise SystemExit(f"Graffiti count mismatch: expected 71, got {len(graffiti_rows)}")
    if len(vehicle_rows) != 3:
        raise SystemExit(f"Flying vehicle count mismatch: expected 3, got {len(vehicle_rows)}")
    if len(preparation_rows) != 618:
        raise SystemExit(f"Preparation count mismatch: expected 618, got {len(preparation_rows)}")
    if len(sound_rows) != 9:
        raise SystemExit(f"Background sound count mismatch: expected 9, got {len(sound_rows)}")
    if len(loading_screen_rows) != 487:
        raise SystemExit(f"Loading screen count mismatch: expected 487, got {len(loading_screen_rows)}")

    zip_sources = [item for item in copied if item["source"].lower().endswith(".zip")]
    if len(zip_sources) != 21:
        raise SystemExit(f"Nested ZIP count mismatch: expected 21, got {len(zip_sources)}")
    if len(menus) != 7:
        raise SystemExit(f"Menu catalog count mismatch: expected 7, got {len(menus)}")

    manifest = {
        "schema_version": 1,
        "source": "NIX Vault 1.20.9 original APK asset trees",
        "resource_prefixes": list(ASSET_PREFIXES),
        "file_count": len(copied),
        "total_bytes": sum(item["size"] for item in copied),
        "zip_archive_count": len(zip_sources),
        "catalog_counts": {
            "radiant_kit_records": len(radiant_rows),
            "radiant_unavailable_records": len(radiant.get("unavailable", [])),
            "graffiti_records": len(graffiti_rows),
            "graffiti_unavailable_records": len(graffiti.get("unavailable", [])),
            "flying_vehicle_targets": len(vehicle_rows),
            "preparation_entries": len(preparation_rows),
            "background_lobby_sounds": len(sound_rows),
            "loading_screen_entries": len(loading_screen_rows),
            "menu_definitions": len(menus),
            "emote_template_archives": sum("emote_templates/" in item["source"] and item["source"].endswith(".zip") for item in copied),
            "restoration_archives": sum("restoration_protection/" in item["source"] and item["source"].endswith(".zip") for item in copied),
            "flying_vehicle_archives": sum("assets/flyingvehicle/" in item["source"] and item["source"].endswith(".zip") for item in copied),
            "guide_archives": sum("com/nixhub/guide/" in item["source"] and item["source"].endswith(".zip") for item in copied),
        },
        "files": copied,
    }
    _write_json(output / "nix_vault_manifest.json", manifest)
    return manifest


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare_nix_catalog.py INPUT.apks OUTPUT_DIRECTORY")
    source = pathlib.Path(sys.argv[1])
    output = pathlib.Path(sys.argv[2])
    payload = source.read_bytes()
    digest = hashlib.sha256(payload).hexdigest()
    if digest != EXPECTED_SHA256:
        raise SystemExit(f"NIX APKS checksum mismatch: {digest}")
    output.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(io.BytesIO(payload)) as bundle:
        apk_names = [name for name in bundle.namelist() if name.endswith("base.apk")]
        if not apk_names:
            raise SystemExit("base.apk not found in the NIX split package")
        with zipfile.ZipFile(io.BytesIO(bundle.read(apk_names[0]))) as apk:
            skin = _json_from_zip(apk, SKIN_PATH)
            scripts = _json_from_zip(apk, SCRIPT_PATH)
            skin_rows = skin.get("skins") if isinstance(skin, dict) else None
            script_rows = scripts.get("records") if isinstance(scripts, dict) else None
            repositories = scripts.get("repositories") if isinstance(scripts, dict) else None
            if not isinstance(skin_rows, list) or len(skin_rows) != 1554:
                raise SystemExit(f"NIX skin count mismatch: expected 1554, got {len(skin_rows) if isinstance(skin_rows, list) else 'invalid'}")
            if not isinstance(script_rows, list) or len(script_rows) != 973:
                raise SystemExit(f"NIX script count mismatch: expected 973, got {len(script_rows) if isinstance(script_rows, list) else 'invalid'}")
            if not isinstance(repositories, dict) or len(repositories) != 6:
                raise SystemExit(f"NIX repository count mismatch: expected 6, got {len(repositories) if isinstance(repositories, dict) else 'invalid'}")
            artwork_records = normalize_skin_artwork(skin_rows)
            if artwork_records == 0:
                raise SystemExit(
                    "NIX skin index contains no recognized artwork URLs. "
                    "The bundled app would show blank skin pictures."
                )
            _write_json(output / "nix_skins_index.json", skin)
            _write_json(output / "nix_script_skin_index.json", scripts)
            manifest = extract_complete_assets(apk, output)
            print(
                "NIX VAULT FULL EXTRACTION VERIFIED: "
                f"{manifest['file_count']} bundled files, {manifest['total_bytes']} bytes, "
                f"{manifest['zip_archive_count']} ZIP archives; "
                f"Radiant={manifest['catalog_counts']['radiant_kit_records']}, "
                f"Graffiti={manifest['catalog_counts']['graffiti_records']}, "
                f"Vehicles={manifest['catalog_counts']['flying_vehicle_targets']}, "
                f"Preparation={manifest['catalog_counts']['preparation_entries']}, "
                f"Lobby sounds={manifest['catalog_counts']['background_lobby_sounds']}, "
                f"loading screens={manifest['catalog_counts']['loading_screen_entries']}."
            )
            print(
                f"NIX skin index: {len(skin_rows)}; artwork URLs: {artwork_records}; "
                f"script mappings: {len(script_rows)}; repositories: {len(repositories)}"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
