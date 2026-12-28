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


def parse_swift_entry_file(path: Path, required: set[str], optional: set[str]) -> list[dict[str, object]]:
    rows: list[dict[str, object]] = []
    field_pattern = re.compile(r'([A-Za-z][A-Za-z0-9]*):\\s*("(?:\\\\.|[^"\\\\])*"|nil)')
    for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if ".init(" not in line:
            continue
        values: dict[str, object] = {}
        for match in field_pattern.finditer(line):
            raw = match.group(2)
            values[match.group(1)] = None if raw == "nil" else json.loads(raw)
        missing = required.difference(values)
        if missing:
            raise SystemExit(f"Could not parse {path.name}:{line_number}; missing {', '.join(sorted(missing))}.")
        for name in optional:
            values.setdefault(name, None)
        rows.append(values)
    if not rows:
        raise SystemExit(f"No catalog rows could be parsed from {path}.")
    return rows


def generated_static_resources() -> dict[str, bytes]:
    skin_path = ROOT / "ios" / "Sources" / "REINSkinCatalogData.swift"
    community_path = ROOT / "ios" / "Sources" / "REINCommunityPackageCatalog.swift"
    skin_rows = parse_swift_entry_file(
        skin_path,
        {"id", "hero", "skin", "source", "url"},
        {"fromSkin", "imageURL"},
    )
    community_rows = parse_swift_entry_file(
        community_path,
        {"id", "category", "hero", "skin", "source", "url"},
        {"imageURL", "fromSkin", "catalogSkinID", "fromSkinTier", "linkURL"},
    )
    return {
        "Catalog/rein_skin_catalog_static.json": json.dumps(skin_rows, ensure_ascii=False, separators=(",", ":")).encode("utf-8"),
        "Catalog/rein_community_package_catalog.json": json.dumps(community_rows, ensure_ascii=False, separators=(",", ":")).encode("utf-8"),
    }


def validate_resources(items: list[tuple[str, Path]], generated: dict[str, bytes]) -> None:
    bin_parts = sorted(
        (path for name, path in items if Path(name).name.startswith("rein_skins_3_catalog_part_") and name.endswith(".bin")),
        key=lambda p: p.name,
    )
    if bin_parts:
        try:
            combined = b"".join(path.read_bytes() for path in bin_parts)
            root = json.loads(zlib.decompress(combined).decode("utf-8"))
            if not isinstance(root.get("heroes"), list) or not root["heroes"]:
                raise ValueError("missing heroes array")
        except Exception as exc:
            raise SystemExit(f"NutCracker compressed catalog validation failed: {exc}") from exc

    json_count = 0
    for name, path in items:
        if not name.lower().endswith(".json"):
            continue
        json_count += 1
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:
            raise SystemExit(f"Invalid JSON resource {name}: {exc}") from exc
    for name, data in generated.items():
        try:
            rows = json.loads(data.decode("utf-8"))
            if not isinstance(rows, list) or not rows:
                raise ValueError("expected a non-empty JSON array")
        except Exception as exc:
            raise SystemExit(f"Generated resource {name} is invalid: {exc}") from exc
    if json_count == 0:
        raise SystemExit("No JSON resources were found.")
    print(f"Validated {json_count} source JSON resources, {len(generated)} generated JSON resources, and {len(bin_parts)} NutCracker chunks.")


def build_archive(items: list[tuple[str, Path]], generated: dict[str, bytes], output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for archive_name, path in items:
            archive.write(path, archive_name)
        for archive_name, data in generated.items():
            archive.writestr(archive_name, data)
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

    status, body = supabase_request(
        url, key, "PUT", f"/storage/v1/object/{BUCKET}/{OBJECT}",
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
    generated = generated_static_resources()
    validate_resources(items, generated)
    output = Path(args.output).resolve()
    build_archive(items, generated, output)
    if args.upload:
        upload_archive(output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
