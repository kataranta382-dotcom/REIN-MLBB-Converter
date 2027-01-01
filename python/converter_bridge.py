from __future__ import annotations


def _texture_decoder_summary(dispatcher=None) -> dict:
    """Return safe decoder telemetry without requiring an optional dispatcher."""
    if dispatcher is not None:
        stats = getattr(dispatcher, "stats", None)
        snapshot = getattr(stats, "snapshot", None)
        if callable(snapshot):
            return snapshot()
    return {"backend": "UnityPy texture conversion table; no high-texture dispatcher configured"}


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


def _build_conversion_summary(preflight: dict, converted_bundles: int) -> dict:
    """Summarize converted Unity bundles and opaque companion files preserved unchanged."""
    unity_bundles = max(0, int(preflight.get("unityBundles", 0)))
    opaque_companions = max(0, int(preflight.get("opaqueUnityCompanions", 0)))
    total_files = unity_bundles + opaque_companions
    mapped_files = min(unity_bundles, max(0, int(converted_bundles)))
    return {
        "totalFiles": total_files,
        "mappedFiles": mapped_files,
        "unsupportedFiles": max(0, total_files - mapped_files),
        "unsupportedPolicy": "preserved_unchanged",
    }


def _streams_identical(left_stream, right_stream, chunk_size: int = 1024 * 1024) -> bool:
    """Compare open binary streams in bounded memory."""
    if chunk_size <= 0:
        raise ValueError("chunk_size must be positive")
    while True:
        left_chunk = left_stream.read(chunk_size)
        right_chunk = right_stream.read(chunk_size)
        if left_chunk != right_chunk:
            return False
        if not left_chunk:
            return True


def _files_identical(left: str | Path, right: str | Path, chunk_size: int = 1024 * 1024) -> bool:
    """Compare two files in bounded memory instead of materializing both in RAM."""
    from pathlib import Path

    left_path, right_path = Path(left), Path(right)
    try:
        if left_path.stat().st_size != right_path.stat().st_size:
            return False
        with left_path.open("rb") as left_stream, right_path.open("rb") as right_stream:
            return _streams_identical(left_stream, right_stream, chunk_size)
    except OSError:
        return False


def _save_size_diagnostic(output_path: str | Path, message: str) -> None:
    """Keep SAVE SIZE checkpoints beside its output and in the app's visible Logs file."""
    from pathlib import Path
    directory = Path(output_path)
    _diagnostic(directory, message)
    if directory.parent.name.casefold() == "converted":
        _diagnostic(directory.parent, message)


def _stage_without_empty_unity_companions(
    input_path: str | Path,
    staging_root: str | Path,
    log,
    source_is_temporary: bool = False,
) -> tuple[Path, int]:
    """Remove zero-byte .unity3d placeholders from a private copy, never the user's source.

    Empty companion placeholders contain no usable Unity payload and can abort
    the entire conversion during preflight. A copy is made only when at least
    one such file is present; non-empty bundles and all unrelated files remain
    byte-for-byte unchanged.
    """
    import shutil
    from pathlib import Path

    source = Path(input_path)
    if not source.is_dir():
        return source, 0

    empty_files = sorted(
        item for item in source.rglob("*")
        if item.is_file()
        and item.suffix.casefold() == ".unity3d"
        and item.stat().st_size == 0
    )
    if not empty_files:
        return source, 0

    # ZIP/folder expansion creates a REIN-owned temporary tree. Removing
    # placeholders there is safe and avoids copying the entire extracted
    # package a second time just because one empty .unity3d file exists.
    if source_is_temporary:
        removed = []
        for original in empty_files:
            try:
                if original.is_file() and original.stat().st_size == 0:
                    original.unlink()
                    removed.append(original.relative_to(source).as_posix())
            except FileNotFoundError:
                continue
        if removed:
            log(
                f"Removed {len(removed)} zero-byte .unity3d companion placeholder(s) "
                "directly from REIN-owned temporary staging; the selected source package remains untouched."
            )
            for name in removed[:12]:
                log(f"Skipped empty Unity companion: {name}")
            if len(removed) > 12:
                log(f"Skipped {len(removed) - 12} additional empty Unity companion(s).")
        return source, len(removed)

    staging = Path(staging_root)
    staging.mkdir(parents=True, exist_ok=True)
    staged_source = staging / "input_without_empty_unity_companions"
    if staged_source.exists():
        shutil.rmtree(staged_source)
    shutil.copytree(source, staged_source, symlinks=True)

    removed = []
    for original in empty_files:
        relative = original.relative_to(source)
        staged_file = staged_source / relative
        try:
            # Recheck the staged copy to avoid deleting a file whose contents
            # changed between the scan and copy.
            if staged_file.is_file() and staged_file.stat().st_size == 0:
                staged_file.unlink()
                removed.append(relative.as_posix())
        except FileNotFoundError:
            continue

    if removed:
        log(
            f"Removed {len(removed)} zero-byte .unity3d companion placeholder(s) "
            "from the temporary conversion copy; the original package was not changed."
        )
        for name in removed[:12]:
            log(f"Skipped empty Unity companion: {name}")
        if len(removed) > 12:
            log(f"Skipped {len(removed) - 12} additional empty Unity companion(s).")

    return staged_source, len(removed)


def _validate_unityfs_declared_size(stream, actual_size: int, label: str) -> None:
    """Reject UnityFS files whose header size disagrees with the available bytes."""
    import struct

    signature = stream.read(8)
    if signature != b"UnityFS\x00":
        return

    def read_exact(count: int, field: str) -> bytes:
        value = stream.read(count)
        if len(value) != count:
            raise ValueError(
                f"Truncated UnityFS bundle '{label}': incomplete {field} in the file header."
            )
        return value

    def read_cstring(field: str) -> None:
        for _ in range(4096):
            byte = stream.read(1)
            if not byte:
                raise ValueError(
                    f"Truncated UnityFS bundle '{label}': incomplete {field} in the file header."
                )
            if byte == b"\x00":
                return
        raise ValueError(
            f"Invalid UnityFS bundle '{label}': {field} exceeds 4096 bytes."
        )

    version = struct.unpack(">I", read_exact(4, "format version"))[0]
    read_cstring("Unity player version")
    read_cstring("Unity engine revision")
    size_width = 8 if version >= 6 else 4
    declared_size = int.from_bytes(read_exact(size_width, "declared bundle size"), "big")
    # UnityFS readers use the declared size to locate the bundle payload.
    # Some MLBB Android companion bundles carry trailing bytes after that
    # declared payload. Those bytes do not make the bundle truncated: UnityPy
    # performs the authoritative block/object parse immediately after this
    # structural preflight. Reject only when the declared payload is larger
    # than the bytes actually available.
    if declared_size and declared_size > int(actual_size):
        raise ValueError(
            f"Truncated UnityFS bundle '{label}': "
            f"header declares {declared_size} bytes, but the file contains only {actual_size} bytes."
        )




def _preflight_ios_input(input_path: str | Path, output_path: str | Path) -> dict:
    """Classify Unity bundles separately from opaque MLBB companion payloads.

    Some MLBB skin packages place non-Unity stream/resource files beside real
    Unity bundles while still naming those files .unity3d. Those companions
    must be preserved, not forced through UnityPy. A package still needs at
    least one real UnityFS/UnityWeb/UnityRaw bundle to be convertible.
    """
    import zipfile
    from pathlib import Path

    source = Path(input_path)
    max_entries = 2000
    max_total_uncompressed = 1024 * 1024 * 1024
    max_single_file = 256 * 1024 * 1024
    max_unity_bundle = 128 * 1024 * 1024
    max_unity_total = 512 * 1024 * 1024
    # There is intentionally no Unity-bundle COUNT cap. Large packages are
    # handled incrementally; byte, per-file, archive-entry, and readability
    # checks remain in place to protect iOS memory and storage.
    accepted_headers = (b"UnityFS", b"UnityWeb", b"UnityRaw")
    audio_folders = {"audio", "audio-android", "audio-ios", "audio-ios-bnk"}

    def is_unity_bundle(header: bytes) -> bool:
        return any(header.startswith(magic) for magic in accepted_headers)

    if source.is_dir():
        files = [item for item in source.rglob("*") if item.is_file()]
        total_size = 0
        bundles = []
        bundle_entries = []
        companions = []
        bundle_total = 0
        companion_total = 0
        for item in files:
            stat_info = item.stat()
            size = stat_info.st_size
            if size < 0 or size > max_single_file:
                raise ValueError(
                    f"Package entry '{item.relative_to(source)}' exceeds the 256 MiB per-file iOS safety limit."
                )
            total_size += size
            if total_size > max_total_uncompressed:
                raise ValueError("Selected folder exceeds the safe 1 GiB iOS import limit.")
            if item.suffix.lower() != ".unity3d":
                continue
            if size <= 0:
                raise ValueError(f"Unity companion '{item.relative_to(source)}' is empty.")
            if size > max_unity_bundle:
                raise ValueError(
                    f"Unity/companion file '{item.relative_to(source)}' exceeds the 128 MiB iOS safety limit."
                )
            with item.open("rb") as stream:
                header = stream.read(8)
                stream.seek(0)
                if header.startswith(b"UnityFS"):
                    _validate_unityfs_declared_size(
                        stream, size, item.relative_to(source).as_posix()
                    )
                    # Preserve the narrowly-scoped raw block-table repair that
                    # used to run during the deep readability pass. This is a
                    # header-only preparation step; UnityPy parsing is deferred
                    # until the converter actually processes the bundle.
                    if source.is_dir() and _normalize_unityfs_raw_block_metadata(item):
                        _diagnostic(
                            output_path,
                            "UnityFS raw block metadata normalized in temporary staging copy: "
                            f"{item.name} (CAB and SerializedFile payload sizes agree; no assets skipped)",
                        )
            if is_unity_bundle(header):
                bundles.append(item)
                relative_path = item.relative_to(source)
                if not any(part.casefold() in audio_folders for part in relative_path.parts):
                    bundle_entries.append({
                        "path": relative_path.as_posix(),
                        "size": int(size),
                        "mtimeNs": int(stat_info.st_mtime_ns),
                    })
                bundle_total += size
            else:
                companions.append(item)
                companion_total += size

        if len(files) > max_entries:
            raise ValueError(f"Selected package contains more than {max_entries} files.")
        if bundle_total + companion_total > max_unity_total:
            raise ValueError("Unity and companion payloads exceed the safe 512 MiB iOS package limit.")
        if not bundles:
            if companions:
                examples = ", ".join(item.relative_to(source).as_posix() for item in companions[:4])
                raise ValueError(
                    "Package contains only opaque/non-Unity .unity3d companion files and no "
                    f"supported UnityFS/UnityWeb/UnityRaw bundle (examples: {examples}). "
                    "REIN preserved the source and did not pass those files to UnityPy; "
                    "a real Unity model/asset bundle is still required for conversion."
                )
            raise ValueError("No .unity3d Unity bundles were found in the selected package.")

        return {
            "files": len(files), "bytes": total_size,
            "unityBundles": len(bundles), "unityBytes": bundle_total,
            "opaqueUnityCompanions": len(companions), "opaqueUnityBytes": companion_total,
            "unityBundleEntries": bundle_entries,
        }

    if not source.is_file():
        raise ValueError("Selected package does not exist.")

    if source.suffix.lower() == ".unity3d":
        size = source.stat().st_size
        if size <= 0 or size > max_unity_bundle:
            raise ValueError("The selected Unity file is empty or exceeds the 128 MiB iOS safety limit.")
        with source.open("rb") as stream:
            header = stream.read(8)
            stream.seek(0)
            if header.startswith(b"UnityFS"):
                _validate_unityfs_declared_size(stream, size, source.name)
        if not is_unity_bundle(header):
            raise ValueError(
                f"Direct .unity3d file '{source.name}' is not a supported UnityFS/UnityWeb/UnityRaw bundle. "
                "Opaque companion files can only be preserved inside a ZIP that also contains "
                "at least one convertible Unity bundle."
            )
        return {
            "files": 1, "bytes": size, "unityBundles": 1, "unityBytes": size,
            "opaqueUnityCompanions": 0, "opaqueUnityBytes": 0,
        }

    if source.suffix.lower() != ".zip" or not zipfile.is_zipfile(source):
        raise ValueError("Auto-conversion requires a valid .zip package, a folder, or a Unity bundle.")

    with zipfile.ZipFile(source, "r") as archive:
        infos = [info for info in archive.infolist() if not info.is_dir()]
        if len(infos) > max_entries:
            raise ValueError(f"ZIP contains more than {max_entries} files.")
        total_size = 0
        bundle_total = 0
        companion_total = 0
        bundles = []
        companions = []
        for info in infos:
            if info.file_size < 0 or info.compress_size < 0:
                raise ValueError("ZIP contains invalid entry size metadata.")
            total_size += info.file_size
            if total_size > max_total_uncompressed:
                raise ValueError("ZIP expands beyond the safe 1 GiB iOS import limit.")
            if info.file_size > max_single_file:
                raise ValueError(
                    f"ZIP entry '{info.filename}' exceeds the 256 MiB per-file iOS safety limit."
                )
            if (
                info.file_size > 1024 * 1024
                and info.compress_size > 0
                and info.file_size / info.compress_size > 200
            ):
                raise ValueError(f"ZIP entry '{info.filename}' has a suspicious compression ratio.")
            if Path(info.filename).suffix.lower() != ".unity3d":
                continue
            if info.file_size <= 0:
                raise ValueError(f"Unity companion '{info.filename}' is empty.")
            if info.file_size > max_unity_bundle:
                raise ValueError(f"Unity/companion file '{info.filename}' exceeds the 128 MiB iOS safety limit.")
            with archive.open(info, "r") as bundle_stream:
                header = bundle_stream.read(8)
                bundle_stream.seek(0)
                if header.startswith(b"UnityFS"):
                    _validate_unityfs_declared_size(
                        bundle_stream, info.file_size, info.filename
                    )
            if is_unity_bundle(header):
                bundles.append(info)
                bundle_total += info.file_size
            else:
                companions.append(info)
                companion_total += info.file_size
            if bundle_total + companion_total > max_unity_total:
                raise ValueError("ZIP contains too much Unity and companion data for safe iOS conversion.")

        # Payload CRC is checked as the converter streams each entry to EOF.
        # A testzip() pass here would decompress the archive once before the
        # actual extraction, doubling I/O for large packages.

    if not bundles:
        if companions:
            examples = ", ".join(info.filename for info in companions[:4])
            raise ValueError(
                "ZIP contains only opaque/non-Unity .unity3d companion files and no "
                f"supported UnityFS/UnityWeb/UnityRaw bundle (examples: {examples}). "
                "REIN preserved the source and did not pass those files to UnityPy; "
                "a real Unity model/asset bundle is still required for conversion."
            )
        raise ValueError("ZIP contains no .unity3d Unity bundles; it is not a convertible skin package.")

    return {
        "files": len(infos), "bytes": total_size,
        "unityBundles": len(bundles), "unityBytes": bundle_total,
        "opaqueUnityCompanions": len(companions), "opaqueUnityBytes": companion_total,
    }


def _zip_has_nested_archives(archive_path: str | Path) -> bool:
    """Detect nested ZIP entries without extracting the normal outer package."""
    import zipfile
    from pathlib import Path

    source = Path(archive_path)
    if not source.is_file() or source.suffix.casefold() != ".zip":
        return False

    signatures = (b"PK\x03\x04", b"PK\x05\x06", b"PK\x07\x08")
    known_payload_suffixes = {
        ".unity3d", ".pdl", ".bnk", ".wem", ".acb", ".awb", ".pck",
        ".fsb", ".hca", ".ogg", ".opus", ".mp3", ".m4a", ".wav",
        ".png", ".jpg", ".jpeg", ".webp", ".gif", ".astc", ".ktx",
        ".dds", ".json", ".xml", ".txt", ".bytes", ".asset",
    }
    with zipfile.ZipFile(source, "r") as archive:
        for info in archive.infolist():
            if info.is_dir() or info.file_size < 4:
                continue
            suffix = Path(info.filename).suffix.casefold()
            if suffix == ".zip":
                return True
            if suffix in known_payload_suffixes:
                continue
            # Some mirrors omit the .zip suffix. Probe only ambiguous file types,
            # not Unity bundles or common media files.
            with archive.open(info, "r") as member:
                if member.read(4) in signatures:
                    return True
    return False


def _expand_nested_skin_archives(input_path, scratch_root, log):
    """Safely flatten nested ZIP packages before the private Unity converter runs.

    ZIPs nested within a skin ZIP/folder are expanded up to three levels, with
    CRC, path, symlink, duplicate, entry count, size, and compression-ratio checks.
    The selected source package is never modified.
    """
    import hashlib
    import shutil
    import stat
    import zipfile
    from pathlib import Path, PurePosixPath

    source = Path(input_path)
    stage = Path(scratch_root) / "expanded_skin_tree"
    max_entries = 2000
    max_total_bytes = 1024 * 1024 * 1024
    max_single_file = 256 * 1024 * 1024
    counters = {"entries": 0, "bytes": 0}
    zip_signatures = (b"PK\x03\x04", b"PK\x05\x06", b"PK\x07\x08")

    def is_zip_candidate(path: Path) -> bool:
        # Large Unity bundles and media files are common in imported game assets.
        # Avoid zipfile.is_zipfile() tail seeks on every unrelated file per scan pass.
        if path.suffix.casefold() == ".zip":
            return True
        try:
            with path.open("rb") as stream:
                return stream.read(4) in zip_signatures
        except OSError:
            return False

    def digest_file(path: Path) -> bytes:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.digest()

    def account(size: int, name: str) -> None:
        if size < 0 or size > max_single_file:
            raise ValueError(f"Nested package entry '{name}' exceeds the 256 MiB per-file safety limit.")
        counters["entries"] += 1
        counters["bytes"] += size
        if counters["entries"] > max_entries:
            raise ValueError(f"Nested skin package exceeds the {max_entries}-file safety limit.")
        if counters["bytes"] > max_total_bytes:
            raise ValueError("Nested skin package expands beyond the safe 1 GiB iOS limit.")

    def member_path(name: str):
        normalized = str(name).replace("\\", "/")
        relative = PurePosixPath(normalized)
        if (
            not normalized or relative.is_absolute()
            or any(part in ("", ".", "..") for part in relative.parts)
            or (relative.parts and relative.parts[0].endswith(":"))
        ):
            raise ValueError(f"Unsafe path in nested skin archive: {name}")
        return relative

    def extract_archive(archive_path: Path, destination_root: Path) -> None:
        root = destination_root.resolve()
        destination_root.mkdir(parents=True, exist_ok=True)
        try:
            with zipfile.ZipFile(archive_path, "r") as archive:
                infos = archive.infolist()
                if len(infos) > max_entries * 2:
                    raise ValueError(f"Nested ZIP has too many directory/file entries: {len(infos)}.")
                prepared = []
                # Validate the central-directory metadata and enforce expanded
                # size/ratio limits BEFORE CRC testing decompresses any payload.
                for info in infos:
                    relative = member_path(info.filename)
                    mode = (info.external_attr >> 16) & 0xFFFF
                    if stat.S_ISLNK(mode):
                        raise ValueError(f"Symbolic links are not allowed in skin ZIPs: {info.filename}")
                    if info.is_dir():
                        target_dir = root.joinpath(*relative.parts).resolve()
                        if target_dir != root and root not in target_dir.parents:
                            raise ValueError(f"Nested ZIP path escapes its extraction folder: {info.filename}")
                        continue
                    if (
                        info.compress_size < 0 or info.file_size < 0
                        or (info.file_size > 1024 * 1024 and info.compress_size > 0
                            and info.file_size / info.compress_size > 200)
                    ):
                        raise ValueError(f"Nested ZIP entry '{info.filename}' has unsafe size/compression metadata.")
                    account(info.file_size, info.filename)
                    target = root.joinpath(*relative.parts).resolve()
                    if target != root and root not in target.parents:
                        raise ValueError(f"Nested ZIP path escapes its extraction folder: {info.filename}")
                    prepared.append((info, relative, target))

                # ZipExtFile checks each member's CRC when it is read through EOF.
                # The extraction/hash loops below already consume every member fully,
                # so this is the integrity check and extraction in one pass. Running
                # archive.testzip() here would decompress the entire ZIP once, then
                # decompress it again while copying its contents to disk.
                for info, relative, target in prepared:
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with archive.open(info, "r") as incoming:
                        if target.exists():
                            if not target.is_file():
                                raise ValueError(f"Nested ZIP file/directory collision at '{relative.as_posix()}'.")
                            incoming_hash = hashlib.sha256()
                            with incoming:
                                for chunk in iter(lambda: incoming.read(1024 * 1024), b""):
                                    incoming_hash.update(chunk)
                            if incoming_hash.digest() != digest_file(target):
                                raise ValueError(
                                    f"Nested ZIP conflict: different files map to '{relative.as_posix()}'."
                                )
                            log(f"Nested ZIP: skipped identical duplicate {relative.as_posix()}")
                            continue
                        with incoming, target.open("wb") as outgoing:
                            shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
        except (zipfile.BadZipFile, EOFError, OSError, RuntimeError, NotImplementedError) as exc:
            raise ValueError(f"Cannot safely expand nested ZIP '{archive_path.name}': {exc}") from exc

    if source.is_dir():
        nested_candidates = [
            item for item in source.rglob("*")
            if item.is_file() and (
                is_zip_candidate(item)
            )
        ]
        if not nested_candidates:
            return source
        stage.mkdir(parents=True, exist_ok=False)
        for item in sorted(source.rglob("*")):
            relative = item.relative_to(source)
            if item.is_symlink():
                raise ValueError(f"Symbolic links are not allowed in skin folders: {relative.as_posix()}")
            if item.is_dir():
                (stage / relative).mkdir(parents=True, exist_ok=True)
                continue
            if not item.is_file():
                continue
            account(item.stat().st_size, relative.as_posix())
            destination = stage / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(item, destination)
    elif source.is_file() and source.suffix.casefold() == ".zip":
        if not zipfile.is_zipfile(source):
            raise ValueError("The selected skin ZIP is damaged or has an invalid ZIP signature.")
        stage.mkdir(parents=True, exist_ok=False)
        extract_archive(source, stage)
        log(f"Nested ZIP: expanded outer package {source.name}")
    else:
        return source

    for depth in range(1, 4):
        candidates = sorted(
            item for item in stage.rglob("*")
            if item.is_file() and (
                is_zip_candidate(item)
            )
        )
        if not candidates:
            break
        for archive_path in candidates:
            if not archive_path.exists():
                continue
            if not zipfile.is_zipfile(archive_path):
                raise ValueError(f"Nested archive '{archive_path.name}' has a .zip extension but is not a valid ZIP.")
            log(f"Nested ZIP: expanding {archive_path.name} (level {depth})")
            extract_archive(archive_path, archive_path.parent)
            archive_path.unlink(missing_ok=True)

    remaining = [
        item for item in stage.rglob("*")
        if item.is_file() and (
            is_zip_candidate(item)
        )
    ]
    if remaining:
        raise ValueError(
            "Nested skin ZIPs exceed the supported three extraction levels: "
            + ", ".join(item.name for item in remaining[:5])
        )
    log(
        f"Nested ZIP expansion complete: {counters['entries']} archive entries, "
        f"{counters['bytes']} expanded bytes."
    )
    return stage


