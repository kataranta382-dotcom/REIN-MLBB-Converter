from __future__ import annotations

"""REIN-owned, deterministic skin-resource index.

This module does not read or emulate Verde's protected VRDD1 payloads. It builds
an equivalent *purpose-specific* index from ZIP central-directory metadata and
optional REIN catalog rows, then validates the skin replacement plan against
the two selected packages.
"""

import hashlib
import json
import re
from pathlib import Path, PurePosixPath
from typing import Iterable, Mapping

DATABASE_FORMAT = "rein.skin-resource-database"
SCHEMA_VERSION = 1

_MODEL_RE = re.compile(
    r"^hero_(?P<hero>[a-z0-9_]+?)_skin(?P<slot>\d+)?(?:_high)?(?:_add)?$",
    re.IGNORECASE,
)
_EFFECT_RE = re.compile(
    r"^next_(?P<hero>[a-z0-9_]+?)_skill(?:\d+)?_skin(?P<slot>\d+)?",
    re.IGNORECASE,
)


class SkinResourceDatabaseError(ValueError):
    """Raised when package metadata cannot be indexed safely."""


def _normalise_path(value: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise SkinResourceDatabaseError("Resource path must be a non-empty string.")
    raw = value.replace("\\", "/")
    path = PurePosixPath(raw)
    if path.is_absolute() or any(part in {"", ".", ".."} for part in raw.split("/")):
        raise SkinResourceDatabaseError(f"Unsafe resource path: {value}")
    return path.as_posix()


def _entry_record(entry: object, origin: str) -> dict:
    if isinstance(entry, str):
        path, size, crc32 = entry, None, None
    elif isinstance(entry, Mapping):
        path = entry.get("path") or entry.get("filename") or entry.get("name")
        size = entry.get("size") if isinstance(entry.get("size"), int) else None
        crc32 = entry.get("crc32")
        if isinstance(crc32, int):
            crc32 = f"{crc32:08x}"
        elif crc32 is not None:
            crc32 = str(crc32).lower().removeprefix("0x")
    else:
        raise SkinResourceDatabaseError("Package entries must be paths or metadata mappings.")
    normalised = _normalise_path(path)
    return {
        "path": normalised,
        "key": normalised.casefold(),
        "origin": origin,
        "size": size,
        "crc32": crc32,
    }


def _asset_group(path: str) -> str:
    parts = [part.casefold() for part in PurePosixPath(path).parts]
    for index, part in enumerate(parts[:-1]):
        if part == "assets" and parts[index + 1] in {"art", "ui", "audio", "document"}:
            return parts[index + 1]
    for group in ("art", "ui", "audio", "document"):
        if group in parts:
            return group
    return "other"


def _classify(record: dict) -> dict:
    path = record["path"]
    stem = PurePosixPath(path).stem
    lower_parts = [part.casefold() for part in PurePosixPath(path).parts]
    model = _MODEL_RE.fullmatch(stem)
    effect = _EFFECT_RE.match(stem)
    split = any(part.startswith(("zzp1_", "zzp2_")) for part in lower_parts) or stem.casefold().startswith(("zzp1_", "zzp2_"))
    role = "resource"
    hero = slot = None
    if model:
        hero, slot, role = model.group("hero").casefold(), model.group("slot"), "model"
    elif effect:
        hero, slot, role = effect.group("hero").casefold(), effect.group("slot"), "effect"
    elif split:
        role = "split"
    elif _asset_group(path) == "audio" or path.casefold().endswith(".bnk"):
        role = "audio"
    elif _asset_group(path) == "ui":
        role = "ui"
    return {
        "group": _asset_group(path),
        "role": role,
        "hero": hero,
        "slot": slot,
        "isSplit": bool(split),
    }


def _catalog_skin_row(row: Mapping[str, object]) -> tuple[str, dict] | None:
    identifier = row.get(
        "skin_id",
        row.get("skinId", row.get("catalog_id", row.get("catalogId", row.get("id")))),
    )
    if identifier is None:
        return None
    identifier = str(identifier).strip()
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._:-]{0,127}", identifier):
        return None
    hero = row.get("hero_slug", row.get("heroSlug", row.get("hero")))
    name = row.get("skin_name", row.get("skinName", row.get("name")))
    rarity = row.get("rarity", row.get("tier"))
    category = row.get("skin_category", row.get("skinCategory"))
    tags = row.get("tags", row.get("skin_tags", row.get("skinTags", [])))
    if isinstance(tags, str):
        tags = [tags]
    if not isinstance(tags, (list, tuple)):
        tags = []
    tag_values = []
    for tag in tags:
        if isinstance(tag, Mapping):
            tag = tag.get("name") or tag.get("id")
        if tag is not None and str(tag).strip():
            tag_values.append(str(tag).strip())
    metadata = {
        "catalogId": identifier,
        "hero": str(hero).strip().casefold() if hero else None,
        "name": str(name).strip() if name else None,
        "rarity": str(rarity).strip() if rarity else None,
        "category": str(category).strip() if category else None,
        "tags": sorted(set(tag_values), key=str.casefold),
    }
    if identifier.isdigit():
        metadata["skinId"] = identifier
    return identifier, {key: value for key, value in metadata.items() if value not in (None, [], "")}


