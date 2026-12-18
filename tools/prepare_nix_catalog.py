#!/usr/bin/env python3
"""Extract the two verified NIX catalog JSON files from the private .apks release."""
from __future__ import annotations

import hashlib
import io
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

EXPECTED_SHA256 = "b1e29bcf2a726481ae389ff82ff3a55c0379c438b7e6f674233e2530d5bbe1cc"
SKIN_PATH = "assets/flutter_assets/assets/data/skins_index.json"
SCRIPT_PATH = "assets/flutter_assets/assets/data/mlbb/script_skin_index.json"
URL_PATTERN = re.compile(rb"""https?://[^\x00\s"'<>]{5,300}""", re.IGNORECASE)


def extract_embedded_http_urls(payload: bytes) -> set[str]:
    """Find complete HTTP(S) strings embedded in binary or text APK resources."""
    urls = set()
    for match in URL_PATTERN.findall(payload):
        candidate = match.decode("utf-8", errors="ignore").rstrip(".,);]")
        if candidate:
            urls.add(candidate)
    return urls


MLBBDEX_API = "https://mlbbdex.com/api/v1"


def _fetch_json(url: str) -> dict | list | None:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "REIN-MLBB-Converter/1.0 (+MLBB skin catalog; source attribution: MLBBDex)"},
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            if response.status != 200:
                return None
            return json.loads(response.read().decode("utf-8"))
    except (urllib.error.URLError, TimeoutError, OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"MLBBDex request failed for {url}: {exc}")
        return None


def _unwrap_data(payload):
    if isinstance(payload, dict) and "data" in payload:
        return payload["data"]
    return payload


def _norm(value) -> str:
    return re.sub(r"[^a-z0-9]+", "", str(value or "").lower())


def _walk_dicts(value):
    if isinstance(value, dict):
        yield value
        for nested in value.values():
            yield from _walk_dicts(nested)
    elif isinstance(value, list):
        for nested in value:
            yield from _walk_dicts(nested)


def _find_url(value):
    """Resolve an image URL from MLBBDex fields, including its relative /visuels paths."""
    if isinstance(value, str):
        candidate = value.strip()
        if not candidate:
            return None
        parsed = urllib.parse.urlsplit(candidate)
        if parsed.scheme in {"http", "https"} and parsed.netloc:
            # AsyncImage and iOS App Transport Security require HTTPS URLs.
            if parsed.scheme == "http" and parsed.hostname == "mlbbdex.com":
                return urllib.parse.urlunsplit(("https", parsed.netloc, parsed.path, parsed.query, parsed.fragment))
            return candidate if parsed.scheme == "https" else None
        if candidate.startswith(("/", "./")) or re.search(r"\.(?:avif|gif|jpe?g|png|webp)(?:[?#]|$)", candidate, re.IGNORECASE):
            resolved = urllib.parse.urljoin("https://mlbbdex.com/", candidate)
            parsed_resolved = urllib.parse.urlsplit(resolved)
            return resolved if parsed_resolved.scheme == "https" and parsed_resolved.netloc else None
    elif isinstance(value, dict):
        for key in ("url", "src", "original", "large", "full", "href", "webp", "image"):
            candidate = _find_url(value.get(key))
            if candidate:
                return candidate
    elif isinstance(value, list):
        for item in value:
            candidate = _find_url(item)
            if candidate:
                return candidate
    return None


def _skin_art_from_profile(profile, hero_name: str, hero_slug: str) -> dict[str, str]:
    """Map MLBBDex's actual skin IDs and illustrations to normalized skin names."""
    data = _unwrap_data(profile)
    if not isinstance(data, dict):
        return {}

    result: dict[str, str] = {}
    images = data.get("images") if isinstance(data.get("images"), dict) else {}
    skin_images = images.get("skins") if isinstance(images.get("skins"), dict) else {}
    illustrations = data.get("illustrations") if isinstance(data.get("illustrations"), dict) else {}
    skin_records = data.get("skins") if isinstance(data.get("skins"), list) else []

    # The public API stores skin metadata and artwork separately:
    # skins[] contains {id, name}; images.skins maps the ID to a relative URL;
    # illustrations maps the exact skin name to another relative URL.
    for skin in skin_records:
        if not isinstance(skin, dict):
            continue
        name = skin.get("name") or skin.get("skin") or skin.get("title")
        if not isinstance(name, str) or not name.strip():
            continue
        skin_id = skin.get("id")
        # Prefer the named skin illustration (full artwork); fall back to
        # the numeric skin image when the profile has no illustration entry.
        image_value = illustrations.get(name)
        if image_value is None and skin_id is not None:
            image_value = skin_images.get(str(skin_id))
        if image_value is None:
            for key in ("artwork", "image", "poster", "splash", "cover", "visual", "portrait", "thumbnail"):
                image_value = skin.get(key)
                if image_value is not None:
                    break
        url = _find_url(image_value)
        if url:
            result[_norm(name)] = url

    # Retain compatibility with alternate profile versions that embed artwork
    # directly inside each skin object instead of the images/illustrations maps.
    allowed_heroes = {_norm(hero_name), _norm(hero_slug)}
    for item in _walk_dicts(data):
        name = item.get("name") or item.get("skin") or item.get("title")
        if not isinstance(name, str) or not name.strip():
            continue
        hero = item.get("hero") or item.get("hero_name") or item.get("character")
        if isinstance(hero, dict):
            hero = hero.get("name") or hero.get("slug")
        if hero and _norm(hero) not in allowed_heroes:
            continue
        if _norm(name) in result:
            continue
        for key in ("artwork", "image", "poster", "splash", "cover", "visual", "portrait", "thumbnail"):
            url = _find_url(item.get(key))
            if url:
                result[_norm(name)] = url
                break

    # Illustration labels sometimes differ only by punctuation/case from
    # the NIX record; normalize the map keys without guessing partial matches.
    for name, image_value in illustrations.items():
        if not isinstance(name, str) or not name.strip():
            continue
        result.setdefault(_norm(name), _find_url(image_value))
    return {name: url for name, url in result.items() if url}


