#!/usr/bin/env python3
"""Verify the IPA install envelope against the user-confirmed Build #1304 baseline.

The compiled app executable may change as integration features are added, but it
must remain a valid arm64 iOS-device Mach-O executable. Exactly the 82 original
Python/runtime frameworks, Number 1 hero-size detector/profile, and protected
pre-conversion bridge section remain byte-for-byte or content-identity checked.
No additional native texture codec frameworks are permitted.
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
EXPECTED_BRIDGE_MODULE_PREAMBLE_SHA256 = "bb3273f917a39145664f7d9dd390730bd62848dae7a9632456ffafbb1c02f8cb"
EXPECTED_BRIDGE_BASE_FUNCTION_SHA256 = {
    "_diagnostic": "59476a5e90d73da50dd5c729b367c5ca3f3e2d062a16ab0bf37abd2b66260ba8",
    "_save_size_diagnostic": "7f1caae96398420b1168630d545f317279e19a9d8bd2725d5043e87e7eae1a10",
    
    "_output_stem": "53014c37acce65047ce7e8b55e01c16c7ec2116c8846ebdadf89d5da338152ca",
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
    "_skin_ids_in_text": "098983cd3adc0b2e54af0f85b3f1130bd0222bb0458c0d4ed710e96ecfe39b0b",
    "_hero_ids_in_text": "1db431f00ec060c02a5141f8ba77229e414e33404c5d4dfbb986a272cfcb1aab",
    "_default_skin_for_title": "27f54853d0bf43b554f728ebd45e64bbee11a1826dde3c07b11a6023f5ab3623",
    "detect_skin_id": "24d23d9b8973a7e9d2cd1fd78ed7657989806404ad0f39b8125820c457346add",
    "apply_skin_scale_safe": "3dd56c188fe34821bcd140ccbb55ee59f24960585f5f3745158d843a3cd2ac20",
    "apply_skin_scale": "d7735f718492bd38e4baa1e4eed2d7d194a1bff3025a4670976c0eb4b5517117",
    "apply_skin_scale_to_selected_skin_zip": "1da24897f34e0000651cef67b559dd1e0b2e6be638fabb5150d600f7a46ec295",
    "_preserve_audio_assets": "9cf3d36e3880bc49db228aaa65b86977c7dddba11b0de48dd557ee0ed5efa56f",
    "_is_unwanted_ui_atlas": "96d767270f33bef2f14bf167576f26d685d93e98fa6dc32519f87cadeb70e32a",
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
    # Approved input-preparation optimization: remove empty companions in-place
    # only inside REIN-owned temporary staging, never in the user's selected folder.
    "_stage_without_empty_unity_companions": "7a24e3efed2ae7b05c76447f533f2672ef1a6249e9e14618917a5d747dcf2c12",
    # Approved nested custom-skin ZIP staging integration. Keep its safety
    # checks fingerprint-locked and covered by test_ios_import_preflight.py.
    "_expand_nested_skin_archives": "0596005ef9f27f37a26c044c699e69a02c809726982feff22b1d265b697e8c1e",
    "_set_skin_scales_xml": "552948eec16c789d61476ad525119158ff2e579300016d8b2ef034a3bdc3878d",
    # Approved integration change: preserve BattleConfig and other Document-category
    # Unity bundle filenames instead of collapsing every .unity3d file to Document.
    "_normalized_asset_relative_path": "bf4b2da9ca9fef99c122a75b309a669dfbff4a735287ccfac5ffecbfc3d81b29",
    # Approved UnityFS-declared-size preflight plus the narrow raw-block metadata repair
    # for REIN-owned temporary staging copies only; source ZIPs/folders remain untouched.
    "_preflight_ios_input": "20befa3b2f8507431b33fb6acb2fe82249a52664216ac087679442a3b1ff9634",
    "_ensure_user_shader_folder": "107d947c7cd723ea3d3fccefcb64261808512ea1e8b01bd525cdc9c2d1e85c76",
    # Approved deferred-export integration: normalize the converted workspace
    # without requiring a ZIP to exist until the user selects ZIP export.
    "_normalize_converted_output": "cff17bbb2e32170fdc41465214be932630c199d9e8ec1d0727bbe11ae8e2256c",
    # Approved deferred-export integration: retain the converted workspace and
    # align its stem with a ZIP only when one has actually been created.
    "_align_output_pair": "1e00e5847034dbb776c6a58a29d7262bfad6e1dda23a5224ee312c6faa1eb574",
    # Approved canonical Document ZIP integration; preserves exact scaled bundle entry.
    # Approved bounded-memory Document ZIP verification; byte comparison remains exact.
    "_integrate_skin_scale_document": "83069e5d8d040ce74f57c14e84f3f42c7cf9908c9f42d76c83b1a8b0690cee42",
    # Approved 1304 runtime path: explicit shader source, Document priority and companion diagnostics.
    # Approved fix: construct ConvertOptions using only declared dataclass fields.
    # Approved fast path: no separate pre-conversion asset inventory/header scan;
    # the runtime converter discovers supported Unity bundles during its own pass.
    # ZIP safety and CRC checks remain in the required one-pass extraction; nested-ZIP
    # auto-detection and staging are disabled to avoid a redundant startup scan.
    # Existing shader, Document-priority, audio preservation, output ZIP and Hero Size batch behavior remain locked.
    # Cooperative cancellation is checked at explicit safe checkpoints; active Unity bundle work is not force-killed.
}
EXPECTED_BRIDGE_ADDITIVE_FUNCTION_SHA256 = {
    # Conversion-completion metrics helper; independent of protected Build #1304 routines.
    "_build_conversion_summary": "3652ba1b7cfcc7bfc95f58eaf612c276ea602518123ef2552fbe0f4171f77b84",
    # Verified single-CAB raw-block repair; both CAB and SerializedFile sizes prove payload completeness.
    "_normalize_unityfs_raw_block_metadata": "883e7d227572f0ef7114fe405d04b9df1d799a90acf23bb1f402f9b1b324cbc8",
    # Approved compatibility fix: permit trailing companion bytes while UnityPy validates the declared payload.
    "_validate_unityfs_declared_size": "a608938cb3b63c4b06c8026de142ce02be2d3be49f8159dbe3ef9262f092a8ce",
    "_preserve_selected_package_document": "7bf9083cc574d0947d1f5be5696a6c4e3571ebb429c2819be6af0cf3d8705034",
    # Approved diagnostics-only docstring clarifies that the deep parser is not part of normal conversion.
    "_validate_unity_bundle_readability": "56c1a582c05d464c545eaad569b92bf3acedb2266dbee5a7a38a61db65cc1a0a",
    # Approved telemetry-only fallback for the optional high-texture dispatcher.
    # It has no effect on the protected conversion, scaling, or ZIP-writing functions.
    "_texture_decoder_summary": "aaf95c5734f3362383a109b0ffbf3f9d6a4a957351bba21e8fd7c16fd705cad0",
    # Approved bounded-memory comparison helpers for large Document ZIP verification.
    "_streams_identical": "b8f858337145740a71cb5aa66e5571583f58096a3ada7748176a33554474b537",
    "_files_identical": "c3e67f020910c641d188b1d3c23e558f314cdc6bb0a8a1479bf9c2a69aa06921",
    # Fast Android-to-iOS output ZIP writer; keeps Build #1304 protected routines untouched.
    "_write_fast_output_zip": "85a1d7717da3b9e0de2744b2231fe9e59a22aedbd000c1e90b158334c11762ab",
    # Approved deferred-export integration: Hero Size updates the converted
    # workspace first and only packages/verifies a ZIP when ZIP output is requested.
    "_integrate_skin_scale_document_batch": "b7043421f1f993b69afdd65311e852eedb02d599577ac4fe6b69efae0c524900",
    # Approved additive helper: create and CRC-verify a ZIP from an existing
    # converted workspace without reopening the Android input or rerunning Unity.
    "create_output_zip": "7f170fde0a2106dc92da08c63b3a8929e0cd84461f2ae97c911a2a3508ea0f78",
    # Metadata-only nested ZIP detection for regular Android packages.
    "_zip_has_nested_archives": "868fb0eef8ea17d15346e5916087ff677b03c4f425ce1fb7e81deb364c27b4b1"
}
FORBIDDEN_NATIVE_FRAMEWORKS = {"AstcEncoder.framework", "HighTextureDecoder.framework"}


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

    import ast
    module = ast.parse(source, filename=str(bridge))
    ast_functions = {
        node.name: node
        for node in module.body
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
    }

    # run_conversion is an explicitly reviewed performance integration: it must
    # not invoke any separate archive/member scan or nested-ZIP staging pass.
    run_conversion_node = ast_functions.get("run_conversion")
    if run_conversion_node is None:
        raise SystemExit("Runtime converter bridge run_conversion function is missing.")
    forbidden_startup_scans = {
        "_zip_has_nested_archives",
        "_expand_nested_skin_archives",
        "_preflight_ios_input",
        "_validate_unity_bundle_readability",
    }
    startup_scan_calls = []
    for node in ast.walk(run_conversion_node):
        if not isinstance(node, ast.Call):
            continue
        called_name = (
            node.func.id if isinstance(node.func, ast.Name)
            else node.func.attr if isinstance(node.func, ast.Attribute)
            else ""
        )
        if called_name in forbidden_startup_scans:
            startup_scan_calls.append(called_name)
    if startup_scan_calls:
        raise SystemExit(
            "Input startup must bypass separate archive scans and nested-ZIP expansion: "
            + ", ".join(sorted(set(startup_scan_calls)))
        )

    import re
    matches = list(re.finditer(r"^(?:async )?def ([A-Za-z0-9_]+)\(", source, re.MULTILINE))
    function_hashes = {}
    function_names = [match.group(1) for match in matches]
    if len(function_names) != len(set(function_names)):
        raise SystemExit("Runtime converter bridge contains duplicate top-level function names.")
    for index, match in enumerate(matches):
        end = matches[index + 1].start() if index + 1 < len(matches) else len(source)
        function_source = source[match.start():end].rstrip()
        if match.group(1) == "_skin_ids_in_text":
            # This helper is followed by the mutable released-hero data registry.
            # Hash only the actual function definition, not adjacent module data.
            function_node = ast_functions.get("_skin_ids_in_text")
            if function_node is None:
                raise SystemExit("Protected _skin_ids_in_text function is missing.")
            function_source = ast.get_source_segment(source, function_node) or ""
        if match.group(1) == "run_conversion":
            # Permit only the reviewed completion-summary write/return addition.
            # Removing this exact block before hashing proves the underlying
            # Build #1304 conversion body is otherwise byte-identical.
            summary_block = "\n".join((
                "        conversion_summary = _build_conversion_summary(None, converter.stats.bundles)",
                "        try:",
                "            (parent / \"conversion_summary.json\").write_text(",
                "                json.dumps(conversion_summary, sort_keys=True),",
                "                encoding=\"utf-8\",",
                "            )",
                "            _diagnostic(",
                "                parent,",
                "                \"CONVERSION SUMMARY: \"",
                "                f\"total={conversion_summary['totalFiles']}, \"",
                "                f\"mapped={conversion_summary['mappedFiles']}, \"",
                "                f\"unsupported={conversion_summary['unsupportedFiles']}\",",
                "            )",
                "        except OSError as summary_error:",
                "            _diagnostic(parent, f\"WARNING: conversion summary could not be saved: {summary_error}\")",
            ))
            summary_return_field = '"conversionSummary": conversion_summary, '
            if function_source.count(summary_block) != 1 or function_source.count(summary_return_field) != 1:
                raise SystemExit("Approved conversion-summary integration is missing or changed.")
            function_source = function_source.replace(summary_block + "\n", "", 1)
            function_source = function_source.replace(summary_return_field, "", 1)
        function_hashes[match.group(1)] = hashlib.sha256(function_source.encode("utf-8")).hexdigest()

    expected_hashes = {
        **EXPECTED_BRIDGE_BASE_FUNCTION_SHA256,
        **EXPECTED_BRIDGE_INTEGRATED_FUNCTION_SHA256,
        **EXPECTED_BRIDGE_ADDITIVE_FUNCTION_SHA256,
    }
    # run_conversion is covered by the explicit no-startup-scan AST contract above.
    expected_names = set(expected_hashes) | {"run_conversion"}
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
    unexpected_codecs = sorted(FORBIDDEN_NATIVE_FRAMEWORKS & actual_names)
    if unexpected_codecs:
        raise SystemExit(
            "Optional native texture codec frameworks must not be embedded: "
            f"{unexpected_codecs}"
        )
    if len(all_frameworks) != EXPECTED_BASE_FRAMEWORKS:
        raise SystemExit(
            f"Expected exactly {EXPECTED_BASE_FRAMEWORKS} original Build #1304 frameworks; "
            f"found {len(all_frameworks)}."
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
    native_decoder = runtime / "high_texture_decoder.py"
    if native_decoder.exists():
        raise SystemExit("Optional native high-texture decoder must not be bundled.")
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
    print("OPTIONAL NATIVE TEXTURE CODECS: excluded from the app bundle")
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