def _ensure_user_shader_folder(preferred_target: str | Path | None = None) -> Path:
    """Seed and return the complete shader directory, including UnityFS .pdl files."""
    import os
    import shutil
    from pathlib import Path

    if preferred_target:
        requested = Path(preferred_target).expanduser()
        target = requested.parent if requested.is_file() else requested
    else:
        home = Path(os.path.expanduser("~"))
        target = home / "Documents" / "REIN Converter iOS" / "Shaders"

    target.mkdir(parents=True, exist_ok=True)
    bundled = Path(__file__).resolve().parent / "ios_shaders"
    if bundled.is_dir():
        sources = sorted(
            path for path in bundled.iterdir()
            if path.is_file() and path.suffix.casefold() in {".unity3d", ".pdl"}
        )
        # v4 deliberately refreshes old v3 folders once so the newly bundled
        # .pdl and updated UnityFS files are copied together. Later runs keep
        # user edits and only restore missing bundled files.
        migration_marker = target / ".rein_shader_bundle_v4"
        if sources and not migration_marker.exists():
            for source in sources:
                shutil.copy2(source, target / source.name)
            temporary_marker = migration_marker.with_suffix(".tmp")
            temporary_marker.write_text("v4", encoding="utf-8")
            temporary_marker.replace(migration_marker)
        else:
            for source in sources:
                destination = target / source.name
                if not destination.exists():
                    shutil.copy2(source, destination)
    return target


def _output_stem(display_name: str) -> str:
    import re

    stem = display_name.strip()
    for suffix in (".unity3d", ".zip", ".rar"):
        if stem.lower().endswith(suffix.lower()):
            stem = stem[:-len(suffix)]
    # Skin mirrors sometimes prepend generated numeric IDs, e.g.
    # 38292sk2929suyou-basic-to-sasuke. These are not part of the skin name.
    cleaned = re.sub(r"^\d+(?:sk\d+)?[\s._-]*", "", stem, count=1, flags=re.IGNORECASE)
    if cleaned:
        stem = cleaned
    # Keep this lightweight: importing mlbb_ios_converter here also imports
    # UnityPy, although filename normalization itself does not need UnityPy.
    stem = re.sub(r'[<>:"/\\|?*]+', "_", stem).strip(" .")
    return stem or "converted"



def _normalized_asset_relative_path(relative_path):
    """Map converted files into the exact MLBB Documents/dragon2017/assets tree."""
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

    # Accept old combined Audio-ios-BNK names as input aliases only.
    # Every output uses the canonical Audio/ios hierarchy.
    category_aliases = {
        "art": "Art", "art-ios": "Art",
        "audio": "Audio", "audio-ios": "Audio", "audio-ios-bnk": "Audio",
        "ui": "UI", "ui-ios": "UI",
        "document": "Document", "documents": "Document",
    }
    category_index = next(
        (i for i, part in enumerate(tail)
         if part.casefold() in category_aliases),
        None,
    )
    if category_index is not None:
        category = category_aliases[tail[category_index].casefold()]
        remainder = tail[category_index + 1:]
        removable_audio_aliases = {"audio-ios-bnk", "audio-ios"} if category == "Audio" else set()
        if remainder and remainder[0].casefold() in {"android", "ios"} | removable_audio_aliases:
            remainder = remainder[1:]

        # Only the actual Document bundle is a singleton with a canonical
        # filename. Keep BattleConfig.unity3d and other Document-category
        # containers distinct; renaming every .unity3d here causes collisions
        # and can discard one of the user's game-data containers.
        if (
            category == "Document"
            and remainder
            and remainder[-1].casefold() == "document.unity3d"
        ):
            remainder[-1] = "Document.unity3d"

        remainder = ["ios" if part.casefold() == "ios" else
                     "assets" if part.casefold() == "assets" else part
                     for part in remainder]
        return PurePosixPath(
            "com.mobile.legends", "Documents", "dragon2017", "assets",
            category, "ios", *remainder
        )

    while tail and tail[0].casefold() in {"assets", "files"}:
        tail.pop(0)
    tail = ["ios" if part.casefold() == "ios" else
            "assets" if part.casefold() == "assets" else part
            for part in tail]
    return PurePosixPath(
        "com.mobile.legends", "Documents", "dragon2017", "assets", *tail
    )


def _canonical_selected_skin_archive_path(relative_path) -> str:
    """Canonicalize game asset paths while keeping unrelated preview files unchanged."""
    from pathlib import PurePosixPath

    raw = str(relative_path).replace("\\", "/")
    path = PurePosixPath(raw)
    if path.is_absolute() or any(part in ("", ".", "..") for part in path.parts):
        raise ValueError(f"Unsafe selected-skin archive path: {relative_path}")
    if not path.parts:
        raise ValueError("Selected-skin archive contains an empty path.")

    parts = [part.casefold() for part in path.parts]
    game_categories = {"art", "ui", "audio", "document"}
    first = parts[0] if parts else ""
    is_game_tree = (
        "dragon2017" in parts
        or first in game_categories
        or (first == "assets" and len(parts) > 1 and parts[1] in game_categories)
    )
    if is_game_tree:
        return _normalized_asset_relative_path(path).as_posix()
    return path.as_posix()

def _set_skin_scales_xml(xml_text: str, scale_entries) -> tuple[str, set[str]]:
    """Update only requested SSkinScale records; preserve all unrelated XML text."""
    import re
    import xml.etree.ElementTree as ET

    ET.fromstring(xml_text)
    wrapper_pattern = re.compile(
        r"<AModelScale\b[^>]*>(.*?)</AModelScale\s*>",
        flags=re.IGNORECASE | re.DOTALL,
    )
    tag_pattern = re.compile(r"<SSkinScale\b[^>]*/>", flags=re.IGNORECASE)
    wrappers = list(wrapper_pattern.finditer(xml_text))
    if len(wrappers) != 1:
        raise ValueError(
            f"Expected exactly one AModelScale block in BattleSystemConfig.xml; found {len(wrappers)}."
        )

    requested = {}
    for item in scale_entries:
        if not isinstance(item, dict):
            raise ValueError("Each SSkinScale item must be an object.")
        skin_id = str(item.get("skinID", "")).strip()
        percent = int(item.get("percent", 0))
        if not skin_id.isdigit() or not skin_id.strip("0"):
            raise ValueError("Skin ID must be a positive integer.")
        if not 10 <= percent <= 500:
            raise ValueError("Skin scale must be between 10% and 500%.")
        if skin_id in requested and requested[skin_id] != percent:
            raise ValueError(
                f"Conflicting scale percentages were submitted for Skin ID {skin_id}."
            )
        requested[skin_id] = percent
    if not requested:
        raise ValueError("Walang valid SSkinScale entries na ise-save.")

    def format_factor(percent):
        value = f"{percent / 100.0:.6f}".rstrip("0").rstrip(".")
        return value if "." in value else value + ".0"

    def update_tag(tag_text, percent):
        factor_text = format_factor(percent)
        scale_match = re.search(
            r"""(\bfScale\s*=\s*)(["'])(.*?)\2""",
            tag_text,
            flags=re.IGNORECASE,
        )
        if scale_match:
            return (
                tag_text[:scale_match.start(3)]
                + factor_text
                + tag_text[scale_match.end(3):]
            )
        return tag_text[:-2].rstrip() + f' fScale="{factor_text}" />'

    wrapper = wrappers[0]
    body_start, body_end = wrapper.start(1), wrapper.end(1)
    existing_requested = set()
    selected_matches = {}
    edits = []

    for match in tag_pattern.finditer(xml_text):
        inside_model_scale = body_start <= match.start() < body_end
        original_tag = match.group(0)
        try:
            entry = ET.fromstring(original_tag)
        except ET.ParseError as exc:
            raise ValueError(f"Invalid SSkinScale XML entry: {exc}") from exc
        entry_id = entry.attrib.get("iSkinID", "").strip()

        # Do not migrate or rewrite legacy entries outside AModelScale.
        if not inside_model_scale:
            if entry_id in requested:
                raise ValueError(
                    f"Skin ID {entry_id} exists outside AModelScale; refusing to move or duplicate it."
                )
            continue

        if entry_id in requested:
            existing_requested.add(entry_id)
            selected_matches.setdefault(entry_id, []).append((match, entry, original_tag))

    # Consolidate only duplicate records for IDs explicitly selected by the
    # user. Keep the first record, merge non-conflicting attributes from later
    # records, and reject conflicting metadata instead of discarding it.
    for entry_id, matches in selected_matches.items():
        first_match, merged_entry, first_tag = matches[0]
        for _, duplicate_entry, _ in matches[1:]:
            for key, value in duplicate_entry.attrib.items():
                if key in merged_entry.attrib and merged_entry.attrib[key] != value:
                    if key.casefold() == "fscale":
                        continue
                    raise ValueError(
                        f"Conflicting SSkinScale metadata for selected Skin ID {entry_id} "
                        f"(attribute {key}); no XML data was changed."
                    )
                merged_entry.attrib.setdefault(key, value)
        merged_entry.attrib["iSkinID"] = entry_id
        merged_tag = update_tag(ET.tostring(merged_entry, encoding="unicode"), requested[entry_id])
        if len(matches) == 1:
            merged_tag = update_tag(first_tag, requested[entry_id])
        edits.append((first_match.start(), first_match.end(), merged_tag))
        for duplicate_match, _, _ in matches[1:]:
            # Delete only the duplicate tag itself. Preserve any unrelated
            # SSkinScale nodes that may appear between selected duplicates.
            edits.append((duplicate_match.start(), duplicate_match.end(), ""))

    added_ids = set(requested) - existing_requested
    insertion_tags = [
        f'<SSkinScale iSkinID="{skin_id}" fScale="{format_factor(requested[skin_id])}" />'
        for skin_id in requested
        if skin_id in added_ids
    ]

    updated = xml_text
    for edit_start, edit_end, replacement_text in sorted(
        edits, key=lambda value: value[0], reverse=True
    ):
        updated = updated[:edit_start] + replacement_text + updated[edit_end:]

    if insertion_tags:
        wrapper_match = wrapper_pattern.search(updated)
        if wrapper_match is None:
            raise ValueError("AModelScale block disappeared while updating SSkinScale entries.")
        body_start, body_end = wrapper_match.start(1), wrapper_match.end(1)
        body = updated[body_start:body_end]
        newline = "\r\n" if "\r\n" in updated else "\n"
        joined_tags = "".join(insertion_tags)

        # Append to the line of the final existing SSkinScale without changing
        # unrelated whitespace or inserting separators between self-closing tags.
        skin_tags = list(tag_pattern.finditer(body))
        if skin_tags:
            insertion_at = body_start + skin_tags[-1].end()
            insertion = joined_tags
        else:
            first_transform = re.search(
                r"<STransformationScale\b",
                body,
                flags=re.IGNORECASE,
            )
            if first_transform:
                transform_absolute = body_start + first_transform.start()
                line_start = updated.rfind("\n", body_start, transform_absolute) + 1
                prefix = updated[line_start:transform_absolute]
                if prefix.strip() == "":
                    insertion_at = line_start
                    insertion = prefix + joined_tags + newline
                else:
                    insertion_at = transform_absolute
                    insertion = newline + "\t\t" + joined_tags + newline + "\t\t"
            else:
                close_match = re.search(
                    r"</AModelScale\s*>",
                    updated[body_start:],
                    flags=re.IGNORECASE,
                )
                if close_match is None:
                    raise ValueError("AModelScale closing tag is missing.")
                insertion_at = body_start + close_match.start()
                insertion = joined_tags

        updated = updated[:insertion_at] + insertion + updated[insertion_at:]

    final_root = ET.fromstring(updated)
    model_blocks = [
        node for node in list(final_root)
        if node.tag.rsplit("}", 1)[-1] == "AModelScale"
    ]
    if len(model_blocks) != 1:
        raise ValueError("SSkinScale post-check failed: AModelScale is missing or ambiguous.")
    direct_skin_nodes = [
        node for node in list(model_blocks[0])
        if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
    ]
    all_skin_nodes = [
        node for node in final_root.iter()
        if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
    ]

    for skin_id, percent in requested.items():
        all_matches = [
            node for node in all_skin_nodes
            if node.attrib.get("iSkinID", "").strip() == skin_id
        ]
        direct_matches = [
            node for node in direct_skin_nodes
            if node.attrib.get("iSkinID", "").strip() == skin_id
        ]
        if len(all_matches) != 1 or len(direct_matches) != 1:
            raise ValueError(f"SSkinScale post-check failed for Skin ID {skin_id}.")
        try:
            actual = float(direct_matches[0].attrib.get("fScale", "nan"))
        except (TypeError, ValueError):
            actual = float("nan")
        if abs(actual - percent / 100.0) > 1e-6:
            raise ValueError(f"SSkinScale post-check failed: wrong fScale for Skin ID {skin_id}.")

    if insertion_tags:
        inserted_ids = list(added_ids)
        located_lines = {
            index + 1
            for index, line in enumerate(updated.splitlines())
            if all(
                re.search(
                    r"""\biSkinID\s*=\s*(["'])""" + re.escape(skin_id) + r"""["']""",
                    line,
                )
                for skin_id in inserted_ids
            )
        }
        if len(located_lines) != 1:
            raise ValueError("SSkinScale post-check failed: new entries are not on one physical XML line.")

    return updated, added_ids


def _set_skin_scale_xml(xml_text: str, skin_id: str | int, scale_percent: int) -> tuple[str, bool]:
    """Backward-compatible single-entry wrapper that preserves Skin ID text."""
    exact_skin_id = str(skin_id).strip()
    updated, added_ids = _set_skin_scales_xml(
        xml_text,
        [{"skinID": exact_skin_id, "percent": int(scale_percent)}],
    )
    return updated, exact_skin_id in added_ids

def _parse_mlbb_document(data: bytes):
    """Parse MLBB's MLBB+count+directory+contiguous-payload container."""
    import struct
    if len(data) < 8 or data[:4] != b"MLBB":
        raise ValueError("Not an MLBB Document container (missing MLBB header).")
    count = struct.unpack_from("<I", data, 4)[0]
    if not 1 <= count <= 20000:
        raise ValueError(f"Invalid MLBB Document entry count: {count}.")
    cursor = 8
    entries = []
    names = set()
    for _ in range(count):
        if cursor + 4 > len(data):
            raise ValueError("Truncated MLBB Document directory.")
        name_length = struct.unpack_from("<I", data, cursor)[0]
        cursor += 4
        if not 1 <= name_length <= 4096 or cursor + name_length + 8 > len(data):
            raise ValueError("Invalid MLBB Document entry name length.")
        try:
            name = data[cursor:cursor + name_length].decode("utf-8", errors="strict")
        except UnicodeError as exc:
            raise ValueError("Invalid UTF-8 entry name in MLBB Document.") from exc
        cursor += name_length
        size, relative_offset = struct.unpack_from("<II", data, cursor)
        cursor += 8
        if name in names:
            raise ValueError(f"Duplicate MLBB Document entry name: {name}.")
        names.add(name)
        entries.append((name, size, relative_offset))
    payload_start = cursor
    payload_size = len(data) - payload_start
    expected_offset = 0
    payloads = []
    for name, size, relative_offset in entries:
        if relative_offset != expected_offset or size > payload_size - expected_offset:
            raise ValueError(f"Invalid or non-contiguous payload range for {name}.")
        payloads.append((name, data[payload_start + relative_offset:payload_start + relative_offset + size]))
        expected_offset += size
    if expected_offset != payload_size:
        raise ValueError("MLBB Document has unindexed or trailing payload bytes.")
    return payloads


def _build_mlbb_document(entries) -> bytes:
    """Rebuild the MLBB container and recalculate every payload offset."""
    import struct
    if not entries or len(entries) > 20000:
        raise ValueError("Invalid MLBB Document entry list.")
    directory = bytearray()
    payload = bytearray()
    seen = set()
    for name, content in entries:
        encoded_name = name.encode("utf-8")
        if not encoded_name or len(encoded_name) > 4096 or name in seen:
            raise ValueError(f"Invalid or duplicate MLBB Document entry name: {name!r}.")
        if len(content) > 0xFFFFFFFF or len(payload) > 0xFFFFFFFF:
            raise ValueError("MLBB Document exceeds the supported 4 GB format limit.")
        seen.add(name)
        directory.extend(struct.pack("<I", len(encoded_name)))
        directory.extend(encoded_name)
        directory.extend(struct.pack("<II", len(content), len(payload)))
        payload.extend(content)
    return b"MLBB" + struct.pack("<I", len(entries)) + bytes(directory) + bytes(payload)


def _read_mlbb_document_directory(stream):
    """Read only the MLBB directory; leave all asset payloads on disk."""
    import os
    import struct

    stream.seek(0, os.SEEK_END)
    file_size = stream.tell()
    stream.seek(0)
    header = stream.read(8)
    if len(header) != 8 or header[:4] != b"MLBB":
        raise ValueError("Not an MLBB Document container (missing MLBB header).")
    count = struct.unpack_from("<I", header, 4)[0]
    if not 1 <= count <= 20000:
        raise ValueError(f"Invalid MLBB Document entry count: {count}.")

    entries = []
    names = set()
    expected_offset = 0
    for _ in range(count):
        raw_length = stream.read(4)
        if len(raw_length) != 4:
            raise ValueError("Truncated MLBB Document directory.")
        name_length = struct.unpack("<I", raw_length)[0]
        if not 1 <= name_length <= 4096:
            raise ValueError("Invalid MLBB Document entry name length.")
        encoded_name = stream.read(name_length)
        raw_sizes = stream.read(8)
        if len(encoded_name) != name_length or len(raw_sizes) != 8:
            raise ValueError("Truncated MLBB Document directory entry.")
        try:
            name = encoded_name.decode("utf-8", errors="strict")
        except UnicodeError as exc:
            raise ValueError("Invalid UTF-8 entry name in MLBB Document.") from exc
        size, relative_offset = struct.unpack("<II", raw_sizes)
        if name in names:
            raise ValueError(f"Duplicate MLBB Document entry name: {name}.")
        names.add(name)
        if relative_offset != expected_offset or size > 0xFFFFFFFF - expected_offset:
            raise ValueError(f"Invalid or non-contiguous payload range for {name}.")
        entries.append({"name": name, "size": size, "offset": relative_offset})
        expected_offset += size

    payload_start = stream.tell()
    if payload_start + expected_offset != file_size:
        raise ValueError("MLBB Document has truncated, unindexed, or trailing payload bytes.")
    return entries, payload_start, file_size


