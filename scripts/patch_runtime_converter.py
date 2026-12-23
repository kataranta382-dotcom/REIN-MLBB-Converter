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
    """Find real Unity bundles while excluding Audio and opaque companions."""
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
            elif source.suffix.lower() == ".unity3d" and source.stat().st_size == 0:
                # Zero-byte companion placeholders have no usable game payload.
                # Skip them without copying the whole input tree for cleanup.
                continue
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