def load_bundled_catalog_rows() -> list[dict]:
    """Load only the app's own bundled skin catalogs, when present."""
    roots = []
    try:
        resource_root = Path(__file__).resolve().parents[2]
        roots.extend([resource_root, resource_root / "Catalog"])
    except (IndexError, OSError):
        pass
    try:
        app_root = Path(__file__).resolve().parent
        roots.extend([app_root, app_root / "Catalog"])
    except OSError:
        pass

    rows: list[dict] = []
    seen_files = set()
    for root in roots:
        for filename in ("skins.json", "skin_upgrades.json", "tin0521_packages.json"):
            path = root / filename
            try:
                resolved = path.resolve()
                if resolved in seen_files or not resolved.is_file() or resolved.stat().st_size > 16 * 1024 * 1024:
                    continue
                seen_files.add(resolved)
                payload = json.loads(resolved.read_text(encoding="utf-8"))
            except (OSError, UnicodeError, json.JSONDecodeError):
                continue

            if filename == "skins.json" and isinstance(payload, Mapping):
                for hero in payload.get("heroes", []):
                    if not isinstance(hero, Mapping):
                        continue
                    for skin in hero.get("skins", []):
                        if not isinstance(skin, Mapping):
                            continue
                        rows.append({
                            "id": skin.get("id"),
                            "heroSlug": hero.get("id") or hero.get("name"),
                            "skinName": skin.get("skin_name") or skin.get("name"),
                            "tags": skin.get("tags", []),
                        })
            elif filename == "skin_upgrades.json" and isinstance(payload, Mapping):
                for upgrade in payload.get("skin_upgrades", []):
                    if not isinstance(upgrade, Mapping):
                        continue
                    rows.append({
                        "id": upgrade.get("id"),
                        "hero": upgrade.get("hero"),
                        "skinName": upgrade.get("base_name"),
                        "tags": upgrade.get("skin_tags", []),
                    })
                    for target in upgrade.get("targets", []):
                        if isinstance(target, Mapping):
                            rows.append({
                                "id": target.get("id"),
                                "hero": upgrade.get("hero"),
                                "skinName": target.get("name"),
                                "tags": target.get("skin_tags", []),
                            })
            elif filename == "tin0521_packages.json" and isinstance(payload, Mapping):
                for package in payload.get("entries", []):
                    if not isinstance(package, Mapping):
                        continue
                    rows.append({
                        "id": package.get("catalogRef") or package.get("id"),
                        "hero": package.get("hero"),
                        "skinName": package.get("catalogSkinName") or package.get("skin"),
                        "rarity": package.get("tier"),
                        "tags": package.get("tags", []),
                    })
    return rows


