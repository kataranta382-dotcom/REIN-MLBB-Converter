"""Read-only inspection of base hero skin files under Art/android/h.

The scanner reads archive member names only. It never extracts, rewrites, or
modifies game assets. A JSON sidecar is written outside the game output ZIP.
"""
from __future__ import annotations

import json
import re
import zipfile
from pathlib import Path, PurePosixPath
from typing import Iterable

MAX_ZIP_ENTRIES = 300_000
MAX_PATH_LENGTH = 1024
HIGH_LOW = re.compile(r"(?:^|_)(?:high|low)(?:_|$)", re.IGNORECASE)


def _is_h_skin_member(raw: str, *, allow_ios: bool = False) -> bool:
    normalized = raw.replace("\\", "/").strip("/")
    if not normalized or len(normalized) > MAX_PATH_LENGTH:
        return False
    parts = [part.casefold() for part in normalized.split("/") if part]
    folder_pair = ("art", "android", "h")
    is_android_h = any(tuple(parts[index:index + 3]) == folder_pair for index in range(max(0, len(parts) - 2)))
    is_ios_h = allow_ios and any(
        tuple(parts[index:index + 3]) == ("art", "ios", "h")
        for index in range(max(0, len(parts) - 2))
    )
    if not (is_android_h or is_ios_h):
        return False

    basename = PurePosixPath(normalized).name
    lower = basename.casefold()
    suffix = PurePosixPath(lower).suffix
    if suffix not in {"", ".add"}:
        return False
    stem = lower[:-len(suffix)] if suffix else lower
    return stem.startswith("hero_") and "_skin" in stem and HIGH_LOW.search(stem) is None


def _archive_names(path: Path) -> list[str]:
    with zipfile.ZipFile(path, "r") as archive:
        infos = archive.infolist()
        if len(infos) > MAX_ZIP_ENTRIES:
            raise ValueError(f"ZIP has {len(infos)} entries; limit is {MAX_ZIP_ENTRIES}.")
        return sorted(
            {
                info.filename.replace("\\", "/")
                for info in infos
                if not info.is_dir() and _is_h_skin_member(info.filename)
            },
            key=str.casefold,
        )


def _directory_names(root: Path) -> list[str]:
    if not root.is_dir():
        return []
    found: set[str] = set()
    for item in root.rglob("*"):
        if item.is_file():
            try:
                relative = item.relative_to(root).as_posix()
            except ValueError:
                continue
            if _is_h_skin_member(relative, allow_ios=True):
                found.add(relative)
    return sorted(found, key=str.casefold)


def inspect_h_folder_skin_assets(input_path: str, converted_root: str, output_directory: str, output_name: str) -> str:
    """Inspect source ZIP/folder and converted tree; return a compact JSON report."""
    source = Path(input_path)
    converted = Path(converted_root)
    destination_dir = Path(output_directory)
    source_names: list[str] = []
    source_status = "not_scanned"
    try:
        if source.is_file() and source.suffix.casefold() == ".zip":
            source_names = _archive_names(source)
            source_status = "indexed" if source_names else "no_base_h_skin_assets"
        elif source.is_dir():
            source_names = _directory_names(source)
            source_status = "indexed" if source_names else "no_base_h_skin_assets"
        else:
            source_status = "unsupported_input"
    except (OSError, zipfile.BadZipFile, ValueError) as exc:
        source_status = f"scan_failed: {type(exc).__name__}: {exc}"

    converted_names = _directory_names(converted)
    converted_status = "indexed" if converted_names else "no_base_h_skin_assets"
    report = {
        "schema_version": 1,
        "scan_method": "read-only ZIP central-directory / converted-tree path inspection",
        "source_input": str(source),
        "source_status": source_status,
        "source_asset_count": len(source_names),
        "source_assets": source_names,
        "converted_root": str(converted),
        "converted_status": converted_status,
        "converted_asset_count": len(converted_names),
        "converted_assets": converted_names,
        "excluded_variants": ["*_high_*", "*_low_*"],
        "asset_folder": "Art/android/h",
    }
    destination_dir.mkdir(parents=True, exist_ok=True)
    stem = Path(output_name).stem or "converted"
    sidecar = destination_dir / f"{stem}.h-folder-assets.json"
    sidecar.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    return json.dumps({
        "ok": True,
        "sidecar": str(sidecar),
        "sourceCount": len(source_names),
        "convertedCount": len(converted_names),
        "sourceStatus": source_status,
        "convertedStatus": converted_status,
    }, ensure_ascii=False)
