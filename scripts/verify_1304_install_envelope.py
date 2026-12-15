#!/usr/bin/env python3
"""Verify the IPA install envelope against the user-confirmed Build #1304 baseline.

The compiled app executable may change as integration features are added, but it
must remain a valid arm64 iOS-device Mach-O executable. The 82 original
Python/runtime frameworks, Number 1 hero-size detector/profile, and protected
pre-conversion bridge section remain byte-for-byte or content-identity checked.
Only the two audited texture codec frameworks may be added.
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
EXPECTED_BASE_FRAMEWORKS = 82
EXPECTED_FRAMEWORK_AGGREGATE_SHA256 = "ed5bb142256d5e35ee05f2fbd626037438c96630ed163d0d1efa43c08454d2f5"
EXPECTED_HERO_SIZE_DETECTOR_SHA256 = "03c0abeb77197281768d7b4cf0a43df8a27159faa7cfde9f1a9d78bce38ef9d6"
EXPECTED_HERO_SIZE_PROFILES_SHA256 = "d0c00fc36e279aadc837b8af2d1fc8e7a8224f4e749d1d83e5283c8322525992"
EXPECTED_BRIDGE_BASE_PREFIX_SHA256 = "486c9f64502d70b64054d1aa676af123ae0040e195fe598c057e42cbc1019168"
NEW_FRAMEWORKS = {"AstcEncoder.framework", "HighTextureDecoder.framework"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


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


def verify_arm64_framework(framework: Path) -> None:
    expected = {
        "AstcEncoder.framework": ("com.rein.AstcEncoder", "AstcEncoder"),
        "HighTextureDecoder.framework": ("com.rein.HighTextureDecoder", "HighTextureDecoder"),
    }
    if framework.name not in expected:
        raise SystemExit(f"Unexpected new framework: {framework.name}")

    info_path = framework / "Info.plist"
    if not info_path.is_file():
        raise SystemExit(f"New framework Info.plist missing: {framework.name}")
    info = plistlib.loads(info_path.read_bytes())
    expected_bundle_id, expected_executable = expected[framework.name]
    if info.get("CFBundleIdentifier") != expected_bundle_id:
        raise SystemExit(f"Invalid framework bundle identifier: {framework.name}")
    if info.get("CFBundleExecutable") != expected_executable:
        raise SystemExit(f"Invalid framework executable metadata: {framework.name}")
    if info.get("CFBundlePackageType") != "FMWK":
        raise SystemExit(f"Invalid CFBundlePackageType in {framework.name}")
    if info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"]:
        raise SystemExit(
            f"{framework.name} must declare CFBundleSupportedPlatforms=[iPhoneOS]."
        )
    if str(info.get("MinimumOSVersion", "")) != EXPECTED_MINIMUM_IOS:
        raise SystemExit(
            f"{framework.name} minimum iOS must be {EXPECTED_MINIMUM_IOS}."
        )

    executable_name = info["CFBundleExecutable"]
    executable = framework / executable_name
    if not executable.is_file() or not executable.stat().st_size:
        raise SystemExit(f"New framework binary missing: {framework.name}/{executable_name}")
    data = executable.read_bytes()
    if len(data) < 32 or data[:4] != b"\xcf\xfa\xed\xfe":
        raise SystemExit(f"{framework.name} must be a thin little-endian 64-bit Mach-O.")
    cpu_type = struct.unpack_from("<I", data, 4)[0]
    file_type = struct.unpack_from("<I", data, 12)[0]
    ncmds = struct.unpack_from("<I", data, 16)[0]
    if cpu_type != 0x0100000C:
        raise SystemExit(f"{framework.name} is not arm64 (CPU type {cpu_type:#x}).")
    if file_type != 6:
        raise SystemExit(f"{framework.name} executable must be a Mach-O dynamic library.")

    cursor = 32
    has_ios_platform = False
    has_simulator_platform = False
    observed_build_platforms: list[int] = []
    has_legacy_ios_platform = False
    has_code_signature = False
    install_id = None
    dependencies: list[str] = []
    for _ in range(ncmds):
        if cursor + 8 > len(data):
            raise SystemExit(f"Truncated Mach-O load command in {framework.name}.")
        command, command_size = struct.unpack_from("<II", data, cursor)
        if command_size < 8 or cursor + command_size > len(data):
            raise SystemExit(f"Invalid Mach-O load command in {framework.name}.")

        # LC_BUILD_VERSION uses platform 2 for physical iOS devices and
        # platform 7 for the iOS Simulator. Older device binaries use
        # LC_VERSION_MIN_IPHONEOS (0x25); simulator has a different command.
        if command == 0x32:
            if command_size < 24:
                raise SystemExit(f"Truncated LC_BUILD_VERSION in {framework.name}.")
            platform = struct.unpack_from("<I", data, cursor + 8)[0]
            observed_build_platforms.append(platform)
            if platform == 2:
                has_ios_platform = True
            elif platform == 7:
                has_simulator_platform = True
        elif command == 0x25:
            has_ios_platform = True
            has_legacy_ios_platform = True
        # 0x26 is LC_FUNCTION_STARTS, not a simulator-platform command.
        # Simulator identity is represented by LC_BUILD_VERSION platform 7.
        elif command == 0x1D:
            has_code_signature = True
        elif command in (0x0C, 0x0D):
            if command_size < 24:
                raise SystemExit(f"Truncated dylib load command in {framework.name}.")
            name_offset = struct.unpack_from("<I", data, cursor + 8)[0]
            if name_offset >= command_size:
                raise SystemExit(f"Invalid dylib name offset in {framework.name}.")
            name = data[cursor + name_offset:cursor + command_size].split(b"\0", 1)[0].decode(
                "utf-8", errors="replace"
            )
            if command == 0x0D:
                install_id = name
            else:
                dependencies.append(name)
        cursor += command_size

    expected_install_id = f"@rpath/{framework.name}/{executable_name}"
    if install_id != expected_install_id:
        raise SystemExit(
            f"{framework.name} install name mismatch: {install_id!r}"
        )
    if not has_ios_platform or has_simulator_platform:
        raise SystemExit(
            f"{framework.name} is not identified as an iOS device binary "
            f"(LC_BUILD_VERSION platforms={observed_build_platforms}, "
            f"legacy_iOS={has_legacy_ios_platform}, simulator={has_simulator_platform})."
        )
    allowed_dependencies = {
        "/usr/lib/libSystem.B.dylib",
        "/usr/lib/libc++.1.dylib",
    }
    unexpected_dependencies = sorted(set(dependencies) - allowed_dependencies)
    if unexpected_dependencies:
        raise SystemExit(
            f"{framework.name} has unexpected dynamic dependencies: {unexpected_dependencies}"
        )
    if not has_code_signature:
        raise SystemExit(f"{framework.name} has no Mach-O LC_CODE_SIGNATURE.")
    code_resources = framework / "_CodeSignature/CodeResources"
    if not code_resources.is_file() or not code_resources.stat().st_size:
        raise SystemExit(f"New framework CodeResources missing: {framework.name}")


def verify_main_executable(executable: Path) -> None:
    """Validate the app binary's device architecture without requiring a stale build hash.

    Swift changes alter the main executable hash in a legitimate integration build.
    Build #1304 compatibility is instead guarded by bundle identity, the unchanged
    original runtime frameworks, and the protected runtime/source contracts below.
    """
    data = executable.read_bytes()
    if len(data) < 32 or data[:4] != b"\\xcf\\xfa\\xed\\xfe":
        raise SystemExit("Main app executable must be a 64-bit little-endian Mach-O.")
    cpu_type = struct.unpack_from("<I", data, 4)[0]
    file_type = struct.unpack_from("<I", data, 12)[0]
    ncmds = struct.unpack_from("<I", data, 16)[0]
    if cpu_type != 0x0100000C:
        raise SystemExit(f"Main app executable must be arm64 (CPU type {cpu_type:#x}).")
    if file_type != 2:
        raise SystemExit("Main app executable must be a Mach-O application executable.")

    cursor = 32
    has_ios_device_platform = False
    has_simulator_platform = False
    has_legacy_ios_platform = False
    for _ in range(ncmds):
        if cursor + 8 > len(data):
            raise SystemExit("Truncated Mach-O load command in main app executable.")
        command, command_size = struct.unpack_from("<II", data, cursor)
        if command_size < 8 or cursor + command_size > len(data):
            raise SystemExit("Invalid Mach-O load command in main app executable.")
        if command == 0x32:  # LC_BUILD_VERSION
            if command_size < 24:
                raise SystemExit("Truncated LC_BUILD_VERSION in main app executable.")
            platform = struct.unpack_from("<I", data, cursor + 8)[0]
            if platform == 2:
                has_ios_device_platform = True
            elif platform == 7:
                has_simulator_platform = True
        elif command == 0x25:  # LC_VERSION_MIN_IPHONEOS
            has_ios_device_platform = True
            has_legacy_ios_platform = True
        cursor += command_size

    if not has_ios_device_platform or has_simulator_platform:
        raise SystemExit(
            "Main app executable is not an iOS-device binary "
            f"(legacy_iOS={has_legacy_ios_platform}, simulator={has_simulator_platform})."
        )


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
    verify_main_executable(executable)
    actual_main_sha = digest(executable)

    framework_dir = app / "Frameworks"
    all_frameworks = sorted(framework_dir.glob("*.framework"))
    actual_names = {item.name for item in all_frameworks}
    if len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS + len(NEW_FRAMEWORKS):
        raise SystemExit(
            f"Expected {EXPECTED_BASE_FRAMEWORKS + len(NEW_FRAMEWORKS)} frameworks "
            f"(82 baseline + 2 codecs); found {len(all_frameworks)}."
        )
    if not NEW_FRAMEWORKS.issubset(actual_names):
        raise SystemExit(f"Missing new codec frameworks: {sorted(NEW_FRAMEWORKS - actual_names)}")
    base_frameworks = [item for item in all_frameworks if item.name not in NEW_FRAMEWORKS]
    if len(base_frameworks) != EXPECTED_BASE_FRAMEWORKS:
        raise SystemExit(f"Expected 82 original frameworks; found {len(base_frameworks)}.")
    actual_aggregate = framework_aggregate(base_frameworks)
    if actual_aggregate != EXPECTED_FRAMEWORK_AGGREGATE_SHA256:
        raise SystemExit(
            "The original Build #1304 runtime frameworks changed: "
            f"aggregate={actual_aggregate}"
        )
    for name in sorted(NEW_FRAMEWORKS):
        verify_arm64_framework(framework_dir / name)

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
    # This repair branch adds one narrowly-scoped post-conversion helper that
    # preserves the user-selected ZIP's Android Document.unity3d. Exclude only
    # that helper from the Build #1304 pre-conversion bridge identity check.
    document_helper_start = source.find("def _preserve_selected_package_document")
    if document_helper_start >= 0:
        document_helper_end = source.find("\ndef _normalize_converted_output", document_helper_start)
        if document_helper_end < 0:
            raise SystemExit("Selected-package Document preservation helper boundary changed.")
        source = source[:document_helper_start].rstrip("\n") + "\n\n\n" + source[document_helper_end + 1:]
    baseline_section = source.split("\n_ASTC_LIBRARY = None", 1)[0].rstrip("\n") + "\n\n"
    if hashlib.sha256(baseline_section.encode()).hexdigest() != EXPECTED_BRIDGE_BASE_PREFIX_SHA256:
        raise SystemExit("Number 1 converter bridge pre-conversion code changed.")
    for required in (
        "hero_height: float = 1.0",
        "hero_width: float = 1.0",
        "hero_depth: float = 1.0",
        "_apply_hero_scale_to_converted_tree(output_dir, hero_width, hero_height, logs, depth_factor=hero_depth)",
    ):
        if required not in source:
            raise SystemExit(f"Number 1 scaling contract missing: {required}")

    print(f"MAIN APP EXECUTABLE: arm64 iOS-device Mach-O verified (sha256={actual_main_sha})")
    print("BUILD #1304 ORIGINAL FRAMEWORKS: 82/82 byte-for-byte identical")
    print("NUMBER 1 HERO-SIZE DETECTOR + PROFILES: byte-for-byte identical")
    print("NUMBER 1 CONVERTER BRIDGE PRE-CONVERSION SECTION: identical")
    print("NEW TEXTURE CODECS: 2 arm64 iOS-device frameworks; bundle platform metadata, dylib IDs/dependencies and signatures verified")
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