def build_resource_database(
    base_entries: Iterable[object],
    donor_entries: Iterable[object],
    *,
    platform: str = "unknown",
    catalog_rows: Iterable[Mapping[str, object]] = (),
) -> dict:
    """Build the REIN GameRes/IosNames/SkinTags-equivalent index from package data."""
    platform = str(platform).casefold()
    if platform not in {"ios", "android", "unknown"}:
        raise SkinResourceDatabaseError(f"Unsupported package platform: {platform}")

    base = [_entry_record(entry, "base") for entry in base_entries]
    donor = [_entry_record(entry, "donor") for entry in donor_entries]
    entries = base + donor
    if not entries:
        raise SkinResourceDatabaseError("Cannot build a resource database from empty packages.")

    by_name: dict[str, list[dict]] = {}
    by_hero_slot: dict[str, dict] = {}
    bases: dict[str, list[str]] = {}
    effects: dict[str, list[str]] = {}
    split_paths: list[str] = []
    for record in entries:
        by_name.setdefault(record["key"], []).append(record)
        details = _classify(record)
        record.update(details)
        hero, slot, role = details["hero"], details["slot"], details["role"]
        if hero and role == "model":
            key = f"{hero}:{slot or 'default'}"
            item = by_hero_slot.setdefault(key, {"hero": hero, "skinSlot": slot, "models": [], "effects": [], "resources": []})
            item["models"].append(record["path"])
            item["resources"].append(record["path"])
            if slot is None:
                bases.setdefault(hero, []).append(record["path"])
        elif hero and role == "effect":
            key = f"{hero}:{slot or 'unspecified'}"
            item = by_hero_slot.setdefault(key, {"hero": hero, "skinSlot": slot, "models": [], "effects": [], "resources": []})
            item["effects"].append(record["path"])
            item["resources"].append(record["path"])
            effects.setdefault(hero, []).append(record["path"])
        elif details["isSplit"]:
            split_paths.append(record["path"])

    # Keep a lossless path index. A case-insensitive collision is recorded,
    # never silently flattened, because iOS bundle names can be case-sensitive.
    name_index = {}
    duplicate_keys = []
    for key, matches in sorted(by_name.items()):
        name_index[key] = [
            {field: item[field] for field in ("path", "origin", "size", "crc32")}
            for item in matches
        ]
        spellings = {item["path"] for item in matches}
        if len(spellings) > 1:
            duplicate_keys.append({"key": key, "paths": sorted(spellings, key=str.casefold)})

    skin_tags = {}
    for row in catalog_rows:
        if not isinstance(row, Mapping):
            continue
        parsed = _catalog_skin_row(row)
        if parsed:
            skin_id, metadata = parsed
            merged = dict(skin_tags.get(skin_id, {}))
            for key, value in metadata.items():
                if key == "tags":
                    merged[key] = sorted(set(merged.get(key, [])) | set(value), key=str.casefold)
                elif value not in (None, [], ""):
                    merged[key] = value
            skin_tags[skin_id] = merged

    by_hero_slot = {
        key: {
            **value,
            "models": sorted(set(value["models"]), key=str.casefold),
            "effects": sorted(set(value["effects"]), key=str.casefold),
            "resources": sorted(set(value["resources"]), key=str.casefold),
        }
        for key, value in sorted(by_hero_slot.items())
    }
    digest_input = json.dumps(
        {
            "platform": platform,
            "base": [(item["path"], item["size"], item["crc32"]) for item in base],
            "donor": [(item["path"], item["size"], item["crc32"]) for item in donor],
            "skinTags": skin_tags,
        },
        sort_keys=True,
        separators=(",", ":"),
    ).encode("utf-8")
    return {
        "format": DATABASE_FORMAT,
        "schemaVersion": SCHEMA_VERSION,
        "platform": platform,
        "integrity": {"algorithm": "sha256", "digest": hashlib.sha256(digest_input).hexdigest()},
        "gameRes": {
            "bySkin": by_hero_slot,
            "bases": {key: sorted(set(value), key=str.casefold) for key, value in sorted(bases.items())},
            "effects": {key: sorted(set(value), key=str.casefold) for key, value in sorted(effects.items())},
            "splits": sorted(set(split_paths), key=str.casefold),
        },
        "iosNames": {
            "entries": name_index,
            "duplicateCasefoldPaths": duplicate_keys,
        },
        "skinTags": {"bySkin": {key: skin_tags[key] for key in sorted(skin_tags)}},
        "stats": {
            "entryCount": len(entries),
            "baseEntryCount": len(base),
            "donorEntryCount": len(donor),
            "heroSlotCount": len(by_hero_slot),
            "baseHeroCount": len(bases),
            "effectBundleCount": sum(len(value) for value in effects.values()),
            "splitBundleCount": len(set(split_paths)),
            "catalogSkinTagCount": len(skin_tags),
            "duplicateCasefoldPathCount": len(duplicate_keys),
        },
    }


