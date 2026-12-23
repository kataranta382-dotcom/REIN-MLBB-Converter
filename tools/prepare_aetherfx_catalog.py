#!/usr/bin/env python3
"""Extract the versioned AetherFX skin catalog from a split .apks package.

The extractor is deliberately fail-closed: it only emits records containing a
skin identity and AetherFX-specific metadata, and it refuses an unexpected
package checksum or a package with no usable catalog rows.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import sys
import zipfile
from typing import Any

EXPECTED_SHA256 = "5f5a44c3cb2f922e9f8864ebdab5d032e72382c6266c1bed13f6a405ad93aaf9"
MAX_JSON_BYTES = 48 * 1024 * 1024
MAX_JSON_FILES_PER_APK = 2000

_ID_KEYS = ("id", "skinId", "skin_id", "catalogSkinId", "catalog_skin_id")
_NAME_KEYS = ("name", "skinName", "skin_name", "rawName", "raw_name")
_SIGNAL_KEYS = (
    "defSid", "def_sid", "replaceSid", "replace_sid",
    "defShortId", "def_short_id", "replaceShortId", "replace_short_id",
    "skinTag", "skin_tag", "skinTagUrl", "skin_tag_url",
    "replaceTag", "replace_tag", "codename",
    "defModelStem", "def_model_stem", "skinModelStem", "skin_model_stem",
    "replaceModelStem", "replace_model_stem", "defPortraitStem",
    "portraitStem", "replacePortraitStem", "customScale",
    "secondFormEnabled", "radiantKitEnabled", "dynamicPortraitEnabled",
    "extraCodenames",
)


class AetherFXCatalogError(RuntimeError):
    pass


def _scalar_text(value: Any) -> str:
    if value is None or isinstance(value, (dict, list)):
        return ""
    return str(value).strip()


def _first_text(mapping: dict[str, Any], keys: tuple[str, ...]) -> str:
    for key in keys:
        value = _scalar_text(mapping.get(key))
        if value:
            return value
    return ""


def _hero_context(mapping: dict[str, Any], inherited: dict[str, str]) -> dict[str, str]:
    context = dict(inherited)
    has_hero_children = isinstance(mapping.get("skins"), list)
    name = _first_text(mapping, ("heroName", "hero_name", "hero"))
    if not name and has_hero_children:
        name = _first_text(mapping, ("name", "displayName", "display_name"))
    hero_id = _first_text(mapping, ("heroId", "hero_id"))
    if not hero_id and has_hero_children:
        hero_id = _first_text(mapping, ("id",))
    slug = _first_text(mapping, ("heroSlug", "hero_slug", "slug"))
    if not slug and has_hero_children:
        slug = _first_text(mapping, ("codename", "name"))
    if name:
        context["heroName"] = name
    if hero_id:
        context["heroId"] = hero_id
    if slug:
        context["heroSlug"] = slug
    return context


def _is_skin_record(value: dict[str, Any]) -> bool:
    # AetherFX rows can carry extraCodenames or nested asset metadata.
    # Identity plus AetherFX-specific fields, rather than a scalar-only rule,
    # determines whether the object is a skin row.
    has_id = bool(_first_text(value, _ID_KEYS))
    has_name = bool(_first_text(value, _NAME_KEYS))
    has_aether_signal = any(_scalar_text(value.get(key)) for key in _SIGNAL_KEYS)
    return has_id and has_name and has_aether_signal


def _collect_records(value: Any, inherited: dict[str, str] | None = None) -> list[dict[str, Any]]:
    records: list[dict[str, Any]] = []
    context = inherited or {}

    def visit(node: Any, parent: dict[str, str]) -> None:
        if isinstance(node, list):
            for child in node:
                visit(child, parent)
            return
        if not isinstance(node, dict):
            return

        current = _hero_context(node, parent)
        if _is_skin_record(node):
            record = dict(node)
            for field, context_key in (
                ("heroName", "heroName"),
                ("heroId", "heroId"),
                ("heroSlug", "heroSlug"),
            ):
                if not _scalar_text(record.get(field)) and current.get(context_key):
                    record[field] = current[context_key]
            records.append(record)

        for key, child in node.items():
            if isinstance(child, (dict, list)):
                visit(child, current if key in {"heroes", "skins", "data", "catalog"} else parent)

    visit(value, context)
    return records


def _decode_json(payload: bytes) -> Any | None:
    if not payload or len(payload) > MAX_JSON_BYTES:
        return None
    try:
        return json.loads(payload.decode("utf-8-sig"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return None


def _normalize_and_dedupe(records: list[dict[str, Any]]) -> list[dict[str, Any]]:
    unique: dict[tuple[str, str, str], dict[str, Any]] = {}
    for raw in records:
        record = dict(raw)
        skin_id = _first_text(record, _ID_KEYS)
        skin_name = _first_text(record, _NAME_KEYS)
        hero = _first_text(record, ("heroSlug", "hero_slug", "heroName", "hero_name", "heroId", "hero_id"))
        if not skin_id or not skin_name:
            continue
        if not _first_text(record, ("id",)):
            record["id"] = skin_id
        if not _first_text(record, ("name",)):
            record["name"] = skin_name
        if hero and not _first_text(record, ("heroSlug", "hero_slug")):
            record["heroSlug"] = re.sub(r"[^A-Za-z0-9_-]+", "_", hero).strip("_").lower()
        key = (hero.casefold(), skin_id, skin_name.casefold())
        unique.setdefault(key, record)
    return sorted(
        unique.values(),
        key=lambda row: (
            _first_text(row, ("heroName", "hero_name", "heroSlug", "hero_slug")).casefold(),
            _first_text(row, _NAME_KEYS).casefold(),
            _first_text(row, _ID_KEYS),
        ),
    )


def build_catalog(apks_path: Path, expected_sha256: str = EXPECTED_SHA256) -> dict[str, Any]:
    package_bytes = apks_path.read_bytes()
    actual_sha256 = hashlib.sha256(package_bytes).hexdigest()
    if actual_sha256.lower() != expected_sha256.lower():
        raise AetherFXCatalogError(
            f"AetherFX package checksum mismatch: expected {expected_sha256}, got {actual_sha256}"
        )

    source_files: list[dict[str, Any]] = []
    collected: list[dict[str, Any]] = []
    with zipfile.ZipFile(io.BytesIO(package_bytes)) as split_bundle:
        apk_members = [
            item for item in split_bundle.namelist()
            if item.lower().endswith(".apk") and not item.endswith("/")
        ]
        if not apk_members:
            raise AetherFXCatalogError("No APK splits were found inside the AetherFX .apks package.")

        for apk_member in sorted(apk_members):
            apk_payload = split_bundle.read(apk_member)
            try:
                apk = zipfile.ZipFile(io.BytesIO(apk_payload))
            except zipfile.BadZipFile:
                continue
            with apk:
                json_members = [
                    item for item in apk.namelist()
                    if item.lower().endswith(".json") and not item.endswith("/")
                ]
                if len(json_members) > MAX_JSON_FILES_PER_APK:
                    raise AetherFXCatalogError(
                        f"{apk_member} contains too many JSON assets ({len(json_members)})."
                    )
                for json_member in json_members:
                    info = apk.getinfo(json_member)
                    if info.file_size > MAX_JSON_BYTES:
                        continue
                    decoded = _decode_json(apk.read(json_member))
                    if decoded is None:
                        continue
                    rows = _collect_records(decoded)
                    if rows:
                        collected.extend(rows)
                        source_files.append({
                            "apk_split": apk_member,
                            "path": json_member,
                            "candidate_records": len(rows),
                        })

    skins = _normalize_and_dedupe(collected)
    if not skins:
        raise AetherFXCatalogError(
            "No AetherFX skin catalog was found in the APK JSON assets. "
            "The package layout must be inspected; no catalog was fabricated."
        )

    return {
        "schema_version": 1,
        "source": "Aether.FX_4.3.apks",
        "package_sha256": actual_sha256,
        "apk_split_count": len(apk_members),
        "skin_count": len(skins),
        "skins": skins,
        "source_files": source_files,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_apks", type=Path)
    parser.add_argument("output_json", type=Path)
    args = parser.parse_args()

    try:
        catalog = build_catalog(args.input_apks)
        args.output_json.parent.mkdir(parents=True, exist_ok=True)
        args.output_json.write_text(
            json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
    except (OSError, zipfile.BadZipFile, AetherFXCatalogError) as exc:
        print(f"AetherFX catalog extraction failed: {exc}", file=sys.stderr)
        return 2

    print(
        f"AetherFX catalog extracted: {catalog['skin_count']} unique skins "
        f"from {catalog['apk_split_count']} APK split(s)."
    )
    print(f"Catalog: {args.output_json}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