def _copy_exact_range(source, destination, absolute_offset, byte_count):
    """Copy a payload range in bounded chunks and return its SHA-256 digest."""
    import hashlib
    source.seek(absolute_offset)
    remaining = byte_count
    digest = hashlib.sha256()
    while remaining:
        chunk = source.read(min(1024 * 1024, remaining))
        if not chunk:
            raise ValueError("Unexpected end of MLBB Document payload during streaming repack.")
        destination.write(chunk)
        digest.update(chunk)
        remaining -= len(chunk)
    return digest.digest()


def _hash_exact_range(stream, absolute_offset, byte_count):
    """Hash a payload range without loading it into memory."""
    import hashlib
    stream.seek(absolute_offset)
    remaining = byte_count
    digest = hashlib.sha256()
    while remaining:
        chunk = stream.read(min(1024 * 1024, remaining))
        if not chunk:
            raise ValueError("Unexpected end of MLBB Document during output verification.")
        digest.update(chunk)
        remaining -= len(chunk)
    return digest.digest()


def _stream_repack_mlbb_document(source_path, temporary_path, entries, payload_start, replacement_index, replacement_payload):
    """Rebuild the directory and stream untouched payloads verbatim."""
    import os
    import struct

    new_sizes = [
        len(replacement_payload) if index == replacement_index else item["size"]
        for index, item in enumerate(entries)
    ]
    payload_offset = 0
    directory = bytearray(b"MLBB" + struct.pack("<I", len(entries)))
    normalized_entries = []
    for item, new_size in zip(entries, new_sizes):
        encoded_name = item["name"].encode("utf-8")
        if not encoded_name or len(encoded_name) > 4096:
            raise ValueError(f"Invalid MLBB Document entry name: {item['name']!r}.")
        if new_size > 0xFFFFFFFF or payload_offset > 0xFFFFFFFF - new_size:
            raise ValueError("Repacked MLBB Document exceeds the supported 4 GB format limit.")
        directory.extend(struct.pack("<I", len(encoded_name)))
        directory.extend(encoded_name)
        directory.extend(struct.pack("<II", new_size, payload_offset))
        normalized_entries.append({
            "name": item["name"], "size": new_size, "offset": payload_offset
        })
        payload_offset += new_size

    untouched_hashes = {}
    with open(source_path, "rb") as source, open(temporary_path, "wb") as output:
        output.write(directory)
        for index, item in enumerate(entries):
            if index == replacement_index:
                output.write(replacement_payload)
            else:
                untouched_hashes[item["name"]] = _copy_exact_range(
                    source, output, payload_start + item["offset"], item["size"]
                )
        output.flush()
        os.fsync(output.fileno())

    # Re-parse the output directory and verify every unchanged asset hash.
    with open(temporary_path, "rb") as check:
        checked_entries, checked_payload_start, checked_size = _read_mlbb_document_directory(check)
        if len(checked_entries) != len(normalized_entries):
            raise RuntimeError("Streamed Document repack changed the entry count.")
        for index, (expected, actual) in enumerate(zip(normalized_entries, checked_entries)):
            if expected != actual:
                raise RuntimeError(f"Streamed Document directory mismatch at entry {index}.")
            if index != replacement_index:
                digest = _hash_exact_range(
                    check, checked_payload_start + actual["offset"], actual["size"]
                )
                if digest != untouched_hashes[actual["name"]]:
                    raise RuntimeError(
                        f"Untouched Document asset changed during repack: {actual['name']}."
                    )
    return normalized_entries, checked_payload_start, checked_size


def _apply_mlbb_document_scale_batch(source, output_root, scale_entries, diagnostics_directory=None):
    """Apply all Skin IDs in one XML edit and one streaming MLBB repack."""
    import base64
    import json
    import os
    import tempfile
    import xml.etree.ElementTree as ET
    from pathlib import Path

    source = Path(source)
    output_root = Path(output_root)
    output_root.mkdir(parents=True, exist_ok=True)
    diagnostics_root = Path(diagnostics_directory) if diagnostics_directory else output_root
    diagnostics_root.mkdir(parents=True, exist_ok=True)
    _save_size_diagnostic(
        diagnostics_root,
        f"SAVE SIZE BATCH begin: file={source.name}, entries={len(scale_entries)}"
    )

    normalized = []
    by_id = {}
    for item in scale_entries:
        if not isinstance(item, dict):
            raise ValueError("Each SSkinScale batch item must be an object.")
        skin_id = str(item.get("skinID", "")).strip()
        percent = int(item.get("percent", 0))
        if not skin_id.isdigit() or not skin_id.strip("0"):
            raise ValueError("Skin ID must be a positive integer.")
        if not 10 <= percent <= 500:
            raise ValueError("Skin scale must be between 10% and 500%.")
        if skin_id in by_id:
            if by_id[skin_id] != percent:
                raise ValueError(
                    f"Conflicting scale percentages were submitted for Skin ID {skin_id}."
                )
            continue
        by_id[skin_id] = percent
        normalized.append({
            "skinID": skin_id,
            "percent": percent,
            "name": str(item.get("name", "")),
        })
    if not normalized:
        raise ValueError("Walang valid SSkinScale entries na ise-save.")

    with source.open("rb") as stream:
        entries, payload_start, original_size = _read_mlbb_document_directory(stream)
        matches = [
            index for index, item in enumerate(entries)
            if item["name"] == "BattleSystemConfig.xml"
        ]
        if len(matches) != 1:
            raise ValueError(
                "Hindi makita ang iisang BattleSystemConfig.xml sa Document.unity3d "
                f"(found: {len(matches)}). Walang output na ginawa."
            )
        config_index = matches[0]
        config_item = entries[config_index]
        _save_size_diagnostic(
            diagnostics_root,
            f"SAVE SIZE BATCH directory read: entries={len(entries)}, bytes={original_size}"
        )
        stream.seek(payload_start + config_item["offset"])
        encoded_config = stream.read(config_item["size"])
        if len(encoded_config) != config_item["size"]:
            raise ValueError("BattleSystemConfig.xml payload is truncated.")

    try:
        xml_bytes = base64.b64decode(b"".join(encoded_config.split()), validate=True)
        xml_text = xml_bytes.decode("utf-8-sig", errors="strict")
    except Exception as exc:
        raise ValueError(
            f"BattleSystemConfig.xml is not valid Base64 UTF-8 XML: {exc}"
        ) from exc

    original_root = ET.fromstring(xml_text)
    original_ids = [
        node.attrib.get("iSkinID", "").strip()
        for node in original_root.iter()
        if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
    ]
    duplicate_ids = sorted({
        value for value in original_ids
        if value and original_ids.count(value) > 1
    })

    updated_xml, added_ids = _set_skin_scales_xml(xml_text, normalized)
    applied = [
        {
            "skinID": item["skinID"],
            "percent": item["percent"],
            "action": "added" if item["skinID"] in added_ids else "updated",
            "name": item["name"],
        }
        for item in normalized
    ]

    updated_xml_bytes = updated_xml.encode("utf-8")
    updated_encoded_config = base64.b64encode(updated_xml_bytes)
    _save_size_diagnostic(
        diagnostics_root,
        "SAVE SIZE BATCH XML ready: "
        f"applied={len(applied)}, normalizedDuplicates={len(duplicate_ids)}, "
        f"xmlBytes={len(updated_xml_bytes)}"
    )

    output_path = output_root / "Document.unity3d"
    fd, temporary_name = tempfile.mkstemp(
        prefix="rein_document_batch_", suffix=".tmp", dir=str(output_root)
    )
    os.close(fd)
    try:
        normalized_entries, verify_payload_start, verified_size = _stream_repack_mlbb_document(
            source, temporary_name, entries, payload_start,
            config_index, updated_encoded_config
        )
        _save_size_diagnostic(
            diagnostics_root,
            f"SAVE SIZE BATCH streamed repack complete: bytes={verified_size}"
        )

        checked_config = normalized_entries[config_index]
        with open(temporary_name, "rb") as check:
            check.seek(verify_payload_start + checked_config["offset"])
            check_encoded = check.read(checked_config["size"])
        if len(check_encoded) != checked_config["size"]:
            raise RuntimeError("Repacked BattleSystemConfig.xml is truncated.")
        verify_xml = base64.b64decode(check_encoded, validate=True).decode(
            "utf-8-sig", errors="strict"
        )
        verify_root = ET.fromstring(verify_xml)
        model_blocks = [
            node for node in list(verify_root)
            if node.tag.rsplit("}", 1)[-1] == "AModelScale"
        ]
        if len(model_blocks) != 1:
            raise RuntimeError(
                "Post-save verification failed: expected exactly one AModelScale block."
            )
        direct_skin_nodes = [
            node for node in list(model_blocks[0])
            if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
        ]
        all_skin_nodes = [
            node for node in verify_root.iter()
            if node.tag.rsplit("}", 1)[-1] == "SSkinScale"
        ]
        for item in normalized:
            matched = [
                node for node in direct_skin_nodes
                if node.attrib.get("iSkinID", "").strip() == str(item["skinID"])
            ]
            all_matches = [
                node for node in all_skin_nodes
                if node.attrib.get("iSkinID", "").strip() == str(item["skinID"])
            ]
            if len(all_matches) != 1:
                raise RuntimeError(
                    f"Post-save verification failed: selected Skin ID {item['skinID']} "
                    "must exist exactly once in the complete XML."
                )
            if (
                len(matched) != 1
                or abs(
                    float(matched[0].attrib.get("fScale", "nan"))
                    - item["percent"] / 100.0
                ) > 1e-6
            ):
                raise RuntimeError(
                    f"Post-save verification failed for Skin ID {item['skinID']}."
                )

        os.replace(temporary_name, output_path)
        _save_size_diagnostic(
            diagnostics_root,
            f"SAVE SIZE BATCH output committed: {output_path.name}"
        )
    finally:
        try:
            os.unlink(temporary_name)
        except FileNotFoundError:
            pass

    return json.dumps({
        "ok": True,
        "verified": True,
        "output": str(output_path),
        "container": "MLBB",
        "applied": applied,
        "entryCount": len(applied),
        "documentEntryCount": len(entries),
        "originalBytes": original_size,
        "outputBytes": output_path.stat().st_size,
        "preExistingDuplicateIdsPreserved": duplicate_ids,
        "preservedUntouchedEntries": len(entries) - 1,
    })


def _apply_mlbb_document_scale(source, output_root, skin_id: int, scale_percent: int) -> str:
    """Backward-compatible single-entry wrapper around the streaming batch writer."""
    return _apply_mlbb_document_scale_batch(
        source, output_root,
        [{"skinID": str(skin_id), "percent": int(scale_percent)}]
    )


def apply_skin_scale_batch_safe(input_path: str, output_directory: str, entries_json: str) -> str:
    """iOS-safe batch API: one XML edit, one bounded-memory repack, one verification."""
    import json
    from pathlib import Path

    source = Path(input_path)
    if not source.is_file() or source.suffix.lower() != ".unity3d":
        raise ValueError("Pumili ng Document.unity3d file.")
    with source.open("rb") as stream:
        magic = stream.read(4)
    if magic != b"MLBB":
        raise ValueError(
            "Hindi suportado ang Document container na ito ng streaming SSkinScale writer. "
            "Walang UnityPy fallback na tatakbo sa app process."
        )
    try:
        entries = json.loads(entries_json)
    except Exception as exc:
        raise ValueError(f"Invalid SSkinScale batch request: {exc}") from exc
    if not isinstance(entries, list):
        raise ValueError("SSkinScale batch request must be a JSON array.")
    return _apply_mlbb_document_scale_batch(source, output_directory, entries)