def validate_resource_database(database: Mapping[str, object], plan: Mapping[str, object]) -> dict:
    """Validate planned redirects and split links against the indexed ZIP entries."""
    if database.get("format") != DATABASE_FORMAT or database.get("schemaVersion") != SCHEMA_VERSION:
        raise SkinResourceDatabaseError("Unsupported or malformed REIN resource database.")
    ios_names = database.get("iosNames")
    entries = ios_names.get("entries") if isinstance(ios_names, Mapping) else None
    if not isinstance(entries, Mapping):
        raise SkinResourceDatabaseError("REIN resource database has no path index.")

    base_paths = {
        item["path"].casefold()
        for matches in entries.values() if isinstance(matches, list)
        for item in matches if isinstance(item, Mapping) and item.get("origin") == "base" and isinstance(item.get("path"), str)
    }
    donor_paths = {
        item["path"].casefold()
        for matches in entries.values() if isinstance(matches, list)
        for item in matches if isinstance(item, Mapping) and item.get("origin") == "donor" and isinstance(item.get("path"), str)
    }
    redirects = plan.get("resourceRedirects", [])
    if not isinstance(redirects, list):
        redirects = []
    missing_sources, missing_targets = [], []
    validated = 0
    for row in redirects:
        if not isinstance(row, Mapping):
            continue
        source, target = row.get("from"), row.get("to")
        if not isinstance(source, str) or not isinstance(target, str):
            continue
        source_found = source.casefold() in donor_paths
        target_found = target.casefold() in base_paths
        if source_found and target_found:
            validated += 1
        else:
            if not source_found:
                missing_sources.append(source)
            if not target_found:
                missing_targets.append(target)

    split = plan.get("wrapperSplit", {})
    split_rows = split.get("resolvedReferences", []) if isinstance(split, Mapping) else []
    unresolved_splits = split.get("unresolvedReferences", []) if isinstance(split, Mapping) else []
    known_paths = base_paths | donor_paths
    missing_split_targets = []
    for row in split_rows if isinstance(split_rows, list) else []:
        if not isinstance(row, Mapping):
            continue
        resolved = row.get("resolvedTo")
        if isinstance(resolved, str) and resolved.casefold() not in known_paths:
            missing_split_targets.append(resolved)

    missing_sources = sorted(set(missing_sources), key=str.casefold)
    missing_targets = sorted(set(missing_targets), key=str.casefold)
    missing_split_targets = sorted(set(missing_split_targets), key=str.casefold)
    return {
        "ok": not (missing_sources or missing_targets or missing_split_targets),
        "validatedRedirectCount": validated,
        "redirectCount": len(redirects),
        "missingSources": missing_sources,
        "missingTargets": missing_targets,
        "missingSplitTargets": missing_split_targets,
        "unresolvedSplitReferenceCount": len(unresolved_splits) if isinstance(unresolved_splits, list) else 0,
        "duplicateCasefoldPathCount": int(database.get("stats", {}).get("duplicateCasefoldPathCount", 0))
        if isinstance(database.get("stats"), Mapping) else 0,
    }


def resource_database_summary(database: Mapping[str, object], validation: Mapping[str, object]) -> dict:
    """Return compact conversion diagnostics without exposing the full internal index."""
    stats = database.get("stats", {})
    if not isinstance(stats, Mapping):
        stats = {}
    return {
        "format": database.get("format"),
        "schemaVersion": database.get("schemaVersion"),
        "platform": database.get("platform"),
        **{key: stats.get(key, 0) for key in (
            "entryCount", "baseEntryCount", "donorEntryCount", "heroSlotCount",
            "baseHeroCount", "effectBundleCount", "splitBundleCount",
            "catalogSkinTagCount", "duplicateCasefoldPathCount"
        )},
        "validation": dict(validation),
    }


def encode_resource_database(database: Mapping[str, object]) -> str:
    """Serialize a generated REIN database deterministically for future catalog caching."""
    if database.get("format") != DATABASE_FORMAT or database.get("schemaVersion") != SCHEMA_VERSION:
        raise SkinResourceDatabaseError("Cannot serialize an unsupported REIN resource database.")
    return json.dumps(database, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
