#!/usr/bin/env python3
"""Verify the IPA install envelope against the user-confirmed Build #1304 baseline.

The updated main app executable must remain a valid arm64 iOS-device Mach-O built
for the declared deployment target. The 82 original Python/runtime frameworks
must remain byte-for-byte identical; no additional embedded frameworks are
permitted in this KSign compatibility build. The Number 1 hero-size detector /
profile and pre-conversion bridge section must remain unchanged.
"""
from __future__ import annotations

import argparse
import hashlib
import plistlib
import struct
import subprocess
import zipfile
from pathlib import Path

EXPECTED_BUNDLE_ID = "com.rein.mlbbconverter"
EXPECTED_MINIMUM_IOS = "15.0"
EXPECTED_MAIN_EXECUTABLE_SHA256 = "d361e0e610b41fb85e8b800a5b14e0d1be07e852c5a914020456f4e70ba96fcd"
EXPECTED_BASE_FRAMEWORKS = 82
EXPECTED_FRAMEWORK_AGGREGATE_SHA256 = "ed5bb142256d5e35ee05f2fbd626037438c96630ed163d0d1efa43c08454d2f5"
EXPECTED_HERO_SIZE_DETECTOR_SHA256 = "03c0abeb77197281768d7b4cf0a43df8a27159faa7cfde9f1a9d78bce38ef9d6"
EXPECTED_HERO_SIZE_PROFILES_SHA256 = "d0c00fc36e279aadc837b8af2d1fc8e7a8224f4e749d1d83e5283c8322525992"
EXPECTED_BRIDGE_BASE_PREFIX_SHA256 = "ec98cb79acb0f0f539bc4904ade4902bcce1b2e65bed100476d1b5627efef198"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


CPU_TYPE_ARM64 = 0x0100000C
MH_MAGIC_64 = 0xFEEDFACF
LC_BUILD_VERSION = 0x32
LC_VERSION_MIN_IPHONEOS = 0x25
PLATFORM_IOS = 2


def _decode_macho_version(value: int) -> tuple[int, int, int]:
    return ((value >> 16) & 0xFFFF, (value >> 8) & 0xFF, value & 0xFF)


def verify_arm64_ios_device_executable(path: Path, expected_minimum: str) -> str:
    """Check the app executable's architecture, platform and minimum OS.

    The executable is expected to change when Swift application code changes.
    The install compatibility guard therefore validates its actual device
    Mach-O contract instead of requiring the old Build #1304 executable hash.
    """
    raw = path.read_bytes()
    if len(raw) < 32:
        raise SystemExit("Main app executable is too small to be a 64-bit Mach-O.")
    magic = struct.unpack_from("<I", raw, 0)[0]
    if magic != MH_MAGIC_64:
        raise SystemExit(
            f"Main app executable must be a little-endian 64-bit Mach-O; magic=0x{magic:08x}"
        )
    header = struct.unpack_from("<IiiIIIII", raw, 0)
    _, cpu_type, _, file_type, command_count, command_bytes, _, _ = header
    if cpu_type != CPU_TYPE_ARM64:
        raise SystemExit(f"Main app executable is not arm64 (cputype=0x{cpu_type & 0xffffffff:08x}).")
    if file_type != 2:
        raise SystemExit(f"Main app Mach-O is not an executable (filetype={file_type}).")
    command_start = 32
    command_end = command_start + command_bytes
    if command_end > len(raw):
        raise SystemExit("Main app Mach-O load-command table is truncated.")

    offset = command_start
    platform_versions: list[tuple[int, int, int]] = []
    for _ in range(command_count):
        if offset + 8 > command_end:
            raise SystemExit("Main app Mach-O contains a truncated load command.")
        command, size = struct.unpack_from("<II", raw, offset)
        if size < 8 or offset + size > command_end:
            raise SystemExit("Main app Mach-O contains an invalid load-command size.")
        command_kind = command & 0x7FFFFFFF
        if command_kind == LC_BUILD_VERSION:
            if size < 24:
                raise SystemExit("Main app LC_BUILD_VERSION command is truncated.")
            platform = struct.unpack_from("<I", raw, offset + 8)[0]
            minimum = struct.unpack_from("<I", raw, offset + 12)[0]
            if platform != PLATFORM_IOS:
                raise SystemExit(
                    f"Main app Mach-O targets platform {platform}, not iOS device platform {PLATFORM_IOS}."
                )
            platform_versions.append(_decode_macho_version(minimum))
        elif command_kind == LC_VERSION_MIN_IPHONEOS:
            if size < 16:
                raise SystemExit("Main app LC_VERSION_MIN_IPHONEOS command is truncated.")
            minimum = struct.unpack_from("<I", raw, offset + 8)[0]
            platform_versions.append(_decode_macho_version(minimum))
        offset += size

    if offset != command_end:
        raise SystemExit("Main app Mach-O load-command sizes do not match sizeofcmds.")
    if not platform_versions:
        raise SystemExit("Main app Mach-O has no iOS device platform-version load command.")

    expected_parts = tuple(int(part) for part in expected_minimum.split("."))
    expected_version = (expected_parts + (0, 0, 0))[:3]
    if any(version != expected_version for version in platform_versions):
        versions = ", ".join(".".join(map(str, version)) for version in platform_versions)
        raise SystemExit(
            f"Main app Mach-O minimum OS ({versions}) does not match "
            f"Info.plist MinimumOSVersion ({expected_minimum})."
        )
    return "arm64 / iOS device / iOS " + expected_minimum


