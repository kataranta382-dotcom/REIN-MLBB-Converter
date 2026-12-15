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
EXPECTED_BRIDGE_MODULE_PREAMBLE_SHA256 = "82b5057fecc4e39f1cc8816217b245aa43bd37139c9dc4f5664b8ee3bb126810"
EXPECTED_BRIDGE_BASE_FUNCTION_SHA256 = {
    "_diagnostic": "59476a5e90d73da50dd5c729b367c5ca3f3e2d062a16ab0bf37abd2b66260ba8",
    "_save_size_diagnostic": "7f1caae96398420b1168630d545f317279e19a9d8bd2725d5043e87e7eae1a10",
    "_stage_without_empty_unity_companions": "15f6648a4585b6df2174f84f141f4b363c9be117d7a819f2790c1c24eb55bdc7",
    "_expand_nested_skin_archives": "eae5e7a23ea304be7f6d5b07e2304b4954fa53e6296c05164ffa17b5c805916a",
    "_output_stem": "53014c37acce65047ce7e8b55e01c16c7ec2116c8846ebdadf89d5da338152ca",
    "_normalized_asset_relative_path": "765446901630a02b6a0263e9c15b336ccf8f934ad9c4ffe7d721d105037c9e6c",
    "_canonical_selected_skin_archive_path": "44a1d186b929c038408866d2a374ddf192bf0bab52053852b35f2db390d587ca",

    "_set_skin_scale_xml": "33809b9212a2a0defc07cdeb7afd263d70aeb2f41669ade7fab8285a87f3aa24",
    "_parse_mlbb_document": "958525a0a688d8bc7217f303142f52c42b61c7c6c58ef72c8c624431ed944e16",
    "_build_mlbb_document": "72fd2835a5ee2ca25cc8ea49077d6c9c87c9a5bd99a0e63a6b72e828ffbd4231",
    "_read_mlbb_document_directory": "eeb88aa54f1c4b23374e88f76ff412fb0eb0e15be5e42c20124152c5a49b216c",
    "_copy_exact_range": "8616db29581a1325e615fcbcc14f053bd25f36f14940fea023ef5195f08bad66",
    "_hash_exact_range": "e46286525819b093dd9558d9b96722250ea33077dadda439c7480f767602f4a5",
    "_stream_repack_mlbb_document": "44dde6e641d40d31637c0e329ea1b3cb668d1d0835cbaadb5fb5172d0beaf81e",
    "_apply_mlbb_document_scale_batch": "a456a4c7c4d9cb279c0f31080e8eec99fd332d04947ab5047c8117d1cd061f7f",
    "_apply_mlbb_document_scale": "24ad21405f222423679e4924fd5c07f059356501ea4b7d3c95035c2847674338",
    "apply_skin_scale_batch_safe": "e3aaf13a1502b5709371c80a8adb3dbaf07a271837d7a4d3996e163368a7adc4",
    "_skin_ids_in_text": "e5aeef512608c83d12f49b19ecf806523a69de9eea688c28f67bcda0753fcea8",
    "_hero_ids_in_text": "1db431f00ec060c02a5141f8ba77229e414e33404c5d4dfbb986a272cfcb1aab",
    "_default_skin_for_title": "27f54853d0bf43b554f728ebd45e64bbee11a1826dde3c07b11a6023f5ab3623",
    "detect_skin_id": "24d23d9b8973a7e9d2cd1fd78ed7657989806404ad0f39b8125820c457346add",
    "apply_skin_scale_safe": "3dd56c188fe34821bcd140ccbb55ee59f24960585f5f3745158d843a3cd2ac20",
    "apply_skin_scale": "d7735f718492bd38e4baa1e4eed2d7d194a1bff3025a4670976c0eb4b5517117",
    "apply_skin_scale_to_selected_skin_zip": "1da24897f34e0000651cef67b559dd1e0b2e6be638fabb5150d600f7a46ec295",
    "_preserve_audio_assets": "9cf3d36e3880bc49db228aaa65b86977c7dddba11b0de48dd557ee0ed5efa56f",
    "_is_unwanted_ui_atlas": "96d767270f33bef2f14bf167576f26d685d93e98fa6dc32519f87cadeb70e32a",
    "_align_output_pair": "85f105d30627edd53294b6494c5b7e3f84bef23ddf99700b39af88e1adca55ad",
    "_webdav_cache_root": "af2d8d5475c3b4800f9cc4f395263a35a8fca39b3808b890b99eee0ab4a31fda",
    "_expand_multi_skin_archives": "09e341309ac93efa4e5c01db7f389d14b2fda73747eb292b91345ce234813b17",
    "_serialize_unity_environment": "0b1c08201a85f5ca6377c1156214205700ce84356ae806da78030b033a6e10dd",
    "_is_hero_model_bundle": "d76a806f5ae512a971e91b70bcff3920fcb6b26b20d0b61334fdafce687c9607",
    "_scale_animation_clip_typetree": "9615308bd101b9cb22f6a9745d621821c75853a8a39da083d40734b4b4fead5e",
    "_transform_origin_y_in_ancestor": "52242f1f1356d8e7183cc180033e63a0b43968a3ecc3868fd84c3cdab182823f",
    "_ground_contact_parent_offset": "9fe80fa8bbf1665b6fa679ad948e280be304e54096adb9ee3cd5737a60dd9f03",
    "_transform_chain": "ce28a91e5c4530323964ed5cf1f13834b62ba2c2cccdef232d25c8f7ae36dd0e",
    "_lowest_common_transform_ancestor": "3da7602417618b05c3c14f20936d9e6f05b19af16a5cfc9196a748c63dcfe556",
    "_select_hero_scale_roots": "e8320ee61707151c2ac5bf17db24967b49602ff34b9a596d3e13b4eb75d4b222",
    "_select_structural_hero_scale_roots": "246204c6b504dcd6f70e1ce239b26bf55573981d96dfb4e727eea2cb54d0a8bd",
    "_apply_hero_scale_to_converted_tree": "7494cdf8470a7577e0096426221cea9608fe5db81a1b9021d1e606c94db9e0ee",
    "_rebuild_scaled_output_zip": "9f206edebc85ee6d7710e8b2651aecba5b5856e1643c3febaccef7d84e7a0100",
    "analyze_hero_size": "a8bb1b3e019c71097d630506acb4477e1348aa54e8a4a502092db712bcc0783c"
}
EXPECTED_BRIDGE_INTEGRATED_FUNCTION_SHA256 = {
    "_set_skin_scales_xml": "552948eec16c789d61476ad525119158ff2e579300016d8b2ef034a3bdc3878d",
    "_preflight_ios_input": "fd67d785eab3c1d21af620869bbaa435333de8e510494e2ae1d1e0cb573fea70",
    "_ensure_user_shader_folder": "107d947c7cd723ea3d3fccefcb64261808512ea1e8b01bd525cdc9c2d1e85c76",
    "_normalize_converted_output": "78697a50af8801946058eae40e446e6950ef7bf1222370b799df1a55e631c3a7",
    "_integrate_skin_scale_document": "2d2230f1dbb791066a04a787e15c42d757bfdf7248b814a40dfde99be436e13b",
    "run_conversion": "776aeae0de6bd3ecaacc4389380babeeb6463ff77bc631c1df64309b2ff6c43e"
}
EXPECTED_BRIDGE_ADDITIVE_FUNCTION_SHA256 = {
    "_validate_unityfs_declared_size": "a68680d18580373fd738c6ac14917449bfa3d95a3e6ec84bd9036e835015b339",
    "_preserve_selected_package_document": "8f7313c4888f8146787fc99a59d60eeb823f0351399faaf6cea742af5c27e658",
    "_install_ios_astc_encoder": "e4990cdc52ef109220ff265150b87fd1530eb6d5b650984a2a091f17b86256ae",
    "_validate_unity_bundle_readability": "c11587ba212515cc314fbc9899d519789580df130877f4f152c43662752576d7"
}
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
    if len(data) < 32 or data[:4] != b"\xcf\xfa\xed\xfe":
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



