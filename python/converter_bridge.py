from __future__ import annotations


class _BoundedCapture:
    """Bound captured UnityPy output so repeat conversions do not retain huge buffers."""
    def __init__(self, limit: int = 256 * 1024):
        from collections import deque
        self.limit = limit
        self.parts = deque()
        self.length = 0

    def write(self, value: str) -> int:
        value = str(value)
        written = len(value)
        if len(value) >= self.limit:
            self.parts.clear()
            self.parts.append(value[-self.limit:])
            self.length = self.limit
            return written
        if value:
            self.parts.append(value)
            self.length += len(value)
        while self.length > self.limit and self.parts:
            excess = self.length - self.limit
            first = self.parts[0]
            if len(first) <= excess:
                self.parts.popleft()
                self.length -= len(first)
            else:
                self.parts[0] = first[excess:]
                self.length -= excess
        return written

    def flush(self) -> None:
        pass

    def getvalue(self) -> str:
        return "".join(self.parts)


def _diagnostic(output_path: str | Path, message: str) -> None:
    """Write checkpoints immediately so iOS crashes can be localized."""
    import os
    from datetime import datetime
    from pathlib import Path
    try:
        parent = Path(output_path)
        parent.mkdir(parents=True, exist_ok=True)
        with (parent / "conversion_diagnostics.log").open("a", encoding="utf-8") as stream:
            stream.write(f"{datetime.now().isoformat(timespec='seconds')} PYTHON: {message}\n")
            stream.flush()
            os.fsync(stream.fileno())
    except Exception:
        pass


def _ensure_user_shader_folder() -> Path:
    import os
    import shutil
    from pathlib import Path
    home = Path(os.path.expanduser("~"))
    target = home / "Documents" / "REIN Converter iOS" / "Shaders"
    target.mkdir(parents=True, exist_ok=True)
    bundled = Path(__file__).resolve().parent / "ios_shaders"
    if bundled.is_dir():
        sources = list(bundled.glob("*.unity3d"))
        # Replace existing Documents copies once when the updated shader bundle
        # first runs. Later runs only recreate missing files, preserving user edits.
        migration_marker = target / ".rein_shader_bundle_v3"
        if sources and not migration_marker.exists():
            for source in sources:
                shutil.copy2(source, target / source.name)
            temporary_marker = migration_marker.with_suffix(".tmp")
            temporary_marker.write_text("v3", encoding="utf-8")
            temporary_marker.replace(migration_marker)
        else:
            for source in sources:
                destination = target / source.name
                if not destination.exists():
                    shutil.copy2(source, destination)
    return target


def _clean_output_name(display_name: str) -> str:
    """Remove converter-generated trailing IDs while preserving the skin/hero name."""
    import re
    stem = str(display_name or "").strip()
    stem = re.sub(r"\.(unity3d|zip|rar|7z|3105)$", "", stem, flags=re.IGNORECASE)
    # iOS import copies selected files under a UUID-prefixed temporary name.
    # Strip that internal import ID so it never leaks into ZIP/.3105 filenames.
    stem = re.sub(
        r"^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}[_\-\s]+",
        "", stem,
    )
    stem = re.sub(r"[_\-\s]+ios$", "", stem, flags=re.IGNORECASE)
    generated_patterns = (
        r"[_\-\s]+[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$",
        r"[_\-\s]+(?:19|20)\d{6,}(?:[_\-\s]+\d{1,4})?$",
        r"[_\-\s]+[A-Za-z0-9]{4,}$",
        r"[_\-\s]+\d{4,}$",
    )
    while True:
        previous = stem
        for pattern in generated_patterns:
            match = re.search(pattern, stem)
            if match:
                token = match.group(0)
                # Mixed alphanumeric suffixes are generated IDs; ordinary words
                # and short numeric labels remain part of the user-facing name.
                if (
                    re.search(r"[A-Za-z]", token)
                    and re.search(r"\d", token)
                ) or re.fullmatch(r"[_\-\s]+[0-9a-fA-F]{6,}", token) or (
                    re.fullmatch(r"[_\-\s]+\d{4,}", token)
                ) or re.search(r"(?:19|20)\d{2}", token):
                    stem = stem[:match.start()].rstrip(" _-")
                    break
        if stem == previous:
            break
    return stem or "Converted"


def _output_stem(display_name: str) -> str:
    from mlbb_ios_converter import safe_name
    stem = _clean_output_name(display_name)
    if not stem.lower().endswith("_ios"):
        stem = f"{stem}_iOS"
    return safe_name(stem)



def _normalized_asset_relative_path(relative_path):
    """Map converted files into the MLBB iOS Documents/dragon2017/Assets layout."""
    from pathlib import PurePosixPath

    parts = list(PurePosixPath(str(relative_path).replace("\\", "/")).parts)
    lowered = [part.casefold() for part in parts]
    try:
        dragon_index = lowered.index("dragon2017")
        tail = parts[dragon_index + 1:]
    except ValueError:
        tail = parts[:]
        while tail and tail[0].casefold() in {
            "com.mobile.legends", "files", "assets", "documents"
        }:
            tail.pop(0)

    while tail and tail[0].casefold() in {"assets", "files"}:
        tail.pop(0)

    category_index = next(
        (i for i, part in enumerate(tail)
         if part.casefold() in {"art", "audio", "ui", "document", "documents"}),
        None,
    )
    if category_index is not None:
        category_key = tail[category_index].casefold()
        category = {
            "art": "Art",
            "audio": "Audio",
            "ui": "UI",
            "document": "Document",
            "documents": "Document",
        }[category_key]
        remainder = tail[category_index + 1:]
        if remainder and remainder[0].casefold() in {"android", "ios"}:
            remainder = remainder[1:]
        return PurePosixPath(
            "com.mobile.legends", "Documents", "dragon2017", "Assets",
            category, "ios", *remainder
        )

    return PurePosixPath(
        "com.mobile.legends", "Documents", "dragon2017", "Assets", *tail
    )