def _skin_ids_in_text(value: str) -> set[int]:
    """Extract only explicitly-labelled Skin ID fields; never infer from arbitrary numbers."""
    import re
    pattern = re.compile(
        r"(?i)(?<![A-Za-z0-9])(?:i?skin[_-]?id)(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    )
    found = set()
    for match in pattern.finditer(value):
        number = int(match.group(1))
        if number > 0:
            found.add(number)
    return found


# Verified released-hero default-skin registry.
# Attribution: MLBBDex (achedon12/mlbb, src/data/game/heroes.json) and
# MLBB Codex (nooryoosuf/mlbb-codex, src/data/heroes.json); the latter's first
# skin per hero was cross-checked against the game ID in MLBBDex. Both datasets
# derive factual game data from the community MLBB Wiki (CC BY-SA).
# Snapshot checked 2027-01-01: 134/134 released heroes have matching IDs.
_DEFAULT_SKIN_RECORDS = {
    "1091": {"hero_id":"1091","hero":"Aamon","default_skin_id":"1091","default_skin":"Duke of Shards"},
    "091": {"hero_id":"091","hero":"Akai","default_skin_id":"091","default_skin":"Panda Warrior"},
    "641": {"hero_id":"641","hero":"Aldous","default_skin_id":"641","default_skin":"Contractor"},
    "041": {"hero_id":"041","hero":"Alice","default_skin_id":"041","default_skin":"Queen of Blood"},
    "281": {"hero_id":"281","hero":"Alpha","default_skin_id":"281","default_skin":"Blade of Enmity"},
    "071": {"hero_id":"071","hero":"Alucard","default_skin_id":"071","default_skin":"Demon Hunter"},
    "551": {"hero_id":"551","hero":"Angela","default_skin_id":"551","default_skin":"Bunnylove"},
    "451": {"hero_id":"451","hero":"Argus","default_skin_id":"451","default_skin":"Dark Angel"},
    "1201": {"hero_id":"1201","hero":"Arlott","default_skin_id":"1201","default_skin":"Lone Lancer"},
    "931": {"hero_id":"931","hero":"Atlas","default_skin_id":"931","default_skin":"Ocean Gladiator"},
    "1081": {"hero_id":"1081","hero":"Aulus","default_skin_id":"1081","default_skin":"Warrior of Ferocity"},
    "361": {"hero_id":"361","hero":"Aurora","default_skin_id":"361","default_skin":"Maiden of the Glacier"},
    "771": {"hero_id":"771","hero":"Badang","default_skin_id":"771","default_skin":"Tribal Warrior"},
    "021": {"hero_id":"021","hero":"Balmond","default_skin_id":"021","default_skin":"Bloody Beast"},
    "111": {"hero_id":"111","hero":"Bane","default_skin_id":"111","default_skin":"Frozen King"},
    "991": {"hero_id":"991","hero":"Barats","default_skin_id":"991","default_skin":"Dino Rider"},
    "871": {"hero_id":"871","hero":"Baxia","default_skin_id":"871","default_skin":"Mystic Tortoise"},
    "1051": {"hero_id":"1051","hero":"Beatrix","default_skin_id":"1051","default_skin":"Dawnbreak Soldier"},
    "701": {"hero_id":"701","hero":"Belerick","default_skin_id":"701","default_skin":"Guard of Nature"},
    "971": {"hero_id":"971","hero":"Benedetta","default_skin_id":"971","default_skin":"Shadow Ranger"},
    "1001": {"hero_id":"1001","hero":"Brody","default_skin_id":"1001","default_skin":"The Lone Star"},
    "121": {"hero_id":"121","hero":"Bruno","default_skin_id":"121","default_skin":"The Protector"},
    "921": {"hero_id":"921","hero":"Carmilla","default_skin_id":"921","default_skin":"Shadow of Twilight"},
    "911": {"hero_id":"911","hero":"Cecilion","default_skin_id":"911","default_skin":"Embrace of Night"},
    "611": {"hero_id":"611","hero":"Chang'e","default_skin_id":"611","default_skin":"Moon Palace Immortal"},
    "1241": {"hero_id":"1241","hero":"Chip","default_skin_id":"1241","default_skin":"Phase Technician"},
    "261": {"hero_id":"261","hero":"Chou","default_skin_id":"261","default_skin":"Kung Fu Boy"},
    "1231": {"hero_id":"1231","hero":"Cici","default_skin_id":"1231","default_skin":"Buoyant Performer"},
    "651": {"hero_id":"651","hero":"Claude","default_skin_id":"651","default_skin":"Master Thief"},
    "131": {"hero_id":"131","hero":"Clint","default_skin_id":"131","default_skin":"West Justice"},
    "331": {"hero_id":"331","hero":"Cyclops","default_skin_id":"331","default_skin":"Starsoul Magician"},
    "481": {"hero_id":"481","hero":"Diggie","default_skin_id":"481","default_skin":"Timekeeper"},
    "1341": {"hero_id":"1341","hero":"Dori","default_skin_id":"1341","default_skin":"Shepherd of Smiles"},
    "851": {"hero_id":"851","hero":"Dyrroth","default_skin_id":"851","default_skin":"Prince of the Abyss"},
    "1111": {"hero_id":"1111","hero":"Edith","default_skin_id":"1111","default_skin":"Ancient Guard"},
    "811": {"hero_id":"811","hero":"Esmeralda","default_skin_id":"811","default_skin":"Astrologer"},
    "341": {"hero_id":"341","hero":"Estes","default_skin_id":"341","default_skin":"Moon Elf King"},
    "151": {"hero_id":"151","hero":"Eudora","default_skin_id":"151","default_skin":"Lightning Weaver"},
    "171": {"hero_id":"171","hero":"Fanny","default_skin_id":"171","default_skin":"Blade Dancer"},
    "761": {"hero_id":"761","hero":"Faramis","default_skin_id":"761","default_skin":"Soul Binder"},
    "1121": {"hero_id":"1121","hero":"Floryn","default_skin_id":"1121","default_skin":"The Budding Hope"},
    "101": {"hero_id":"101","hero":"Franco","default_skin_id":"101","default_skin":"Frozen Warrior"},
    "1171": {"hero_id":"1171","hero":"Fredrinn","default_skin_id":"1171","default_skin":"Rogue Appraiser"},
    "221": {"hero_id":"221","hero":"Freya","default_skin_id":"221","default_skin":"Valkyrie"},
    "411": {"hero_id":"411","hero":"Gatotkaca","default_skin_id":"411","default_skin":"Mighty Legend"},
    "1041": {"hero_id":"1041","hero":"Gloo","default_skin_id":"1041","default_skin":"Swamp Spirits"},
    "231": {"hero_id":"231","hero":"Gord","default_skin_id":"231","default_skin":"Professor of the Mystics"},
    "791": {"hero_id":"791","hero":"Granger","default_skin_id":"791","default_skin":"Death Chanter"},
    "441": {"hero_id":"441","hero":"Grock","default_skin_id":"441","default_skin":"Fortress Titan"},
    "801": {"hero_id":"801","hero":"Guinevere","default_skin_id":"801","default_skin":"Ms. Violet"},
    "561": {"hero_id":"561","hero":"Gusion","default_skin_id":"561","default_skin":"Holy Blade"},
    "601": {"hero_id":"601","hero":"Hanabi","default_skin_id":"601","default_skin":"Scarlet Flower"},
    "691": {"hero_id":"691","hero":"Hanzo","default_skin_id":"691","default_skin":"Akuma Ninja"},
    "731": {"hero_id":"731","hero":"Harith","default_skin_id":"731","default_skin":"Time Traveler"},
    "421": {"hero_id":"421","hero":"Harley","default_skin_id":"421","default_skin":"Mage Genius"},
    "211": {"hero_id":"211","hero":"Hayabusa","default_skin_id":"211","default_skin":"Crimson Shadow"},
    "511": {"hero_id":"511","hero":"Helcurt","default_skin_id":"511","default_skin":"Shadowbringer"},
    "351": {"hero_id":"351","hero":"Hilda","default_skin_id":"351","default_skin":"Power of Megalith"},
    "1331": {"hero_id":"1331","hero":"Hirara","default_skin_id":"1331","default_skin":"Fallen Scarlet"},
    "491": {"hero_id":"491","hero":"Hylos","default_skin_id":"491","default_skin":"Grand Warden"},
    "431": {"hero_id":"431","hero":"Irithel","default_skin_id":"431","default_skin":"Jungle Heart"},
    "1211": {"hero_id":"1211","hero":"Ixia","default_skin_id":"1211","default_skin":"Archlight Outlaw"},
    "541": {"hero_id":"541","hero":"Jawhead","default_skin_id":"541","default_skin":"Steel Sweetheart"},
    "321": {"hero_id":"321","hero":"Johnson","default_skin_id":"321","default_skin":"Wild Engine"},
    "1181": {"hero_id":"1181","hero":"Joy","default_skin_id":"1181","default_skin":"Flash of Miracle"},
    "1161": {"hero_id":"1161","hero":"Julian","default_skin_id":"1161","default_skin":"Scarlet Raven"},
    "751": {"hero_id":"751","hero":"Kadita","default_skin_id":"751","default_skin":"Ocean Goddess"},
    "251": {"hero_id":"251","hero":"Kagura","default_skin_id":"251","default_skin":"Onmyouji Master"},
    "621": {"hero_id":"621","hero":"Kaja","default_skin_id":"621","default_skin":"Nazar King"},
    "1281": {"hero_id":"1281","hero":"Kalea","default_skin_id":"1281","default_skin":"Surging Wave"},
    "081": {"hero_id":"081","hero":"Karina","default_skin_id":"081","default_skin":"Shadow Blade"},
    "401": {"hero_id":"401","hero":"Karrie","default_skin_id":"401","default_skin":"Lost Star"},
    "981": {"hero_id":"981","hero":"Khaleed","default_skin_id":"981","default_skin":"Desert Scimitar"},
    "781": {"hero_id":"781","hero":"Khufra","default_skin_id":"781","default_skin":"Desert Tyrant"},
    "711": {"hero_id":"711","hero":"Kimmy","default_skin_id":"711","default_skin":"Hoverjet Outrider"},
    "471": {"hero_id":"471","hero":"Lancelot","default_skin_id":"471","default_skin":"Blade of Roses"},
    "371": {"hero_id":"371","hero":"Lapu-Lapu","default_skin_id":"371","default_skin":"Courageous Blade"},
    "181": {"hero_id":"181","hero":"Layla","default_skin_id":"181","default_skin":"Energy Gunner"},
    "671": {"hero_id":"671","hero":"Leomord","default_skin_id":"671","default_skin":"Sworn Sword"},
    "531": {"hero_id":"531","hero":"Lesley","default_skin_id":"531","default_skin":"Deadly Sniper"},
    "841": {"hero_id":"841","hero":"Ling","default_skin_id":"841","default_skin":"Cyan Finch"},
    "201": {"hero_id":"201","hero":"Lolita","default_skin_id":"201","default_skin":"Steel Elf"},
    "1271": {"hero_id":"1271","hero":"Lukas","default_skin_id":"1271","default_skin":"Beast of Light"},
    "681": {"hero_id":"681","hero":"Lunox","default_skin_id":"681","default_skin":"Twilight Goddess"},
    "961": {"hero_id":"961","hero":"Luo Yi","default_skin_id":"961","default_skin":"Yin-yang Geomancer"},
    "861": {"hero_id":"861","hero":"Lylia","default_skin_id":"861","default_skin":"Little Witch"},
    "1321": {"hero_id":"1321","hero":"Marcel","default_skin_id":"1321","default_skin":"Soul Photographer"},
    "581": {"hero_id":"581","hero":"Martis","default_skin_id":"581","default_skin":"Ashura King"},
    "881": {"hero_id":"881","hero":"Masha","default_skin_id":"881","default_skin":"Wild-oats Fist"},
    "1021": {"hero_id":"1021","hero":"Mathilda","default_skin_id":"1021","default_skin":"Swift Plume"},
    "1141": {"hero_id":"1141","hero":"Melissa","default_skin_id":"1141","default_skin":"Cursed Needle"},
    "191": {"hero_id":"191","hero":"Minotaur","default_skin_id":"191","default_skin":"Son of Minos"},
    "741": {"hero_id":"741","hero":"Minsitthar","default_skin_id":"741","default_skin":"Courageous Warrior"},
    "011": {"hero_id":"011","hero":"Miya","default_skin_id":"011","default_skin":"Moonlight Archer"},
    "311": {"hero_id":"311","hero":"Moskov","default_skin_id":"311","default_skin":"Spear of Quiescence"},
    "051": {"hero_id":"051","hero":"Nana","default_skin_id":"051","default_skin":"Sweet Leonin"},
    "241": {"hero_id":"241","hero":"Natalia","default_skin_id":"241","default_skin":"Bright Claw"},
    "1071": {"hero_id":"1071","hero":"Natan","default_skin_id":"1071","default_skin":"Spacetime Walker"},
    "1221": {"hero_id":"1221","hero":"Nolan","default_skin_id":"1221","default_skin":"Cosmic Wayfinder"},
    "1191": {"hero_id":"1191","hero":"Novaria","default_skin_id":"1191","default_skin":"Star Rebel"},
    "1301": {"hero_id":"1301","hero":"Obsidia","default_skin_id":"1301","default_skin":"Sovereign of Dark's End"},
    "461": {"hero_id":"461","hero":"Odette","default_skin_id":"461","default_skin":"Swan Princess"},
    "1031": {"hero_id":"1031","hero":"Paquito","default_skin_id":"1031","default_skin":"The Heavenly Fist"},
    "521": {"hero_id":"521","hero":"Pharsa","default_skin_id":"521","default_skin":"Wings of Vengeance"},
    "1061": {"hero_id":"1061","hero":"Phoveus","default_skin_id":"1061","default_skin":"Chains of Sin"},
    "941": {"hero_id":"941","hero":"Popol and Kupa","default_skin_id":"941","default_skin":"Icefield Companions"},
    "141": {"hero_id":"141","hero":"Rafaela","default_skin_id":"141","default_skin":"Wings of Holiness"},
    "391": {"hero_id":"391","hero":"Roger","default_skin_id":"391","default_skin":"Dire Wolf Hunter"},
    "291": {"hero_id":"291","hero":"Ruby","default_skin_id":"291","default_skin":"Little Red Hood"},
    "031": {"hero_id":"031","hero":"Saber","default_skin_id":"031","default_skin":"Wandering Sword"},
    "631": {"hero_id":"631","hero":"Selena","default_skin_id":"631","default_skin":"Abyssal Witch"},
    "901": {"hero_id":"901","hero":"Silvanna","default_skin_id":"901","default_skin":"Imperial Knightess"},
    "1311": {"hero_id":"1311","hero":"Sora","default_skin_id":"1311","default_skin":"Shifting Cloud"},
    "271": {"hero_id":"271","hero":"Sun","default_skin_id":"271","default_skin":"Monkey King"},
    "1261": {"hero_id":"1261","hero":"Suyou","default_skin_id":"1261","default_skin":"Mask of the Immortal"},
    "821": {"hero_id":"821","hero":"Terizla","default_skin_id":"821","default_skin":"Executioner"},
    "721": {"hero_id":"721","hero":"Thamuz","default_skin_id":"721","default_skin":"Lord Lava"},
    "061": {"hero_id":"061","hero":"Tigreal","default_skin_id":"061","default_skin":"Warrior of Dawn"},
    "591": {"hero_id":"591","hero":"Uranus","default_skin_id":"591","default_skin":"Aethereal Defender"},
    "661": {"hero_id":"661","hero":"Vale","default_skin_id":"661","default_skin":"Windtalker"},
    "1101": {"hero_id":"1101","hero":"Valentina","default_skin_id":"1101","default_skin":"Prophetess of the Night"},
    "571": {"hero_id":"571","hero":"Valir","default_skin_id":"571","default_skin":"Son of Flames"},
    "381": {"hero_id":"381","hero":"Vexana","default_skin_id":"381","default_skin":"Shimmer of Hope"},
    "891": {"hero_id":"891","hero":"Wanwan","default_skin_id":"891","default_skin":"Agile Tiger"},
    "831": {"hero_id":"831","hero":"X.Borg","default_skin_id":"831","default_skin":"Firaga Armor"},
    "1151": {"hero_id":"1151","hero":"Xavier","default_skin_id":"1151","default_skin":"Defier of Light"},
    "301": {"hero_id":"301","hero":"Yi Sun-shin","default_skin_id":"301","default_skin":"Paenlong Legend"},
    "1131": {"hero_id":"1131","hero":"Yin","default_skin_id":"1131","default_skin":"Martial Genius"},
    "951": {"hero_id":"951","hero":"Yu Zhong","default_skin_id":"951","default_skin":"Black Dragon"},
    "1011": {"hero_id":"1011","hero":"Yve","default_skin_id":"1011","default_skin":"Astrowarden"},
    "1291": {"hero_id":"1291","hero":"Zetian","default_skin_id":"1291","default_skin":"Celestial Empress"},
    "501": {"hero_id":"501","hero":"Zhask","default_skin_id":"501","default_skin":"The King of Swarms"},
    "1251": {"hero_id":"1251","hero":"Zhuxin","default_skin_id":"1251","default_skin":"Beacon of Spirits"},
    "161": {"hero_id":"161","hero":"Zilong","default_skin_id":"161","default_skin":"Spear of Dragon"},
}
_DEFAULT_SKIN_BY_TITLE = {
    ("".join(ch for ch in record["hero"].casefold() if ch.isalnum()),
     "".join(ch for ch in record["default_skin"].casefold() if ch.isalnum())): record
    for record in _DEFAULT_SKIN_RECORDS.values()
}


def _hero_ids_in_text(value: str) -> set[str]:
    """Extract only explicitly labelled in-game Hero ID fields."""
    import re
    pattern = re.compile(
        r"(?i)(?<![A-Za-z0-9])(?:i?hero[_-]?id)(?![A-Za-z0-9])"
        r"[\"']?\s*(?:=|:)\s*[\"']?([0-9]{1,9})"
    )
    return {match.group(1) for match in pattern.finditer(value) if int(match.group(1)) > 0}


def _default_skin_for_title(context_title: str):
    """Resolve only an exact Hero - Default Skin title from the verified registry."""
    import re
    parts = re.split(r"\s+(?:-|–|—)\s+", str(context_title).strip(), maxsplit=1)
    if len(parts) != 2:
        return None
    normalize = lambda value: "".join(ch for ch in value.casefold() if ch.isalnum())
    return _DEFAULT_SKIN_BY_TITLE.get((normalize(parts[0]), normalize(parts[1])))


def detect_skin_id(archive_path: str, context_title: str = "") -> str:
    """Find one explicit Skin ID while bounding ZIP and UnityPy memory use."""
    import json
    import os
    import tempfile
    import zipfile
    from pathlib import Path

    source = Path(archive_path)
    if not source.is_file():
        raise ValueError("Selected skin archive does not exist.")
    if source.stat().st_size > 1024 * 1024 * 1024:
        raise ValueError("Skin ZIP is larger than the safe 1 GB import limit.")

    candidates: set[int] = set()
    hero_candidates: set[str] = set()
    text_suffixes = {".xml", ".json", ".txt", ".cfg", ".ini", ".bytes", ".asset", ".dat"}
    max_entries = 300
    max_total_uncompressed = 1024 * 1024 * 1024
    max_text_file = 2 * 1024 * 1024
    max_total_text = 16 * 1024 * 1024
    max_bundle_size = 128 * 1024 * 1024
    max_bundle_total = 512 * 1024 * 1024
    max_bundles_to_inspect = 4
    bundles = []
    total_uncompressed = 0
    total_text_read = 0
    total_bundle_size = 0

    def inspect_text(raw: bytes) -> None:
        try:
            decoded = raw.decode("utf-8-sig", errors="strict")
        except UnicodeError:
            return
        candidates.update(_skin_ids_in_text(decoded))
        hero_candidates.update(_hero_ids_in_text(decoded))

    if zipfile.is_zipfile(source):
        try:
            with zipfile.ZipFile(source, "r") as archive:
                infos = [info for info in archive.infolist() if not info.is_dir()]
                if len(infos) > max_entries:
                    raise ValueError(
                        f"Skin archive has {len(infos)} files; safe limit is {max_entries}."
                    )
                for info in infos:
                    if info.flag_bits & 0x1:
                        continue
                    if info.file_size < 0 or info.compress_size < 0:
                        raise ValueError("Skin ZIP contains invalid file metadata.")
                    total_uncompressed += info.file_size
                    if total_uncompressed > max_total_uncompressed:
                        raise ValueError("Skin ZIP expands beyond the safe 1 GB limit.")
                    if info.file_size > 1024 * 1024 and info.compress_size == 0:
                        raise ValueError("Skin ZIP contains a suspicious compressed entry.")
                    if (
                        info.file_size > 1024 * 1024
                        and info.compress_size > 0
                        and info.file_size / info.compress_size > 200
                    ):
                        raise ValueError("Skin ZIP contains a suspicious compression ratio.")

                    suffix = Path(info.filename).suffix.lower()
                    if suffix == ".unity3d":
                        if (
                            info.file_size <= max_bundle_size
                            and total_bundle_size + info.file_size <= max_bundle_total
                            and len(bundles) < max_bundles_to_inspect
                        ):
                            bundles.append(info)
                            total_bundle_size += info.file_size
                        continue
                    if (
                        suffix in text_suffixes
                        and info.file_size <= max_text_file
                        and total_text_read + info.file_size <= max_total_text
                    ):
                        with archive.open(info, "r") as stream:
                            raw = stream.read(max_text_file + 1)
                        if len(raw) > max_text_file:
                            raise ValueError("A skin metadata file exceeded the safe read limit.")
                        total_text_read += len(raw)
                        inspect_text(raw)
        except (zipfile.BadZipFile, EOFError, OSError, RuntimeError) as exc:
            raise ValueError(f"Skin ZIP is damaged or cannot be safely read: {exc}") from exc
    elif source.suffix.lower() == ".unity3d":
        if source.stat().st_size > max_bundle_size:
            raise ValueError("Unity3D file is larger than the safe 48 MB metadata-scan limit.")
        bundles = [source]
    else:
        raise ValueError("Auto-detection requires a skin ZIP or Unity3D asset.")

    # IMPORTANT: Do not load UnityPy inside the iOS app's embedded CPython.
    # UnityPy/native parser failures can terminate the host process (SIGABRT /
    # EXC_BAD_ACCESS), which Python try/except cannot catch. Detection remains
    # metadata-only; default skins are resolved only from verified IDs/titles.
    if len(candidates) > 1:
        raise ValueError(
            "Maraming Skin ID ang nakita sa archive (" + ", ".join(map(str, sorted(candidates))) +
            "). Hindi ligtas pumili nang awtomatiko; walang binagong Document."
        )

    if len(candidates) == 1:
        resolved_skin_id = next(iter(candidates))
        detection_source = "explicit_skin_id"
        resolved_hero_id = None
    else:
        if len(hero_candidates) > 1:
            raise ValueError(
                "Maraming Hero ID ang nakita sa archive (" + ", ".join(map(str, sorted(hero_candidates))) +
                "). Hindi ligtas pumili nang awtomatiko; walang binagong Document."
            )
        record = None
        if len(hero_candidates) == 1:
            resolved_hero_id = next(iter(hero_candidates))
            record = _DEFAULT_SKIN_RECORDS.get(resolved_hero_id)
            if record is None:
                raise ValueError(
                    f"Hero ID {resolved_hero_id} is not in the verified default-skin registry. "
                    "Walang binagong Document."
                )
            detection_source = "hero_id_default_skin"
        else:
            record = _default_skin_for_title(context_title)
            resolved_hero_id = record["hero_id"] if record else None
            detection_source = "verified_default_skin_title" if record else None

        if record is None:
            if bundles:
                raise ValueError(
                    "Walang explicit Skin ID o Hero ID metadata sa ZIP. "
                    "Hindi ligtas i-load ang Unity3D bundle sa iOS automatic detector. "
                    "Pumili ng skin na may verified metadata o exact default-skin catalogue title."
                )
            raise ValueError(
                "Walang explicit Skin ID/Hero ID metadata at walang exact default-skin title match. "
                "Hindi huhulaan ang ID; walang binagong Document."
            )
        resolved_skin_id = int(record["default_skin_id"])

    return json.dumps({
        "ok": True,
        "skinID": int(resolved_skin_id),
        "heroID": resolved_hero_id,
        "detectionSource": detection_source,
        "verifiedMetadata": detection_source in {"explicit_skin_id", "hero_id_default_skin"},
        "verifiedDefaultCatalog": detection_source == "verified_default_skin_title",
    })



def apply_skin_scale_safe(
    input_path: str,
    output_directory: str,
    skin_id: int,
    scale_percent: int,
    diagnostics_directory: str | None = None,
) -> str:
    """iOS-safe entry point: never load UnityPy/native bundle parsers in the app process."""
    from pathlib import Path
    source = Path(input_path)
    if not source.is_file() or source.suffix.lower() != ".unity3d":
        raise ValueError("Pumili ng Document.unity3d file.")
    with source.open("rb") as stream:
        magic = stream.read(4)
    if magic != b"MLBB":
        raise ValueError(
            "Hindi suportado ng safe SSkinScale path ang file container na ito. "
            "Hindi ni-load ang UnityPy para maiwasan ang app crash; walang binagong Document."
        )
    return apply_skin_scale(
        str(source), output_directory, int(skin_id), int(scale_percent),
        diagnostics_directory=diagnostics_directory,
    )


def apply_skin_scale(
    input_path: str,
    output_directory: str,
    skin_id: int,
    scale_percent: int,
    diagnostics_directory: str | None = None,
) -> str:
    """Patch and reopen-verify BattleSystemConfig in a Document.unity3d bundle."""
    import json
    import os
    import tempfile
    from pathlib import Path
    source = Path(input_path)
    if not source.is_file() or source.suffix.lower() != ".unity3d":
        raise ValueError("Pumili ng Document.unity3d file.")
    output_root = Path(output_directory)
    output_root.mkdir(parents=True, exist_ok=True)
    diagnostics_root = Path(diagnostics_directory) if diagnostics_directory else output_root
    diagnostics_root.mkdir(parents=True, exist_ok=True)
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE begin: file={source.name}, skinID={int(skin_id)}, percent={int(scale_percent)}")
    with source.open("rb") as stream:
        magic = stream.read(4)
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE input header: {magic!r}")
    if magic == b"MLBB":
        _save_size_diagnostic(diagnostics_root, "SAVE SIZE using native MLBB Document parser")
        result = _apply_mlbb_document_scale(source, output_root, int(skin_id), int(scale_percent))
        _save_size_diagnostic(diagnostics_root, "SAVE SIZE native MLBB Document parser finished")
        return result
    _save_size_diagnostic(diagnostics_root, "SAVE SIZE importing UnityPy")
    import UnityPy
    _save_size_diagnostic(diagnostics_root, "SAVE SIZE UnityPy imported; loading Document bundle")
    env = UnityPy.load(str(source))
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE UnityPy loaded; objectCount={len(env.objects)}")
    candidates = []
    for obj in env.objects:
        if obj.type.name != "TextAsset":
            continue
        try:
            data = obj.read()
            name = str(getattr(data, "m_Name", ""))
            script = getattr(data, "m_Script", "")
            if isinstance(script, bytes):
                script = script.decode("utf-8-sig")
            script = str(script)
            if "battlesystemconfig" in name.casefold() or "BattleSystemConfig" in script or "SSkinScale" in script:
                candidates.append((obj, data, name, script))
        except Exception:
            continue
    named = [entry for entry in candidates if "battlesystemconfig" in entry[2].casefold()]
    selected = named if named else candidates
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE BattleSystemConfig candidates: total={len(candidates)}, named={len(named)}, selected={len(selected)}")
    if len(selected) != 1:
        raise RuntimeError(
            "Hindi matukoy ang iisang BattleSystemConfig TextAsset sa Document.unity3d "
            f"(candidates: {len(selected)}). Walang output na ginawa."
        )
    obj, data, asset_name, xml_text = selected[0]
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE selected TextAsset: {asset_name}, xmlBytes={len(xml_text.encode('utf-8'))}")
    updated_xml, added = _set_skin_scale_xml(xml_text, int(skin_id), int(scale_percent))
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE XML updated: action={'added' if added else 'updated'}")
    data.m_Script = updated_xml
    _save_size_diagnostic(diagnostics_root, "SAVE SIZE serializing TextAsset")
    obj.save()
    _save_size_diagnostic(diagnostics_root, "SAVE SIZE TextAsset serialized; saving UnityPy environment")
    saved = env.file.save()
    _save_size_diagnostic(diagnostics_root, f"SAVE SIZE UnityPy environment saved; bytes={len(saved) if isinstance(saved, (bytes, bytearray)) else 'invalid'}")
    if not isinstance(saved, (bytes, bytearray)) or not saved:
        raise RuntimeError("UnityPy did not serialize a valid Document bundle.")
    output_path = output_root / f"{source.stem}_SkinScale_{int(skin_id)}_{int(scale_percent)}pct.unity3d"
    fd, temporary_name = tempfile.mkstemp(prefix="rein_skin_scale_", suffix=".tmp", dir=str(output_root))
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(saved)
            stream.flush()
            os.fsync(stream.fileno())
        _save_size_diagnostic(diagnostics_root, "SAVE SIZE reopening temporary Unity bundle for verification")
        check_env = UnityPy.load(temporary_name)
        _save_size_diagnostic(diagnostics_root, f"SAVE SIZE verification bundle loaded; objectCount={len(check_env.objects)}")
        verified = False
        for check_obj in check_env.objects:
            if check_obj.type.name != "TextAsset":
                continue
            try:
                check_data = check_obj.read()
                if str(getattr(check_data, "m_Name", "")) != asset_name:
                    continue
                check_script = getattr(check_data, "m_Script", "")
                if isinstance(check_script, bytes):
                    check_script = check_script.decode("utf-8-sig")
                import xml.etree.ElementTree as ET
                root = ET.fromstring(str(check_script))
                verified = any(
                    node.tag.rsplit("}", 1)[-1] == "SSkinScale"
                    and node.attrib.get("iSkinID") == str(int(skin_id))
                    and abs(float(node.attrib.get("fScale", "nan")) - int(scale_percent) / 100.0) < 1e-6
                    for node in root.iter()
                )
                if verified:
                    break
            except Exception:
                continue
        if not verified:
            raise RuntimeError("Post-save verification failed: SSkinScale did not survive bundle serialization.")
        _save_size_diagnostic(diagnostics_root, "SAVE SIZE post-save verification passed; committing output file")
        os.replace(temporary_name, output_path)
        _save_size_diagnostic(diagnostics_root, f"SAVE SIZE output committed: {output_path.name}")
    finally:
        try:
            os.unlink(temporary_name)
        except FileNotFoundError:
            pass
    return json.dumps({
        "ok": True, "output": str(output_path), "skinID": int(skin_id),
        "scalePercent": int(scale_percent), "factor": int(scale_percent) / 100.0,
        "action": "added" if added else "updated", "asset": asset_name, "verified": True
    })


def apply_skin_scale_to_selected_skin_zip(document_path: str, skin_zip_path: str, output_directory: str, skin_id: int, scale_percent: int) -> str:
    """Create one selected-skin ZIP containing its original files and the scaled Document at the game path."""
    import json
    import os
    import tempfile
    import zipfile
    from pathlib import Path, PurePosixPath

    source_zip = Path(skin_zip_path)
    if not source_zip.is_file() or not zipfile.is_zipfile(source_zip):
        raise ValueError("The selected Skin Browser item must be a valid ZIP archive.")
    output_root = Path(output_directory)
    output_root.mkdir(parents=True, exist_ok=True)
    _save_size_diagnostic(output_root, f"SAVE SIZE ZIP begin: skinZIP={source_zip.name}, skinID={int(skin_id)}, percent={int(scale_percent)}")
    with tempfile.TemporaryDirectory(prefix="rein_selected_skin_document_") as temporary:
        _save_size_diagnostic(output_root, "SAVE SIZE ZIP stage: scaling Document")
        scaled = json.loads(apply_skin_scale(
            str(document_path), temporary, int(skin_id), int(scale_percent),
            diagnostics_directory=str(output_root),
        ))
        _save_size_diagnostic(output_root, "SAVE SIZE ZIP stage: Document scale call returned")
        if scaled.get("ok") is not True or scaled.get("verified") is not True:
            raise RuntimeError("The selected skin Document did not pass SSkinScale verification.")
        scaled_document = Path(scaled["output"])
        if not scaled_document.is_file():
            raise RuntimeError("The verified scaled Document file is missing.")

        # The MLBB iOS Documents tree uses lowercase "assets" and the game
        # requires this exact filename even when the source ZIP used another name.
        target = "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
        output_zip = output_root / (
            f"{source_zip.stem}_SkinScale_{int(skin_id)}_{int(scale_percent)}pct.zip"
        )
        temporary_zip = output_zip.with_name(output_zip.name + ".rein-tmp")
        accumulated_folder = output_root / "Accumulated"
        accumulated_folder.mkdir(parents=True, exist_ok=True)
        accumulated_document = accumulated_folder / "Document.unity3d"
        accumulated_temporary = accumulated_folder / "Document.unity3d.rein-tmp"
        try:
            _save_size_diagnostic(output_root, "SAVE SIZE ZIP stage: opening selected skin archive")
            import copy
            import hashlib
            import shutil

            with zipfile.ZipFile(source_zip, "r") as original:
                with zipfile.ZipFile(temporary_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as result:
                    seen_archive_paths = set()
                    for info in original.infolist():
                        if info.is_dir():
                            continue
                        normalized = info.filename.replace("\\", "/")
                        relative = PurePosixPath(normalized)
                        if relative.is_absolute() or any(part in ("..", ".") for part in relative.parts):
                            raise ValueError(f"Unsafe path in selected skin ZIP: {info.filename}")
                        normalized_target = _canonical_selected_skin_archive_path(normalized)
                        if normalized_target.casefold() == target.casefold():
                            continue
                        path_key = normalized_target.casefold()
                        if path_key in seen_archive_paths:
                            raise ValueError(
                                "Selected skin ZIP has colliding paths after lowercase assets/ios normalization: "
                                + normalized_target
                            )
                        seen_archive_paths.add(path_key)
                        # Stream original payload bytes unchanged while only rewriting
                        # the ZIP entry name to the canonical iOS asset hierarchy.
                        output_info = copy.copy(info)
                        output_info.filename = normalized_target
                        with original.open(info, "r") as source_stream:
                            with result.open(output_info, "w", force_zip64=True) as output_stream:
                                shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)
                    result.write(scaled_document, target)

            _save_size_diagnostic(output_root, "SAVE SIZE ZIP stage: validating temporary ZIP CRC and Document payload")
            with zipfile.ZipFile(temporary_zip, "r") as check:
                if check.testzip() is not None:
                    raise RuntimeError("Selected-skin ZIP failed CRC validation.")
                matches = [name for name in check.namelist() if name == target]
                if len(matches) != 1:
                    raise RuntimeError("Selected-skin ZIP must contain exactly one scaled Document at the required path.")
                expected_size = scaled_document.stat().st_size
                actual_info = check.getinfo(target)
                if actual_info.file_size != expected_size:
                    raise RuntimeError("Scaled Document size changed during selected-skin ZIP packaging.")
                expected_hash = hashlib.sha256()
                with scaled_document.open("rb") as source_stream:
                    for chunk in iter(lambda: source_stream.read(1024 * 1024), b""):
                        expected_hash.update(chunk)
                actual_hash = hashlib.sha256()
                with check.open(target, "r") as packaged_stream:
                    for chunk in iter(lambda: packaged_stream.read(1024 * 1024), b""):
                        actual_hash.update(chunk)
                if actual_hash.digest() != expected_hash.digest():
                    raise RuntimeError("Scaled Document bytes did not survive selected-skin ZIP packaging.")
            # Stage the cumulative Document only after the skin ZIP passed validation.
            # Stream it to disk to avoid a second full-sized in-memory copy.
            with scaled_document.open("rb") as source_stream:
                with accumulated_temporary.open("wb") as stream:
                    shutil.copyfileobj(source_stream, stream, length=1024 * 1024)
                    stream.flush()
                    os.fsync(stream.fileno())
            _save_size_diagnostic(output_root, "SAVE SIZE ZIP stage: committing validated skin ZIP and accumulated Document")
            os.replace(temporary_zip, output_zip)
            os.replace(accumulated_temporary, accumulated_document)
            _save_size_diagnostic(output_root, "SAVE SIZE ZIP completed successfully")
        finally:
            temporary_zip.unlink(missing_ok=True)
            accumulated_temporary.unlink(missing_ok=True)

    return json.dumps({
        "ok": True,
        "output": str(output_zip),
        "documentPath": str(accumulated_document),
        "zipDocumentPath": target,
        "skinID": int(skin_id),
        "scalePercent": int(scale_percent),
        "action": scaled.get("action"),
        "verified": True,
    })



def _preserve_audio_assets(source_input, output_dir, logs: list[str]) -> int:
    """Preserve non-Unity audio assets from Audio folders in the converted iOS tree.

    Wwise banks/media and other standalone audio files are not Unity bundles, so
    the Unity bundle scanner never sees them. This copies their bytes unchanged
    into Audio/ios while retaining their paths. It does not transcode Android
    middleware data into an iOS-native bank.
    """
    import hashlib
    import shutil
    import zipfile
    from pathlib import Path, PurePosixPath

    allowed_extensions = {
        ".bnk", ".wem", ".acb", ".awb", ".pck", ".fsb", ".ogg",
        ".mp3", ".wav", ".m4a", ".aiff", ".flac", ".opus", ".hca", ".at9",
    }
    source = Path(source_input)
    target_root = Path(output_dir) / "Audio" / "ios"
    copied = 0
    seen = set()

    def audio_relative(name: str):
        normalized = str(name).replace("\\", "/")
        relative = PurePosixPath(normalized)
        if (
            not normalized or relative.is_absolute()
            or any(part in ("", ".", "..") for part in relative.parts)
            or (relative.parts and relative.parts[0].endswith(":"))
        ):
            return None
        parts = list(relative.parts)
        audio_index = next(
            (i for i, part in enumerate(parts)
             if part.casefold() in {"audio", "audio-android", "audio-ios", "audio-ios-bnk"}),
            None,
        )
        if audio_index is None:
            return None
        tail = parts[audio_index + 1:]
        if tail and tail[0].casefold() in {"android", "ios", "audio-ios-bnk"}:
            tail = tail[1:]
        if not tail:
            return None
        # Audio is a pass-through category: preserve every regular file under
        # Audio regardless of extension, without decoding or transcoding it.
        return PurePosixPath(*tail)

    def digest_file(path: Path) -> str:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest()

    def write_stream(relative, stream, source_label: str):
        nonlocal copied
        key = relative.as_posix().casefold()
        if key in seen:
            logs.append(f"Audio asset duplicate skipped: {relative.as_posix()} ({source_label})")
            return
        seen.add(key)
        destination = target_root.joinpath(*relative.parts)
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists():
            temporary = destination.with_name(destination.name + ".audio-tmp")
            try:
                with temporary.open("wb") as output:
                    shutil.copyfileobj(stream, output, length=1024 * 1024)
                if digest_file(temporary) != digest_file(destination):
                    raise RuntimeError(
                        f"Audio asset conflict at {destination}; refusing to overwrite different data."
                    )
            finally:
                temporary.unlink(missing_ok=True)
            logs.append(f"Audio asset already present: {relative.as_posix()}")
            return
        with destination.open("wb") as output:
            shutil.copyfileobj(stream, output, length=1024 * 1024)
        copied += 1
        logs.append(f"Audio asset preserved: {relative.as_posix()} ({source_label})")

    if source.is_dir():
        for item in sorted(source.rglob("*")):
            if not item.is_file():
                continue
            try:
                relative = audio_relative(item.relative_to(source).as_posix())
                if relative is None:
                    continue
                with item.open("rb") as stream:
                    write_stream(relative, stream, "source file")
            except Exception as exc:
                logs.append(f"Audio asset warning for {item.name}: {type(exc).__name__}: {exc}")
    elif source.is_file() and zipfile.is_zipfile(source):
        with zipfile.ZipFile(source, "r") as archive:
            for info in archive.infolist():
                if info.is_dir():
                    continue
                relative = audio_relative(info.filename)
                if relative is None:
                    continue
                with archive.open(info, "r") as stream:
                    write_stream(relative, stream, "source ZIP")
    elif source.is_file() and source.suffix.casefold() == ".rar":
        try:
            import rarfile
            with rarfile.RarFile(source) as archive:
                for info in archive.infolist():
                    if info.isdir():
                        continue
                    relative = audio_relative(info.filename)
                    if relative is None:
                        continue
                    with archive.open(info) as stream:
                        write_stream(relative, stream, "source RAR")
        except ImportError:
            logs.append("Audio asset warning: RAR audio preservation requires rarfile.")
    if copied:
        logs.append(
            f"Audio preservation complete: {copied} standalone audio file(s) copied byte-for-byte. "
            "BNK and other audio files are preserved byte-for-byte in Audio/ios; no transcoding performed."
        )
    else:
        logs.append("Audio preservation: no supported standalone audio files found under an Audio folder.")
    return copied

def _is_unwanted_ui_atlas(relative_path) -> bool:
    """Exclude only the known problematic hero-head/shared-background UI atlases."""
    from pathlib import PurePosixPath

    parts = [part.casefold() for part in PurePosixPath(
        str(relative_path).replace("\\", "/")
    ).parts]
    in_ui = any(part in {"ui", "ui-ios"} for part in parts)
    if not in_ui:
        return False
    filename = parts[-1] if parts else ""
    stem = filename.rsplit(".", 1)[0]
    return stem.startswith(("atlas_hero_head", "atlas_sharedbackground"))



def _preserve_selected_package_document(source_root, output_root, logger=None):
    """Prefer the Document bundle supplied by the selected skin ZIP over stale converted copies.

    Some Android-script ZIPs store their edited Document.unity3d under an Assets/Document
    path that does not contain an explicit "android" directory. The converter later emits
    that bundle beside an older iOS Document, causing both to normalize to one destination.
    This stages the selected package's unique Document bundle under a known Android source
    path before output normalization, preserving its exact bytes and avoiding that collision.
    """
    import hashlib
    import shutil
    from pathlib import Path

    source_root = Path(source_root)
    output_root = Path(output_root)
    log = logger or (lambda message: None)
    expected = (
        "com.mobile.legends/Documents/dragon2017/assets/"
        "Document/ios/Document.unity3d"
    ).casefold()

    candidates = []
    if source_root.is_file():
        if source_root.name.casefold() == "document.unity3d":
            candidates = [source_root]
    elif source_root.is_dir():
        for item in source_root.rglob("*"):
            if not item.is_file() or item.suffix.casefold() != ".unity3d":
                continue
            relative = item.relative_to(source_root)
            relative_parts = [part.casefold() for part in relative.parts]
            try:
                target = _normalized_asset_relative_path(relative).as_posix().casefold()
            except (ValueError, OSError):
                target = ""
            # Android scripts sometimes rename the edited Document bundle while
            # keeping it inside the explicit Assets/Document directory.
            # Treat that directory as authoritative Document-source metadata;
            # ambiguity and digest checks below still reject conflicting peers.
            is_document_asset = (
                "assets" in relative_parts
                and "document" in relative_parts
                and "document" in item.stem.casefold()
            )
            if (
                target == expected
                or item.name.casefold() == "document.unity3d"
                or is_document_asset
            ):
                candidates.append(item)

    if not candidates:
        log("Selected package has no standalone Document.unity3d source; keeping converter output.")
        return False

    def source_parts(path):
        if source_root.is_file():
            return [path.name.casefold()]
        return [part.casefold() for part in path.relative_to(source_root).parts]

    android_candidates = [item for item in candidates if "android" in source_parts(item)]
    non_ios_candidates = [item for item in candidates if "ios" not in source_parts(item)]
    preferred_pool = android_candidates or non_ios_candidates or candidates

    # Multiple byte-identical copies are safe to collapse. Different candidates without
    # a unique Android/non-iOS source are ambiguous and must never be silently discarded.
    digests = {}
    for item in preferred_pool:
        digest = hashlib.sha256()
        with item.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        digests[item] = digest.hexdigest()
    if len(set(digests.values())) > 1:
        names = [
            item.relative_to(source_root).as_posix() if source_root.is_dir() else item.name
            for item in preferred_pool
        ]
        raise RuntimeError(
            "Selected package contains multiple different Document.unity3d candidates "
            "without one unambiguous Android source: " + ", ".join(names[:8])
        )

    selected = sorted(preferred_pool, key=lambda item: item.as_posix().casefold())[0]

    # Remove only generated files that normalize to the singleton Document destination.
    # Other Document-folder assets (for example XML/config files) remain untouched.
    if output_root.is_dir():
        for item in output_root.rglob("*"):
            if not item.is_file() or item.suffix.casefold() != ".unity3d":
                continue
            try:
                normalized = _normalized_asset_relative_path(
                    item.relative_to(output_root)
                ).as_posix().casefold()
            except (ValueError, OSError):
                continue
            if normalized == expected:
                item.unlink(missing_ok=True)

    staged = output_root / "Document" / "android" / "Document.unity3d"
    staged.parent.mkdir(parents=True, exist_ok=True)
    if selected.resolve() != staged.resolve():
        shutil.copy2(selected, staged)

    digest_prefix = digests[selected][:16]
    size = staged.stat().st_size
    log(
        "Preserved selected package Document.unity3d as the preferred source "
        f"({size} bytes, sha256={digest_prefix}); stale converted Document copies removed."
    )
    return True

def _write_fast_output_zip(root, archive_path, validate: bool = True) -> None:
    """Build the Android-to-iOS output ZIP without recompressing Unity/media payloads.

    UnityFS bundles, Wwise banks, and already-compressed image/audio/archive
    formats are stored byte-for-byte. Small structured files use DEFLATE level
    1, reducing the CPU time spent in the Preparing output stage.
    """
    import os
    import time
    import zipfile
    from pathlib import Path

    root = Path(root)
    archive_path = Path(archive_path)
    if not root.is_dir():
        raise RuntimeError(f"Converted output folder is missing: {root}")

    files = sorted(path for path in root.rglob("*") if path.is_file())
    if not files:
        raise RuntimeError("Converted output folder is empty.")

    # UnityFS already applies its own block compression in normal MLBB assets.
    # Re-deflating those bundles in an outer ZIP wastes CPU with little gain.
    stored_extensions = {
        ".unity3d", ".assetbundle", ".bnk", ".wem", ".acb", ".awb", ".pck",
        ".fsb", ".hca", ".at9", ".ogg", ".opus", ".mp3", ".m4a", ".wav",
        ".aiff", ".aif", ".flac", ".png", ".jpg", ".jpeg", ".webp", ".gif",
        ".astc", ".ktx", ".dds", ".zip", ".rar", ".7z", ".gz", ".bz2",
        ".xz", ".zst", ".mp4", ".m4v", ".mov", ".webm", ".pdf",
    }
    temporary_zip = archive_path.with_name(archive_path.name + ".fast-output.tmp")
    started = time.monotonic()
    try:
        archive_path.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(temporary_zip, "w", allowZip64=True) as archive:
            for item in files:
                stored = item.suffix.casefold() in stored_extensions
                archive.write(
                    item,
                    item.relative_to(root).as_posix(),
                    compress_type=zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED,
                    compresslevel=None if stored else 1,
                )

        if validate:
            with zipfile.ZipFile(temporary_zip, "r") as check:
                bad = check.testzip()
                if bad:
                    raise RuntimeError(f"Fast output ZIP failed CRC validation at {bad}")

        os.replace(temporary_zip, archive_path)
        elapsed = time.monotonic() - started
        _diagnostic(
            root.parent,
            f"FAST OUTPUT ZIP: {len(files)} files, {archive_path.stat().st_size:,} bytes "
            f"written in {elapsed:.2f}s; UnityFS/precompressed assets stored, text DEFLATE level 1.",
        )
    finally:
        temporary_zip.unlink(missing_ok=True)


def _normalize_converted_output(output_dir, output_zip):
    """Route iOS categories, remove known bad UI atlases, and rebuild the ZIP."""
    import os
    import zipfile
    from pathlib import Path

    root = Path(output_dir)
    archive_path = Path(output_zip)
    if not root.is_dir():
        raise RuntimeError(f"Converted output folder is missing: {root}")
    files = sorted(path for path in root.rglob("*") if path.is_file())
    # Prefer explicit iOS source assets before Android counterparts. Both paths
    # normalize to the same iOS destination; retaining Android first caused a
    # false collision or could overwrite the correct iOS file.
    files.sort(key=lambda path: (
        0 if any(part.casefold() == "ios" for part in path.relative_to(root).parts) else 1,
        path.as_posix().casefold(),
    ))
    if not files:
        raise RuntimeError("Converted output folder is empty.")

    removed_atlases = []
    kept_files = []
    for source in files:
        relative = source.relative_to(root)
        if _is_unwanted_ui_atlas(relative):
            removed_atlases.append(relative.as_posix())
            source.unlink(missing_ok=True)
        else:
            kept_files.append(source)

    if removed_atlases:
        _diagnostic(root.parent, "Removed problematic UI atlas file(s): " + ", ".join(removed_atlases[:30]))
    if not kept_files:
        raise RuntimeError(
            "No convertible files remain after removing the specified UI atlas files."
        )

    moves = []
    destinations = {}
    for source in kept_files:
        target_relative = _normalized_asset_relative_path(source.relative_to(root))
        target_key = target_relative.as_posix().casefold()
        target = root.joinpath(*target_relative.parts)
        relative_parts = source.relative_to(root).parts
        is_audio = any(
            part.casefold() in {"audio", "audio-android", "audio-ios", "audio-ios-bnk"}
            for part in relative_parts
        ) or source.suffix.casefold() in {".bnk", ".wem", ".pck"}

        previous = destinations.get(target_key)
        existing = target if target.exists() and target.resolve() != source.resolve() else None
        collision = previous or existing
        if collision is not None:
            if is_audio:
                # Compare against the already planned source or existing
                # canonical file before skipping an overlapping duplicate.
                if source.is_file() and collision.is_file() and _files_identical(source, collision):
                    source.unlink(missing_ok=True)
                    _diagnostic(
                        root.parent,
                        f"Skipped identical duplicate audio copy: {source.relative_to(root).as_posix()}",
                    )
                    continue
                raise RuntimeError(
                    f"Different audio files share the same filename '{target.name}'. "
                    "Cannot keep both in Documents/dragon2017/assets/Audio/ios/ without renaming."
                )
            collision_relative = (
                collision.relative_to(root)
                if isinstance(collision, Path) and collision.is_relative_to(root)
                else None
            )
            collision_parts = collision_relative.parts if collision_relative is not None else ()
            collision_is_ios = any(part.casefold() == "ios" for part in collision_parts)
            source_is_ios = any(part.casefold() == "ios" for part in relative_parts)

            # Document.unity3d is a singleton in the final MLBB iOS tree.
            # The user-selected Android-script ZIP may contain an edited
            # Document bundle, while an iOS-path copy can be stale. Prefer
            # the Android-script source, then explicit iOS, then root copy.
            # This preserves the edited Android Document during conversion.
            is_document_target = (
                len(target_relative.parts) >= 3
                and target_relative.parts[-3].casefold() == "document"
                and target_relative.name.casefold() == "document.unity3d"
            )
            if is_document_target:
                def document_source_rank(parts):
                    folded = [part.casefold() for part in parts]
                    document_indexes = [
                        index for index, part in enumerate(folded)
                        if part in {"document", "documents"}
                    ]
                    document_index = document_indexes[-1] if document_indexes else len(folded)
                    assets_scoped = "assets" in folded[:document_index]
                    # Prefer the edited top-level dragon2017/Document/android
                    # source over the duplicate Assets/Document/android copy.
                    # Explicit iOS sources remain fallbacks.
                    if "android" in folded:
                        return 4 if not assets_scoped else 3
                    if "ios" in folded:
                        return 2 if not assets_scoped else 1
                    return 0

                source_rank = document_source_rank(relative_parts)
                collision_rank = document_source_rank(collision_parts)
                if source.is_file() and isinstance(collision, Path) and collision.is_file():
                    if _files_identical(source, collision):
                        source.unlink(missing_ok=True)
                        _diagnostic(root.parent, f"Skipped identical duplicate Document bundle: {source.relative_to(root).as_posix()}")
                        continue
                if source_rank > collision_rank:
                    if isinstance(collision, Path) and collision.exists():
                        collision.unlink(missing_ok=True)
                    if previous is not None:
                        previous.unlink(missing_ok=True)
                        moves = [move for move in moves if move[0] != previous]
                    destinations[target_key] = source
                    moves.append((source, target))
                    _diagnostic(
                        root.parent,
                        f"Preferred higher-priority Document source (rank {source_rank}) for {target_relative.as_posix()}",
                    )
                    continue
                if source_rank < collision_rank:
                    source.unlink(missing_ok=True)
                    _diagnostic(
                        root.parent,
                        f"Skipped lower-priority Document source (rank {source_rank}); kept rank {collision_rank} for {target_relative.as_posix()}",
                    )
                    continue

            if source_is_ios and not collision_is_ios:
                if isinstance(collision, Path) and collision.exists():
                    collision.unlink(missing_ok=True)
                if previous is not None:
                    previous.unlink(missing_ok=True)
                    moves = [move for move in moves if move[0] != previous]
                # Register the preferred iOS source even when the collision
                # came from an existing on-disk destination rather than a
                # previously planned move. Previously this was nested under
                # the previous-is-not-None branch, leaving stale destination
                # bookkeeping and causing a later false layout conflict.
                destinations[target_key] = source
                moves.append((source, target))
                _diagnostic(
                    root.parent,
                    f"Preferred iOS asset over Android counterpart for {target_relative.as_posix()}",
                )
                continue
            if collision_is_ios and not source_is_ios:
                source.unlink(missing_ok=True)
                _diagnostic(
                    root.parent,
                    f"Skipped Android counterpart; kept iOS asset for {target_relative.as_posix()}",
                )
                continue
            if source.is_file() and isinstance(collision, Path) and collision.is_file():
                if _files_identical(source, collision):
                    source.unlink(missing_ok=True)
                    _diagnostic(
                        root.parent,
                        f"Skipped identical duplicate asset: {source.relative_to(root).as_posix()}",
                    )
                    continue
            raise RuntimeError(
                f"Output layout conflict: different files still map to '{target_relative.as_posix()}'. "
                "No file was overwritten; check the source package for duplicate same-platform assets."
            )

        destinations[target_key] = source
        moves.append((source, target))

    for source, target in moves:
        if source == target:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            raise RuntimeError(f"Output layout conflict: destination already exists: {target}")
        os.replace(source, target)

    # Remove all empty folders, including Art/UI/Audio categories with no files.
    for directory in sorted(
        (path for path in root.rglob("*") if path.is_dir()),
        key=lambda path: len(path.parts),
        reverse=True,
    ):
        try:
            directory.rmdir()
        except OSError:
            pass

    _write_fast_output_zip(root, archive_path, validate=True)

    return root, archive_path

def _align_output_pair(parent, stem: str, output_dir, output_zip):
    """Keep the extracted converted tree beside its ZIP under the same stem.

    The old flow renamed only the ZIP to a unique name, leaving the extracted
    tree under its previous name. Swift then looked for ZIP-stem/ as the source
    folder and found no replacement .unity3d files when creating a .3105 patch.
    """
    import os
    import shutil
    from pathlib import Path

    parent = Path(parent)
    output_dir = Path(output_dir)
    output_zip = Path(output_zip)
    if not output_dir.is_dir():
        raise RuntimeError(f"Converted output folder is missing: {output_dir}")
    if not output_zip.is_file():
        raise RuntimeError(f"Converted ZIP is missing: {output_zip}")

    # Output names must match the original input basename. Replace an older
    # conversion with the same name instead of appending numeric suffixes.
    target_root = parent / stem
    target_zip = parent / f"{stem}.zip"

    if target_root.resolve() != output_dir.resolve() and target_root.exists():
        if target_root.is_dir():
            shutil.rmtree(target_root)
        else:
            target_root.unlink()
    if target_zip.resolve() != output_zip.resolve() and target_zip.exists():
        target_zip.unlink()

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
    max_uncompressed_bytes = 1024 * 1024 * 1024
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
                    "Multi Replace unpacked files exceed the 1 GiB safety limit. "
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
            if parent is None or parent is env:
                break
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


def _is_hero_model_bundle(bundle_path) -> bool:
    """Allow hero/skin model bundles only; never scale skill or effect bundles."""
    from pathlib import Path

    name = Path(str(bundle_path)).stem.casefold()
    excluded_tokens = (
        "skill", "effect", "recall", "projectile", "bullet", "missile",
        "trail", "impact", "buff", "summon", "spawn", "emote",
        "cityaction", "skillpos", "hit_effect",
    )
    if any(token in name for token in excluded_tokens):
        return False

    # MLBB hero model assets are conventionally named hero_<id>_skin...;
    # accept skin-named variants too, but do not infer a hero from a rig alone.
    return name.startswith("hero_") or "_skin" in name or name.endswith("skin")


def _scale_animation_clip_typetree(tree, width_factor: float, height_factor: float, depth_factor: float | None = None) -> int:
    """Scale AnimationClip Transform.localScale curves on their corresponding axes."""
    if depth_factor is None:
        depth_factor = width_factor
    import math
    import re

    changed = 0

    def scale_number(value, factor):
        number = float(value)
        if not math.isfinite(number):
            raise ValueError("non-finite animation curve value")
        return number * float(factor)

    def scale_vector(value):
        if not isinstance(value, dict) or not all(axis in value for axis in ("x", "y", "z")):
            return False
        value["x"] = scale_number(value["x"], width_factor)
        value["y"] = scale_number(value["y"], height_factor)
        value["z"] = scale_number(value["z"], depth_factor)
        return True

    def scale_curve(curve, vector: bool, axis_factor: float = 1.0) -> int:
        if not isinstance(curve, dict):
            return 0
        keys = curve.get("m_Curve", curve.get("curve", []))
        if not isinstance(keys, list):
            return 0
        count = 0
        for key in keys:
            if not isinstance(key, dict):
                continue
            value = key.get("value")
            if vector:
                key_changed = scale_vector(value)
            elif isinstance(value, (int, float)):
                key["value"] = scale_number(value, axis_factor)
                key_changed = True
            else:
                key_changed = False
            if not key_changed:
                continue
            for tangent_name in ("inSlope", "outSlope"):
                tangent = key.get(tangent_name)
                if vector:
                    scale_vector(tangent)
                elif isinstance(tangent, (int, float)):
                    key[tangent_name] = scale_number(tangent, axis_factor)
            count += 1
        return count

    # Unity's vector scale curves contain Vector3 key values.
    rows = tree.get("m_ScaleCurves", [])
    if isinstance(rows, list):
        for row in rows:
            if isinstance(row, dict):
                changed += scale_curve(row.get("curve", {}), vector=True)

    # Some Unity clips serialize localScale as three scalar float bindings.
    scale_binding = re.compile(
        r"(?:^|[./])(?:m_LocalScale|localScale)\.(?:x|y|z)$",
        re.IGNORECASE,
    )
    for field in ("m_FloatCurves", "m_EditorCurves"):
        rows = tree.get(field, [])
        if not isinstance(rows, list):
            continue
        for row in rows:
            if isinstance(row, dict) and scale_binding.search(str(row.get("attribute", "")).strip()):
                attribute = str(row.get("attribute", "")).strip().lower()
                axis_factor = height_factor if attribute.endswith(".y") else width_factor if attribute.endswith(".x") else depth_factor if attribute.endswith(".z") else 1.0
                if axis_factor != 1.0:
                    changed += scale_curve(row.get("curve", {}), vector=False, axis_factor=axis_factor)

    return changed


def _transform_origin_y_in_ancestor(transform_id: int, ancestor_id: int, transform_by_id: dict) -> float:
    """Resolve a Transform origin in an ancestor's local coordinates."""
    import math
    point = [0.0, 0.0, 0.0]
    current_id = int(transform_id)
    visited = set()
    while current_id != int(ancestor_id):
        if current_id in visited or current_id not in transform_by_id:
            raise ValueError("broken or cyclic Transform parent chain")
        visited.add(current_id)
        row = transform_by_id[current_id]
        tree = row["tree"]
        position = tree.get("m_LocalPosition")
        rotation = tree.get("m_LocalRotation")
        scale = tree.get("m_LocalScale")
        if not all(isinstance(v, dict) for v in (position, rotation, scale)):
            raise ValueError("Transform is missing local TRS data")
        v = [point[i] * float(scale[k]) for i, k in enumerate(("x", "y", "z"))]
        q = [float(rotation.get(k, d)) for k, d in (("x", 0.0), ("y", 0.0), ("z", 0.0), ("w", 1.0))]
        if not all(math.isfinite(n) for n in v + q):
            raise ValueError("Transform contains non-finite TRS data")
        norm = math.sqrt(sum(n*n for n in q))
        if norm <= 1e-12:
            raise ValueError("Transform has invalid quaternion")
        x, y, z, w = [n / norm for n in q]
        vx, vy, vz = v
        cx, cy, cz = y*vz-z*vy, z*vx-x*vz, x*vy-y*vx
        tx, ty, tz = cx+w*vx, cy+w*vy, cz+w*vz
        rx, ry, rz = y*tz-z*ty, z*tx-x*tz, x*ty-y*tx
        point = [
            float(position.get("x", 0.0)) + vx + 2.0*rx,
            float(position.get("y", 0.0)) + vy + 2.0*ry,
            float(position.get("z", 0.0)) + vz + 2.0*rz,
        ]
        current_id = int(row["parent_id"])
    return point[1]


def _ground_contact_parent_offset(foot_local_y: float, scale_factor: float) -> float:
    """Return the shared-parent Y offset that keeps a foot anchor at its original height."""
    import math
    foot_y = float(foot_local_y)
    scale = float(scale_factor)
    if not math.isfinite(foot_y) or not math.isfinite(scale) or scale <= 0:
        raise ValueError("foot position and scale must be finite; scale must be positive")
    return (1.0 - scale) * foot_y


def _transform_chain(transform_id: int, transform_by_id: dict) -> list[int]:
    """Return a Transform's chain from itself to its highest known ancestor."""
    chain = []
    seen = set()
    current = int(transform_id or 0)
    while current and current in transform_by_id and current not in seen:
        seen.add(current)
        chain.append(current)
        current = int(transform_by_id[current]["parent_id"] or 0)
    return chain


def _lowest_common_transform_ancestor(transform_ids, transform_by_id):
    """Find the nearest common Transform ancestor without relying on bone names/counts."""
    chains = [_transform_chain(value, transform_by_id) for value in transform_ids]
    chains = [chain for chain in chains if chain]
    if not chains:
        return None
    common = set(chains[0])
    for chain in chains[1:]:
        common.intersection_update(chain)
    if not common:
        return None
    return next((item for item in chains[0] if item in common), None)


def _select_hero_scale_roots(
    transform_by_id: dict,
    skinned_renderer_rows: list[dict],
    static_renderer_rows: list[dict] | None = None,
) -> list[int]:
    """Find rig roots and include static mesh siblings only under a named model container."""
    candidates = []
    model_root_tokens = ("model", "hero", "character", "avatar")

    for renderer in skinned_renderer_rows:
        bone_ids = list(dict.fromkeys(
            int(value) for value in renderer.get("bone_ids", [])
            if int(value) in transform_by_id
        ))
        root_bone = int(renderer.get("root_bone_id", 0) or 0)
        if root_bone not in transform_by_id:
            root_bone = 0
        renderer_transform = int(renderer.get("renderer_transform_id", 0) or 0)
        if renderer_transform not in transform_by_id:
            renderer_transform = 0

        if len(bone_ids) >= 2:
            anchors = list(bone_ids)
            # Include rootBone when it is a genuine ancestor of the bone
            # cohort. This prevents selecting an inner branch (for example,
            # Spine) and leaving sibling limbs/meshes outside the scaled rig.
            if root_bone and root_bone not in anchors:
                bone_chain = _transform_chain(
                    _lowest_common_transform_ancestor(anchors, transform_by_id) or 0,
                    transform_by_id,
                )
                if root_bone in bone_chain:
                    anchors.append(root_bone)

            bone_root = _lowest_common_transform_ancestor(anchors, transform_by_id)
            root_id = bone_root

            # The renderer GameObject and the complete bone cohort jointly
            # define the model boundary. Do not require a particular name such
            # as "model"/"hero": real MLBB bundles often use numeric or generic
            # container names. The filename gate already restricts this pass to
            # hero/skin bundles, and the nearest common ancestor is the smallest
            # Transform that scales both the rendered body and its rig.
            if renderer_transform and bone_root is not None:
                model_lca = _lowest_common_transform_ancestor(
                    [renderer_transform, *anchors], transform_by_id
                )
                if model_lca is not None:
                    root_id = model_lca

            if root_id is None and root_bone:
                root_id = root_bone
        elif root_bone:
            root_id = root_bone
        elif renderer_transform:
            root_id = renderer_transform
        else:
            root_id = None

        if root_id is not None:
            candidates.append(root_id)

    # A hero can contain rigid/static mesh pieces (armor, weapons, accessories)
    # outside the skinned bone hierarchy. Include those only when this bundle has
    # exactly one unambiguous rig and the mesh shares a positively named model
    # container with it. Scene-level effects and unrelated renderers are ignored.
    selected = list(dict.fromkeys(candidates))
    static_renderer_rows = static_renderer_rows or []
    if len(selected) == 1:
        rig_root = selected[0]
        for renderer in static_renderer_rows:
            renderer_transform = int(renderer.get("renderer_transform_id", 0) or 0)
            if renderer_transform not in transform_by_id:
                continue
            model_lca = _lowest_common_transform_ancestor(
                [rig_root, renderer_transform], transform_by_id
            )
            if model_lca is None:
                continue
            model_name = str(transform_by_id[model_lca].get("name", "")).casefold()
            if any(token in model_name for token in model_root_tokens):
                selected = [model_lca]
                break
    return [
        candidate for candidate in selected
        if not any(
            other != candidate
            and other in _transform_chain(candidate, transform_by_id)[1:]
            for other in selected
        )
    ]


def _select_structural_hero_scale_roots(transform_by_id: dict) -> list[int]:
    """Find model roots from rig names when renderer bone links are unusable."""
    name_roots = [
        tid for tid, item in transform_by_id.items()
        if any(token in item["name"].casefold()
               for token in ("skeleton", "armature", "rigroot", "bip001"))
    ]
    structural = []
    for tid in name_roots:
        chain = _transform_chain(tid, transform_by_id)
        if chain:
            structural.append(chain[-1])
    return list(dict.fromkeys(structural))


def _apply_hero_scale_to_converted_tree(output_dir, width_factor: float, height_factor: float, logs: list[str], depth_factor: float = 1.0) -> int:
    """Scale each renderer-linked hero model root uniformly, independent of rig naming or bone count."""
    if all(abs(float(value) - 1.0) < 1e-6 for value in (width_factor, height_factor, depth_factor)):
        logs.append("Hero size: 100% X, Y, and Z selected; no change requested.")
        return 0

    import gc
    import math
    import UnityPy
    from pathlib import Path

    root = Path(output_dir)
    scaled_total = 0
    bundle_count = 0
    bundle_paths = sorted(root.rglob("*.unity3d"))
    logs.append(
        f"Hero size: independent XYZ X={float(width_factor):.2f}x Y={float(height_factor):.2f}x Z={float(depth_factor):.2f}x; scanning "
        f"{len(bundle_paths)} converted Unity bundle(s) in {root}."
    )

    def pointer_id(value):
        if isinstance(value, dict):
            return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
        return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)

    for bundle_path in bundle_paths:
        bundle_count += 1
        relative = bundle_path.relative_to(root).as_posix()
        if not _is_hero_model_bundle(bundle_path):
            logs.append(
                f"Hero scale skipped non-hero bundle {relative}: "
                "skill/effect or non-skin asset; hero model bundles only."
            )
            continue
        try:
            env = UnityPy.load(str(bundle_path))
            objects = list(env.objects)
        except Exception as exc:
            logs.append(f"Hero scale: cannot inspect {relative}: {type(exc).__name__}: {exc}")
            continue

        game_names = {}
        game_to_transform = {}
        transform_by_id = {}
        for obj in objects:
            if obj.type.name == "GameObject":
                try:
                    game_names[obj.path_id] = str(obj.read_typetree().get("m_Name", "")).strip()
                except Exception:
                    pass

        for obj in objects:
            if obj.type.name != "Transform":
                continue
            try:
                tree = obj.read_typetree()
                game_id = pointer_id(tree.get("m_GameObject", {}))
                transform_by_id[obj.path_id] = {
                    "obj": obj,
                    "tree": tree,
                    "parent_id": pointer_id(tree.get("m_Father", {})),
                    "name": game_names.get(game_id, ""),
                    "game_id": game_id,
                }
                if game_id:
                    game_to_transform[game_id] = obj.path_id
            except Exception as exc:
                logs.append(
                    f"Hero scale: unreadable Transform in {relative}: "
                    f"{type(exc).__name__}: {exc}"
                )

        skinned_rows = []
        for obj in objects:
            if obj.type.name != "SkinnedMeshRenderer":
                continue
            try:
                tree = obj.read_typetree()
                game_id = pointer_id(tree.get("m_GameObject", {}))
                skinned_rows.append({
                    "renderer_transform_id": game_to_transform.get(game_id, 0),
                    "root_bone_id": pointer_id(tree.get("m_RootBone", {})),
                    "bone_ids": [
                        pointer_id(value) for value in tree.get("m_Bones", [])
                        if pointer_id(value)
                    ],
                })
            except Exception as exc:
                logs.append(
                    f"Hero scale: unreadable SkinnedMeshRenderer in {relative}: "
                    f"{type(exc).__name__}: {exc}"
                )

        static_renderer_rows = []
        for obj in objects:
            if obj.type.name != "MeshRenderer":
                continue
            try:
                tree = obj.read_typetree()
                game_id = pointer_id(tree.get("m_GameObject", {}))
                renderer_transform = game_to_transform.get(game_id, 0)
                if renderer_transform:
                    static_renderer_rows.append({"renderer_transform_id": renderer_transform})
            except Exception as exc:
                logs.append(
                    f"Hero scale: unreadable MeshRenderer in {relative}: "
                    f"{type(exc).__name__}: {exc}"
                )

        scale_roots = _select_hero_scale_roots(
            transform_by_id, skinned_rows, static_renderer_rows
        )

        # Fallback for bundles whose Unity version omits m_Bones: use the
        # SkinnedMeshRenderer rootBone link plus renderer Transform ancestry.
        if not scale_roots and skinned_rows:
            fallback_anchors = []
            for row in skinned_rows:
                for key in ("renderer_transform_id", "root_bone_id"):
                    value = int(row.get(key, 0) or 0)
                    if value in transform_by_id:
                        fallback_anchors.append(value)
            fallback_root = _lowest_common_transform_ancestor(
                list(dict.fromkeys(fallback_anchors)), transform_by_id
            )
            if fallback_root is not None:
                scale_roots = [fallback_root]

        # Last-resort structural fallback for older assets with no usable
        # SkinnedMeshRenderer references. It accepts any skeleton/armature root
        # name and has no fixed minimum or expected bone count.
        if not scale_roots:
            # Even when a SkinnedMeshRenderer component exists, Unity bundles may
            # omit or corrupt its serialized bone/rootBone links. Fall back to
            # structural rig roots rather than silently scaling only an unrelated
            # accessory renderer or skipping the hero model entirely.
            scale_roots = _select_structural_hero_scale_roots(transform_by_id)

        if not scale_roots:
            logs.append(
                f"Hero scale skipped {relative}: no renderer-linked rig/model root found "
                f"({len(transform_by_id)} Transform(s), {len(skinned_rows)} skinned renderer(s))."
            )
            del env
            gc.collect()
            continue

        changed_roots = 0
        expected_scales = {}
        for root_id in scale_roots:
            root_row = transform_by_id.get(root_id)
            if not root_row:
                continue

            # Foot anchors are resolved from every descendant, regardless of
            # rig naming convention or number of bones.
            foot_ids = []
            for tid, item in transform_by_id.items():
                chain = _transform_chain(tid, transform_by_id)
                if root_id not in chain:
                    continue
                name = item["name"].casefold().replace("_", "").replace(" ", "")
                if any(token in name for token in ("foot", "toe", "ankle")):
                    foot_ids.append(tid)

            foot_y_values = []
            for foot_id in foot_ids:
                try:
                    foot_y_values.append(
                        _transform_origin_y_in_ancestor(foot_id, root_id, transform_by_id)
                    )
                except (TypeError, ValueError, OverflowError):
                    continue

            root_tree = root_row["tree"]
            local_scale = root_tree.get("m_LocalScale")
            local_position = root_tree.get("m_LocalPosition")
            if not isinstance(local_scale, dict) or not isinstance(local_position, dict):
                logs.append(
                    f"Hero scale skipped root {root_id} in {relative}: root Transform lacks writable scale/position."
                )
                continue

            updated_scale = dict(local_scale)
            valid = True
            for axis in ("x", "y", "z"):
                try:
                    current = float(updated_scale[axis])
                    if not math.isfinite(current):
                        valid = False
                        break
                    factor = {"x": width_factor, "y": height_factor, "z": depth_factor}[axis]
                    updated_scale[axis] = current * float(factor)
                except (KeyError, TypeError, ValueError, OverflowError):
                    valid = False
                    break
            if not valid:
                logs.append(f"Hero scale skipped root {root_id} in {relative}: invalid localScale values.")
                continue

            updated_position = dict(local_position)
            if foot_y_values:
                lowest_foot_y = min(foot_y_values)
                offset = _ground_contact_parent_offset(lowest_foot_y, height_factor)
                current_y = float(updated_position.get("y", 0.0))
                if not math.isfinite(current_y):
                    logs.append(f"Hero scale skipped root {root_id} in {relative}: invalid root Y position.")
                    continue
                updated_position["y"] = current_y + offset
                logs.append(
                    f"Hero ground contact: root {root_id} offset {offset:.5f} local Y "
                    f"from {len(foot_y_values)} foot/toe/ankle anchor(s) in {relative}."
                )
            else:
                logs.append(
                    f"Hero scale warning: no named foot/toe/ankle anchor under root {root_id} "
                    f"in {relative}; XYZ scale applied but ground contact needs in-game verification."
                )

            root_tree["m_LocalScale"] = updated_scale
            root_tree["m_LocalPosition"] = updated_position
            expected_scales[root_id] = tuple(
                float(updated_scale[axis]) for axis in ("x", "y", "z")
            )
            try:
                root_row["obj"].save_typetree(root_tree)
                changed_roots += 1
                descendant_count = sum(
                    1 for tid in transform_by_id
                    if root_id in _transform_chain(tid, transform_by_id)
                )
                root_name = str(root_row.get("name", "") or "<unnamed>")
                logs.append(
                    f"Hero size XYZ=({width_factor:.2f}x,{height_factor:.2f}x,{depth_factor:.2f}x) applied at model root {root_id} "
                    f"({root_name}): {descendant_count} descendant Transform(s) inherited scale; "
                    f"{len(skinned_rows)} skinned renderer(s), {len(static_renderer_rows)} static "
                    f"renderer(s), renderer-linked model-boundary detection, bundle={relative}."
                )
            except Exception as exc:
                logs.append(
                    f"Hero size XYZ=({width_factor:.2f}x,{height_factor:.2f}x,{depth_factor:.2f}x) FAILED root {root_id} in {relative}: "
                    f"{type(exc).__name__}: {exc}"
                )

        # Scaling the model root, rather than rewriting every bone's localScale,
        # keeps the full hierarchy scaled during movement and skills. Child
        # AnimationClip localScale curves must remain untouched to avoid
        # multiplying bone scale tracks a second time.
        if changed_roots:
            try:
                bundle_path.write_bytes(_serialize_unity_environment(env, bundle_path))
                # Re-open the bytes written to disk and verify the edited root
                # scale survived serialization. A successful save call alone
                # is not proof that the final Unity bundle contains the value.
                verify_env = UnityPy.load(str(bundle_path))
                verified = {}
                for verify_obj in verify_env.objects:
                    if verify_obj.type.name != "Transform" or verify_obj.path_id not in expected_scales:
                        continue
                    verify_tree = verify_obj.read_typetree()
                    verify_scale = verify_tree.get("m_LocalScale", {})
                    verified[verify_obj.path_id] = tuple(
                        float(verify_scale[axis]) for axis in ("x", "y", "z")
                    )
                for root_id, expected in expected_scales.items():
                    if root_id not in verified:
                        raise RuntimeError(f"saved model root {root_id} missing after reload")
                    if any(
                        abs(actual - target) > max(1e-5, abs(target) * 1e-5)
                        for actual, target in zip(verified[root_id], expected)
                    ):
                        raise RuntimeError(
                            f"saved XYZ scale mismatch at root {root_id}: "
                            f"expected {expected}, got {verified[root_id]}"
                        )
                scaled_total += changed_roots
                logs.append(
                    f"Hero size SAVED+RELOADED VERIFIED {relative}: "
                    f"{changed_roots} renderer-linked model root(s), XYZ scale persisted."
                )
                del verify_env
            except Exception as exc:
                logs.append(
                    f"Hero size XYZ=({width_factor:.2f}x,{height_factor:.2f}x,{depth_factor:.2f}x) FAILED to save {relative}: "
                    f"{type(exc).__name__}: {exc}"
                )

        del env
        gc.collect()

    if not bundle_paths:
        logs.append("Hero scale requested, but no .unity3d bundles were found in converted output.")
    else:
        logs.append(
            f"Hero scale COMPLETE: {scaled_total} renderer-linked model root(s) changed "
            f"across {bundle_count} scanned bundle(s)."
        )
    return scaled_total