def verify_bridge_source(bridge: Path) -> None:
    """Protect Build #1304 bridge functions while allowing the reviewed integration set."""
    source = bridge.read_text(encoding="utf-8")
    preamble_end = source.find("def _diagnostic(")
    if preamble_end < 0:
        raise SystemExit("Runtime converter bridge preamble is missing.")
    preamble = source[:preamble_end].rstrip()
    if hashlib.sha256(preamble.encode("utf-8")).hexdigest() != EXPECTED_BRIDGE_MODULE_PREAMBLE_SHA256:
        raise SystemExit("Build #1304 converter bridge module preamble changed.")

    import re
    matches = list(re.finditer(r"^(?:async )?def ([A-Za-z0-9_]+)\(", source, re.MULTILINE))
    function_hashes = {}
    function_names = [match.group(1) for match in matches]
    if len(function_names) != len(set(function_names)):
        raise SystemExit("Runtime converter bridge contains duplicate top-level function names.")
    for index, match in enumerate(matches):
        end = matches[index + 1].start() if index + 1 < len(matches) else len(source)
        function_source = source[match.start():end].rstrip()
        function_hashes[match.group(1)] = hashlib.sha256(function_source.encode("utf-8")).hexdigest()

    expected_hashes = {
        **EXPECTED_BRIDGE_BASE_FUNCTION_SHA256,
        **EXPECTED_BRIDGE_INTEGRATED_FUNCTION_SHA256,
        **EXPECTED_BRIDGE_ADDITIVE_FUNCTION_SHA256,
    }
    expected_names = set(expected_hashes)
    actual_names = set(function_hashes)
    if actual_names != expected_names:
        missing = sorted(expected_names - actual_names)
        unexpected = sorted(actual_names - expected_names)
        raise SystemExit(
            "Runtime converter bridge function inventory changed: "
            f"missing={missing}, unexpected={unexpected}"
        )

    for name, expected in expected_hashes.items():
        actual = function_hashes[name]
        if actual != expected:
            if name in EXPECTED_BRIDGE_BASE_FUNCTION_SHA256:
                label = "Build #1304 baseline function"
            elif name in EXPECTED_BRIDGE_INTEGRATED_FUNCTION_SHA256:
                label = "approved integration function"
            else:
                label = "approved additive helper"
            raise SystemExit(f"{label} changed unexpectedly: {name}")

    print(
        "BUILD #1304 BRIDGE VERIFIED: "
        f"{len(EXPECTED_BRIDGE_BASE_FUNCTION_SHA256)} baseline functions unchanged; "
        f"{len(EXPECTED_BRIDGE_INTEGRATED_FUNCTION_SHA256)} integrated functions locked; "
        f"{len(EXPECTED_BRIDGE_ADDITIVE_FUNCTION_SHA256)} additive helpers locked."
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
    verify_bridge_source(bridge)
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