def _preserve_audio_bnk(input_path, output_dir, log=None):
    """Copy source BNK files byte-for-byte into the final iOS Audio folder."""
    import os
    import stat
    import zipfile
    from pathlib import Path, PurePosixPath

    source = Path(input_path)
    destination_root = (Path(output_dir) / "com.mobile.legends" / "Documents" /
                        "dragon2017" / "Assets" / "Audio" / "ios")
    copied = 0

    def audio_relative(raw_name):
        parts = PurePosixPath(str(raw_name).replace("\\\\", "/")).parts
        if not parts or any(part in {"", ".", ".."} for part in parts):
            return None
        audio_index = next((i for i, part in enumerate(parts)
                            if part.casefold() == "audio"), None)
        if audio_index is None:
            return None
        remainder = list(parts[audio_index + 1:])
        if remainder and remainder[0].casefold() in {"android", "ios"}:
            remainder.pop(0)
        if not remainder or not remainder[-1].lower().endswith(".bnk"):
            return None
        return PurePosixPath(*remainder)

    def write_bytes(relative, data):
        nonlocal copied
        target = destination_root.joinpath(*relative.parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            if target.read_bytes() == data:
                return
            stem, suffix = target.stem, target.suffix
            index = 2
            while True:
                candidate = target.with_name(f"{stem}__duplicate_{index}{suffix}")
                if not candidate.exists():
                    target = candidate
                    break
                if candidate.read_bytes() == data:
                    return
                index += 1
        temporary = target.with_name(target.name + ".rein-audio-tmp")
        try:
            with temporary.open("wb") as stream:
                stream.write(data)
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(temporary, target)
        finally:
            temporary.unlink(missing_ok=True)
        copied += 1

    if source.is_dir():
        for item in sorted(source.rglob("*")):
            if item.is_file() and not item.is_symlink():
                relative = audio_relative(item.relative_to(source).as_posix())
                if relative is not None:
                    write_bytes(relative, item.read_bytes())
    elif source.is_file() and source.suffix.lower() == ".zip":
        with zipfile.ZipFile(source) as archive:
            for info in archive.infolist():
                if info.is_dir() or stat.S_ISLNK((info.external_attr >> 16) & 0xFFFF):
                    continue
                relative = audio_relative(info.filename)
                if relative is not None:
                    with archive.open(info) as stream:
                        write_bytes(relative, stream.read())

    if log:
        log(f"Preserved {copied} BNK audio file(s) byte-for-byte in Assets/Audio/ios.")
    return copied


def _normalize_converted_output(output_dir, output_zip):
    """Normalize output paths, safely resolve duplicate names, and rebuild the ZIP.

    Identical files that map to one destination are deduplicated. Different
    files are both retained using deterministic __duplicate_N filenames.
    """
    import hashlib
    import os
    import zipfile
    from pathlib import Path

    root = Path(output_dir)
    archive_path = Path(output_zip)
    if not root.is_dir():
        raise RuntimeError(f"Converted output folder is missing: {root}")
    files = sorted(path for path in root.rglob("*") if path.is_file())
    if not files:
        raise RuntimeError("Converted output folder is empty.")

    digest_cache = {}

    def file_digest(path):
        path = Path(path)
        cached = digest_cache.get(path)
        if cached is not None:
            return cached
        value = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                value.update(chunk)
        result = value.hexdigest()
        digest_cache[path] = result
        return result

    moves = []
    duplicate_sources = []
    destinations = {}
    source_paths = {path.resolve() for path in files}

    for source in files:
        target_relative = _normalized_asset_relative_path(source.relative_to(root))
        target = root.joinpath(*target_relative.parts)
        target_key = target_relative.as_posix().casefold()
        previous = destinations.get(target_key)

        if previous is not None:
            if file_digest(source) == file_digest(previous[0]):
                duplicate_sources.append(source)
                continue

            # Keep both non-identical source files. The first sorted source
            # retains the canonical name; later files receive stable suffixes.
            stem = target.stem
            suffix = target.suffix
            number = 2
            while True:
                candidate_name = f"{stem}__duplicate_{number}{suffix}"
                candidate_relative = target_relative.with_name(candidate_name)
                candidate_key = candidate_relative.as_posix().casefold()
                candidate = root.joinpath(*candidate_relative.parts)
                if candidate_key not in destinations and (
                    not candidate.exists() or candidate.resolve() in source_paths
                ):
                    target_relative = candidate_relative
                    target = candidate
                    target_key = candidate_key
                    break
                number += 1

        if target.exists() and target.resolve() not in source_paths:
            raise RuntimeError(
                f"Output layout conflict: destination already exists: {target}"
            )

        destinations[target_key] = (source, target)
        moves.append((source, target))

    # Remove only byte-identical duplicate source entries after the complete
    # mapping has been checked, so a failed mapping never destroys input data.
    for source in duplicate_sources:
        source.unlink(missing_ok=True)

    for source, target in moves:
        if source == target:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            # A target can already exist only when it is the same source path.
            # Any other overwrite would silently discard a converted asset.
            if target.resolve() == source.resolve():
                continue
            raise RuntimeError(
                f"Output layout conflict: refusing to overwrite existing file: {target}"
            )
        os.replace(source, target)

    for directory in sorted(
        (path for path in root.rglob("*") if path.is_dir()),
        key=lambda path: len(path.parts),
        reverse=True,
    ):
        try:
            directory.rmdir()
        except OSError:
            pass

    temporary_zip = archive_path.with_name(archive_path.name + ".normalized.tmp")
    try:
        with zipfile.ZipFile(
            temporary_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
        ) as archive:
            for item in sorted(root.rglob("*")):
                if item.is_file():
                    archive.write(item, item.relative_to(root).as_posix())
        with zipfile.ZipFile(temporary_zip, "r") as archive:
            bad = archive.testzip()
            if bad:
                raise RuntimeError(f"Normalized ZIP failed CRC validation at {bad}")
        os.replace(temporary_zip, archive_path)
    finally:
        temporary_zip.unlink(missing_ok=True)

    return root, archive_path

def _align_output_pair(parent, stem: str, output_dir, output_zip):
    """Keep the extracted converted tree beside its ZIP under the same stem.

    The old flow renamed only the ZIP to a unique name, leaving the extracted
    tree under its previous name. Swift then looked for ZIP-stem/ as the source
    folder and found no replacement .unity3d files when creating a .3105 patch.
    """
    import os
    from pathlib import Path

    parent = Path(parent)
    output_dir = Path(output_dir)
    output_zip = Path(output_zip)
    if not output_dir.is_dir():
        raise RuntimeError(f"Converted output folder is missing: {output_dir}")
    if not output_zip.is_file():
        raise RuntimeError(f"Converted ZIP is missing: {output_zip}")

    number = 1
    while True:
        suffix = "" if number == 1 else f" ({number})"
        target_root = parent / f"{stem}{suffix}"
        target_zip = parent / f"{stem}{suffix}.zip"
        root_available = target_root == output_dir or not target_root.exists()
        zip_available = target_zip == output_zip or not target_zip.exists()
        if root_available and zip_available:
            break
        number += 1

    if output_dir.resolve() != target_root.resolve():
        os.replace(output_dir, target_root)
    if output_zip.resolve() != target_zip.resolve():
        os.replace(output_zip, target_zip)

    bundles = [
        path for path in target_root.rglob("*")
        if path.is_file() and path.suffix.lower() == ".unity3d"
    ]
    if not bundles:
        raise RuntimeError(
            f"Converted output folder contains no .unity3d replacements: {target_root}"
        )
    return target_root, target_zip


def _webdav_cache_root(path: Path) -> Path | None:
    from pathlib import Path
    resolved = path.resolve()
    lowered = [part.lower() for part in resolved.parts]
    try:
        marker = lowered.index("webdav imports")
    except ValueError:
        return None
    if marker + 1 >= len(resolved.parts):
        return resolved
    return Path(*resolved.parts[: marker + 2])



def _expand_multi_skin_archives(archive_root, scratch_root, log):
    """Flatten selected and nested skin ZIPs into one safe input ZIP."""
    import hashlib
    import shutil
    import stat
    import zipfile
    from pathlib import Path, PurePosixPath

    archive_root = Path(archive_root)
    scratch_root = Path(scratch_root)
    expanded_root = scratch_root / "expanded_skin_tree"
    expanded_root.mkdir(parents=True, exist_ok=True)
    max_uncompressed_bytes = 4 * 1024 * 1024 * 1024
    total_uncompressed_bytes = 0
    extracted_count = 0

    def digest(path: Path) -> str:
        value = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                value.update(chunk)
        return value.hexdigest()

    def safe_extract(archive_path: Path, destination: Path) -> None:
        root = destination.resolve()
        destination.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(archive_path, "r") as archive:
            for info in archive.infolist():
                normalized = info.filename.replace("\\", "/")
                relative = PurePosixPath(normalized)
                if (
                    not normalized
                    or relative.is_absolute()
                    or any(part in ("", ".", "..") for part in relative.parts)
                    or (relative.parts and relative.parts[0].endswith(":"))
                ):
                    raise RuntimeError(
                        f"Unsafe path in skin archive '{archive_path.name}': {info.filename}"
                    )

                mode = (info.external_attr >> 16) & 0xFFFF
                if stat.S_ISLNK(mode):
                    raise RuntimeError(
                        f"Symbolic links are not allowed in skin ZIPs: {info.filename}"
                    )

                target = (root / Path(*relative.parts)).resolve()
                if target != root and root not in target.parents:
                    raise RuntimeError(
                        f"Archive path escapes the extraction folder: {info.filename}"
                    )

                if info.is_dir():
                    target.mkdir(parents=True, exist_ok=True)
                    continue

                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(info, "r") as source, target.open("wb") as output:
                    shutil.copyfileobj(source, output, length=1024 * 1024)

    def merge_extraction(extraction: Path) -> None:
        nonlocal total_uncompressed_bytes
        for item in sorted(extraction.rglob("*")):
            relative = item.relative_to(extraction)
            destination = expanded_root / relative
            if item.is_dir():
                destination.mkdir(parents=True, exist_ok=True)
                continue

            destination.parent.mkdir(parents=True, exist_ok=True)
            if destination.exists():
                if digest(item) == digest(destination):
                    log(f"Multi Replace: skipped identical duplicate {relative.as_posix()}")
                    continue
                raise RuntimeError(
                    "Multi Replace conflict: selected skin ZIPs contain different files "
                    f"at '{relative.as_posix()}'. Remove one conflicting replacement."
                )

            size = item.stat().st_size
            if total_uncompressed_bytes + size > max_uncompressed_bytes:
                raise RuntimeError(
                    "Multi Replace unpacked files exceed the 4 GB safety limit. "
                    "Select fewer replacement skins."
                )
            shutil.copy2(item, destination)
            total_uncompressed_bytes += size

    for depth in range(3):
        search_root = archive_root if depth == 0 else expanded_root
        archives = sorted(
            path for path in search_root.rglob("*")
            if path.is_file() and path.suffix.lower() == ".zip"
        )
        if not archives:
            break

        for archive_path in archives:
            extracted_count += 1
            extraction = scratch_root / f"extract_{extracted_count:04d}"
            log(f"Multi Replace: extracting {archive_path.name} (level {depth + 1})")
            try:
                safe_extract(archive_path, extraction)
                merge_extraction(extraction)
            finally:
                shutil.rmtree(extraction, ignore_errors=True)

            if depth > 0:
                archive_path.unlink(missing_ok=True)

    nested_archives = [
        path for path in expanded_root.rglob("*")
        if path.is_file() and path.suffix.lower() == ".zip"
    ]
    if nested_archives:
        raise RuntimeError(
            "Multi Replace has nested ZIP files deeper than three levels: "
            + ", ".join(path.name for path in nested_archives[:5])
        )
    if extracted_count == 0:
        raise RuntimeError("Multi Replace batch is empty: no skin ZIP archives were found.")

    combined_zip = scratch_root / "Multi_Replace_Combined.zip"
    with zipfile.ZipFile(combined_zip, "w", compression=zipfile.ZIP_STORED) as output:
        for item in sorted(expanded_root.rglob("*")):
            if item.is_file():
                output.write(item, item.relative_to(expanded_root).as_posix())

    if combined_zip.stat().st_size == 0:
        raise RuntimeError("Multi Replace created an empty combined input archive.")

    log(
        f"Multi Replace: combined {extracted_count} archive(s), "
        f"{total_uncompressed_bytes} unpacked bytes into {combined_zip.name}."
    )
    return combined_zip



def _serialize_unity_environment(env, source_path):
    """Serialize edited UnityPy data without assuming a single container layout."""
    objects = list(env.objects)
    roots = {}
    for obj in objects:
        node = obj.assets_file
        while True:
            parent = getattr(node, "parent", None)
            if parent is None or parent is env:                break
            node = parent
        if callable(getattr(node, "save", None)):
            roots[id(node)] = node

    direct = getattr(env, "file", None)
    if callable(getattr(direct, "save", None)):
        roots[id(direct)] = direct

    if len(roots) == 1:
        return next(iter(roots.values())).save(packer="lz4")
    if not objects and not roots:
        return source_path.read_bytes()
    if not roots:
        raise RuntimeError(f"Edited Unity file has no writable root container: {source_path}")
    raise RuntimeError(f"Unity file has multiple writable root containers: {source_path}")


def _scale_position_about_anchor(position: dict, anchor: dict, factor: float) -> dict | None:
    """Scale a local position around a fixed ground/pivot point.

    This keeps the chosen foot contact reference stationary while every other
    rig transform moves proportionally away from it.
    """
    import math

    result = dict(position)
    for axis in ("x", "y", "z"):
        try:
            current = float(position[axis])
            origin = float(anchor[axis])
        except (KeyError, TypeError, ValueError):
            return None
        if not math.isfinite(current) or not math.isfinite(origin):
            return None
        result[axis] = origin + (current - origin) * float(factor)
    return result


def _common_transform_ancestor(transform_ids, transforms):
    """Return the deepest shared Transform ancestor for a connected rig."""
    ids = [int(value) for value in transform_ids if int(value) in transforms]
    if not ids:
        return 0

    def chain(transform_id):
        result = []
        seen = set()
        current = transform_id
        while current in transforms and current not in seen:
            seen.add(current)
            result.append(current)
            current = transforms[current]["parent_id"]
        return result

    shared = set(chain(ids[0]))
    for transform_id in ids[1:]:
        shared.intersection_update(chain(transform_id))
        if not shared:
            return 0
    return next((value for value in chain(ids[0]) if value in shared), 0)


def _scale_animation_clip_curves(objects, rig_root_names, factor: float, logs: list[str], bundle_label: str) -> int:
    """Scale AnimationClip localScale keys for the detected rig roots.

    Unity's Animator can overwrite Transform.m_LocalScale every frame. Updating
    only the serialized Transform therefore does not persist when a clip animates
    that rig root. Patch matching root scale curves in both runtime float curves
    and editor curves; leave unrelated paths and properties untouched.
    """
    import math

    root_names = {
        str(name).strip().casefold()
        for name in rig_root_names
        if str(name).strip()
    }
    if not root_names:
        return 0

    changed_bindings = 0
    changed_keys = 0
    for obj in objects:
        if getattr(getattr(obj, "type", None), "name", "") != "AnimationClip":
            continue
        try:
            tree = obj.read_typetree()
        except Exception as exc:
            logs.append(f"Hero scale: could not read AnimationClip in {bundle_label}: {exc}")
            continue

        clip_changed = False
        clip_bindings_changed = 0
        clip_keys_changed = 0
        for curve_field in ("m_FloatCurves", "m_EditorCurves"):
            bindings = tree.get(curve_field, []) or []
            if not isinstance(bindings, list):
                continue
            for binding in bindings:
                if not isinstance(binding, dict):
                    continue
                attribute = str(binding.get("attribute", "")).casefold()
                if not (
                    attribute == "m_localscale"
                    or attribute.startswith("m_localscale.")
                ):
                    continue
                path = str(binding.get("path", "") or "").strip("/")
                path_leaf = path.rsplit("/", 1)[-1].casefold() if path else ""
                if path_leaf not in root_names:
                    continue

                curve = binding.get("curve")
                if not isinstance(curve, dict):
                    continue
                keys = curve.get("m_Curve", []) or []
                if not isinstance(keys, list):
                    continue
                key_changed = False
                for key in keys:
                    if not isinstance(key, dict):
                        continue
                    value = key.get("value")
                    if isinstance(value, (int, float)) and math.isfinite(float(value)):
                        key["value"] = float(value) * float(factor)
                        key_changed = True
                    for tangent in ("inSlope", "outSlope"):
                        slope = key.get(tangent)
                        if isinstance(slope, (int, float)) and math.isfinite(float(slope)):
                            key[tangent] = float(slope) * float(factor)
                if key_changed:
                    clip_bindings_changed += 1
                    clip_keys_changed += len(keys)
                    clip_changed = True

        if clip_changed:
            try:
                obj.save_typetree(tree)
            except Exception as exc:
                logs.append(f"Hero scale: could not save AnimationClip in {bundle_label}: {exc}")
            else:
                # Only report curve edits after UnityPy confirms the modified
                # typetree was serialized into the object.
                changed_bindings += clip_bindings_changed
                changed_keys += clip_keys_changed

    if changed_bindings:
        logs.append(
            f"Hero scale {float(factor):.2f}x: updated {changed_bindings} matching "
            f"AnimationClip scale curve(s) across {changed_keys} keyframe(s) in {bundle_label}."
        )
    return changed_bindings


def _apply_hero_scale_to_converted_tree(output_dir, factor: float, logs: list[str]) -> int:
    """Detect playable rigs from SkinnedMeshRenderer bone references and scale their roots.

    Bone counts and names vary by hero. Renderer m_Bones/rootBone references are
    therefore the primary rig signature; Bip001 is not required. Only top-level
    referenced bone transforms are scaled, avoiding cumulative scaling of every
    nested joint. A guarded sibling-cohort fallback supports older MLBB assets
    whose renderer has an empty m_Bones array but a valid rootBone reference.
    """
    if abs(float(factor) - 1.0) < 1e-6:
        return 0

    import gc
    import math
    import UnityPy
    from collections import defaultdict
    from pathlib import Path

    def pointer_id(value):
        if isinstance(value, dict):
            return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
        return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)

    excluded_tokens = (
        "shadow", "hpbar", "hp_bar", "headbox", "move", "target",
        "skill", "effect", "camera", "ui", "indicator", "selection",
    )

    root = Path(output_dir)
    scaled_total = 0
    matching_bundles = 0
    detected_bundles = 0
    all_rig_root_names = set()
    rig_bundle_paths = set()

    # Discover model bundles by their Unity rig structure, not by a fixed
    # directory such as Art/ios/h. Include hero skins stored in other asset
    # buckets, while excluding known non-character resource trees up front.
    excluded_path_tokens = {
        "audio", "sound", "sounds", "music", "ui", "shader", "shaders",
        "shadervariants", "effect", "effects", "fx", "particle", "particles",
        "texture", "textures", "video", "videos",
    }
    def is_hero_art_bundle(path):
        # Scale only converted character-art assets. Scanning every Unity bundle
        # lets an unrelated rig in a map/prop/other resource bundle satisfy the
        # success check while the playable hero in Art/ios remains unchanged.
        parts = tuple(part.casefold() for part in path.relative_to(root).parts[:-1])
        has_canonical_art_ios = any(
            parts[index:index + 3] == ("assets", "art", "ios")
            for index in range(max(0, len(parts) - 2))
        )
        return has_canonical_art_ios and not (excluded_path_tokens & set(parts))

    candidate_bundles = sorted(
        path for path in root.rglob("*")
        if path.is_file() and path.suffix.lower() == ".unity3d"
        and is_hero_art_bundle(path)
    )
    if not candidate_bundles:
        logs.append("Hero scale skipped: no candidate Unity bundles were found in converted output.")
        return 0

    logs.append(
        f"Hero scale auto-detection: inspecting {len(candidate_bundles)} candidate Unity bundle(s) "
        "inside Assets/Art/ios for SkinnedMeshRenderer bone/rootBone rig signatures."
    )
    for bundle_path in candidate_bundles:
        try:
            env = UnityPy.load(str(bundle_path))
        except Exception as exc:
            logs.append(
                f"Hero scale: skipped unreadable candidate {bundle_path.relative_to(root).as_posix()}: "
                f"{type(exc).__name__}: {exc}"
            )
            continue
        matching_bundles += 1
        objects = list(env.objects)

        game_names = {}
        for obj in objects:
            if obj.type.name == "GameObject":
                try:
                    game_names[obj.path_id] = str(
                        obj.read_typetree().get("m_Name", "")
                    ).strip()
                except Exception:
                    continue

        transforms = {}
        game_to_transform = {}
        for obj in objects:
            if obj.type.name != "Transform":
                continue
            try:
                tree = obj.read_typetree()
                parent_id = pointer_id(tree.get("m_Father", {}))
                game_id = pointer_id(tree.get("m_GameObject", {}))
                row = {
                    "obj": obj,
                    "tree": tree,
                    "parent_id": parent_id,
                    "name": game_names.get(game_id, ""),
                    "game_id": game_id,
                }
                transforms[obj.path_id] = row
                if game_id:
                    game_to_transform[game_id] = obj.path_id
            except Exception as exc:
                logs.append(
                    f"Hero scale: unreadable Transform in "
                    f"{bundle_path.relative_to(root).as_posix()}: {exc}"
                )

        # Build the transform child index once. A renderer's rootBone anchors
        # the complete descendant skeleton even when m_Bones is incomplete.
        children_by_parent = defaultdict(list)
        for transform_id, row in transforms.items():
            if row["parent_id"] in transforms:
                children_by_parent[row["parent_id"]].append(transform_id)

        # parent -> set of top-level bone transforms; merge renderers that share a rig.
        rig_groups = defaultdict(dict)
        renderer_count = 0
        detected_bone_ids = set()
        for obj in objects:
            if obj.type.name != "SkinnedMeshRenderer":
                continue
            try:
                renderer = obj.read_typetree()
                bone_ids = {
                    pointer_id(ref)
                    for ref in (renderer.get("m_Bones", []) or [])
                    if pointer_id(ref) in transforms
                }
                root_id = pointer_id(renderer.get("m_RootBone", {}))
                if root_id in transforms:
                    bone_ids.add(root_id)
                    # Expand the referenced rootBone subtree first. This works
                    # even when Unity serializes only a partial m_Bones array.
                    pending = [root_id]
                    visited = set()
                    while pending:
                        current_id = pending.pop()
                        if current_id in visited:
                            continue
                        visited.add(current_id)
                        for child_id in children_by_parent.get(current_id, []):
                            child_name = transforms[child_id]["name"].casefold()
                            if any(token in child_name for token in excluded_tokens):
                                continue
                            bone_ids.add(child_id)
                            pending.append(child_id)

                # MLBB rigs commonly place RootBone below a named armature
                # (for example Bip001). Walk upward from every referenced bone
                # and include the nearest explicit rig root so scaling the
                # ancestor also scales every bone and attached skinned mesh.
                rig_root_tokens = (
                    "bip001", "armature", "skeleton", "skeletonroot",
                    "rigroot", "rootbone",
                )
                named_rig_roots = set()
                for bone_id in tuple(bone_ids):
                    ancestor_id = transforms[bone_id]["parent_id"]
                    ancestor_seen = set()
                    while ancestor_id in transforms and ancestor_id not in ancestor_seen:
                        ancestor_seen.add(ancestor_id)
                        ancestor_name = transforms[ancestor_id]["name"].casefold().replace(" ", "")
                        if (
                            any(token in ancestor_name for token in rig_root_tokens)
                            and not any(token in ancestor_name for token in excluded_tokens)
                        ):
                            named_rig_roots.add(ancestor_id)
                            break
                        ancestor_id = transforms[ancestor_id]["parent_id"]

                # If a Bip001/Armature/Skeleton ancestor exists, make it the
                # top of the detected rig and include its complete safe subtree.
                # Do not climb into unnamed scene roots or unrelated siblings.
                if named_rig_roots:
                    for rig_root_id in named_rig_roots:
                        bone_ids.add(rig_root_id)
                        pending = [rig_root_id]
                        visited = set()
                        while pending:
                            current_id = pending.pop()
                            if current_id in visited:
                                continue
                            visited.add(current_id)
                            for child_id in children_by_parent.get(current_id, []):
                                child_name = transforms[child_id]["name"].casefold()
                                if any(token in child_name for token in excluded_tokens):
                                    continue
                                bone_ids.add(child_id)
                                pending.append(child_id)

                renderer_game_id = pointer_id(renderer.get("m_GameObject", {}))
                renderer_transform_id = game_to_transform.get(renderer_game_id, 0)
                if not bone_ids:
                    continue

                renderer_count += 1
                detected_bone_ids.update(bone_ids)

                # A top-level referenced bone is a transform whose parent is not
                # itself part of this renderer's referenced skeleton.
                top_ids = {
                    bone_id for bone_id in bone_ids
                    if transforms[bone_id]["parent_id"] not in bone_ids
                }

                # Collapse fragmented bone references to their deepest shared
                # ancestor only when it is anchored by m_RootBone or explicitly
                # named as an armature/skeleton root.
                common_bone_root = _common_transform_ancestor(bone_ids, transforms)
                if common_bone_root:
                    common_name = transforms[common_bone_root]["name"].casefold().replace(" ", "")
                    is_explicit_rig_root = any(
                        token in common_name for token in rig_root_tokens
                    )
                    if common_bone_root == root_id or is_explicit_rig_root:
                        top_ids = {common_bone_root}
                        logs.append(
                            f"Hero scale rig hierarchy: collapsed {len(bone_ids)} bone reference(s) "
                            f"to shared root '{transforms[common_bone_root]['name'] or common_bone_root}' "
                            f"in {bundle_path.relative_to(root).as_posix()}."
                        )

                if not (renderer.get("m_Bones") or []):
                    # Some older bundles expose rootBone but serialize an empty
                    # m_Bones array. Include only siblings around that root and the
                    # renderer node; explicitly exclude common non-rig helpers.
                    root_row = transforms.get(root_id)
                    if root_row and root_row["parent_id"]:
                        parent_id = root_row["parent_id"]
                        sibling_rows = [
                            row for row in transforms.values()
                            if row["parent_id"] == parent_id
                            and not any(token in row["name"].casefold() for token in excluded_tokens)
                        ]
                        renderer_is_sibling = (
                            renderer_transform_id in transforms
                            and transforms[renderer_transform_id]["parent_id"] == parent_id
                        )
                        if renderer_is_sibling and len(sibling_rows) >= 2:
                            top_ids.update(
                                row["obj"].path_id for row in sibling_rows
                            )

                for transform_id in top_ids:
                    row = transforms.get(transform_id)
                    if not row:
                        continue
                    parent_id = row["parent_id"]
                    # A root transform can still be scaled safely around its own
                    # origin; use a stable synthetic group for parentless roots.
                    group_key = parent_id if parent_id else -transform_id
                    rig_groups[group_key][transform_id] = row

                # A renderer's GameObject can live on a sibling branch of the
                # referenced skeleton (common in split MLBB hero bundles). Scaling
                # only the bone root then changes the rig but may leave the visible
                # skinned mesh object at its original size. Include the renderer
                # Transform as an additional root only when it is not already
                # covered by a detected bone root. If the renderer is the ancestor
                # of the bone roots, scale the renderer root instead to avoid
                # multiplying the requested factor twice.
                if renderer_transform_id in transforms:
                    render_row = transforms[renderer_transform_id]
                    render_name = render_row["name"].casefold()
                    if not any(token in render_name for token in excluded_tokens):
                        def is_descendant(candidate_id, ancestor_id):
                            cursor = candidate_id
                            visited_chain = set()
                            while cursor in transforms and cursor not in visited_chain:
                                if cursor == ancestor_id:
                                    return True
                                visited_chain.add(cursor)
                                cursor = transforms[cursor]["parent_id"]
                            return False

                        renderer_covered = any(
                            is_descendant(renderer_transform_id, root_id)
                            for root_id in top_ids
                        )
                        renderer_contains_rig = any(
                            is_descendant(root_id, renderer_transform_id)
                            for root_id in top_ids
                        )
                        if renderer_contains_rig:
                            # Remove child rig roots from their pending groups;
                            # scaling this parent scales the renderer and skeleton.
                            for root_id in top_ids:
                                if is_descendant(root_id, renderer_transform_id):
                                    parent_id = transforms[root_id]["parent_id"]
                                    group_key = parent_id if parent_id else -root_id
                                    rig_groups[group_key].pop(root_id, None)
                            renderer_covered = False

                        if not renderer_covered:
                            parent_id = render_row["parent_id"]
                            group_key = parent_id if parent_id else -renderer_transform_id
                            rig_groups[group_key][renderer_transform_id] = render_row

            except Exception as exc:
                logs.append(
                    f"Hero scale: could not read SkinnedMeshRenderer "
                    f"in {bundle_path.relative_to(root).as_posix()}: {exc}"
                )

        if not rig_groups:
            if transforms:
                logs.append(
                    f"Hero scale {factor:.2f}x skipped: no usable SkinnedMeshRenderer "
                    f"bone/rootBone references in {bundle_path.relative_to(root).as_posix()}."
                )
            del env
            gc.collect()
            continue

        rig_root_names = {
            row["name"] for rows_by_id in rig_groups.values()
            for row in rows_by_id.values() if row.get("name")
        }
        all_rig_root_names.update(rig_root_names)
        rig_bundle_paths.add(bundle_path.resolve())
        animation_curve_count = _scale_animation_clip_curves(
            objects, rig_root_names, float(factor), logs,
            bundle_path.relative_to(root).as_posix(),
        )

        changed = 0
        changed_ids = set()
        for parent_id, rows_by_id in rig_groups.items():
            rows = list(rows_by_id.values())
            if not rows:
                continue

            # Each group contains sibling roots in one local coordinate space.
            # Prefer a named foot marker only within that same coordinate space.
            foot_rows = [
                row for row in rows
                if any(token in row["name"].casefold() for token in ("foot", "toe", "ankle"))
            ]
            anchor_rows = foot_rows if foot_rows else rows
            try:
                anchor_row = min(
                    anchor_rows,
                    key=lambda row: float(
                        row["tree"].get("m_LocalPosition", {}).get("y", 0.0)
                    ),
                )
                anchor_value = anchor_row["tree"].get("m_LocalPosition", {})
                ground_anchor = {
                    axis: float(anchor_value.get(axis, 0.0))
                    for axis in ("x", "y", "z")
                }
                if not all(math.isfinite(value) for value in ground_anchor.values()):
                    raise ValueError("non-finite anchor")
            except (TypeError, ValueError):
                logs.append(
                    f"Hero scale: skipped invalid ground anchor in "
                    f"{bundle_path.relative_to(root).as_posix()}."
                )
                continue

            for row in rows:
                transform_id = row["obj"].path_id
                if transform_id in changed_ids:
                    continue
                tree = row["tree"]
                local_scale = tree.get("m_LocalScale")
                local_position = tree.get("m_LocalPosition")
                if not isinstance(local_scale, dict) or not isinstance(local_position, dict):
                    continue

                scale_value = dict(local_scale)
                valid = True
                for axis in ("x", "y", "z"):
                    try:
                        current = float(scale_value[axis])
                    except (KeyError, TypeError, ValueError):
                        valid = False
                        break
                    if not math.isfinite(current):
                        valid = False
                        break
                    scale_value[axis] = current * float(factor)
                if not valid:
                    continue

                position_value = _scale_position_about_anchor(
                    local_position, ground_anchor, float(factor)
                )
                if position_value is None:
                    continue

                tree["m_LocalScale"] = scale_value
                tree["m_LocalPosition"] = position_value
                row["obj"].save_typetree(tree)
                changed_ids.add(transform_id)
                changed += 1

        if changed or animation_curve_count:
            bundle_path.write_bytes(_serialize_unity_environment(env, bundle_path))
            # A bundle can be scale-corrected entirely through AnimationClip
            # curves when its rig-root Transform is not writable/serialized in
            # the same asset file. Count that as a real applied change too;
            # otherwise run_conversion sees zero and deletes the corrected ZIP.
            scaled_total += changed if changed else 1
            detected_bundles += 1
            logs.append(
                f"Hero scale {factor:.2f}x: detected {len(detected_bone_ids)} unique bone "
                f"Transform(s) across {renderer_count} SkinnedMeshRenderer(s); applied at "
                f"{changed} rig root Transform(s) and updated {animation_curve_count} "
                f"matching animation scale curve(s) so animated roots retain the requested "
                f"uniform XYZ scale: {bundle_path.relative_to(root).as_posix()}"
            )
        else:
            logs.append(
                f"Hero scale {factor:.2f}x found renderer bone references but no "
                f"writable rig roots: {bundle_path.relative_to(root).as_posix()}"
            )

        del env
        gc.collect()

    # AnimationClips may live in separate Art/ios bundles with no renderer.
    # Discover rig names first, then process every candidate bundle in a second
    # pass so animation-only bundles are not silently skipped.
    animation_bundle_count = 0
    if all_rig_root_names:
        for bundle_path in candidate_bundles:
            if bundle_path.resolve() in rig_bundle_paths:
                continue
            try:
                animation_env = UnityPy.load(str(bundle_path))
                animation_objects = list(animation_env.objects)
                curve_count = _scale_animation_clip_curves(
                    animation_objects, all_rig_root_names, float(factor), logs,
                    bundle_path.relative_to(root).as_posix(),
                )
                if curve_count:
                    bundle_path.write_bytes(
                        _serialize_unity_environment(animation_env, bundle_path)
                    )
                    animation_bundle_count += 1
                del animation_env
                gc.collect()
            except Exception as exc:
                logs.append(
                    f"Hero scale: animation pass skipped "
                    f"{bundle_path.relative_to(root).as_posix()}: "
                    f"{type(exc).__name__}: {exc}"
                )
    if animation_bundle_count:
        logs.append(
            f"Hero scale {factor:.2f}x: serialized AnimationClip changes in "
            f"{animation_bundle_count} bundle(s), including animation-only bundles."
        )

    if matching_bundles == 0:
        logs.append("Hero scale requested, but no readable Unity bundles were found to inspect.")
    elif detected_bundles == 0:
        logs.append(
            "Hero scale was not applied: no unambiguous renderer-linked rig roots "
            "were found. No generic scene/UI roots were modified."
        )
    return scaled_total + animation_bundle_count

