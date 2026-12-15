from __future__ import annotations

"""Metadata-only AetherFX ZIP scanner.

Reads explicit text metadata from an AetherFX/skin ZIP. It deliberately does
not parse Unity binary bundles, infer IDs from catalog keys, or treat AetherFX
defSid/replaceSid as the same field as the game's Hero ID/Skin ID.
"""

import json
import re
import zipfile
from pathlib import Path, PurePosixPath
from typing import Any


MAX_ARCHIVE_BYTES = 1024 * 1024 * 1024
MAX_ENTRIES = 2000
MAX_UNCOMPRESSED_BYTES = 1024 * 1024 * 1024
MAX_TEXT_FILE_BYTES = 2 * 1024 * 1024
MAX_TOTAL_TEXT_BYTES = 16 * 1024 * 1024
TEXT_SUFFIXES = {".json", ".xml", ".txt", ".cfg", ".ini", ".bytes", ".asset", ".dat"}

_TEXT_PATTERNS = {
    "heroID": re.compile(
        r"(?i)(?<![A-Za-z0-9])(?:i?hero[_-]?id)(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    ),
    "skinID": re.compile(
        r"(?i)(?<![A-Za-z0-9])(?:i?skin[_-]?id|game[_-]?skin[_-]?id)(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    ),
    "defSid": re.compile(
        r"(?i)(?<![A-Za-z0-9])def[_-]?sid(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    ),
    "replaceSid": re.compile(
        r"(?i)(?<![A-Za-z0-9])replace[_-]?sid(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    ),
}


def _positive_id(value: Any) -> str | None:
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        number = value
    elif isinstance(value, str) and value.isascii() and value.isdigit():
        number = int(value)
    else:
        return None
    if number <= 0 or number > 999_999_999:
        return None
    return str(number)


def _walk_json(value: Any, found: dict[str, set[str]]) -> None:
    if isinstance(value, dict):
        for raw_key, raw_value in value.items():
            key = re.sub(r"[^a-z0-9]", "", str(raw_key).casefold())
            field = None
            if key in {"heroid", "iheroid"}:
                field = "heroID"
            elif key in {"skinid", "iskinid", "gameskinid"}:
                field = "skinID"
            elif key == "defsid":
                field = "defSid"
            elif key == "replacesid":
                field = "replaceSid"
            if field:
                parsed = _positive_id(raw_value)
                if parsed:
                    found[field].add(parsed)
            _walk_json(raw_value, found)
    elif isinstance(value, list):
        for item in value:
            _walk_json(item, found)


def scan_aetherfx_archive(path: str) -> dict[str, Any]:
    source = Path(path)
    if not source.is_file():
        raise ValueError("Selected AetherFX archive does not exist.")
    if source.stat().st_size <= 0 or source.stat().st_size > MAX_ARCHIVE_BYTES:
        raise ValueError("AetherFX ZIP must be non-empty and no larger than 1 GB.")
    if not zipfile.is_zipfile(source):
        raise ValueError("Selected AetherFX file is not a valid ZIP archive.")

    found: dict[str, set[str]] = {
        "heroID": set(),
        "skinID": set(),
        "defSid": set(),
        "replaceSid": set(),
    }
    total_uncompressed = 0
    total_text = 0
    text_files = 0
    unity_bundles = 0

    try:
        with zipfile.ZipFile(source, "r") as archive:
            infos = [info for info in archive.infolist() if not info.is_dir()]
            if len(infos) > MAX_ENTRIES:
                raise ValueError(f"AetherFX ZIP contains {len(infos)} files; safe limit is {MAX_ENTRIES}.")
            for info in infos:
                if info.flag_bits & 0x1:
                    continue
                if info.file_size < 0 or info.compress_size < 0:
                    raise ValueError("AetherFX ZIP contains invalid file metadata.")
                total_uncompressed += info.file_size
                if total_uncompressed > MAX_UNCOMPRESSED_BYTES:
                    raise ValueError("AetherFX ZIP expands beyond the safe 1 GB limit.")
                if info.file_size > 1024 * 1024 and info.compress_size == 0:
                    raise ValueError("AetherFX ZIP contains a suspicious compressed entry.")
                if (
                    info.file_size > 1024 * 1024
                    and info.compress_size > 0
                    and info.file_size / info.compress_size > 200
                ):
                    raise ValueError("AetherFX ZIP contains a suspicious compression ratio.")

                name = info.filename.replace("\\", "/")
                posix = PurePosixPath(name)
                if posix.is_absolute() or any(part in {"", ".", ".."} for part in posix.parts):
                    continue
                suffix = posix.suffix.casefold()
                if suffix == ".unity3d":
                    unity_bundles += 1
                    continue
                if suffix not in TEXT_SUFFIXES:
                    continue
                if info.file_size > MAX_TEXT_FILE_BYTES:
                    continue
                if total_text + info.file_size > MAX_TOTAL_TEXT_BYTES:
                    continue

                with archive.open(info, "r") as stream:
                    raw = stream.read(MAX_TEXT_FILE_BYTES + 1)
                if len(raw) > MAX_TEXT_FILE_BYTES:
                    raise ValueError(f"Metadata entry exceeded the safe text-read limit: {info.filename}")
                total_text += len(raw)
                text_files += 1

                try:
                    decoded = raw.decode("utf-8-sig", errors="strict")
                except UnicodeError:
                    continue

                if suffix == ".json":
                    try:
                        _walk_json(json.loads(decoded), found)
                    except (json.JSONDecodeError, UnicodeError):
                        pass
                for field, pattern in _TEXT_PATTERNS.items():
                    found[field].update(
                        match.group(1)
                        for match in pattern.finditer(decoded)
                        if int(match.group(1)) > 0
                    )
    except (zipfile.BadZipFile, EOFError, OSError, RuntimeError) as exc:
        raise ValueError(f"AetherFX ZIP is damaged or cannot be safely read: {exc}") from exc

    conflicts = {key: sorted(values) for key, values in found.items() if len(values) > 1}
    if conflicts:
        details = "; ".join(f"{key}: {', '.join(values)}" for key, values in sorted(conflicts.items()))
        raise ValueError("Ambiguous AetherFX metadata; refusing to guess: " + details)

    result = {
        "ok": True,
        "heroID": next(iter(found["heroID"]), None),
        "skinID": next(iter(found["skinID"]), None),
        "defSid": next(iter(found["defSid"]), None),
        "replaceSid": next(iter(found["replaceSid"]), None),
        "metadataFilesScanned": text_files,
        "unityBundlesFound": unity_bundles,
        "binaryBundleParsing": False,
    }
    result["detectionSource"] = (
        "explicit_game_ids"
        if result["heroID"] or result["skinID"]
        else "aetherfx_sid_metadata"
        if result["defSid"] or result["replaceSid"]
        else "no_explicit_id_metadata"
    )
    if not any(result[key] for key in ("heroID", "skinID", "defSid", "replaceSid")):
        raise ValueError(
            "No explicit Hero ID, Skin ID, defSid, or replaceSid found in ZIP text metadata. "
            "Unity binary bundles were not parsed; no IDs were guessed."
        )
    return result


def scan_aetherfx_archive_json(path: str) -> str:
    try:
        result = scan_aetherfx_archive(path)
        return json.dumps(result, separators=(",", ":"), ensure_ascii=False)
    except Exception as exc:
        return json.dumps({"ok": False, "error": str(exc)}, separators=(",", ":"), ensure_ascii=False)
