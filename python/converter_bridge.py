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


def run_conversion(input_path: str, shader_path: str, output_path: str, display_name: str) -> str:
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
        return json.dumps({"ok": True, "output": str(final_zip), "convertedBundles": converter.stats.bundles, "logs": logs[-120:]})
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