def _record_hero_name(record: dict) -> str:
    for key in ("hero", "hero_name", "heroName", "character"):
        value = record.get(key)
        if isinstance(value, dict):
            value = value.get("name") or value.get("slug")
        if isinstance(value, str) and value.strip():
            return value.strip()
    return ""


def _record_skin_name(record: dict) -> str:
    for key in ("name", "skin", "skin_name", "skinName", "title"):
        value = record.get(key)
        if isinstance(value, str) and value.strip():
            return value.strip()
    return ""


def enrich_nix_skin_artwork(records: list[dict]) -> tuple[int, dict]:
    """Use MLBBDex's public hero/skin artwork API when NIX stores relative paths."""
    missing = [
        record for record in records
        if isinstance(record, dict)
        and not (
            isinstance(record.get("image"), str)
            and record["image"].strip().lower().startswith("https://")
        )
    ]
    if not missing:
        return 0, {"provider": "NIX", "missingBefore": 0, "matched": 0}

    hero_list_payload = _fetch_json(f"{MLBBDEX_API}/heroes")
    hero_list = _unwrap_data(hero_list_payload)
    if not isinstance(hero_list, list):
        return 0, {"provider": "MLBBDex fallback unavailable", "missingBefore": len(missing), "matched": 0}

    hero_lookup = {}
    for hero in hero_list:
        if not isinstance(hero, dict):
            continue
        slug = hero.get("slug") or hero.get("id")
        name = hero.get("name") or hero.get("hero")
        if isinstance(slug, str) and isinstance(name, str):
            hero_lookup[_norm(name)] = (slug, name)

    needed = {}
    for record in missing:
        hero_name = _record_hero_name(record)
        hero_key = _norm(hero_name)
        if hero_key in hero_lookup:
            slug, canonical_name = hero_lookup[hero_key]
            needed[slug] = canonical_name

    artwork_by_hero = {}
    failed_profiles = []
    # Hero profiles contain the full skin/artwork maps, so fetch only the
    # profiles actually needed by this NIX catalog. Bound concurrency to avoid
    # serial 15-second timeouts while remaining polite to the public API.
    from concurrent.futures import ThreadPoolExecutor, as_completed

    with ThreadPoolExecutor(max_workers=8) as executor:
        pending = {
            executor.submit(
                _fetch_json,
                f"{MLBBDEX_API}/heroes/{urllib.parse.quote(slug, safe='')}",
            ): (slug, hero_name)
            for slug, hero_name in sorted(needed.items())
        }
        for future in as_completed(pending):
            slug, hero_name = pending[future]
            try:
                profile = future.result()
            except Exception as exc:
                print(f"MLBBDex profile fetch failed for {hero_name} ({slug}): {exc}")
                profile = None
            if profile is None:
                failed_profiles.append(hero_name)
                continue
            artwork_by_hero[slug] = _skin_art_from_profile(profile, hero_name, slug)

    matched = 0
    unmatched = []
    for record in missing:
        hero_name = _record_hero_name(record)
        skin_name = _record_skin_name(record)
        hero_key = _norm(hero_name)
        hero_entry = hero_lookup.get(hero_key)
        if not hero_entry:
            unmatched.append(f"{hero_name} / {skin_name}")
            continue
        slug, _ = hero_entry
        image = artwork_by_hero.get(slug, {}).get(_norm(skin_name))
        if image:
            record["image"] = image
            record["source"] = "MLBBDex artwork fallback"
            matched += 1
        else:
            unmatched.append(f"{record.get('hero')} / {record.get('name')}")

    return matched, {
        "provider": "MLBBDex public API",
        "api": MLBBDEX_API,
        "license": "CC BY-SA (community-wiki-derived data; retain attribution)",
        "missingBefore": len(missing),
        "heroProfilesFetched": len(artwork_by_hero),
        "heroProfilesFailed": failed_profiles,
        "matched": matched,
        "unmatchedCount": len(unmatched),
        "unmatchedSamples": unmatched[:30],
    }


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
            # NIX's skin index stores relative Splash image paths rather than
            # absolute URLs. Flutter's compiled libapp.so may live in an ABI
            # config split instead of base.apk, so inspect every APK in the
            # .apks container for the CDN/API host used to resolve those paths.
            all_apk_names = [
                name for name in bundle.namelist()
                if name.lower().endswith(".apk")
            ]
            discovered_urls = set()
            inspected_binaries = []
            inspected_apk_splits = []
            for split_name in all_apk_names:
                try:
                    with zipfile.ZipFile(io.BytesIO(bundle.read(split_name))) as split_apk:
                        inspected_apk_splits.append(split_name)
                        for name in split_apk.namelist():
                            lowered = name.lower()
                            if not (
                                lowered.endswith((".so", ".dex", ".json", ".xml", ".txt", ".yaml", ".yml"))
                                and (
                                    lowered.startswith("lib/")
                                    or "flutter_assets" in lowered
                                    or "assets/data" in lowered
                                )
                            ):
                                continue
                            try:
                                blob = split_apk.read(name)
                            except Exception:
                                continue
                            if lowered.endswith((".so", ".dex")):
                                inspected_binaries.append((split_name, name, len(blob)))
                            discovered_urls.update(extract_embedded_http_urls(blob))
                except zipfile.BadZipFile:
                    print(f"WARNING: NIX split entry is not a readable APK: {split_name}")
            url_hosts = {}
            for candidate in sorted(discovered_urls):
                host_match = re.match(r"https?://([^/:?#]+)", candidate, flags=re.IGNORECASE)
                if host_match:
                    host = host_match.group(1).lower()
                    url_hosts[host] = url_hosts.get(host, 0) + 1
            print(f"NIX APK splits scanned: {inspected_apk_splits}")
            print(f"NIX APK binary/config files scanned: {inspected_binaries}")
            print(f"NIX APK embedded URL hosts: {url_hosts}")
            print(
                "NIX APK URL samples: "
                + json.dumps(sorted(discovered_urls)[:100], ensure_ascii=False)
            )
            image_asset_names = [
                name for name in apk.namelist()
                if pathlib.PurePosixPath(name).suffix.lower() in {
                    ".png", ".jpg", ".jpeg", ".webp", ".avif"
                }
                and ("assets/flutter_assets/" in name or "/res/" in name)
            ]
            print(
                f"NIX APK artwork files: {len(image_asset_names)} candidates; "
                f"samples={image_asset_names[:30]}"
            )
            for source_path, target_name, expected_key, expected_count in (
                (SKIN_PATH, "nix_skins_index.json", "skins", 1554),
                (SCRIPT_PATH, "nix_script_skin_index.json", "records", 973),
            ):
                try:
                    data = apk.read(source_path)
                except KeyError as exc:
                    raise SystemExit(f"Missing NIX catalog resource: {source_path}") from exc
                parsed = json.loads(data)
                records = parsed.get(expected_key)
                if not isinstance(records, list) or len(records) != expected_count:
                    raise SystemExit(
                        f"{target_name} count mismatch: expected {expected_count}, "
                        f"got {len(records) if isinstance(records, list) else 'invalid'}"
                    )
                if expected_key == "skins":
                    dex_matched, dex_audit = enrich_nix_skin_artwork(records)
                    print(
                        f"MLBBDex artwork fallback: matched {dex_matched} additional skins; "
                        f"audit={json.dumps(dex_audit, ensure_ascii=False)}"
                    )
                    (output / "nix_artwork_diagnostics.json").write_text(
                        json.dumps(dex_audit, ensure_ascii=False, indent=2),
                        encoding="utf-8",
                    )
                    nonempty_images = [
                        record.get("image")
                        for record in records
                        if isinstance(record, dict) and record.get("image") not in (None, "")
                    ]
                    image_urls = [
                        value for value in nonempty_images
                        if isinstance(value, str)
                        and value.strip().lower().startswith(("https://", "http://"))
                    ]
                    image_key_counts = {}
                    for record in records:
                        if not isinstance(record, dict):
                            continue
                        for key, value in record.items():
                            lowered = str(key).lower()
                            if any(token in lowered for token in ("image", "art", "photo", "portrait", "thumbnail", "cover", "icon")) and value not in (None, ""):
                                image_key_counts[key] = image_key_counts.get(key, 0) + 1
                    print(
                        f"NIX artwork schema: {len(nonempty_images)}/{len(records)} non-empty image values; "
                        f"{len(image_urls)} HTTP(S) image URLs; candidate keys={image_key_counts}"
                    )
                    print(
                        "NIX artwork samples: "
                        + json.dumps(nonempty_images[:8], ensure_ascii=False, default=str)
                    )
                    print(
                        "NIX skin record sample: "
                        + json.dumps(records[0], ensure_ascii=False, default=str)[:2500]
                    )
                (output / target_name).write_bytes(
                    json.dumps(parsed, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
                )
                print(f"{target_name}: {len(records)} records verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