def _rebuild_scaled_output_zip(output_dir, output_zip) -> None:
    """Rebuild the output ZIP after applying root Transform scale."""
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


def _integrate_skin_scale_document_batch(source_document, output_root, output_zip, scale_entries) -> str:
    """Apply multiple Hero Size values and embed the verified Document in the normal output ZIP."""
    import json
    import shutil
    import tempfile
    import zipfile
    from pathlib import Path

    source_document = Path(source_document)
    output_root = Path(output_root)
    output_zip = Path(output_zip)
    if not source_document.is_file() or source_document.name.casefold() != "document.unity3d":
        raise ValueError("Hero Size source must be the bundled Document.unity3d.")
    with source_document.open("rb") as stream:
        if stream.read(4) != b"MLBB":
            raise ValueError("Built-in Document.unity3d is not a supported MLBB container.")

    relative = Path(
        "com.mobile.legends", "Documents", "dragon2017", "assets",
        "Document", "ios", "Document.unity3d"
    )
    destination = output_root / relative
    expected = relative.as_posix()
    destination.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="rein_hero_size_batch_") as temporary:
        result = json.loads(_apply_mlbb_document_scale_batch(
            source_document,
            temporary,
            scale_entries,
            diagnostics_directory=output_root.parent,
        ))
        if result.get("ok") is not True or result.get("verified") is not True:
            raise RuntimeError("Hero Size Document batch failed verification.")
        scaled_document = Path(result.get("output", ""))
        if not scaled_document.is_file() or scaled_document.stat().st_size <= 0:
            raise RuntimeError("Verified Hero Size Document output is missing.")

        expected_key = expected.casefold()
        for candidate in list(output_root.rglob("*")):
            if not candidate.is_file() or candidate == destination:
                continue
            candidate_name = candidate.relative_to(output_root).as_posix()
            canonical_name = _canonical_selected_skin_archive_path(candidate_name)
            if canonical_name.casefold() == expected_key:
                candidate.unlink(missing_ok=True)
        shutil.copy2(scaled_document, destination)

    _write_fast_output_zip(output_root, output_zip, validate=True)

    with zipfile.ZipFile(output_zip, "r") as check:
        matching_names = [
            name for name in check.namelist()
            if name.casefold() == expected.casefold()
        ]
        if matching_names != [expected]:
            raise RuntimeError(
                "Hero Size ZIP verification failed: expected the canonical Document exactly once; "
                f"found {matching_names!r}."
            )
        with check.open(expected, "r") as archived_document, destination.open("rb") as disk_document:
            while True:
                archive_chunk = archived_document.read(1024 * 1024)
                disk_chunk = disk_document.read(1024 * 1024)
                if archive_chunk != disk_chunk:
                    raise RuntimeError("ZIP Document bytes differ from the verified Hero Size Document.")
                if not archive_chunk:
                    break

    result.update({
        "archivePath": str(output_zip),
        "canonicalPath": expected,
    })
    return json.dumps(result)


