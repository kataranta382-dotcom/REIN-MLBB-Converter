#!/usr/bin/env python3
"""Normalize an authorized AetherFX 4.4 Cloud Vault wiki-metadata JSON export.

This tool accepts the already-exported mlbb_hero_wiki_assets.json file only.
It does not call AetherFX endpoints, decrypt aether_vault.enc, create a session,
or derive game replacement IDs / skin ZIP URLs.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
from typing import Any
from urllib.parse import urlsplit

MAX_INPUT_BYTES = 32 * 1024 * 1024
DIRECT_URL_KEYS = ("downloadUrl", "download_url", "zipUrl", "zip_url")


class AetherFX44MetadataError(ValueError):
    pass


def _scalar(value: Any, field: str) -> str:
    if value is None or isinstance(value, (dict, list, bool)):
        raise AetherFX44MetadataError(f"{field} must be a scalar string or number.")
    text = str(value).strip()
    if not text:
        raise AetherFX44MetadataError(f"{field} cannot be empty.")
    return text


def _https_source(row: dict[str, Any]) -> str:
    for key in DIRECT_URL_KEYS:
        value = row.get(key)
        if not isinstance(value, str) or not value.strip():
            continue
        candidate = value.strip()
        parts = urlsplit(candidate)
        if parts.scheme.lower() == "https" and parts.hostname:
            return candidate
    return ""


def normalize_metadata(payload: bytes) -> dict[str, Any]:
    if not payload or len(payload) > MAX_INPUT_BYTES:
        raise AetherFX44MetadataError("Input JSON is empty or exceeds the 32 MiB limit.")
    try:
        root = json.loads(payload.decode("utf-8-sig"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise AetherFX44MetadataError(f"Invalid UTF-8 JSON: {exc}") from exc
    if not isinstance(root, dict) or not isinstance(root.get("heroes"), list):
        raise AetherFX44MetadataError(
            "Expected the AetherFX 4.4 wiki metadata shape: an object containing heroes[].skins[]."
        )

    heroes: list[dict[str, Any]] = []
    seen_heroes: set[str] = set()
    skin_count = 0
    direct_source_count = 0
    metadata_only_count = 0

    for hero_index, raw_hero in enumerate(root["heroes"]):
        if not isinstance(raw_hero, dict):
            raise AetherFX44MetadataError(f"heroes[{hero_index}] must be an object.")
        hero_name_raw = raw_hero.get("hero", raw_hero.get("heroName", raw_hero.get("name")))
        hero_slug_raw = raw_hero.get("slug", raw_hero.get("heroSlug", ""))
        hero_id_raw = raw_hero.get("hero_id", raw_hero.get("heroId"))
        hero_name = _scalar(hero_name_raw, f"heroes[{hero_index}].hero")
        hero_slug = str(hero_slug_raw).strip() if hero_slug_raw is not None else ""
        if not hero_slug:
            hero_slug = hero_name.lower().replace(" ", "_")
        hero_id = str(hero_id_raw).strip() if hero_id_raw is not None else ""
        raw_skins = raw_hero.get("skins")
        if not isinstance(raw_skins, list):
            raise AetherFX44MetadataError(f"heroes[{hero_index}].skins must be an array.")

        hero_key = hero_slug.casefold()
        if hero_key in seen_heroes:
            raise AetherFX44MetadataError(f"Duplicate hero slug: {hero_slug}.")
        seen_heroes.add(hero_key)

        hero_out = dict(raw_hero)
        hero_out["heroName"] = hero_name
        hero_out["heroSlug"] = hero_slug
        if hero_id:
            hero_out["heroId"] = hero_id
        normalized_skins: list[dict[str, Any]] = []
        seen_skins: set[tuple[str, str]] = set()

        for skin_index, raw_skin in enumerate(raw_skins):
            if not isinstance(raw_skin, dict):
                raise AetherFX44MetadataError(
                    f"heroes[{hero_index}].skins[{skin_index}] must be an object."
                )
            skin_id_value = raw_skin.get("skin_id", raw_skin.get("id"))
            skin_name_value = raw_skin.get("skin_name", raw_skin.get("name"))
            skin_id = _scalar(skin_id_value, f"heroes[{hero_index}].skins[{skin_index}].skin_id")
            skin_name = _scalar(skin_name_value, f"heroes[{hero_index}].skins[{skin_index}].skin_name")
            identity = (skin_id, skin_name.casefold())
            if identity in seen_skins:
                raise AetherFX44MetadataError(
                    f"Duplicate skin record for {hero_slug}: {skin_id} / {skin_name}."
                )
            seen_skins.add(identity)

            skin_out = dict(raw_skin)
            skin_out["id"] = skin_id
            skin_out["name"] = skin_name
            if "tier" in raw_skin and "skinTier" not in skin_out:
                skin_out["skinTier"] = raw_skin["tier"]
            if "wiki_skin_id" in raw_skin and "shortId" not in skin_out:
                skin_out["shortId"] = str(raw_skin["wiki_skin_id"])
            if "skin_tag" in raw_skin and "skinTag" not in skin_out:
                skin_out["skinTag"] = raw_skin["skin_tag"]
            if "skin_tag_url" in raw_skin and "skinTagUrl" not in skin_out:
                skin_out["skinTagUrl"] = raw_skin["skin_tag_url"]
            if "portrait_url" in raw_skin and "portraitUrl" not in skin_out:
                skin_out["portraitUrl"] = raw_skin["portrait_url"]
            if "landscape_url" in raw_skin and "landscapeUrl" not in skin_out:
                skin_out["landscapeUrl"] = raw_skin["landscape_url"]
            if "skin_icon_url" in raw_skin and "iconUrl" not in skin_out:
                skin_out["iconUrl"] = raw_skin["skin_icon_url"]
            if "icon_url" in raw_skin and "iconUrl" not in skin_out:
                skin_out["iconUrl"] = raw_skin["icon_url"]
            if "hero_icon_url" in raw_skin and "heroIconUrl" not in skin_out:
                skin_out["heroIconUrl"] = raw_skin["hero_icon_url"]

            # Preserve true binary IDs only if explicitly supplied by the export.
            # Do not map skin_id or wiki_skin_id into defSid / replaceSid.
            source_url = _https_source(raw_skin)
            if source_url:
                direct_source_count += 1
            else:
                metadata_only_count += 1
            normalized_skins.append(skin_out)
            skin_count += 1

        hero_out["skins"] = normalized_skins
        heroes.append(hero_out)

    if skin_count == 0:
        raise AetherFX44MetadataError("The AetherFX metadata export contains no skin records.")

    result = dict(root)
    result.update({
        "schema_version": 1,
        "source": "AetherFX 4.4 Cloud Vault wiki metadata export",
        "metadata_format": "mlbb_hero_wiki_assets.json",
        "heroes": heroes,
        "skin_count": skin_count,
        "explicit_https_download_source_count": direct_source_count,
        "metadata_only_skin_count": metadata_only_count,
        "binary_id_policy": "defSid and replaceSid are retained only when explicitly provided; catalog/wiki IDs are never substituted.",
        "download_url_policy": "Only explicit downloadUrl/download_url/zipUrl/zip_url fields are treated as download candidates; artwork URLs are never converted into ZIP links.",
    })
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_json", type=Path, help="Authorized exported mlbb_hero_wiki_assets.json")
    parser.add_argument("output_json", type=Path, help="Normalized JSON accepted by REIN's AetherFX importer")
    args = parser.parse_args()
    try:
        output = normalize_metadata(args.input_json.read_bytes())
        args.output_json.parent.mkdir(parents=True, exist_ok=True)
        args.output_json.write_text(
            json.dumps(output, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
    except (OSError, AetherFX44MetadataError) as exc:
        print(f"AetherFX 4.4 metadata normalization failed: {exc}", file=sys.stderr)
        return 2
    print(
        f"Normalized {output['skin_count']} skins across {len(output['heroes'])} heroes; "
        f"{output['explicit_https_download_source_count']} explicit HTTPS download source(s), "
        f"{output['metadata_only_skin_count']} metadata-only record(s)."
    )
    print("No ZIP URLs or binary replacement IDs were inferred.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