def _rebuild_scaled_output_zip(output_dir, output_zip) -> None:
    """Rebuild the output ZIP after applying uniform XYZ rig scaling."""
    import os
    import zipfile
    from pathlib import Path

    root = Path(output_dir)
    zip_path = Path(output_zip)
    temporary = zip_path.with_name(zip_path.name + ".scale-tmp")
    try:
        with zipfile.ZipFile(
            temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
        ) as archive:
            for item in sorted(root.rglob("*")):
                if item.is_file():
                    archive.write(item, item.relative_to(root).as_posix())
        os.replace(temporary, zip_path)
    finally:
        temporary.unlink(missing_ok=True)




def export_model_preview_json(converted_root: str, preview_root: str) -> str:
    """Export real converted renderer geometry and its Unity transform hierarchy from h/ only."""
    import gc
    import json
    import re
    import traceback
    from pathlib import Path

    root = Path(converted_root).resolve()
    destination = Path(preview_root).resolve()

    def pointer_id(value):
        if isinstance(value, dict):
            return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
        return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)

    try:
        hero_root = root / "com.mobile.legends" / "Documents" / "dragon2017" / "Assets" / "Art" / "ios" / "h"
        if not hero_root.is_dir():
            raise RuntimeError("Canonical Assets/Art/ios/h folder is missing; preview did not scan other folders.")
        bundles = sorted(path for path in hero_root.rglob("*.unity3d") if path.is_file() and hero_root in path.parents)
        if not bundles:
            raise RuntimeError("No converted Unity bundles were found inside Assets/Art/ios/h.")

        destination.mkdir(parents=True, exist_ok=True)
        model_entries = []
        failures = []
        renderer_count = 0
        mesh_fallback_count = 0
        material_file_count = 0
        texture_file_count = 0
        max_renderers = 160
        import UnityPy

        for bundle_index, bundle_path in enumerate(bundles):
            try:
                env = UnityPy.load(str(bundle_path))
            except Exception as exc:
                failures.append(f"{bundle_path.name}: bundle load failed: {exc}")
                continue

            transforms = {}
            game_to_transform = {}
            for obj in env.objects:
                if getattr(getattr(obj, "type", None), "name", "") != "Transform":
                    continue
                try:
                    tree = obj.read_typetree()
                    game_id = pointer_id(tree.get("m_GameObject", {}))
                    transforms[obj.path_id] = {
                        "name": str(tree.get("m_GameObject", {}).get("m_Name", "") or ""),
                        "parent_id": pointer_id(tree.get("m_Father", {})),
                        "position": tree.get("m_LocalPosition", {}),
                        "rotation": tree.get("m_LocalRotation", {}),
                        "scale": tree.get("m_LocalScale", {}),
                    }
                    if game_id:
                        game_to_transform[game_id] = obj.path_id
                except Exception as exc:
                    failures.append(f"{bundle_path.name} transform {obj.path_id}: {exc}")

            def transform_chain(game_id):
                transform_id = game_to_transform.get(game_id, 0)
                chain = []
                visited = set()
                while transform_id in transforms and transform_id not in visited:
                    visited.add(transform_id)
                    row = transforms[transform_id]
                    position = row["position"] if isinstance(row["position"], dict) else {}
                    rotation = row["rotation"] if isinstance(row["rotation"], dict) else {}
                    scale = row["scale"] if isinstance(row["scale"], dict) else {}
                    chain.append({
                        "name": row["name"] or f"Transform_{transform_id}",
                        "position": [float(position.get(axis, 0.0)) for axis in ("x", "y", "z")],
                        "rotation": [float(rotation.get(axis, 0.0)) for axis in ("x", "y", "z", "w")],
                        "scale": [float(scale.get(axis, 1.0)) for axis in ("x", "y", "z")],
                    })
                    transform_id = row["parent_id"]
                chain.reverse()
                return chain

            bundle_exported = 0
            for obj in env.objects:
                type_name = getattr(getattr(obj, "type", None), "name", "")
                if type_name != "SkinnedMeshRenderer":
                    continue
                if renderer_count >= max_renderers:
                    failures.append(f"Preview renderer limit reached ({max_renderers}); remaining renderers skipped.")
                    break
                try:
                    renderer_tree = obj.read_typetree()
                    game_id = pointer_id(renderer_tree.get("m_GameObject", {}))
                    hierarchy = transform_chain(game_id)
                    renderer = obj.read()
                    game_object = getattr(renderer, "m_GameObject", None)
                    try:
                        game_name = game_object.deref().peek_name() if game_object else "HeroModel"
                    except Exception:
                        game_name = "HeroModel"
                    safe_name = re.sub(r"[^A-Za-z0-9_.-]+", "_", str(game_name)).strip("._") or "HeroModel"
                    renderer_folder = destination / f"{bundle_index:03d}_{bundle_path.stem}" / f"{safe_name}_{obj.path_id}"
                    renderer_folder.mkdir(parents=True, exist_ok=True)
                    export_error = None
                    try:
                        renderer.export(str(renderer_folder))
                    except Exception as exc:
                        export_error = exc
                    obj_files = sorted(renderer_folder.rglob("*.obj"))
                    if not obj_files:
                        # UnityPy renderer export also walks optional material texture
                        # collections. Some MLBB materials serialize m_TexEnvs as None,
                        # which raises TypeError before geometry is written. Export the
                        # referenced Mesh directly as OBJ so missing material metadata
                        # cannot block a real 3D geometry preview.
                        try:
                            from UnityPy.export.MeshExporter import export_mesh_obj
                            mesh_pointer = getattr(renderer, "m_Mesh", None)
                            if not mesh_pointer:
                                raise RuntimeError("SkinnedMeshRenderer has no mesh pointer.")
                            mesh = mesh_pointer.deref_parse_as_object()
                            obj_text = export_mesh_obj(mesh)
                            if not isinstance(obj_text, str) or not obj_text.strip():
                                raise RuntimeError("UnityPy mesh exporter returned empty geometry.")
                            mesh_name = re.sub(r"[^A-Za-z0-9_.-]+", "_", str(getattr(mesh, "m_Name", "HeroMesh"))).strip("._") or "HeroMesh"
                            fallback_obj = renderer_folder / f"{mesh_name}_{obj.path_id}.obj"
                            fallback_obj.write_text(obj_text, encoding="utf-8")
                            obj_files = [fallback_obj]
                            mesh_fallback_count += 1
                            failures.append(
                                f"{bundle_path.name} renderer {obj.path_id}: used geometry-only mesh fallback"
                                + (f" after renderer export error: {export_error}" if export_error else "")
                            )
                        except Exception as fallback_exc:
                            if export_error is not None:
                                raise RuntimeError(
                                    f"renderer export failed ({export_error}); geometry fallback failed ({fallback_exc})"
                                ) from fallback_exc
                            raise
                    # Preserve available UnityPy OBJ/MTL and image assets for SceneKit.
                    material_file_count += len(list(renderer_folder.rglob("*.mtl")))
                    texture_extensions = {".png", ".jpg", ".jpeg", ".tga", ".bmp", ".tif", ".tiff", ".dds"}
                    texture_file_count += sum(1 for asset in renderer_folder.rglob("*")
                                              if asset.is_file() and asset.suffix.lower() in texture_extensions)
                    for obj_file in obj_files:
                        model_entries.append({"path": obj_file.relative_to(destination).as_posix(), "hierarchy": hierarchy, "rendererType": type_name})
                    renderer_count += 1
                    bundle_exported += len(obj_files)
                except Exception as exc:
                    failures.append(f"{bundle_path.name} renderer {obj.path_id}: {exc}")

            # Do not export unrigged Mesh objects: they can be props or scene geometry, not the hero rig.
            del env
            gc.collect()

        unique_entries = []
        seen = set()
        for entry in model_entries:
            key = entry["path"]
            if key not in seen:
                seen.add(key)
                unique_entries.append(entry)
        if not unique_entries:
            details = "; ".join(failures[:5]) or "UnityPy found no exportable renderer or mesh objects."
            raise RuntimeError(f"No 3D geometry could be exported from h/ bundles. {details}")

        manifest = {
            "schemaVersion": 2,
            "source": "converted Assets/Art/ios/h",
            "pathFormat": "preview-relative",
            "modelFiles": [entry["path"] for entry in unique_entries],
            "modelEntries": unique_entries,
            "rendererCount": renderer_count,
            "materialFileCount": material_file_count,
            "textureFileCount": texture_file_count,
            "meshFallbackCount": mesh_fallback_count,
            "bundleCount": len(bundles),
            "warnings": failures[:80],
        }
        (destination / "preview_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
        return json.dumps({"ok": True, "previewDirectory": str(destination),
                           "modelCount": len(unique_entries), "rendererCount": renderer_count, "materialFileCount": material_file_count,
                           "textureFileCount": texture_file_count,
                           "meshFallbackCount": mesh_fallback_count, "bundleCount": len(bundles),
                           "warnings": failures[:20]})
    except Exception as exc:
        return json.dumps({"ok": False, "error": f"{type(exc).__name__}: {exc}",
                           "trace": traceback.format_exc(limit=5)})


def inspect_hero_scale_json(input_path: str) -> str:
    """Estimate effective imported hero scale from renderer-linked Unity rig roots."""
    import json, math, statistics, zipfile
    import UnityPy

    def pid(value):
        if isinstance(value, dict):
            return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
        return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)

    samples = {"x": [], "y": [], "z": []}
    inspected = renderer_total = 0
    warnings = []
    try:
        with zipfile.ZipFile(input_path, "r") as archive:
            names = [n for n in archive.namelist() if n.lower().endswith((".unity3d", ".assetbundle")) and not n.endswith("/")]
            for name in names:
                try:
                    env = UnityPy.load(archive.read(name))
                    transforms, game_to_transform, renderers = {}, {}, []
                    for obj in env.objects:
                        kind = getattr(getattr(obj, "type", None), "name", "")
                        if kind == "Transform":
                            tree = obj.read_typetree()
                            game_id = pid(tree.get("m_GameObject", {}))
                            scale = tree.get("m_LocalScale", {}) or {}
                            transforms[obj.path_id] = {
                                "parent": pid(tree.get("m_Father", {})),
                                "scale": tuple(float(scale.get(k, 1.0)) for k in ("x", "y", "z"))
                            }
                            if game_id:
                                game_to_transform[game_id] = obj.path_id
                        elif kind == "SkinnedMeshRenderer":
                            renderers.append(obj)
                    for renderer in renderers:
                        try:
                            tree = renderer.read_typetree()
                            bone_ids = {game_to_transform.get(pid(v), 0) for v in (tree.get("m_Bones") or [])}
                            root_id = game_to_transform.get(pid(tree.get("m_RootBone", {})), 0)
                            bone_ids.discard(0)
                            if root_id:
                                bone_ids.add(root_id)
                            roots = [tid for tid in bone_ids if transforms.get(tid, {}).get("parent") not in bone_ids]
                            for root_id in roots:
                                chain, current, seen = [], root_id, set()
                                while current in transforms and current not in seen:
                                    seen.add(current)
                                    chain.append(transforms[current]["scale"])
                                    parent_id = transforms[current]["parent"]
                                    if parent_id not in transforms:
                                        break
                                    current = parent_id
                                effective = [1.0, 1.0, 1.0]
                                for local in reversed(chain):
                                    effective = [effective[i] * local[i] for i in range(3)]
                                if all(math.isfinite(v) and abs(v) > 1e-8 for v in effective):
                                    for i, axis in enumerate(("x", "y", "z")):
                                        samples[axis].append(abs(effective[i]))
                        except Exception:
                            continue
                    inspected += 1
                    renderer_total += len(renderers)
                    del env
                except Exception as exc:
                    warnings.append(f"{name}: {type(exc).__name__}: {exc}")
        if not any(samples.values()):
            return json.dumps({"ok": False, "error": "No renderer-linked hero rig scale could be detected.", "bundlesInspected": inspected, "rendererCount": renderer_total, "warnings": warnings[:8]})
        xyz = {axis: statistics.median(values) if values else None for axis, values in samples.items()}
        valid = [v for v in xyz.values() if v is not None and v > 0]
        scale = math.prod(valid) ** (1.0 / len(valid))
        label = "BIG" if abs(scale - 1.0) <= 0.03 else ("SMALL" if abs(scale - 0.774648) <= 0.03 else "CUSTOM")
        return json.dumps({"ok": True, "scale": scale, "xyz": xyz, "classification": label, "bundlesInspected": inspected, "rendererCount": renderer_total, "warnings": warnings[:8]})
    except Exception as exc:
        return json.dumps({"ok": False, "error": f"{type(exc).__name__}: {exc}", "bundlesInspected": inspected, "rendererCount": renderer_total})