def _integrate_skin_scale_document(source_document, output_root, output_zip, skin_id: int, scale_percent: int) -> str:
    """Patch the imported base Document and include it in this selected skin's output."""
    import json
    import os
    import shutil
    import tempfile
    import zipfile
    from pathlib import Path, PurePosixPath

    source_document = Path(source_document)
    output_root = Path(output_root)
    output_zip = Path(output_zip)
    if not source_document.is_file() or source_document.name.casefold() != "document.unity3d":
        raise ValueError("Imported source must be Document.unity3d; no selected-skin output was changed.")
    relative = Path(
        "com.mobile.legends", "Documents", "dragon2017", "assets",
        "Document", "ios", "Document.unity3d"
    )
    destination = output_root / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="rein_skin_document_") as temporary:
        result = json.loads(apply_skin_scale(
            str(source_document), temporary, int(skin_id), int(scale_percent)
        ))
        if result.get("ok") is not True or result.get("verified") is not True:
            raise RuntimeError("Selected-skin Document scaler did not pass verification.")
        shutil.copy2(result["output"], destination)

    temporary_zip = output_zip.with_name(output_zip.name + ".rein-tmp")
    expected = relative.as_posix()
    try:
        package_files = []
        seen_archive_paths = set()
        for item in sorted(output_root.rglob("*")):
            if not item.is_file() or item == output_zip or item == temporary_zip:
                continue
            raw_name = item.relative_to(output_root).as_posix()
            archive_name = _canonical_selected_skin_archive_path(raw_name)
            archive_parts = PurePosixPath(archive_name).parts
            # Replace every stale/differently-cased Document Unity bundle with the
            # verified scaled Document, exactly once, at the canonical iOS path.
            if (
                len(archive_parts) >= 7
                and tuple(part.casefold() for part in archive_parts[:4])
                    == ("com.mobile.legends", "documents", "dragon2017", "assets")
                and archive_parts[4].casefold() == "document"
                and PurePosixPath(archive_name).name.casefold() == "document.unity3d"
            ):
                continue
            path_key = archive_name.casefold()
            if path_key in seen_archive_paths:
                raise RuntimeError(
                    "Selected-skin output has colliding paths after lowercase assets/ios normalization: "
                    + archive_name
                )
            seen_archive_paths.add(path_key)
            package_files.append((item, archive_name))

        with zipfile.ZipFile(temporary_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for item, archive_name in package_files:
                archive.write(item, archive_name)
            if not destination.is_file() or destination.stat().st_size <= 0:
                raise RuntimeError("Scaled Document.unity3d is missing before ZIP packaging.")
            archive.write(destination, expected)
        with zipfile.ZipFile(temporary_zip, "r") as check:
            names = check.namelist()
            document_entries = [name for name in names if name.casefold().endswith("/document/ios/document.unity3d")]
            bad = check.testzip()
            if bad or names.count(expected) != 1 or document_entries != [expected]:
                raise RuntimeError(
                    "Selected-skin ZIP verification failed: "
                    f"bad_member={bad!r}, canonical_count={names.count(expected)}, "
                    f"document_entries={document_entries!r}"
                )
            with check.open(expected, "r") as zipped_document, destination.open("rb") as disk_document:
                if not _streams_identical(zipped_document, disk_document):
                    raise RuntimeError("Selected-skin ZIP Document bytes differ from the verified scaled Document.")
        os.replace(temporary_zip, output_zip)
    finally:
        try:
            temporary_zip.unlink()
        except FileNotFoundError:
            pass
    return str(destination)



def _normalize_unityfs_raw_block_metadata(bundle_path) -> bool:
    """Repair a bounded raw-block size overstatement only when the CAB proves completeness.

    A repair is permitted only for a single uncompressed UnityFS block containing
    one CAB. The CAB node size, physical payload length, and embedded SerializedFile
    declared size must all agree. This allows verified metadata gaps larger than a
    few padding bytes (including the 232-byte example) without masking truncation.

    Only REIN-owned temporary staging trees are modified. Compressed, multi-block,
    ambiguous, genuinely truncated, or disproportionately mismatched bundles are
    left untouched for UnityPy to reject normally.
    """
    import os
    import re
    import struct
    from pathlib import Path

    path = Path(bundle_path)
    staging_prefixes = (
        "rein_skin_archive_",
        "rein_empty_companion_cleanup_",
        "rein_multi_replace_",
    )
    if not any(
        parent.name.startswith(staging_prefixes)
        for parent in (path, *path.parents)
    ):
        return False

    try:
        actual_size = path.stat().st_size
        with path.open("r+b") as stream:
            if stream.read(8) != b"UnityFS\x00":
                return False

            version_raw = stream.read(4)
            if len(version_raw) != 4 or struct.unpack(">I", version_raw)[0] < 6:
                return False

            def skip_cstring():
                for _ in range(4096):
                    value = stream.read(1)
                    if not value:
                        raise ValueError("incomplete UnityFS version string")
                    if value == b"\x00":
                        return
                raise ValueError("oversized UnityFS version string")

            skip_cstring()
            skip_cstring()

            size_raw = stream.read(8)
            if len(size_raw) != 8:
                return False
            declared_size = struct.unpack(">Q", size_raw)[0]
            if declared_size != actual_size:
                return False

            info_header = stream.read(12)
            if len(info_header) != 12:
                return False
            compressed_info_size, uncompressed_info_size, flags = struct.unpack(">III", info_header)

            # Only front-loaded, uncompressed block metadata is supported here.
            if flags & (0x3F | 0x80 | 0x200):
                return False
            if compressed_info_size != uncompressed_info_size or compressed_info_size < 55:
                return False

            info_offset = stream.tell()
            info = stream.read(compressed_info_size)
            if len(info) != compressed_info_size:
                return False

            block_count = struct.unpack_from(">I", info, 16)[0]
            if block_count != 1:
                return False

            block_uncompressed_size, block_compressed_size = struct.unpack_from(">II", info, 20)
            block_flags = struct.unpack_from(">H", info, 28)[0]
            if block_flags & 0x3F:
                return False
            if block_uncompressed_size != block_compressed_size:
                return False

            node_count_offset = 30
            node_count = struct.unpack_from(">I", info, node_count_offset)[0]
            if node_count != 1:
                return False

            node_offset, node_size = struct.unpack_from(">QQ", info, node_count_offset + 4)
            name_start = node_count_offset + 24
            name_end = info.find(b"\x00", name_start)
            if name_end < 0:
                return False
            node_name = info[name_start:name_end].decode("ascii", "strict")
            if not re.fullmatch(r"CAB-[0-9a-fA-F]{32}", node_name) or node_offset != 0:
                return False

            block_data_offset = info_offset + compressed_info_size
            available_payload_size = declared_size - block_data_offset
            if available_payload_size <= 20 or node_size != available_payload_size:
                return False

            size_gap = block_uncompressed_size - available_payload_size
            # The embedded CAB/SerializedFile checks below are the proof that
            # no payload bytes are missing. Still bound the repair to avoid
            # normalizing grossly malformed bundles or unrelated format errors.
            maximum_proven_gap = min(64 * 1024 * 1024, max(64, available_payload_size // 4))
            if not 1 <= size_gap <= maximum_proven_gap:
                return False

            # The embedded SerializedFile header independently confirms the
            # complete CAB size and the metadata/data layout.
            stream.seek(block_data_offset)
            serialized_header = stream.read(20)
            if len(serialized_header) != 20:
                return False
            metadata_size, serialized_size, serialized_version, data_offset, _endian = struct.unpack(
                ">IIIII", serialized_header
            )
            if (
                serialized_size != node_size
                or not 6 <= serialized_version <= 50
                or metadata_size < 16
                or metadata_size > data_offset
                or data_offset > node_size
            ):
                return False

            # Only the two redundant raw block-table lengths are corrected.
            # The source payload, CAB entry, and SerializedFile bytes are intact.
            stream.seek(info_offset + 20)
            stream.write(struct.pack(">II", available_payload_size, available_payload_size))
            stream.flush()
            try:
                os.fsync(stream.fileno())
            except OSError:
                pass

        return True
    except (OSError, ValueError, UnicodeError, struct.error):
        return False


def _validate_unity_bundle_readability(input_path, logger, unitypy_module=None):
    """Optional deep diagnostic for checking Unity bundle readability outside conversion.

    Normal conversions intentionally do not call this helper: the conversion
    engine must parse each source bundle anyway, so loading every bundle here
    would duplicate the expensive UnityPy parse. The normal path retains ZIP CRC,
    UnityFS header/declared-size checks, and the narrowly-scoped staging repair.
    """
    import gc
    from pathlib import Path

    source = Path(input_path)
    if source.is_file():
        candidates = [source] if source.suffix.casefold() == ".unity3d" else []
    elif source.is_dir():
        candidates = sorted(
            item for item in source.rglob("*")
            if item.is_file() and item.suffix.casefold() == ".unity3d"
        )
    else:
        raise ValueError(f"Unity preflight input does not exist: {source}")

    if unitypy_module is None:
        import UnityPy as unitypy_module

    failures = []
    checked = 0
    for bundle in candidates:
        try:
            size = bundle.stat().st_size
            with bundle.open("rb") as stream:
                header = stream.read(8)
            if source.is_dir() and header.startswith(b"UnityFS"):
                if _normalize_unityfs_raw_block_metadata(bundle):
                    logger(
                        "UnityFS raw block metadata normalized in temporary staging copy: "
                        f"{bundle.name} (CAB and SerializedFile payload sizes agree; no assets skipped)"
                    )
            if not header.startswith((b"UnityFS", b"UnityWeb", b"UnityRaw")):
                # Opaque MLBB companions are preserved separately and are not
                # Unity serialized bundles; do not send them through UnityPy.
                continue
            env = unitypy_module.load(str(bundle))
            objects = list(env.objects)
            checked += 1
            logger(
                f"Unity bundle preflight OK: {bundle.name} "
                f"({size} bytes, {len(objects)} objects)"
            )
            del objects, env
            # Avoid a full cyclic-heap scan for every bundle. Young-generation
            # collection is cheap per bundle; periodically collect all generations
            # to keep UnityPy's cyclic object graphs bounded on large packages.
            if checked % 8 == 0:
                gc.collect(2)
            else:
                gc.collect(0)
        except Exception as exc:
            try:
                relative = bundle.relative_to(source).as_posix() if source.is_dir() else bundle.name
                actual_size = bundle.stat().st_size
            except OSError:
                relative, actual_size = bundle.name, -1
            failures.append(
                f"{relative} ({actual_size} bytes): {type(exc).__name__}: {exc}"
            )
            logger(f"Unity bundle preflight FAILED: {failures[-1]}")

    if failures:
        details = "\n".join(f"  - {item}" for item in failures[:20])
        remaining = len(failures) - 20
        if remaining > 0:
            details += f"\n  - ... and {remaining} additional failed bundle(s)"
        raise RuntimeError(
            f"Unity bundle preflight found {len(failures)} unreadable bundle(s) "
            f"out of {checked + len(failures)} UnityFS bundles. No conversion output "
            f"was committed because source assets must not be silently skipped:\n{details}"
        )
    if checked == 0:
        raise RuntimeError("Unity bundle preflight found no readable UnityFS bundles.")
    logger(f"Unity bundle preflight passed: {checked} bundle(s) parsed.")
    return {"checked": checked, "failed": 0}


def run_conversion(input_path: str, shader_path: str, output_path: str, display_name: str, hero_height: float = 1.0, hero_width: float = 1.0, hero_depth: float = 1.0, skin_document_path: str = "", selected_skin_id: int = 0, skin_scale_percent: int = 100, texture_quality: str = "high", skin_scale_entries_json: str = "[]", cancel_file_path: str = "") -> str:
    # Keep module import lightweight; load the standard-library stack only when conversion starts.
    import io
    import json
    import os
    import shutil
    import time
    import traceback
    import zipfile
    import tempfile
    from contextlib import redirect_stderr, redirect_stdout
    from pathlib import Path

    cancel_marker = Path(cancel_file_path) if cancel_file_path else None

    class _ConversionCancelled(Exception):
        pass

    def check_cancelled():
        if cancel_marker is not None and cancel_marker.is_file():
            raise _ConversionCancelled("Conversion cancelled by the user.")

    def conversion_log(message):
        check_cancelled()
        logs.append(str(message))

    def conversion_progress(value, message):
        check_cancelled()
        logs.append(f"[{value:.0f}%] {message}")
        _diagnostic(parent, f"PROGRESS {value:.0f}%: {message}")

    logs, capture = [], _BoundedCapture()
    output_dir = output_zip = None
    existing_output_children: set[str] = set()
    converter = report = None
    prepared_temp = None
    prepared_archive_temp = None
    prepared_clean_temp = None
    conversion_started = None
    phase_started = None
    unity_manifest_path = None
    previous_unity_manifest_env = None
    unity_manifest_env_overridden = False
    try:
        parent = Path(output_path)
        hero_height = float(hero_height)
        hero_width = float(hero_width)
        hero_depth = float(hero_depth)
        for axis, value in (("X/width", hero_width), ("Y/height", hero_height), ("Z/depth", hero_depth)):
            if not 0.10 <= value <= 5.0:
                raise ValueError(f"Hero {axis} scale must be between 0.10x and 5.00x.")
        parent.mkdir(parents=True, exist_ok=True)
        existing_output_children = {
            str(child.resolve()) for child in parent.iterdir()
        }
        check_cancelled()
        conversion_started = time.perf_counter()
        phase_started = conversion_started
        _diagnostic(parent, "run_conversion entered; preparing user shader folder")
        _diagnostic(parent, "Hero scale detector: renderer-linked hierarchy v3; independent XYZ; no fixed bone name or bone-count threshold")
        _diagnostic(parent, "PROGRESS 1%: Preparing conversion environment...")
        try:
            shader_source = _ensure_user_shader_folder(shader_path)
            check_cancelled()
            _diagnostic(parent, f"user shader folder ready: {shader_source}")
        except _ConversionCancelled:
            raise
        except Exception as shader_exc:
            logs.append(f"WARNING: Could not prepare user shader folder: {shader_exc}")
            _diagnostic(parent, f"shader-folder setup warning: {type(shader_exc).__name__}: {shader_exc}")
        converter_input = Path(input_path)
        input_prepare_started = time.perf_counter()
        _diagnostic(parent, "PROGRESS 2%: Preparing input package...")
        multi_marker = converter_input / ".rein_multi_replace_manifest.json"
        if multi_marker.is_file():
            prepared_temp = tempfile.TemporaryDirectory(prefix="rein_multi_replace_")
            converter_input = _expand_multi_skin_archives(
                Path(input_path) / "archives",
                Path(prepared_temp.name),
                lambda message: (check_cancelled(), _diagnostic(parent, message)),
            )
            check_cancelled()
        # Extract the outer ZIP early only when it actually contains nested
        # ZIP content. A regular Android package stays compressed through
        # metadata preflight and is extracted once by Converter.prepare_input().
        nested_expand_started = time.perf_counter()
        expand_nested_archives = converter_input.is_dir()
        if converter_input.is_file() and converter_input.suffix.casefold() == ".zip":
            expand_nested_archives = _zip_has_nested_archives(converter_input)
            if not expand_nested_archives:
                _diagnostic(
                    parent,
                    "ZIP inspection: no nested archives; deferring extraction to the converter's single pass.",
                )
        if expand_nested_archives:
            prepared_archive_temp = tempfile.TemporaryDirectory(prefix="rein_skin_archive_")
            converter_input = _expand_nested_skin_archives(
                converter_input,
                Path(prepared_archive_temp.name),
                lambda message: (check_cancelled(), _diagnostic(parent, message)),
            )
            check_cancelled()
        _diagnostic(
            parent,
            f"TIMING ZIP extraction + nested archive resolution: {time.perf_counter() - nested_expand_started:.3f}s",
        )
        # Empty companions in REIN-owned staging are removed in place; only
        # a user-selected folder is copied, so the original input is immutable.
        empty_cleanup_started = time.perf_counter()
        if converter_input.is_dir():
            prepared_clean_temp = tempfile.TemporaryDirectory(
                prefix="rein_empty_companion_cleanup_"
            )
            source_is_temporary = any(
                temporary is not None
                and converter_input.resolve().is_relative_to(Path(temporary.name).resolve())
                for temporary in (prepared_temp, prepared_archive_temp)
            )
            converter_input, removed_empty_companions = _stage_without_empty_unity_companions(
                converter_input,
                Path(prepared_clean_temp.name),
                lambda message: (
                    check_cancelled(),
                    logs.append(message),
                    _diagnostic(parent, message),
                ),
                source_is_temporary=source_is_temporary,
            )
            check_cancelled()
            if removed_empty_companions:
                _diagnostic(
                    parent,
                    f"empty Unity companion cleanup complete: {removed_empty_companions} file(s) removed from staging",
                )
        _diagnostic(
            parent,
            f"TIMING empty Unity companion scan/cleanup: {time.perf_counter() - empty_cleanup_started:.3f}s",
        )
        _diagnostic(parent, "PROGRESS 3%: Checking ZIP integrity and Unity file headers...")
        _diagnostic(parent, f"iOS archive preflight started: {converter_input}")
        structural_preflight_started = time.perf_counter()
        preflight = _preflight_ios_input(converter_input, parent)
        _diagnostic(
            parent,
            f"TIMING structural input preflight: {time.perf_counter() - structural_preflight_started:.3f}s",
        )
        check_cancelled()
        _diagnostic(
            parent,
            "iOS archive preflight passed: "
            f"files={preflight['files']}, expanded={preflight['bytes']}, "
            f"unityBundles={preflight['unityBundles']}, unityBytes={preflight['unityBytes']}, "
            f"opaqueUnityCompanions={preflight['opaqueUnityCompanions']}, "
            f"opaqueCompanionBytes={preflight['opaqueUnityBytes']}",
        )
        _diagnostic(
            parent,
            "UnityPy source parsing deferred to the conversion engine: "
            f"{preflight['unityBundles']} Unity bundle(s); structural headers and staged "
            "UnityFS metadata checked without a duplicate full bundle load.",
        )
        # Reuse the validated Unity-file inventory in the private runtime
        # converter instead of walking the entire input tree a second time.
        # The manifest is stored beside the output, never inside the user's input.
        unity_manifest_entries = preflight.get("unityBundleEntries", [])
        if converter_input.is_dir() and unity_manifest_entries:
            manifest_handle = tempfile.NamedTemporaryFile(
                mode="w",
                encoding="utf-8",
                prefix=".rein-unity-index-",
                suffix=".json",
                dir=parent,
                delete=False,
            )
            unity_manifest_path = Path(manifest_handle.name)
            try:
                json.dump(
                    {
                        "schemaVersion": 1,
                        "root": str(converter_input.resolve()),
                        "files": unity_manifest_entries,
                    },
                    manifest_handle,
                    separators=(",", ":"),
                )
                manifest_handle.flush()
            finally:
                manifest_handle.close()
            previous_unity_manifest_env = os.environ.get("REIN_UNITY_BUNDLE_MANIFEST")
            os.environ["REIN_UNITY_BUNDLE_MANIFEST"] = str(unity_manifest_path)
            unity_manifest_env_overridden = True
            _diagnostic(
                parent,
                "Validated Unity bundle index prepared for runtime discovery: "
                f"{len(unity_manifest_entries)} bundle(s); duplicate recursive scan will be skipped.",
            )
        _diagnostic(
            parent,
            f"TIMING input staging + structural preflight: {time.perf_counter() - phase_started:.3f}s",
        )
        _diagnostic(
            parent,
            f"TIMING input preparation total: {time.perf_counter() - input_prepare_started:.3f}s",
        )
        _diagnostic(parent, "PROGRESS 4%: Input ready; loading Unity conversion engine...")
        phase_started = time.perf_counter()

        with redirect_stdout(capture), redirect_stderr(capture):
            _diagnostic(parent, "importing mlbb_ios_converter / UnityPy")
            from mlbb_ios_converter import Converter, ConvertOptions
            _diagnostic(parent, "mlbb_ios_converter / UnityPy imported")
            _diagnostic(parent, "loading Pillow and UnityPy texture conversion table")
            from PIL import Image
            from UnityPy.export import Texture2DConverter as texture_converter
            _diagnostic(parent, "texture conversion table ready; native ASTC decoder import deferred")

            def decode_astc(image_data: bytes, width: int, height: int, block_size: tuple):
                import texture2ddecoder
                if (
                    width <= 0 or height <= 0
                    or width > 4096 or height > 4096
                    or width * height > 16_777_216
                    or len(block_size) != 2
                    or block_size[0] <= 0 or block_size[1] <= 0
                ):
                    raise ValueError(
                        f"ASTC texture dimensions/block size are unsafe for iOS: "
                        f"{width}x{height}, block={block_size}."
                    )
                expected = texture_converter.calculate_astc_compressed_size(width, height, block_size)
                if len(image_data) < expected:
                    raise ValueError(f"Invalid ASTC data size: {len(image_data)} < {expected}")
                rgba = texture2ddecoder.decode_astc(
                    image_data[:expected], width, height, block_size[0], block_size[1]
                )
                return Image.frombytes("RGBA", (width, height), rgba, "raw", "BGRA")

            for texture_format, (decoder, arguments) in list(texture_converter.CONV_TABLE.items()):
                if decoder is not texture_converter.astc:
                    continue
                format_name = getattr(texture_format, "name", str(texture_format))
                # UnityPy marks ASTC HDR entries with a second True argument.
                # Keep their original HDR-aware decoder; the local ASTC LDR
                # wrapper below must never receive or reinterpret HDR blocks.
                if format_name.startswith("ASTC_HDR_") or (
                    len(arguments) > 1 and bool(arguments[1])
                ):
                    _diagnostic(
                        parent,
                        f"ASTC HDR decoder preserved for {format_name}; using UnityPy HDR path.",
                    )
                    continue
                if len(arguments) != 1 or not isinstance(arguments[0], (tuple, list)) or len(arguments[0]) != 2:
                    _diagnostic(
                        parent,
                        f"ASTC decoder preserved for unsupported argument layout: {format_name} {arguments!r}",
                    )
                    continue
                texture_converter.CONV_TABLE[texture_format] = (decode_astc, arguments)
            _diagnostic(parent, "iOS ASTC LDR decoder installed; ASTC HDR remains on the HDR-aware UnityPy path.")
            _diagnostic(
                parent,
                f"TIMING Python/Unity engine initialization: {time.perf_counter() - phase_started:.3f}s",
            )
            phase_started = time.perf_counter()

            class _SpaceSavingJobs(list):
                def __init__(self, owner):
                    super().__init__()
                    self.owner = owner

                def append(self, job):
                    owner = self.owner
                    # Run a cheap young-generation collection before each bundle.
                    # A full heap scan for every bundle is disproportionately expensive
                    # on large skin packages; the bounded full collection below keeps
                    # UnityPy's cyclic object graphs from accumulating.
                    try:
                        import gc
                        gc.collect(0)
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
                        owner._validated_job_count += 1
                        if owner._validated_job_count % 8 == 0:
                            collected = gc.collect(2)
                            collection_kind = "full"
                        else:
                            collected = gc.collect(0)
                            collection_kind = "young-generation"
                        _diagnostic(
                            owner.output_parent,
                            f"incremental validation finished for {source.name}; "
                            f"{collection_kind} collection reclaimed {collected} objects "
                            f"(validated bundles={owner._validated_job_count})"
                        )
                    except Exception:
                        pass

            class _SpaceSavingConverter(Converter):
                def __init__(self, *args, **kwargs):
                    super().__init__(*args, **kwargs)
                    self._cache_root = _webdav_cache_root(self.input_path)
                    self._incrementally_validated = set()
                    self._validated_job_count = 0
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

            _diagnostic(parent, f"converter input prepared: {converter_input}")

            _diagnostic(parent, "creating converter")
            converter = _SpaceSavingConverter(Path(converter_input), Path(shader_source), parent,
                ConvertOptions(create_zip=True, full_validation=True, strict_matching=True, preserve_shadows=True),
                logger=conversion_log,
                progress=conversion_progress)
            _diagnostic(parent, "starting converter.convert()")
            check_cancelled()
            output_dir, output_zip, report = converter.convert()
            check_cancelled()
            _diagnostic(parent, "converter.convert() returned")
            _diagnostic(
                parent,
                f"TIMING Unity conversion + initial output ZIP: {time.perf_counter() - phase_started:.3f}s",
            )
        phase_started = time.perf_counter()
        check_cancelled()
        audio_files_preserved = _preserve_audio_assets(converter_input, output_dir, logs)
        check_cancelled()
        _diagnostic(parent, f"standalone audio assets preserved: {audio_files_preserved}")
        _preserve_selected_package_document(
            converter_input,
            output_dir,
            logger=lambda message: (
                logs.append(message),
                _diagnostic(parent, message),
            ),
        )
        check_cancelled()
        output_dir, output_zip = _normalize_converted_output(output_dir, output_zip)
        check_cancelled()
        _diagnostic(parent, f"normalized converted tree and ZIP: {output_dir}")
        # Apply saved Hero Size entries to the bundled Document in one XML
        # batch/streaming repack, then put it in the same tree used for ZIP/3105.
        try:
            requested_scale_entries = json.loads(skin_scale_entries_json or "[]")
        except Exception as exc:
            raise ValueError(f"Invalid Hero Size entries JSON: {exc}") from exc
        if not isinstance(requested_scale_entries, list):
            raise ValueError("Hero Size entries must be a JSON array.")

        normalized_scale_entries = []
        for item in requested_scale_entries:
            if not isinstance(item, dict):
                raise ValueError("Each Hero Size entry must be an object.")
            skin_id_value = str(item.get("skinID", item.get("id", ""))).strip()
            percent_value = int(item.get("percent", 0))
            normalized_scale_entries.append({
                "skinID": skin_id_value,
                "percent": percent_value,
                "name": str(item.get("name", "")),
            })

        selected_id_value = int(selected_skin_id)
        if selected_id_value > 0 and not any(
            item["skinID"] == str(selected_id_value)
            for item in normalized_scale_entries
        ):
            normalized_scale_entries.append({
                "skinID": str(selected_id_value),
                "percent": int(skin_scale_percent),
                "name": "Selected Skin",
            })

        if normalized_scale_entries:
            if not skin_document_path:
                raise ValueError(
                    "Hero Size entries are configured, but the built-in Document.unity3d path was not supplied."
                )
            batch_report = json.loads(_integrate_skin_scale_document_batch(
                Path(skin_document_path), output_dir, output_zip,
                normalized_scale_entries
            ))
            if batch_report.get("ok") is not True or batch_report.get("verified") is not True:
                raise RuntimeError("Hero Size Document batch did not pass post-save verification.")
            _diagnostic(
                parent,
                "HERO SIZE BATCH VERIFIED: "
                f"{batch_report.get('entryCount', len(normalized_scale_entries))} Skin ID(s), "
                f"canonical Document path inserted, {batch_report.get('outputBytes', 0):,} bytes."
            )
        if output_zip is None or not output_zip.is_file():
            raise RuntimeError("The converter did not create an output ZIP.")
        check_cancelled()
        scaled_roots = _apply_hero_scale_to_converted_tree(output_dir, hero_width, hero_height, logs, depth_factor=hero_depth)
        check_cancelled()
        if scaled_roots:
            _rebuild_scaled_output_zip(output_dir, output_zip)
            _diagnostic(parent, f"Hero size X={hero_width:.2f}x Y={hero_height:.2f}x Z={hero_depth:.2f}x saved {scaled_roots} renderer-linked model root(s)")
        if output_zip is None or not output_zip.is_file():
            raise RuntimeError("The converter did not create an output ZIP.")
        if scaled_roots:
            # Hero scaling rebuilt the ZIP after normalization/Document checks,
            # so validate this newly written archive once before publishing it.
            _diagnostic(parent, "validating rebuilt output ZIP CRC")
            with zipfile.ZipFile(output_zip) as archive:
                bad = archive.testzip()
                if bad:
                    raise RuntimeError(f"Output ZIP failed CRC validation at {bad}")
        else:
            # _normalize_converted_output already wrote and CRC-validated this ZIP.
            # _integrate_skin_scale_document also validates its own rewritten ZIP.
            # Avoid decompressing every output member a second time on the common
            # no-hero-scale path; that full archive read made large conversions lag.
            _diagnostic(parent, "output ZIP CRC already verified after normalization/Document integration")
        # Keep the ZIP and extracted converted tree paired under one stem.
        # The previous ZIP-only rename made Swift search a non-existent folder,
        # so automatic .3105 creation saw zero replacement files.
        output_dir, final_zip = _align_output_pair(
            parent, _output_stem(display_name), output_dir, output_zip
        )
        _diagnostic(parent, f"converted source tree ready: {output_dir}")
        _diagnostic(
            parent,
            f"TIMING output finalization: {time.perf_counter() - phase_started:.3f}s",
        )
        _diagnostic(
            parent,
            f"TIMING total run_conversion: {time.perf_counter() - conversion_started:.3f}s",
        )
        # Keep the validated converted tree beside the ZIP so the iOS layer can
        # build a direct .3105 package without asking the user to reselect files.
        # Persist captured UnityPy output and converter progress to the on-device log.
        captured_output = capture.getvalue().strip()
        if captured_output:
            logs.extend(captured_output.splitlines()[-120:])
        for line in logs[-120:]:
            _diagnostic(parent, f"LOG: {line}")
        _diagnostic(parent, f"conversion succeeded: {final_zip.name}")
        # No high_texture_dispatcher is constructed by this converter path.
        # Avoid a NameError after the output ZIP has already been created.
        texture_decoder_summary = _texture_decoder_summary()
        _diagnostic(parent, f"texture decoder stats: {texture_decoder_summary}")
        conversion_summary = _build_conversion_summary(preflight, converter.stats.bundles)
        try:
            (parent / "conversion_summary.json").write_text(
                json.dumps(conversion_summary, sort_keys=True),
                encoding="utf-8",
            )
            _diagnostic(
                parent,
                "CONVERSION SUMMARY: "
                f"total={conversion_summary['totalFiles']}, "
                f"mapped={conversion_summary['mappedFiles']}, "
                f"unsupported={conversion_summary['unsupportedFiles']}",
            )
        except OSError as summary_error:
            _diagnostic(parent, f"WARNING: conversion summary could not be saved: {summary_error}")
        check_cancelled()
        return json.dumps({"ok": True, "output": str(final_zip), "convertedBundles": converter.stats.bundles, "conversionSummary": conversion_summary, "heroHeight": hero_height, "heroWidth": hero_width, "heroDepth": hero_depth, "textureQuality": texture_quality, "textureDecoder": texture_decoder_summary, "logs": logs[-120:]})
    except Exception as exc:
        cancelled = isinstance(exc, _ConversionCancelled)
        if output_dir:
            shutil.rmtree(output_dir, ignore_errors=True)
        if output_zip and Path(output_zip).exists():
            Path(output_zip).unlink()
        if cancelled:
            # The Unity converter may raise from a progress/log callback before
            # returning its output paths. Remove only new top-level children from
            # this run; retain prior conversions, the user-visible log and the
            # cancellation marker (Swift removes the marker after the response).
            try:
                for child in parent.iterdir():
                    if str(child.resolve()) in existing_output_children:
                        continue
                    if child.name in {"conversion_diagnostics.log", ".rein_cancel_requested"}:
                        continue
                    if child.is_dir() and not child.is_symlink():
                        shutil.rmtree(child, ignore_errors=True)
                    else:
                        child.unlink(missing_ok=True)
            except OSError:
                pass
            logs.append("Conversion cancelled by the user; partial output was removed.")
            _diagnostic(output_path, "conversion cancelled at a safe checkpoint; partial output removed")
            return json.dumps({
                "ok": False,
                "cancelled": True,
                "error": "Conversion cancelled by the user.",
                "logs": logs[-120:],
            })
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
        if unity_manifest_env_overridden:
            if previous_unity_manifest_env is None:
                os.environ.pop("REIN_UNITY_BUNDLE_MANIFEST", None)
            else:
                os.environ["REIN_UNITY_BUNDLE_MANIFEST"] = previous_unity_manifest_env
        if unity_manifest_path is not None:
            try:
                unity_manifest_path.unlink(missing_ok=True)
            except Exception:
                pass
        if prepared_archive_temp is not None:
            try:
                prepared_archive_temp.cleanup()
            except Exception:
                pass
        if prepared_clean_temp is not None:
            try:
                prepared_clean_temp.cleanup()
            except Exception:
                pass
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


def analyze_hero_size(input_path: str) -> str:
    """Analyze the selected ZIP/bundle and return measured model bounds for the iOS scaler."""
    import json
    try:
        from hero_size_detection import analyze_hero_size as analyze
        result = analyze(input_path)
        return json.dumps(result)
    except Exception as exc:
        return json.dumps({
            "ok": False,
            "error": f"{type(exc).__name__}: {exc}",
        })
