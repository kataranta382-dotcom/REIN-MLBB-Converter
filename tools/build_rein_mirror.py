#!/usr/bin/env python3
"""Build a static REIN mirror from an explicit, rights-cleared source manifest."""
from __future__ import annotations

import argparse
import hashlib
import json
import mimetypes
import os
import re
import shutil
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

ALLOWED_RIGHTS = {"authorized", "permission_granted", "user_owned", "public_domain"}
ARTWORK_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp"}
CHUNK_SIZE = 1024 * 1024
MAX_PACKAGE_BYTES = 1_500_000_000
MAX_ARTWORK_BYTES = 20_000_000


class MirrorError(ValueError):
    """A source manifest or remote file failed validation."""


def validate_https_url(raw: str, field_name: str = "URL") -> str:
    value = str(raw or "").strip()
    try:
        parsed = urllib.parse.urlsplit(value)
    except ValueError as exc:
        raise MirrorError(f"{field_name} is invalid: {exc}") from exc
    if parsed.scheme.lower() != "https" or not parsed.hostname:
        raise MirrorError(f"{field_name} must be an absolute HTTPS URL.")
    if parsed.username or parsed.password:
        raise MirrorError(f"{field_name} must not embed credentials.")
    return value


def validate_rights(value: str | None) -> str:
    rights = str(value or "").strip().lower()
    if rights not in ALLOWED_RIGHTS:
        choices = ", ".join(sorted(ALLOWED_RIGHTS))
        raise MirrorError(f"Binary mirror requires an explicit rights value: {choices}.")
    return rights


def safe_filename(raw: str, extension: str | None = None) -> str:
    value = urllib.parse.unquote(str(raw or "")).replace("\\", "/")
    name = Path(value).name.strip()
    name = re.sub(r"[^A-Za-z0-9._ -]", "_", name).strip(" .")
    if not name or name in {".", ".."}:
        raise MirrorError("A safe, non-empty filename is required.")
    if extension and Path(name).suffix.lower() != extension:
        raise MirrorError(f"Filename must use the {extension} extension.")
    return name[:180]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while True:
            chunk = handle.read(CHUNK_SIZE)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


class HTTPSOnlyRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        validate_https_url(newurl, "Redirect URL")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def download_to_temp(url: str, temp_dir: Path, max_bytes: int) -> tuple[Path, str, int, str, str]:
    validate_https_url(url, "Source URL")
    opener = urllib.request.build_opener(HTTPSOnlyRedirectHandler())
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "REINMirrorBuilder/1.0", "Accept": "*/*"},
        method="GET",
    )
    file_descriptor, temp_name = tempfile.mkstemp(prefix="rein-mirror-", suffix=".part", dir=temp_dir)
    temp_path = Path(temp_name)
    digest = hashlib.sha256()
    total = 0
    try:
        with os.fdopen(file_descriptor, "wb") as output, opener.open(request, timeout=60) as response:
            final_url = validate_https_url(response.geturl(), "Final source URL")
            content_length = response.headers.get("Content-Length")
            if content_length and int(content_length) > max_bytes:
                raise MirrorError(f"Remote file exceeds the {max_bytes:,}-byte limit.")
            content_type = response.headers.get_content_type().lower()
            while True:
                chunk = response.read(CHUNK_SIZE)
                if not chunk:
                    break
                total += len(chunk)
                if total > max_bytes:
                    raise MirrorError(f"Remote file exceeds the {max_bytes:,}-byte limit.")
                digest.update(chunk)
                output.write(chunk)
        if total == 0:
            raise MirrorError("Remote file is empty.")
        return temp_path, digest.hexdigest(), total, final_url, content_type
    except Exception:
        temp_path.unlink(missing_ok=True)
        raise


def mirror_package(url: str, filename: str, output_dir: Path, temp_dir: Path) -> dict[str, Any]:
    url = validate_https_url(url, "sourceURL")
    name = safe_filename(filename or Path(urllib.parse.urlsplit(url).path).name, ".zip")
    temporary, digest, size, final_url, _content_type = download_to_temp(url, temp_dir, MAX_PACKAGE_BYTES)
    destination = output_dir / "packages" / digest / name
    try:
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists():
            destination.unlink()
        shutil.move(str(temporary), destination)
    finally:
        temporary.unlink(missing_ok=True)
    return {
        "filename": name,
        "sha256": digest,
        "sizeBytes": size,
        "downloadURL": f"packages/{digest}/{urllib.parse.quote(name)}",
        "sourceURL": final_url,
    }


