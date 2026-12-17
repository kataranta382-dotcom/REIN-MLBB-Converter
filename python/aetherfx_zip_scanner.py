from __future__ import annotations

"""Safe AetherFX ZIP preflight and MLBB container inspection.

Reads explicit text metadata, validates MLBB container directories, and parses
verified HeroModelSplit plus the 0x33 indexed-row envelope used by production
HeroCostume/PerformanceTrigger tables. It does not decode opaque row fields,
unpack UnityFS bundles, infer IDs, or conflate AetherFX SIDs with game IDs.
"""

import hashlib
import json
import re
import struct
import zipfile
from pathlib import Path, PurePosixPath
from typing import Any

try:
    from .aetherfx_mlbb_tables import (
        MLBB_MAGIC,
        MLBBTableError,
        TABLE_SIGNATURE,
        parse_hero_model_split,
        parse_indexed_table_033,
        read_mlbb_container,
        read_mlbb_payload,
    )
except ImportError:  # Embedded runtime imports modules from a flat app directory.
    from aetherfx_mlbb_tables import (
        MLBB_MAGIC,
        MLBBTableError,
        TABLE_SIGNATURE,
        parse_hero_model_split,
        parse_indexed_table_033,
        read_mlbb_container,
        read_mlbb_payload,
    )


MAX_ARCHIVE_BYTES = 1024 * 1024 * 1024
MAX_ENTRIES = 2000
MAX_UNCOMPRESSED_BYTES = 1024 * 1024 * 1024
MAX_TEXT_FILE_BYTES = 2 * 1024 * 1024
MAX_TOTAL_TEXT_BYTES = 16 * 1024 * 1024
MAX_MLBB_CONTAINER_BYTES = 64 * 1024 * 1024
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


def _normalized_duplicate_target(filename: str) -> str | None:
    """Return the case-insensitive final iOS target path used by the converter."""
    normalized = str(filename).replace("\\", "/")
    path = PurePosixPath(normalized)
    if path.is_absolute() or any(part in {"", ".", ".."} for part in path.parts):
        return None
    try:
        # Reuse the converter's authoritative Android/iOS/category routing so
        # Scan sees platform aliases that will later converge on one 3105 path.
        from converter_bridge import _normalized_asset_relative_path
        return _normalized_asset_relative_path(path).as_posix().casefold()
    except ImportError:
        # Standalone scanner tests can still report exact/case-only duplicates
        # when the converter bridge is not on the module path.
        return "/".join(part.casefold() for part in path.parts)


def _is_document_singleton_target(target_key: str) -> bool:
    parts = target_key.split("/")
    return (
        len(parts) >= 3
        and parts[-3] == "document"
        and parts[-1] == "document.unity3d"
    )


def _document_source_rank(filename: str) -> int:
    """Mirror converter_bridge's explicit Document source-priority contract."""
    folded = [part.casefold() for part in PurePosixPath(filename.replace("\\", "/")).parts]
    document_indexes = [
        index for index, part in enumerate(folded)
        if part in {"document", "documents"}
    ]
    document_index = document_indexes[-1] if document_indexes else len(folded)
    assets_scoped = "assets" in folded[:document_index]
    if "android" in folded:
        return 4 if not assets_scoped else 3
    if "ios" in folded:
        return 2 if not assets_scoped else 1
    return 0


