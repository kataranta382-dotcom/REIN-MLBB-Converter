#!/usr/bin/env python3
"""Package REIN catalog resources for private Supabase Storage.

The upload uses only environment-provided credentials. No service-role key is
written to the repository or printed to stdout.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import urllib.error
import urllib.request
import zipfile
import zlib
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios" / "Resources" / "Catalog"
NIX = ROOT / "ios" / "Resources" / "NIXVault"
BUCKET = "rein-private-catalog"
OBJECT = "catalog-source.zip"


def collect_files() -> list[tuple[str, Path]]:
    items: list[tuple[str, Path]] = []
    for prefix, directory in (("Catalog", CATALOG), ("NIXVault", NIX)):
        if not directory.exists():
            continue
        for path in sorted(directory.rglob("*")):
            if not path.is_file():
                continue
            if path.suffix.lower() in {".json", ".bin"}:
                relative = path.relative_to(directory).as_posix()
                items.append((f"{prefix}/{relative}", path))
    if not any(name.startswith("Catalog/") and name.endswith(".json") for name, _ in items):
        raise SystemExit("No catalog JSON resources were found.")
    return items


def walk_strings(value: object):
    if isinstance(value, str):
        yield value
    elif isinstance(value, list):
        for item in value:
            yield from walk_strings(item)
    elif isinstance(value, dict):
        for item in value.values():
            yield from walk_strings(item)


def validate_archive_urls(value: object, source_name: str) -> int:
    allowed_exact = {
        "github.com",
        "raw.githubusercontent.com",
        "codeload.github.com",
        "release-assets.githubusercontent.com",
        "objects.githubusercontent.com",
    }
    checked = 0
    for raw in walk_strings(value):
        try:
            parsed = urlparse(raw.strip())
        except Exception:
            continue
        if not parsed.path.lower().endswith((".zip", ".unity3d")):
            continue
        host = (parsed.hostname or "").lower()
        trusted = (
            host in allowed_exact
            or host.endswith(".githubusercontent.com")
            or host.endswith(".supabase.co")
        )
        if parsed.scheme.lower() != "https" or not trusted or parsed.username or parsed.password:
            raise SystemExit(
                f"Unprotected archive URL in {source_name}: "
                f"{host or 'missing host'} (only allowlisted HTTPS ZIP/.unity3d hosts are accepted)."
            )
        checked += 1
    return checked


def validate_resources(items: list[tuple[str, Path]]) -> None:
    names = {name for name, _ in items}
    required_json = {"Catalog/skins.json", "Catalog/skin_upgrades.json"}
    missing_json = sorted(required_json - names)
    if missing_json:
        raise SystemExit("Missing required protected catalog resources: " + ", ".join(missing_json))

    bin_items = [
        (name, path) for name, path in items
        if Path(name).name.startswith("rein_skins_3_catalog_part_") and name.lower().endswith(".bin")
    ]
    expected_parts = [f"Catalog/rein_skins_3_catalog_part_{index:02d}.bin" for index in range(1, 11)]
    actual_parts = sorted(name for name, _ in bin_items)
    if actual_parts != expected_parts:
        raise SystemExit(
            "NutCracker catalog must contain all ten ordered compressed parts (01–10); "
            f"found {len(actual_parts)} part(s)."
        )

    binary_archive_count = 0
    try:
        part_map = {name: path for name, path in bin_items}
        combined = b"".join(part_map[name].read_bytes() for name in expected_parts)
        root = json.loads(zlib.decompress(combined).decode("utf-8"))
        if not isinstance(root, dict) or not isinstance(root.get("heroes"), list) or not root["heroes"]:
            raise ValueError("missing non-empty heroes array")
        binary_archive_count = validate_archive_urls(root, "compressed NutCracker catalog")
    except Exception as exc:
        raise SystemExit(f"NutCracker compressed catalog validation failed: {exc}") from exc

    json_count = 0
    archive_count = binary_archive_count
    for name, path in items:
        if not name.lower().endswith(".json"):
            continue
        json_count += 1
        try:
            root = json.loads(path.read_text(encoding="utf-8"))
            archive_count += validate_archive_urls(root, name)
        except SystemExit:
            raise
        except Exception as exc:
            raise SystemExit(f"Invalid JSON resource {name}: {exc}") from exc
    if json_count == 0:
        raise SystemExit("No JSON resources were found.")
    print(
        f"Validated {json_count} JSON resources, {archive_count} trusted archive URLs, "
        f"and all {len(expected_parts)} NutCracker chunks."
    )

def build_archive(items: list[tuple[str, Path]], output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for archive_name, path in items:
            archive.write(path, archive_name)
    with zipfile.ZipFile(output, "r") as archive:
        bad = archive.testzip()
        if bad:
            raise SystemExit(f"Private catalog ZIP integrity check failed at {bad}")
    print(f"Created private catalog package: {output} ({output.stat().st_size:,} bytes)")


def supabase_request(url: str, key: str, method: str, path: str, data: bytes | None = None,
                     content_type: str = "application/json") -> tuple[int, bytes]:
    request = urllib.request.Request(
        url.rstrip("/") + path,
        data=data,
        method=method,
        headers={
            "apikey": key,
            "Authorization": f"Bearer {key}",
            "Content-Type": content_type,
            "x-upsert": "true",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=90) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


def upload_archive(output: Path) -> None:
    url = os.environ.get("SUPABASE_URL", "").strip()
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not url.startswith("https://") or not key:
        raise SystemExit("Upload requires SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY environment variables.")

    payload = json.dumps({"id": BUCKET, "name": BUCKET, "public": False}).encode("utf-8")
    status, body = supabase_request(url, key, "POST", "/storage/v1/bucket", payload)
    if status not in (200, 201, 409):
        raise SystemExit(f"Could not create/confirm private bucket (HTTP {status}): {body[:500].decode('utf-8', 'replace')}")

    # Never upload protected catalog data until the bucket's privacy is verified.
    status, bucket_body = supabase_request(url, key, "GET", f"/storage/v1/bucket/{BUCKET}")
    if status != 200:
        raise SystemExit(f"Could not verify private bucket visibility (HTTP {status}): {bucket_body[:500].decode('utf-8', 'replace')}")
    try:
        bucket_info = json.loads(bucket_body.decode("utf-8"))
    except Exception as exc:
        raise SystemExit(f"Could not parse Supabase bucket settings: {exc}") from exc
    if bucket_info.get("public") is not False:
        raise SystemExit(
            f"Supabase bucket {BUCKET} is not private. Set it to Private in Supabase Storage before uploading."
        )

    status, body = supabase_request(
        url, key, "POST", f"/storage/v1/object/{BUCKET}/{OBJECT}",
        output.read_bytes(), "application/zip",
    )
    if status not in (200, 201):
        raise SystemExit(f"Private catalog upload failed (HTTP {status}): {body[:500].decode('utf-8', 'replace')}")
    print(f"Uploaded {OBJECT} to private Supabase bucket {BUCKET}.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default=str(ROOT / "build" / OBJECT))
    parser.add_argument("--upload", action="store_true", help="Upload to the existing private REIN Supabase project.")
    args = parser.parse_args()

    items = collect_files()
    validate_resources(items)
    output = Path(args.output).resolve()
    build_archive(items, output)
    if args.upload:
        upload_archive(output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
