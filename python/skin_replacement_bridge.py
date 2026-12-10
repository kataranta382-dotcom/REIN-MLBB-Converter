from __future__ import annotations

"""Conservative MLBB skin package overlay.

Only Unity bundles under Assets/Art and Assets/UI are eligible. Audio and all
other files in the base package are preserved byte-for-byte. Bundle mapping
uses exact relative path first, then a unique basename; ambiguous mappings fail.
"""

import copy
import json
import os
import shutil
import zipfile
from pathlib import Path, PurePosixPath


class SkinReplacementError(RuntimeError):
    pass


def _safe_name(name: str) -> str:
    normalized = name.replace("\\", "/")
    path = PurePosixPath(normalized)
    if (not normalized or path.is_absolute()
        or any(part in ("", ".", "..") for part in path.parts)
        or (path.parts and path.parts[0].endswith(":"))):
        raise SkinReplacementError(f"Unsafe ZIP path: {name}")
    return path.as_posix()


def _canonical_game_asset_path(name: str) -> str:
    """Normalize MLBB output paths without altering file payloads.

    The game package contract uses lowercase assets and ios path components
    while retaining the category names Art/UI/Audio/Document.
    Non-game paths (previews, metadata, etc.) are left unchanged.
    """
    safe = _safe_name(name)
    parts = list(PurePosixPath(safe).parts)
    try:
        dragon_index = next(
            index for index, part in enumerate(parts)
            if part.casefold() == "dragon2017"
        )
    except StopIteration:
        return safe

    categories = {
        "art": "Art",
        "ui": "UI",
        "audio": "Audio",
        "document": "Document",
    }
    for index in range(dragon_index + 1, len(parts)):
        folded = parts[index].casefold()
        if folded == "assets":
            parts[index] = "assets"
        elif folded in categories:
            parts[index] = categories[folded]
        elif folded in {"ios", "android"}:
            parts[index] = "ios"
    return PurePosixPath(*parts).as_posix()


def _group(name: str) -> str | None:
    parts = [part.casefold() for part in PurePosixPath(name).parts]
    for index, part in enumerate(parts):
        if part == "assets" and index + 1 < len(parts):
            folder = parts[index + 1]
            if folder == "art":
                return "art"
            if folder == "ui":
                return "ui"
    if "art" in parts:
        return "art"
    if "ui" in parts:
        return "ui"
    return None


def _bundle_index(archive: zipfile.ZipFile, enabled: set[str]) -> dict[str, list[str]]:
    result: dict[str, list[str]] = {}
    for info in archive.infolist():
        if info.is_dir():
            continue
        name = _canonical_game_asset_path(info.filename)
        group = _group(name)
        if name.casefold().endswith(".unity3d") and group in enabled:
            result.setdefault(name.casefold(), []).append(name)
    return result


def merge_skin_packages(base_zip: str, replacement_zip: str, output_zip: str,
                        include_art: bool = True, include_ui: bool = True) -> dict:
    base_path, replacement_path, output_path = map(Path, (base_zip, replacement_zip, output_zip))
    if not base_path.is_file() or not replacement_path.is_file():
        raise SkinReplacementError("Both base and replacement ZIP packages are required.")
    if base_path.resolve() == output_path.resolve() or replacement_path.resolve() == output_path.resolve():
        raise SkinReplacementError("Output must be different from both input packages.")
    enabled = set()
    if include_art:
        enabled.add("art")
    if include_ui:
        enabled.add("ui")
    if not enabled:
        raise SkinReplacementError("Select Model/Skill Effects (Art), UI, or both.")

    output_path.parent.mkdir(parents=True, exist_ok=True)
    temp = output_path.with_name(output_path.name + ".tmp")
    try:
        with zipfile.ZipFile(base_path) as base, zipfile.ZipFile(replacement_path) as replacement:
            base_index = _bundle_index(base, enabled)
            replacement_index = _bundle_index(replacement, enabled)
            replacement_names = [name for names in replacement_index.values() for name in names]
            if not replacement_names:
                raise SkinReplacementError("Replacement ZIP has no selected Art/UI .unity3d bundles.")
            base_names = [name for names in base_index.values() for name in names]
            base_by_basename: dict[str, list[str]] = {}
            for name in base_names:
                base_by_basename.setdefault(PurePosixPath(name).name.casefold(), []).append(name)

            mapping: dict[str, str] = {}
            used: set[str] = set()
            for source in replacement_names:
                exact = base_index.get(source.casefold(), [])
                if len(exact) == 1:
                    target = exact[0]
                elif len(exact) > 1:
                    raise SkinReplacementError(f"Duplicate base bundle path: {source}")
                else:
                    candidates = base_by_basename.get(PurePosixPath(source).name.casefold(), [])
                    if len(candidates) != 1:
                        reason = "ambiguous" if candidates else "not found"
                        raise SkinReplacementError(f"Cannot map {source}: base match {reason}.")
                    target = candidates[0]
                key = target.casefold()
                if key in used:
                    raise SkinReplacementError(f"Multiple replacement bundles map to {target}.")
                used.add(key)
                mapping[target] = source

            base_infos = [info for info in base.infolist() if not info.is_dir()]
            normalized = [_canonical_game_asset_path(info.filename) for info in base_infos]
            if len({name.casefold() for name in normalized}) != len(normalized):
                raise SkinReplacementError("Base ZIP contains duplicate paths; refusing unsafe rewrite.")
            replacement_infos = {
                _canonical_game_asset_path(info.filename).casefold(): info
                for info in replacement.infolist() if not info.is_dir()
            }
            with zipfile.ZipFile(temp, "w", allowZip64=True) as output:
                for info, name in zip(base_infos, normalized):
                    replacement_name = mapping.get(name)
                    source_archive = base
                    source_info = info
                    if replacement_name is not None:
                        source_info = replacement_infos.get(replacement_name.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Replacement bundle missing: {replacement_name}")
                        source_archive = replacement

                    # Keep the destination path and source ZIP metadata, but
                    # stream payload bytes in bounded chunks to avoid loading
                    # large Unity bundles into memory all at once.
                    output_info = copy.copy(source_info)
                    output_info.filename = name
                    with source_archive.open(source_info, "r") as source_stream:
                        with output.open(output_info, "w", force_zip64=True) as output_stream:
                            shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

        with zipfile.ZipFile(temp) as check:
            bad = check.testzip()
            if bad:
                raise SkinReplacementError(f"Output ZIP CRC check failed: {bad}")
        os.replace(temp, output_path)
        counts = {"art": 0, "ui": 0}
        for target in mapping:
            counts[_group(target)] += 1
        return {"ok": True, "output": str(output_path), "replacedBundles": len(mapping),
                "counts": counts, "mapping": [{"base": k, "replacement": v}
                for k, v in sorted(mapping.items())]}
    finally:
        temp.unlink(missing_ok=True)


def merge_skin_packages_json(base_zip: str, replacement_zip: str, output_zip: str,
                             include_art: bool = True, include_ui: bool = True) -> str:
    return json.dumps(merge_skin_packages(base_zip, replacement_zip, output_zip, include_art, include_ui))
