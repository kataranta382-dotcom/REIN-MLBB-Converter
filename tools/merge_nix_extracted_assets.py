#!/usr/bin/env python3
"""Overlay a verified extracted NIX Vault Flutter asset tree into the iOS bundle."""
from __future__ import annotations

import gzip
import hashlib
import json
import pathlib
import stat
import sys
import zipfile

SOURCE_PREFIX = "base/assets/flutter_assets/assets/"
MAX_FILES = 2_000
MAX_TOTAL_BYTES = 100 * 1024 * 1024
EXPECTED_COUNTS = {
    "skins": 1554,
    "scripts": 973,
    "skins_en_US": 1202,
    "heroes_en_US": 133,
    "preparation": 618,
    "radiant_kit": 16,
    "graffiti": 71,
    "flying_vehicles": 3,
    "visual_files": 133,
}
REQUIRED_JSON = (
    "catalog.json",
    "skins_index.json",
    "latest_skins_fallback.json",
    "visual_tags.json",
    "graffiti.json",
    "radiant_kit.json",
    "flying_vehicle.json",
    "remote_config.json",
    "loading_intro.json",
    "mlbb/skins_en_US.json",
    "mlbb/heroes_en_US.json",
    "mlbb/script_skin_index.json",
    "mlbb/hero_asset_manifest.json",
    "mlbb/hero_visual_data.json",
    "mlbb/preparation_en_US.json",
    "mlbb/library_v2.json",
    "mlbb/draft_v2.json",
)


def _load_json(path: pathlib.Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError(f"Invalid JSON resource {path}: {exc}") from exc


def validate_catalog(data_root: pathlib.Path) -> dict:
    for relative in REQUIRED_JSON:
        target = data_root / relative
        if not target.is_file():
            raise ValueError(f"Missing required NIX data resource: {relative}")
        _load_json(target)

    skin_index = _load_json(data_root / "skins_index.json")
    script_index = _load_json(data_root / "mlbb/script_skin_index.json")
    skin_names = _load_json(data_root / "mlbb/skins_en_US.json")
    hero_names = _load_json(data_root / "mlbb/heroes_en_US.json")
    prep = _load_json(data_root / "mlbb/preparation_en_US.json")
    radiant = _load_json(data_root / "radiant_kit.json")
    graffiti = _load_json(data_root / "graffiti.json")
    vehicles = _load_json(data_root / "flying_vehicle.json")
    library = _load_json(data_root / "mlbb/library_v2.json")
    draft = _load_json(data_root / "mlbb/draft_v2.json")
    visual_files = list((data_root / "visual").glob("*.json"))

    counts = {
        "skins": len(skin_index.get("skins", [])),
        "scripts": len(script_index.get("records", [])),
        "skins_en_US": len(skin_names) if isinstance(skin_names, list) else -1,
        "heroes_en_US": len(hero_names) if isinstance(hero_names, list) else -1,
        "preparation": len(prep) if isinstance(prep, list) else -1,
        "radiant_kit": len(radiant.get("data", [])),
        "graffiti": len(graffiti.get("data", [])),
        "flying_vehicles": len((vehicles.get("data") or [{}])[0].get("targets", [])),
        "visual_files": len(visual_files),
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

    return counts


def _update_manifest(nixvault_root: pathlib.Path, copied: list[dict], archive_sha256: str, counts: dict) -> None:
    manifest_path = nixvault_root / "nix_vault_manifest.json"
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        manifest = {"schema_version": 1, "files": []}
    manifest.setdefault("files", [])
    existing = {item.get("source") for item in manifest["files"]}
    for item in copied:
        if item["source"] not in existing:
            manifest["files"].append(item)
            existing.add(item["source"])
    manifest["file_count"] = len(manifest["files"])
    manifest["total_bytes"] = sum(int(item.get("size", 0)) for item in manifest["files"])
    manifest["supplemental_extracted_zip"] = {
        "sha256": archive_sha256,
        "asset_name": "NIX_Vault_1.20.9_Extracted.zip",
        "overlay_file_count": len(copied),
        "overlay_bytes": sum(item["size"] for item in copied),
        "validated_counts": counts,
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def merge_extracted_assets(zip_path: pathlib.Path, nixvault_root: pathlib.Path, *, strict: bool = True) -> dict:
    data_root = nixvault_root / "NIXVaultData" / "flutter_assets" / "data"
    if not data_root.is_dir():
        raise ValueError(f"NIXVaultData/flutter_assets/data does not exist: {data_root}")

    archive_digest = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    copied: list[dict] = []
    seen: set[str] = set()
    total_bytes = 0
    with zipfile.ZipFile(zip_path) as archive:
        members = [item for item in archive.infolist() if item.filename.startswith(SOURCE_PREFIX) and not item.is_dir()]
        if not members:
            raise ValueError(f"No files found under {SOURCE_PREFIX}")
        if len(members) > MAX_FILES:
            raise ValueError(f"NIX extracted ZIP has too many asset files: {len(members)}")
        for item in members:
            relative = item.filename[len(SOURCE_PREFIX):]
            parts = pathlib.PurePosixPath(relative).parts
            if not relative or relative.startswith("/") or ".." in parts or "\\" in relative:
                raise ValueError(f"Unsafe NIX asset path in extracted ZIP: {item.filename}")
            mode = item.external_attr >> 16
            if stat.S_ISLNK(mode):
                raise ValueError(f"Symbolic link is not allowed in NIX assets: {item.filename}")
            if relative in seen:
                raise ValueError(f"Duplicate NIX asset path: {relative}")
            seen.add(relative)
            total_bytes += item.file_size
            if total_bytes > MAX_TOTAL_BYTES:
                raise ValueError(f"NIX extracted asset tree exceeds {MAX_TOTAL_BYTES} bytes")

            payload = archive.read(item)
            target = nixvault_root / "NIXVaultData" / "flutter_assets" / pathlib.Path(*parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(payload)
            copied.append({
                "path": str(target.relative_to(nixvault_root)).replace("\\", "/"),
                "source": "assets/flutter_assets/assets/" + relative,
                "size": len(payload),
                "sha256": hashlib.sha256(payload).hexdigest(),
            })

    counts = validate_catalog(data_root) if strict else {}
    _update_manifest(nixvault_root, copied, archive_digest, counts)
    overlay = {
        "sha256": archive_digest,
        "file_count": len(copied),
        "total_bytes": total_bytes,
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
        result = merge_extracted_assets(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))
    except (OSError, zipfile.BadZipFile, ValueError, KeyError, json.JSONDecodeError) as exc:
        raise SystemExit(f"NIX extracted asset overlay failed: {exc}") from exc
    print(
        "NIX EXTRACTED ASSET OVERLAY VERIFIED: "
        f"{result['file_count']} files, {result['total_bytes']} bytes; "
        f"skins={result['counts']['skins']}, scripts={result['counts']['scripts']}, "
        f"library heroes={result['counts']['library_heroes']}, "
        f"draft heroes={result['counts']['draft_heroes']}, "
        f"visual files={result['counts']['visual_files']}."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