def run_conversion(input_path: str, shader_path: str, output_path: str, display_name: str, hero_scale: float = 1.0) -> str:
    # Keep module import lightweight; load the standard-library stack only when conversion starts.
    import io
    import json
    import os
    import shutil
    import traceback
    import zipfile
    import tempfile
    from contextlib import redirect_stderr, redirect_stdout
    from pathlib import Path
    logs, capture = [], _BoundedCapture()
    output_dir = output_zip = None
    converter = report = None
    prepared_temp = None
    try:
        parent = Path(output_path)
        hero_scale = float(hero_scale)
        if not 0.01 <= hero_scale <= 10.0:
            raise ValueError("Uniform XYZ scale must be between 1% and 1000%.")
        parent.mkdir(parents=True, exist_ok=True)
        _diagnostic(parent, "run_conversion entered; preparing user shader folder")
        try:
            _ensure_user_shader_folder()
            _diagnostic(parent, "user shader folder ready")
        except Exception as shader_exc:
            logs.append(f"WARNING: Could not prepare user shader folder: {shader_exc}")
            _diagnostic(parent, f"shader-folder setup warning: {type(shader_exc).__name__}: {shader_exc}")
        with redirect_stdout(capture), redirect_stderr(capture):
            _diagnostic(parent, "importing mlbb_ios_converter / UnityPy")
            from mlbb_ios_converter import Converter, ConvertOptions
            _diagnostic(parent, "mlbb_ios_converter / UnityPy imported")
            _diagnostic(parent, "importing texture decoder dependencies")
            import texture2ddecoder
            from PIL import Image
            from UnityPy.export import Texture2DConverter as texture_converter
            _diagnostic(parent, "texture decoder dependencies imported")

            def decode_astc(image_data: bytes, width: int, height: int, block_size: tuple):
                expected = texture_converter.calculate_astc_compressed_size(width, height, block_size)
                if len(image_data) < expected:
                    raise ValueError(f"Invalid ASTC data size: {len(image_data)} < {expected}")
                rgba = texture2ddecoder.decode_astc(
                    image_data[:expected], width, height, block_size[0], block_size[1]
                )
                return Image.frombytes("RGBA", (width, height), rgba, "raw", "BGRA")

            for texture_format, (decoder, arguments) in list(texture_converter.CONV_TABLE.items()):
                if decoder is texture_converter.astc:
                    texture_converter.CONV_TABLE[texture_format] = (decode_astc, arguments)
            _diagnostic(parent, "iOS ASTC decoder installed")

            class _SpaceSavingJobs(list):
                def __init__(self, owner):
                    super().__init__()
                    self.owner = owner

                def append(self, job):
                    owner = self.owner
                    # Reclaim cyclic objects left by _convert_bundle before opening
                    # another pair of UnityPy source/output environments for validation.
                    try:
                        import gc
                        gc.collect()
                    except Exception:
                        pass
                    saved_jobs = owner.jobs
                    owner.jobs = [job]
                    try:
                        # Validate each output as soon as it is produced.
                        # This bounds the number of live UnityPy object graphs.
                        Converter._validate_all(owner)
                    finally:
                        owner.jobs = saved_jobs
                    super().append(job)
                    owner._incrementally_validated.add(owner._job_key(job))
                    source = Path(job[0])
                    if owner._cache_root is not None:
                        try:
                            source.unlink(missing_ok=True)
                            owner.log(f"Validated and released temporary Android bundle: {source.name}")
                        except OSError as exc:
                            owner.log(f"WARNING: Could not release temporary bundle {source.name}: {exc}")
                    try:
                        import gc
                        collected = gc.collect()
                        _diagnostic(owner.output_parent, f"incremental validation finished for {source.name}; collected {collected} objects")
                    except Exception:
                        pass

            class _SpaceSavingConverter(Converter):
                def __init__(self, *args, **kwargs):
                    super().__init__(*args, **kwargs)
                    self._cache_root = _webdav_cache_root(self.input_path)
                    self._incrementally_validated = set()
                    self.jobs = _SpaceSavingJobs(self)
                    if self._cache_root is not None:
                        self.log("Low-storage mode enabled for WebDAV input.")

                @staticmethod
                def _job_key(job):
                    return (str(job[0]), str(job[1]))

                def _validate_all(self):
                    jobs = list(self.jobs)
                    if jobs and all(self._job_key(job) in self._incrementally_validated for job in jobs):
                        self.log("All converted bundles passed incremental validation.")
                        if self._cache_root is not None:
                            shutil.rmtree(self._cache_root, ignore_errors=True)
                            self.log("Released the remaining WebDAV input cache before ZIP creation.")
                        return
                    return super()._validate_all()

            converter_input = Path(input_path)
            multi_marker = converter_input / ".rein_multi_replace_manifest.json"
            if multi_marker.is_file():
                prepared_temp = tempfile.TemporaryDirectory(prefix="rein_multi_replace_")
                converter_input = _expand_multi_skin_archives(
                    Path(input_path) / "archives",                    Path(prepared_temp.name),
                    lambda message: _diagnostic(parent, message),
                )
            _diagnostic(parent, f"converter input prepared: {converter_input}")

            _diagnostic(parent, "creating converter")
            converter = _SpaceSavingConverter(Path(converter_input), Path(shader_path), parent,
                ConvertOptions(create_zip=True, full_validation=True, strict_matching=True, preserve_shadows=True),
                logger=logs.append,
                progress=lambda value, message: (
                    logs.append(f"[{value:.0f}%] {message}"),
                    _diagnostic(parent, f"PROGRESS {value:.0f}%: {message}")
                ))
            _diagnostic(parent, "starting converter.convert()")
            output_dir, output_zip, report = converter.convert()
            _diagnostic(parent, "converter.convert() returned")
        converted_bundle_count = sum(
            1 for path in Path(output_dir).rglob("*")
            if path.is_file() and path.suffix.lower() == ".unity3d"
        )
        reported_bundle_count = int(getattr(converter.stats, "bundles", 0))
        _diagnostic(
            parent,
            f"conversion output audit: {converted_bundle_count} Unity bundle file(s), "
            f"{reported_bundle_count} bundle(s) reported converted"
        )
        if converted_bundle_count <= 0 or reported_bundle_count <= 0:
            raise RuntimeError(
                "Conversion produced no confirmed converted Unity bundles. "
                "The output will not be marked successful or packaged as a valid conversion."
            )
        preserved_audio = _preserve_audio_bnk(input_path, output_dir, logs.append)
        _diagnostic(parent, f"preserved {preserved_audio} original BNK audio file(s) before ZIP/3105 packaging")
        output_dir, output_zip = _normalize_converted_output(output_dir, output_zip)
        _diagnostic(parent, f"normalized converted tree and ZIP: {output_dir}")
        if output_zip is None or not output_zip.is_file():
            raise RuntimeError("The converter did not create an output ZIP.")
        scaled_roots = _apply_hero_scale_to_converted_tree(output_dir, hero_scale, logs)
        if scaled_roots:
            _rebuild_scaled_output_zip(output_dir, output_zip)
            _diagnostic(parent, f"Hero scale {hero_scale:.2f}x serialized successfully across {scaled_roots} rig/animation change unit(s)")
        elif abs(hero_scale - 1.0) >= 1e-6:
            raise RuntimeError(
                "Hero scale was not applied: automatic detection found no supported "
                "renderer-linked hero rig. The converted ZIP was not marked successful "
                "with an unapplied scale."
            )
        if output_zip is None or not output_zip.is_file():
            raise RuntimeError("The converter did not create an output ZIP.")
        _diagnostic(parent, "validating output ZIP CRC")
        with zipfile.ZipFile(output_zip) as archive:
            bad = archive.testzip()
            if bad:
                raise RuntimeError(f"Output ZIP failed CRC validation at {bad}")
        # Keep the ZIP and extracted converted tree paired under one stem.
        # The previous ZIP-only rename made Swift search a non-existent folder,
        # so automatic .3105 creation saw zero replacement files.
        output_dir, final_zip = _align_output_pair(
            parent, _output_stem(display_name), output_dir, output_zip
        )
        _diagnostic(parent, f"converted source tree ready: {output_dir}")
        # Keep the validated converted tree beside the ZIP so the iOS layer can
        # build a direct .3105 package without asking the user to reselect files.
        # Persist captured UnityPy output and converter progress to the on-device log.
        captured_output = capture.getvalue().strip()
        if captured_output:
            logs.extend(captured_output.splitlines()[-120:])
        for line in logs[-120:]:
            _diagnostic(parent, f"LOG: {line}")
        _diagnostic(parent, f"conversion succeeded: {final_zip.name}")
        return json.dumps({"ok": True, "output": str(final_zip), "convertedBundles": converter.stats.bundles, "heroScale": hero_scale, "logs": logs[-120:]})
    except Exception as exc:
        if output_dir:
            shutil.rmtree(output_dir, ignore_errors=True)
        if output_zip and Path(output_zip).exists():
            Path(output_zip).unlink()
        details = capture.getvalue().strip()
        if details:
            logs.extend(details.splitlines()[-40:])
        logs.append(traceback.format_exc(limit=12))
        # The SwiftUI layer shares this file with the user, so retain Python
        # warnings, UnityPy output, and the final traceback here as well.
        for line in logs[-120:]:
            _diagnostic(output_path, f"LOG: {line}")
        _diagnostic(output_path, f"conversion error: {type(exc).__name__}: {exc}")
        _diagnostic(output_path, traceback.format_exc(limit=12))
        return json.dumps({"ok": False, "error": f"{type(exc).__name__}: {exc}", "logs": logs[-120:]})
    finally:
        if prepared_temp is not None:
            try:
                prepared_temp.cleanup()
            except Exception:
                pass
        # UnityPy/Pillow keep sizable object graphs alive during bundle conversion.
        # Drop the converter/report references before collecting so a later
        # conversion doesn't inherit memory pressure from the previous one.
        converter = None
        report = None
        capture = None
        try:
            import gc
            collected = gc.collect()
            _diagnostic(output_path, f"post-conversion cleanup completed; collected {collected} objects")
        except Exception:
            pass