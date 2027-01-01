#!/usr/bin/env python3
"""Patch the private bundled converter engine so Audio is copied, never converted.

The full UnityPy converter engine lives in the private runtime ZIP. This patch is
applied after that ZIP is downloaded and before the iOS app is archived.
"""
from __future__ import annotations

import argparse
from pathlib import Path

DISCOVER_OLD = '''def discover_unity_files(source_root: Path) -> list[Path]:
    """Recursively include every Unity bundle regardless of extension casing."""
    return sorted(
        path
        for path in source_root.rglob("*")
        if path.is_file() and path.suffix.lower() == ".unity3d"
    )
'''

DISCOVER_NEW = '''def _is_audio_source_path(relative_path: Path) -> bool:
    """Audio middleware/bundles are pass-through assets, not Unity conversion inputs."""
    audio_folders = {"audio", "audio-android", "audio-ios", "audio-ios-bnk"}
    return any(part.casefold() in audio_folders for part in relative_path.parts)


def _is_convertible_unity_bundle(path: Path) -> bool:
    """Only UnityFS/UnityWeb/UnityRaw payloads are sent to UnityPy."""
    try:
        with path.open("rb") as stream:
            header = stream.read(8)
    except OSError:
        return False
    return header.startswith((b"UnityFS", b"UnityWeb", b"UnityRaw"))


def discover_unity_files(source_root: Path) -> list[Path]:
    """Reuse the bridge's validated index, falling back to the ordinary safe scan."""
    import json
    import os
    from pathlib import PurePosixPath

    manifest_name = os.environ.get("REIN_UNITY_BUNDLE_MANIFEST")
    if manifest_name:
        try:
            manifest = json.loads(Path(manifest_name).read_text(encoding="utf-8"))
        except (OSError, ValueError, TypeError):
            manifest = None
        if isinstance(manifest, dict):
            try:
                manifest_root = Path(str(manifest["root"])).resolve()
                current_root = source_root.resolve()
            except (KeyError, OSError, TypeError, ValueError):
                manifest_root = None
                current_root = None
            if manifest_root is not None and manifest_root == current_root:
                entries = manifest.get("files")
                if not isinstance(entries, list):
                    raise ConversionError("Validated Unity bundle index is malformed.")
                verified = []
                seen = set()
                for entry in entries:
                    if not isinstance(entry, dict):
                        raise ConversionError("Validated Unity bundle index contains an invalid entry.")
                    relative_name = entry.get("path")
                    if not isinstance(relative_name, str) or not relative_name or chr(92) in relative_name:
                        raise ConversionError("Validated Unity bundle index contains an unsafe path.")
                    relative = PurePosixPath(relative_name)
                    if relative.is_absolute() or ".." in relative.parts or not relative.parts:
                        raise ConversionError("Validated Unity bundle index contains a path traversal.")
                    if _is_audio_source_path(Path(*relative.parts)):
                        raise ConversionError("Audio assets must remain pass-through files, not Unity conversion jobs.")
                    candidate = source_root.joinpath(*relative.parts)
                    try:
                        if candidate.is_symlink():
                            raise ConversionError(f"Unity bundle changed after preflight: {relative_name}")
                        resolved = candidate.resolve()
                        stat_info = candidate.stat()
                    except OSError as exc:
                        raise ConversionError(f"Unity bundle disappeared after preflight: {relative_name}") from exc
                    if not resolved.is_relative_to(current_root):
                        raise ConversionError(f"Unity bundle escaped the selected input folder: {relative_name}")
                    if not candidate.is_file() or candidate.suffix.casefold() != ".unity3d":
                        raise ConversionError(f"Unity bundle path changed after preflight: {relative_name}")
                    if (
                        stat_info.st_size != int(entry.get("size", -1))
                        or stat_info.st_mtime_ns != int(entry.get("mtimeNs", -1))
                    ):
                        raise ConversionError(f"Unity bundle changed after preflight: {relative_name}")
                    if relative_name in seen:
                        raise ConversionError(f"Duplicate Unity bundle path in preflight index: {relative_name}")
                    with candidate.open("rb") as stream:
                        header = stream.read(8)
                    if not header.startswith((b"UnityFS", b"UnityWeb", b"UnityRaw")):
                        raise ConversionError(f"Unity bundle header changed after preflight: {relative_name}")
                    seen.add(relative_name)
                    verified.append(candidate)
                print(
                    "REIN: reused validated Unity bundle index for "
                    f"{len(verified)} bundle(s); skipped a duplicate recursive scan."
                )
                return sorted(verified)

    return sorted(
        path
        for path in source_root.rglob("*")
        if path.is_file()
        and path.suffix.lower() == ".unity3d"
        and not _is_audio_source_path(path.relative_to(source_root))
        and _is_convertible_unity_bundle(path)
    )
'''

COPY_OLD = '''    def _copy_non_unity(self, source_root: Path, output_dir: Path):
        for source in sorted(source_root.rglob("*")):
            relative = path_with_ios_segments(source.relative_to(source_root))
            target = output_dir / relative
            if source.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            elif source.suffix.lower() != ".unity3d":
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, target)
                self.stats.copied_files += 1
'''

COPY_NEW = '''    def _copy_non_unity(self, source_root: Path, output_dir: Path):
        for source in sorted(source_root.rglob("*")):
            source_relative = source.relative_to(source_root)
            relative = path_with_ios_segments(source_relative)
            target = output_dir / relative
            if source.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            elif (
                _is_audio_source_path(source_relative)
                or source.suffix.lower() != ".unity3d"
                or not _is_convertible_unity_bundle(source)
            ):
                # Audio and opaque .unity3d resource/stream companions are
                # pass-through data. Preserve bytes rather than opening them
                # with UnityPy or trusting a filename extension as a format.
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, target)
                self.stats.copied_files += 1
'''

def patch_converter_file(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    if DISCOVER_NEW in text and COPY_NEW in text:
        return False
    if DISCOVER_OLD not in text or COPY_OLD not in text:
        raise RuntimeError(
            "Private runtime converter layout changed; refusing an unsafe partial asset pass-through patch."
        )
    patched = text.replace(DISCOVER_OLD, DISCOVER_NEW, 1)
    patched = patched.replace(COPY_OLD, COPY_NEW, 1)
    path.write_text(patched, encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("converter", type=Path)
    args = parser.parse_args()
    changed = patch_converter_file(args.converter)
    # Compile the exact bundled engine after patching; fail the iOS build early
    # if the runtime release layout no longer matches this checked patch.
    compile(args.converter.read_text(encoding="utf-8"), str(args.converter), "exec")
    print("PRIVATE RUNTIME ASSET FILTER PATCHED" if changed else "PRIVATE RUNTIME ASSET FILTER ALREADY PRESENT")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
