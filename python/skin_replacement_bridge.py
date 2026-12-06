from __future__ import annotations

"""Safe package-level skin replacement for MLBB Unity bundle ZIPs.

The base archive is retained. Replacement .unity3d files are mapped by exact
relative path first, then by a unique bundle basename. Ambiguous or unmatched
replacement bundles are rejected rather than silently producing a partial skin.
"""

import os
import tempfile
import zipfile
from pathlib import Path, PurePosixPath


class SkinReplacementError(RuntimeError):
    pass


def _safe_name(name: str) -> str:
    normalized = name.replace("\\\\", "/")
    path = PurePosixPath(normalized)
    if (
        not normalized
        or path.is_absolute()
        or any(part in ("", ".", "..") for part in path.parts)
        or (path.parts and path.parts[0].endswith(":"))
    ):
        raise SkinReplacementError(f"Unsafe ZIP path: {name}")
    return path.as_posix()


def _index_unity_bundles(archive: zipfile.ZipFile) -> dict[str, list[str]]:
    index: dict[str, list[str]] = {}
    for info in archive.infolist():
        if info.is_dir():
            continue
        name = _safe_name(info.filename)
        if name.casefold().endswith(".unity3d"):
            index.setdefault(name.casefold(), []).append(name)
    return index


def merge_skin_packages(base_zip: str, replacement_zip: str, output_zip: str) -> dict:
    """Overlay replacement Unity bundles onto a base ZIP without changing paths.

    Mapping order:
      1. exact relative path (case-insensitive);
      2. unique basename on both sides.

    Every replacement Unity bundle must map to exactly one base bundle. Other
    base files are copied unchanged. The output is atomically written and CRC
    checked before it is returned.
    """
    base_path = Path(base_zip)
    replacement_path = Path(replacement_zip)
    output_path = Path(output_zip)
    if not base_path.is_file() or not replacement_path.is_file():
        raise SkinReplacementError("Both base and replacement ZIP files must exist.")
    if base_path.resolve() == output_path.resolve() or replacement_path.resolve() == output_path.resolve():
        raise SkinReplacementError("Output ZIP must be different from both input packages.")

    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary_path = output_path.with_name(output_path.name + ".tmp")
    try:
        with zipfile.ZipFile(base_path, "r") as base, zipfile.ZipFile(replacement_path, "r") as replacement:
            base_index = _index_unity_bundles(base)
            replacement_index = _index_unity_bundles(replacement)
            if not replacement_index:
                raise SkinReplacementError("Replacement package contains no .unity3d bundles.")

            replacement_names = [name for names in replacement_index.values() for name in names]
            base_names = [name for names in base_index.values() for name in names]
            base_by_name = {name.casefold(): name for name in base_names}
            base_by_basename: dict[str, list[str]] = {}
            for name in base_names:
                base_by_basename.setdefault(PurePosixPath(name).name.casefold(), []).append(name)

            mapping: dict[str, str] = {}
            used_targets: set[str] = set()
            for replacement_name in replacement_names:
                key = replacement_name.casefold()
                exact = base_index.get(key, [])
                if len(exact) == 1:
                    target = exact[0]
                elif len(exact) > 1:
                    raise SkinReplacementError(
                        f"Base package has duplicate bundle paths for '{replacement_name}'."
                    )
                else:
                    candidates = base_by_basename.get(PurePosixPath(replacement_name).name.casefold(), [])
                    if len(candidates) != 1:
                        reason = "ambiguous" if candidates else "not found"
                        raise SkinReplacementError(
                            f"Cannot safely map replacement bundle '{replacement_name}': base match {reason}."
                        )
                    target = candidates[0]

                target_key = target.casefold()
                if target_key in used_targets:
                    raise SkinReplacementError(
                        f"Multiple replacement bundles map to the same base bundle '{target}'."
                    )
                used_targets.add(target_key)
                mapping[target] = replacement_name

            base_infos = [info for info in base.infolist() if not info.is_dir()]
            base_path_counts: dict[str, int] = {}
            for info in base_infos:
                name = _safe_name(info.filename)
                base_path_counts[name.casefold()] = base_path_counts.get(name.casefold(), 0) + 1
            duplicates = [name for name, count in base_path_counts.items() if count > 1]
            if duplicates:
                raise SkinReplacementError(
                    "Base package contains duplicate file paths; cannot safely rewrite it."
                )

            replacement_infos = {
                _safe_name(info.filename).casefold(): info
                for info in replacement.infolist()
                if not info.is_dir()
            }
            with zipfile.ZipFile(temporary_path, "w") as output:
                output.writestr("REIN_SKIN_REPLACEMENT.txt", (
                    "REIN Skin Replacement\n"
                    f"Base: {base_path.name}\n"
                    f"Replacement: {replacement_path.name}\n"
                    f"Replaced Unity bundles: {len(mapping)}\n"
                ))
                for info in base_infos:
                    name = _safe_name(info.filename)
                    replacement_name = mapping.get(name)
                    if replacement_name is None:
                        data = base.read(info)
                    else:
                        replacement_info = replacement_infos.get(replacement_name.casefold())
                        if replacement_info is None:
                            raise SkinReplacementError(
                                f"Replacement bundle disappeared: '{replacement_name}'."
                            )
                        data = replacement.read(replacement_info)
                    output.writestr(name, data, compress_type=zipfile.ZIP_DEFLATED)

        with zipfile.ZipFile(temporary_path, "r") as check:
            bad = check.testzip()
            if bad:
                raise SkinReplacementError(f"Output ZIP failed CRC validation at '{bad}'.")
            output_names = set(check.namelist())
            if len(mapping) != len(used_targets):
                raise SkinReplacementError("Replacement mapping verification failed.")
            if "REIN_SKIN_REPLACEMENT.txt" not in output_names:
                raise SkinReplacementError("Replacement manifest is missing.")
        os.replace(temporary_path, output_path)
        return {
            "ok": True,
            "output": str(output_path),
            "replacedBundles": len(mapping),
            "mapping": [{"base": base_name, "replacement": replacement_name}
                        for base_name, replacement_name in sorted(mapping.items())],
        }
    finally:
        temporary_path.unlink(missing_ok=True)


def merge_skin_packages_json(base_zip: str, replacement_zip: str, output_zip: str) -> str:
    """JSON adapter for Swift/PythonKit callers."""
    import json
    return json.dumps(merge_skin_packages(base_zip, replacement_zip, output_zip))