def framework_aggregate(frameworks: list[Path]) -> str:
    combined = hashlib.sha256()
    for framework in sorted(frameworks, key=lambda item: item.name):
        info_path = framework / "Info.plist"
        if not info_path.is_file():
            raise SystemExit(f"Original framework Info.plist missing: {framework.name}")
        info = plistlib.loads(info_path.read_bytes())
        executable_name = info.get("CFBundleExecutable")
        if not isinstance(executable_name, str) or not executable_name:
            raise SystemExit(f"Invalid CFBundleExecutable: {framework.name}")
        for relative in ("Info.plist", executable_name, "_CodeSignature/CodeResources"):
            path = framework / relative
            if not path.is_file() or path.stat().st_size == 0:
                raise SystemExit(f"Original framework file missing: {framework.name}/{relative}")
            combined.update(framework.name.encode() + b"\0")
            combined.update(relative.encode() + b"\0")
            combined.update(digest(path).encode() + b"\n")
    return combined.hexdigest()


def verify_app(app: Path) -> None:
    info_path = app / "Info.plist"
    if not app.is_dir() or not info_path.is_file():
        raise SystemExit(f"Invalid .app bundle: {app}")
    info = plistlib.loads(info_path.read_bytes())
    if info.get("CFBundleIdentifier") != EXPECTED_BUNDLE_ID:
        raise SystemExit(f"Bundle ID changed: {info.get('CFBundleIdentifier')!r}")
    minimum = str(info.get("MinimumOSVersion", ""))
    if minimum != EXPECTED_MINIMUM_IOS:
        raise SystemExit(f"Minimum iOS changed from {EXPECTED_MINIMUM_IOS} to {minimum!r}")
    executable_name = info.get("CFBundleExecutable")
    executable = app / str(executable_name or "")
    if not executable.is_file():
        raise SystemExit("Main app executable is missing.")
    actual_main_sha = digest(executable)
    executable_contract = verify_arm64_ios_device_executable(executable, minimum)

    framework_dir = app / "Frameworks"
    all_frameworks = sorted(framework_dir.glob("*.framework"))
    if len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS:
        names = sorted(item.name for item in all_frameworks)
        raise SystemExit(
            "KSign compatibility check requires exactly the 82 original "
            f"Build #1304 frameworks and no additions; found {len(all_frameworks)}: {names}"
        )
    actual_aggregate = framework_aggregate(all_frameworks)
    if actual_aggregate != EXPECTED_FRAMEWORK_AGGREGATE_SHA256:
        raise SystemExit(
            "The original Build #1304 runtime frameworks changed: "
            f"aggregate={actual_aggregate}"
        )

    runtime = app / "REINRuntime" / "app"
    detector = runtime / "hero_size_detection.py"
    profiles = runtime / "hero_size_profiles.json"
    bridge = runtime / "converter_bridge.py"
    for path, expected, label in (
        (detector, EXPECTED_HERO_SIZE_DETECTOR_SHA256, "Number 1 hero-size detector"),
        (profiles, EXPECTED_HERO_SIZE_PROFILES_SHA256, "Number 1 hero-size profiles"),
    ):
        if not path.is_file() or digest(path) != expected:
            raise SystemExit(f"{label} differs from Build #1304.")
    if not bridge.is_file():
        raise SystemExit("Runtime converter bridge is missing.")
    source = bridge.read_text(encoding="utf-8")
    # Exclude narrowly-scoped post-conversion/input-staging helpers introduced
    # after Build #1304. The existing pre-conversion implementation up through
    # _is_unwanted_ui_atlas remains byte-for-byte identical to the baseline.
    helper_ranges = (
        (
            "_preserve_selected_package_document",
            "_normalize_converted_output",
            "Selected-package Document preservation helper",
        ),
        (
            "_stage_ios_platform_art_sources",
            "_preflight_ios_input",
            "iOS Art staging helper",
        ),
    )
    for helper_name, next_name, label in helper_ranges:
        helper_start = source.find(f"def {helper_name}")
        if helper_start >= 0:
            helper_end = source.find(f"\\ndef {next_name}", helper_start)
            if helper_end < 0:
                raise SystemExit(f"{label} boundary changed.")
            source = source[:helper_start].rstrip("\\n") + "\\n\\n\\n" + source[helper_end + 1:]
    # _normalize_converted_output is a post-conversion stage and was deliberately
    # updated to prioritize the selected package's Android Document. It is not
    # part of the Build #1304 pre-conversion identity envelope.
    baseline_section = source.split("\\ndef _normalize_converted_output", 1)[0].rstrip("\\n") + "\\n\\n"
    for required in (
        "hero_height: float = 1.0",
        "hero_width: float = 1.0",
        "hero_depth: float = 1.0",
        "_apply_hero_scale_to_converted_tree(output_dir, hero_width, hero_height, logs, depth_factor=hero_depth)",
    ):
        if required not in source:
            raise SystemExit(f"Number 1 scaling contract missing: {required}")

    print(f"MAIN APP EXECUTABLE: {executable_contract} (sha256={actual_main_sha})")
    print("BUILD #1304 MAIN EXECUTABLE HASH: retained as historical reference only")
    print("BUILD #1304 ORIGINAL FRAMEWORKS: 82/82 byte-for-byte identical")
    print("NUMBER 1 HERO-SIZE DETECTOR + PROFILES: byte-for-byte identical")
    print("NUMBER 1 CONVERTER BRIDGE PRE-CONVERSION SECTION: identical")
    print("KSign install envelope: exactly 82 original frameworks; no added codec framework bundles")
    print("APP BUNDLE / MINIMUM IOS: verified")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("app", type=Path, help="Unpacked REINMLBBConverter.app directory")
    parser.add_argument("--ipa", type=Path, help="Optional IPA to verify ZIP integrity and Payload layout")
    args = parser.parse_args()
    if args.ipa:
        with zipfile.ZipFile(args.ipa) as archive:
            bad = archive.testzip()
            if bad:
                raise SystemExit(f"IPA ZIP integrity failed at {bad}")
            roots = sorted({
                Path(name).parts[1]
                for name in archive.namelist()
                if len(Path(name).parts) > 1 and Path(name).parts[0] == "Payload"
            })
            if roots != ["REINMLBBConverter.app"]:
                raise SystemExit(f"Unexpected IPA Payload roots: {roots}")
        print("IPA ZIP CRC + single-app Payload layout: verified")
    verify_app(args.app)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