def _zip_entry_sha256(archive: zipfile.ZipFile, info: zipfile.ZipInfo) -> bytes:
    """Hash one ZIP member incrementally without extracting or changing it."""
    digest = hashlib.sha256()
    with archive.open(info, "r") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest()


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
    mlbb_containers_inspected = 0
    container_summaries: list[str] = []
    duplicate_targets: dict[str, tuple[bytes, str, int]] = {}
    duplicate_identical_count = 0
    duplicate_conflicts: set[str] = set()

    try:
        with zipfile.ZipFile(source, "r") as archive:
            infos = [info for info in archive.infolist() if not info.is_dir()]
            if len(infos) > MAX_ENTRIES:
                raise ValueError(f"AetherFX ZIP contains {len(infos)} files; safe limit is {MAX_ENTRIES}.")
            unity_bundle_paths = {
                PurePosixPath(info.filename.replace("\\", "/")).as_posix().casefold()
                for info in infos
                if PurePosixPath(info.filename.replace("\\", "/")).suffix.casefold() == ".unity3d"
            }
            # Exact basenames anywhere beneath Art/android or Art/ios are valid
            # filename matches; do not assume every package uses the "h" folder.
            art_unity_bundle_basenames = {
                PurePosixPath(info.filename.replace("\\", "/")).name.casefold()
                for info in infos
                if PurePosixPath(info.filename.replace("\\", "/")).suffix.casefold() == ".unity3d"
                and any(part.casefold() == "art" for part in PurePosixPath(info.filename.replace("\\", "/")).parts)
            }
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
                target_key = _normalized_duplicate_target(name)
                if target_key is not None:
                    is_document_singleton = _is_document_singleton_target(target_key)
                    source_rank = _document_source_rank(name) if is_document_singleton else 0
                    previous = duplicate_targets.get(target_key)
                    if previous is None:
                        duplicate_targets[target_key] = (
                            _zip_entry_sha256(archive, info), name, source_rank
                        )
                    else:
                        current_digest = _zip_entry_sha256(archive, info)
                        if current_digest == previous[0]:
                            duplicate_identical_count += 1
                        elif is_document_singleton and source_rank != previous[2]:
                            # This one exception is not a guess: the converter
                            # has a documented priority for the user-edited
                            # top-level Android Document bundle.
                            if source_rank > previous[2]:
                                duplicate_targets[target_key] = (
                                    current_digest, name, source_rank
                                )
                        else:
                            duplicate_conflicts.add(previous[1])
                            duplicate_conflicts.add(name)
                posix = PurePosixPath(name)
                if posix.is_absolute() or any(part in {"", ".", ".."} for part in posix.parts):
                    continue
                suffix = posix.suffix.casefold()
                if suffix == ".unity3d":
                    unity_bundles += 1
                    if info.file_size <= MAX_MLBB_CONTAINER_BYTES:
                        with archive.open(info, "r") as stream:
                            header = stream.read(4)
                            if header == MLBB_MAGIC:
                                raw_container = header + stream.read(MAX_MLBB_CONTAINER_BYTES - 3)
                                if len(raw_container) != info.file_size:
                                    raise ValueError(
                                        f"MLBB container size does not match ZIP metadata: {info.filename}"
                                    )
                                try:
                                    container_entries, _ = read_mlbb_container(raw_container)
                                    entry_names = {entry.name for entry in container_entries}
                                    details = [f"{len(container_entries)} entries"]
                                    if "HeroModelSplit.bytes" in entry_names:
                                        split_payload = read_mlbb_payload(
                                            raw_container, "HeroModelSplit.bytes"
                                        )
                                        split_rows = parse_hero_model_split(split_payload)
                                        details.append(f"HeroModelSplit {len(split_rows)} rows")
                                        if split_rows:
                                            row_summary = ", ".join(
                                                f"{row.skin_id}={row.model_stem}"
                                                for row in split_rows[:12]
                                            )
                                            details.append(row_summary)
                                            def model_bundle_exists(model_stem: str) -> bool:
                                                expected_name = f"{model_stem}.unity3d".casefold()
                                                return expected_name in art_unity_bundle_basenames

                                            def model_bundle_alias_candidate(model_stem: str) -> str | None:
                                                # Some MLBB exports serialize the first skin variant as
                                                # "@i" in the table but "01" in the asset filename.
                                                # Report as a candidate only; never count it as exact.
                                                if "@i" in model_stem.casefold():
                                                    candidate = model_stem.casefold().replace("@i", "01")
                                                    filename = f"{candidate}.unity3d"
                                                    if filename in art_unity_bundle_basenames:
                                                        return filename
                                                return None

                                            matched_models = [
                                                row for row in split_rows
                                                if model_bundle_exists(row.model_stem)
                                            ]
                                            missing_models = [
                                                row for row in split_rows
                                                if not model_bundle_exists(row.model_stem)
                                            ]
                                            alias_candidates = [
                                                (row, model_bundle_alias_candidate(row.model_stem))
                                                for row in missing_models
                                            ]
                                            alias_candidates = [
                                                (row, filename) for row, filename in alias_candidates
                                                if filename is not None
                                            ]
                                            details.append(
                                                f"exact model bundle filenames matched {len(matched_models)}/{len(split_rows)}"
                                            )
                                            if missing_models:
                                                # Filename-only observation: UnityFS payloads are not
                                                # parsed, so this is not proof that a model is absent.
                                                details.append(
                                                    "no exact model bundle filename match: "
                                                    + ", ".join(
                                                        f"{row.skin_id}={row.model_stem}.unity3d"
                                                        for row in missing_models[:12]
                                                    )
                                                    + " (UnityFS contents not inspected)"
                                                )
                                            if alias_candidates:
                                                details.append(
                                                    "possible filename alias candidates (not verified): "
                                                    + ", ".join(
                                                        f"{row.skin_id}={filename}"
                                                        for row, filename in alias_candidates[:12]
                                                    )
                                                    + " (not counted as exact matches)"
                                                )
                                    if "HeroCostume.bytes" in entry_names:
                                        costume_payload = read_mlbb_payload(
                                            raw_container, "HeroCostume.bytes"
                                        )
                                        try:
                                            costume_table = parse_indexed_table_033(
                                                costume_payload
                                            )
                                            details.append(
                                                "HeroCostume indexed 0x33 table: "
                                                f"{len(costume_table.rows)} rows/"
                                                f"{costume_table.column_count} columns "
                                                "(opaque row clone codec verified; field values not decoded)"
                                            )
                                        except MLBBTableError as exc:
                                            details.append(
                                                "HeroCostume present (unsupported indexed layout: "
                                                f"{exc})"
                                            )
                                    for trigger_name in (
                                        "NextTrigger.bytes",
                                        "PerformanceTrigger.bytes",
                                        "SeasonRotationTrigger.bytes",
                                    ):
                                        if trigger_name not in entry_names:
                                            continue
                                        trigger_payload = read_mlbb_payload(
                                            raw_container, trigger_name
                                        )
                                        if (
                                            len(trigger_payload) >= 29
                                            and trigger_payload.startswith(TABLE_SIGNATURE + b"\x00")
                                        ):
                                            trigger_flag = trigger_payload[20]
                                            trigger_rows, trigger_columns = struct.unpack_from(
                                                "<II", trigger_payload, 21
                                            )
                                            if trigger_flag == 0x33:
                                                try:
                                                    trigger_table = parse_indexed_table_033(
                                                        trigger_payload
                                                    )
                                                    trigger_detail = (
                                                        f"{len(trigger_table.rows)} indexed rows"
                                                    )
                                                except MLBBTableError:
                                                    trigger_detail = "indexed row layout not verified"
                                            else:
                                                trigger_detail = "row field layout not decoded"
                                            details.append(
                                                f"{trigger_name} flag=0x{trigger_flag:02x}, "
                                                f"{trigger_rows} rows/{trigger_columns} columns "
                                                f"({trigger_detail})"
                                            )
                                    if "Trigger.bytes" in entry_names:
                                        extra_trigger_count = sum(
                                            name.startswith("Trigger_extra_") for name in entry_names
                                        )
                                        details.append(
                                            f"Trigger present; {extra_trigger_count} Trigger_extra tables (O1Il writer not enabled)"
                                        )
                                    if "BattleSystemConfig.xml" in entry_names:
                                        details.append("BattleSystemConfig present (payload writer not enabled)")
                                    container_summaries.append(
                                        f"{info.filename}: " + "; ".join(details)
                                    )
                                    mlbb_containers_inspected += 1
                                except MLBBTableError as exc:
                                    raise ValueError(
                                        f"Unsupported or malformed MLBB container {info.filename}: {exc}"
                                    ) from exc
                    elif info.filename.casefold().endswith(("/document.unity3d", "/battleconfig.unity3d")):
                        raise ValueError(
                            f"MLBB game-data container exceeds the safe 64 MB inspection limit: {info.filename}"
                        )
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
        "mlbbContainersInspected": mlbb_containers_inspected,
        "containerSummaries": container_summaries,
        "duplicateIdenticalCount": duplicate_identical_count,
        "duplicateConflicts": sorted(duplicate_conflicts, key=lambda value: (value.casefold(), value)),
        "binaryBundleParsing": False,
        "conversionReady": False,
    }
    result["detectionSource"] = (
        "explicit_game_ids"
        if result["heroID"] or result["skinID"]
        else "aetherfx_sid_metadata"
        if result["defSid"] or result["replaceSid"]
        else "mlbb_container_structure_only"
        if mlbb_containers_inspected
        else "no_explicit_id_metadata"
    )
    if not any(result[key] for key in ("heroID", "skinID", "defSid", "replaceSid")) and not mlbb_containers_inspected:
        raise ValueError(
            "No explicit Hero ID, Skin ID, defSid, or replaceSid found, and no valid MLBB container was detected. "
            "Unity asset bundles were not parsed; no IDs were guessed."
        )
    return result


def scan_aetherfx_archive_json(path: str) -> str:
    try:
        result = scan_aetherfx_archive(path)
        return json.dumps(result, separators=(",", ":"), ensure_ascii=False)
    except Exception as exc:
        return json.dumps({"ok": False, "error": str(exc)}, separators=(",", ":"), ensure_ascii=False)