def mirror_artwork(url: str, output_dir: Path, temp_dir: Path) -> dict[str, str] | None:
    url = validate_https_url(url, "previewURL")
    temporary, digest, _size, final_url, content_type = download_to_temp(url, temp_dir, MAX_ARTWORK_BYTES)
    try:
        extension = Path(urllib.parse.urlsplit(final_url).path).suffix.lower()
        if extension not in ARTWORK_EXTENSIONS:
            extension = (mimetypes.guess_extension(content_type) or "").lower()
        if extension not in ARTWORK_EXTENSIONS or not content_type.startswith("image/"):
            return None
        destination = output_dir / "artwork" / f"{digest}{extension}"
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists():
            destination.unlink()
        shutil.move(str(temporary), destination)
        return {
            "previewURL": f"artwork/{digest}{extension}",
            "previewSHA256": digest,
            "previewSourceURL": final_url,
        }
    finally:
        temporary.unlink(missing_ok=True)


def load_source_manifest(path: Path) -> list[dict[str, Any]]:
    try:
        root = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise MirrorError(f"Could not read source manifest: {exc}") from exc
    if not isinstance(root, dict) or root.get("schemaVersion") != 1:
        raise MirrorError("Source manifest must be an object with schemaVersion 1.")
    rows = root.get("entries")
    if not isinstance(rows, list):
        raise MirrorError("Source manifest must contain an entries array.")
    return rows


def build_manifest(source_path: Path, output_dir: Path, public_base_url: str) -> dict[str, Any]:
    base = validate_https_url(public_base_url, "publicBaseURL").rstrip("/")
    rows = load_source_manifest(source_path)
    output_dir.mkdir(parents=True, exist_ok=True)
    temp_dir = output_dir / ".tmp"
    temp_dir.mkdir(parents=True, exist_ok=True)

    entries: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for index, row in enumerate(rows):
        if not isinstance(row, dict):
            raise MirrorError(f"Entry {index} must be an object.")
        entry_id = str(row.get("id") or "").strip()
        if not entry_id or len(entry_id) > 180 or entry_id in seen_ids:
            raise MirrorError(f"Entry {index} has a missing, oversized, or duplicate id.")
        seen_ids.add(entry_id)

        source_url = str(row.get("sourceURL") or "").strip()
        preview_url = str(row.get("previewURL") or "").strip()
        output: dict[str, Any] = {
            "id": entry_id,
            "source": str(row.get("source") or "User supplied source").strip(),
            "category": str(row.get("category") or "Skins").strip(),
            "hero": str(row.get("hero") or "").strip(),
            "skin": str(row.get("skin") or "").strip(),
            "version": str(row.get("version") or "").strip(),
            "updatedAt": str(row.get("updatedAt") or "").strip(),
        }

        if source_url or preview_url:
            output["rights"] = validate_rights(row.get("rights"))

        if source_url:
            package = mirror_package(
                source_url,
                str(row.get("filename") or Path(urllib.parse.urlsplit(source_url).path).name),
                output_dir,
                temp_dir,
            )
            output.update(package)
            output["downloadURL"] = f"{base}/{package['downloadURL']}"
        elif row.get("filename"):
            output["filename"] = safe_filename(str(row["filename"]))

        if preview_url:
            artwork = mirror_artwork(preview_url, output_dir, temp_dir)
            if artwork:
                output.update(artwork)
                output["previewURL"] = f"{base}/{artwork['previewURL']}"

        entries.append({key: value for key, value in output.items() if value != ""})

    manifest = {
        "schemaVersion": 1,
        "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "entries": entries,
    }
    manifest_path = output_dir / "manifest.json"
    temporary_manifest = output_dir / "manifest.json.tmp"
    temporary_manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary_manifest.replace(manifest_path)

    catalog_dir = output_dir / "catalog"
    catalog_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source_path, catalog_dir / "source-manifest.json")
    for child in list(temp_dir.iterdir()):
        child.unlink(missing_ok=True)
    temp_dir.rmdir()
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-manifest", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--public-base-url", required=True)
    args = parser.parse_args()

    try:
        manifest = build_manifest(args.source_manifest, args.output_dir, args.public_base_url)
    except (MirrorError, OSError, urllib.error.URLError, TimeoutError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    package_count = sum(1 for item in manifest["entries"] if item.get("downloadURL"))
    artwork_count = sum(1 for item in manifest["entries"] if item.get("previewURL"))
    print(
        f"REIN mirror built: {len(manifest['entries'])} catalog entries, "
        f"{package_count} ZIP packages, {artwork_count} artwork files."
    )
    print(f"Manifest: {args.output_dir / 'manifest.json'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
