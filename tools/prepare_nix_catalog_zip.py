#!/usr/bin/env python3
"""Validate and stage the current NIX Vault catalog snapshot from its extracted ZIP."""
from __future__ import annotations

import hashlib
import json
import pathlib
import shutil
import sys
import zipfile

EXPECTED_GIT_BLOB_SHA1 = "498ceccb1cc5c05deb99bc0f71d16c5bc7ea6858"
EXPECTED_SKINS = 1554
EXPECTED_SCRIPTS = 973
EXPECTED_REPOSITORIES = 6
EXPECTED_ARCHIVE_JSON_FILES = 141
EXPECTED_VISUAL_FILES = 133
REQUIRED_FILES = (
    "skins_index.json",
    "mlbb/script_skin_index.json",
    "mlbb/skins_en_US.json",
    "mlbb/heroes_en_US.json",
    "mlbb/hero_asset_manifest.json",
    "latest_skins_fallback.json",
    "remote_config.json",
    "loading_intro.json",
)


def _git_blob_sha1(payload: bytes) -> str:
    header = f"blob {len(payload)}\0".encode("ascii")
    return hashlib.sha1(header + payload).hexdigest()


def _safe_name(name: str) -> pathlib.PurePosixPath:
    normalized = name.replace("\\", "/")
    path = pathlib.PurePosixPath(normalized)
    if path.is_absolute() or any(part in ("", ".", "..") for part in path.parts):
        raise ValueError(f"Unsafe ZIP member path: {name}")
    if not normalized.lower().endswith(".json"):
        raise ValueError(f"Unexpected non-JSON catalog member: {name}")
    return path


def _read_json(archive: zipfile.ZipFile, name: str):
    try:
        return json.loads(archive.read(name).decode("utf-8"))
    except KeyError as exc:
        raise ValueError(f"Missing catalog file: {name}") from exc
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError(f"Invalid JSON in {name}: {exc}") from exc


def extract_catalog(source: pathlib.Path, output: pathlib.Path, *, verify_source: bool = True) -> dict:
    payload = source.read_bytes()
    digest = _git_blob_sha1(payload)
    if verify_source and digest != EXPECTED_GIT_BLOB_SHA1:
        raise ValueError(
            "NIX catalog ZIP source revision mismatch: "
            f"expected Git blob {EXPECTED_GIT_BLOB_SHA1}, got {digest}"
        )

    with zipfile.ZipFile(source) as archive:
        members = [item for item in archive.infolist() if not item.is_dir()]
        names = [item.filename for item in members]
        if len(names) != len(set(names)):
            raise ValueError("NIX catalog ZIP contains duplicate paths")
        for name in names:
            _safe_name(name)
        missing = [name for name in REQUIRED_FILES if name not in names]
        if missing:
            raise ValueError("NIX catalog ZIP is missing required files: " + ", ".join(missing))

        skins = _read_json(archive, "skins_index.json")
        scripts = _read_json(archive, "mlbb/script_skin_index.json")
        skin_rows = skins.get("skins") if isinstance(skins, dict) else None
        script_rows = scripts.get("records") if isinstance(scripts, dict) else None
        repositories = scripts.get("repositories") if isinstance(scripts, dict) else None
        if not isinstance(skin_rows, list) or len(skin_rows) != EXPECTED_SKINS:
            actual = len(skin_rows) if isinstance(skin_rows, list) else "invalid"
            raise ValueError(f"NIX skin count mismatch: expected {EXPECTED_SKINS}, got {actual}")
        if not isinstance(script_rows, list) or len(script_rows) != EXPECTED_SCRIPTS:
            actual = len(script_rows) if isinstance(script_rows, list) else "invalid"
            raise ValueError(f"NIX script mapping count mismatch: expected {EXPECTED_SCRIPTS}, got {actual}")
        if not isinstance(repositories, dict) or len(repositories) != EXPECTED_REPOSITORIES:
            actual = len(repositories) if isinstance(repositories, dict) else "invalid"
            raise ValueError(f"NIX repository count mismatch: expected {EXPECTED_REPOSITORIES}, got {actual}")

        for index, row in enumerate(skin_rows):
            if not isinstance(row, dict) or not all(
                isinstance(row.get(key), str) and row[key] for key in ("id", "hero", "name")
            ):
                raise ValueError(f"Invalid NIX skin record at index {index}")
        for index, row in enumerate(script_rows):
            required = ("role", "repository", "hero", "skin", "archive_name", "download_url")
            if not isinstance(row, dict) or not all(
                isinstance(row.get(key), str) and row[key] for key in required
            ):
                raise ValueError(f"Invalid NIX script mapping at index {index}")
            if not isinstance(row.get("script_id"), int) or isinstance(row.get("script_id"), bool):
                raise ValueError(f"Invalid script_id in NIX mapping at index {index}")

        visual_count = sum(name.startswith("visual/") for name in names)
        if len(names) != EXPECTED_ARCHIVE_JSON_FILES:
            raise ValueError(
                f"NIX archive file count mismatch: expected {EXPECTED_ARCHIVE_JSON_FILES}, got {len(names)}"
            )
        if visual_count != EXPECTED_VISUAL_FILES:
            raise ValueError(
                f"NIX visual catalog count mismatch: expected {EXPECTED_VISUAL_FILES}, got {visual_count}"
            )

        destination = output / "NIXLatest"
        if destination.exists():
            shutil.rmtree(destination)
        destination.mkdir(parents=True, exist_ok=True)
        copied = []
        for item in members:
            relative = _safe_name(item.filename)
            data = archive.read(item)
            target = destination.joinpath(*relative.parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            copied.append({
                "path": relative.as_posix(),
                "size": len(data),
                "sha256": hashlib.sha256(data).hexdigest(),
            })

        (destination / "nix_skins_index.json").write_text(
            json.dumps(skins, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        (destination / "nix_script_skin_index.json").write_text(
            json.dumps(scripts, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        manifest = {
            "schema_version": 1,
            "source": "REFERENCE/NIX_Vault_catalog_extract.zip",
            "source_git_blob_sha1": digest,
            "archive_json_files": len(names),
            "visual_files": visual_count,
            "skin_records": len(skin_rows),
            "script_mappings": len(script_rows),
            "repositories": len(repositories),
            "copied_files": copied,
        }
        (destination / "nix_latest_catalog_manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        return manifest


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare_nix_catalog_zip.py INPUT.zip OUTPUT_CATALOG_DIRECTORY")
    source = pathlib.Path(sys.argv[1])
    output = pathlib.Path(sys.argv[2])
    try:
        manifest = extract_catalog(source, output)
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        raise SystemExit(f"NIX ZIP catalog extraction failed: {exc}") from exc
    print(
        "NIX ZIP CATALOG VERIFIED: "
        f"{manifest['skin_records']} skins, {manifest['script_mappings']} script mappings, "
        f"{manifest['repositories']} repositories, {manifest['visual_files']} hero visual files."
    )
    print(f"Extracted {manifest['archive_json_files']} JSON resources into {output / 'NIXLatest'}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
