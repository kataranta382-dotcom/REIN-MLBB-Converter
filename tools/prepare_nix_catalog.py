#!/usr/bin/env python3
"""Extract the two verified NIX catalog JSON files from the private .apks release."""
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


def extract_embedded_http_urls(payload: bytes) -> set[str]:
    """Find complete HTTP(S) strings embedded in binary or text APK resources."""
    urls = set()
    for match in URL_PATTERN.findall(payload):
        candidate = match.decode("utf-8", errors="ignore").rstrip(".,);]")
        if candidate:
            urls.add(candidate)
    return urls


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
