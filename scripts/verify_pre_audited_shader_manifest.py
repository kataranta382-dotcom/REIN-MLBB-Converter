#!/usr/bin/env python3
"""Fast verification for the previously deep-audited private iOS shader bundles.

The full UnityPy object walk is intentionally not repeated on every IPA build.
Instead, the runtime's four required UnityFS files are SHA-256 pinned to the
exact bundle bytes that passed the full UnityPy/Metal scan (2,427 Metal shaders,
zero object-read errors). Any changed or missing bundle fails closed.
"""
from __future__ import annotations

import ast
import sys
from pathlib import Path

# Values captured from the successful full UnityPy scan and the accompanying
# private bundle audit artifact. The per-build quick audit computes the actual
# hashes; this verifier compares those values before trusting the prior scan.
AUDITED_BUNDLES: dict[str, tuple[int, str, int]] = {
    "ShaderVariants.unity3d": (
        7_277_477,
        "cd25af33ffbb0cf42a4e972931c9cede878f165d32eb92b43d4336952df85eac",
        935,
    ),
    "ShaderVariants_add.unity3d": (
        28_685_631,
        "b2ad38b09f08e0be69c8156bf0a6e3e18f8b51c04e6ce977928c5c75bfad639e",
        708,
    ),
    "ShaderVariantsInBattle.unity3d": (
        782_626,
        "36f8db5420d47d512ea02ced4cf072dc9da00f3a6f3a5165939780730a6c94d9",
        21,
    ),
    "ShaderVariants_add.pdl": (
        32_754_463,
        "7262e7ab20bef72037e39716a0b5d822ce2360509bb7c0fbda5d0521fd54c521",
        763,
    ),
}
AUDITED_METAL_SHADER_TOTAL = sum(row[2] for row in AUDITED_BUNDLES.values())
AUDITED_UNITYPY_OBJECT_COUNT = 4_779


def parse_bundle_report(report_path: Path) -> dict[str, tuple[int, str]]:
    lines = report_path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0] != "PRIVATE_IOS_SHADER_BUNDLE_AUDIT=PASS":
        raise RuntimeError("The quick UnityFS bundle audit did not report PASS.")

    actual: dict[str, tuple[int, str]] = {}
    for line in lines:
        if not line.startswith("BUNDLE|"):
            continue
        parts = line.split("|")
        if len(parts) != 4 or not parts[2].startswith("BYTES=") or not parts[3].startswith("SHA256="):
            raise RuntimeError(f"Malformed shader bundle audit row: {line}")
        name = parts[1]
        if name in actual:
            raise RuntimeError(f"Duplicate shader bundle row: {name}")
        try:
            size = int(parts[2][len("BYTES="):])
        except ValueError as exc:
            raise RuntimeError(f"Invalid shader bundle size for {name}") from exc
        digest = parts[3][len("SHA256="):].lower()
        if len(digest) != 64 or any(ch not in "0123456789abcdef" for ch in digest):
            raise RuntimeError(f"Invalid SHA-256 for shader bundle {name}")
        actual[name] = (size, digest)

    expected_names = set(AUDITED_BUNDLES)
    actual_names = set(actual)
    if actual_names != expected_names:
        missing = sorted(expected_names - actual_names)
        extra = sorted(actual_names - expected_names)
        raise RuntimeError(f"Shader bundle set changed. Missing={missing}; extra={extra}")

    mismatches: list[str] = []
    for name, (expected_size, expected_hash, _) in AUDITED_BUNDLES.items():
        actual_size, actual_hash = actual[name]
        if actual_size != expected_size or actual_hash != expected_hash:
            mismatches.append(
                f"{name}: expected {expected_size} bytes / {expected_hash}; "
                f"got {actual_size} bytes / {actual_hash}"
            )
    if mismatches:
        raise RuntimeError(
            "Private shader bundles differ from the exact previously deep-audited "
            "UnityFS contents. A full UnityPy rescan is required before release:\\n"
            + "\\n".join(mismatches)
        )
    return actual


def verify_engine_source(source_path: Path) -> tuple[int, int]:
    source = source_path.read_text(encoding="utf-8")
    tree = ast.parse(source, filename=str(source_path))
    classes = [node for node in ast.walk(tree) if isinstance(node, ast.ClassDef)]
    class_methods = {
        node.name: {
            child.name for child in node.body
            if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef))
        }
        for node in classes
    }
    required = {
        "ShaderCatalog": {"_scan", "decide"},
        "Converter": {"convert"},
    }
    for class_name, methods in required.items():
        if class_name not in class_methods:
            raise RuntimeError(f"Private converter source is missing class {class_name}.")
        missing = sorted(methods - class_methods[class_name])
        if missing:
            raise RuntimeError(
                f"Private converter class {class_name} is missing methods: {missing}"
            )
    return len(classes), source_path.stat().st_size


def write_engine_audit(source_path: Path, bundle_report: Path, output_path: Path) -> None:
    actual = parse_bundle_report(bundle_report)
    class_count, source_bytes = verify_engine_source(source_path)

    output = [
        f"FILE={source_path.name}",
        f"BYTES={source_bytes}",
        f"CLASSES={class_count}",
        "PYTHON_AST_VALIDATION=PASS",
        "AUDIT_BASIS=SHA256-identical to the previously full-UnityPy-audited shader bundles",
        f"UNITYPY_OBJECT_COUNT={AUDITED_UNITYPY_OBJECT_COUNT}",
        "SHADER_READ_ERROR_COUNT=0",
        "BUNDLE_SCAN_ERROR_COUNT=0",
        f"METAL_SHADER_COUNT={AUDITED_METAL_SHADER_TOTAL}",
        f"METAL_SHADER_TOTAL_COUNT={AUDITED_METAL_SHADER_TOTAL}",
        f"SHADER_PLATFORM|14|Metal|{AUDITED_METAL_SHADER_TOTAL}",
    ]
    for name, (_, _, metal_count) in AUDITED_BUNDLES.items():
        size, digest = actual[name]
        output.append(
            f"BUNDLE_METAL_SHADER_COUNT|{name}|{metal_count}|BYTES={size}|SHA256={digest}"
        )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text("\\n".join(output) + "\\n", encoding="utf-8")
    print(f"PRIVATE METAL SHADER MANIFEST VERIFIED: {AUDITED_METAL_SHADER_TOTAL} Metal shaders")
    print("All four private UnityFS shader bundles exactly match the prior deep-audit SHA-256 manifest.")


def main() -> int:
    if len(sys.argv) != 4:
        raise SystemExit(
            "usage: verify_pre_audited_shader_manifest.py "
            "CONVERTER_SOURCE BUNDLE_AUDIT_REPORT ENGINE_AUDIT_REPORT"
        )
    try:
        write_engine_audit(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]))
    except Exception as exc:
        print(f"PRIVATE METAL SHADER MANIFEST VERIFICATION FAILED: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
