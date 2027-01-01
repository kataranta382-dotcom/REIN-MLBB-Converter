#!/usr/bin/env python3
"""Regression tests for the Build #1304 converter-bridge install-envelope gate."""
from __future__ import annotations

import importlib.util
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERIFIER_PATH = ROOT / "scripts" / "verify_1304_install_envelope.py"
BRIDGE_PATH = ROOT / "python" / "converter_bridge.py"

spec = importlib.util.spec_from_file_location("rein_install_verifier", VERIFIER_PATH)
if spec is None or spec.loader is None:
    raise SystemExit("Could not load the Build #1304 install verifier.")
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)

# The checked-in integration source must match the reviewed baseline/integration
# function inventory exactly.
verifier.verify_bridge_source(BRIDGE_PATH)

# A modified protected baseline function must be rejected.
source = BRIDGE_PATH.read_text(encoding="utf-8")

# Released-hero records may grow without mutating the protected helper above them.
registry_mutation = source.replace('"hero":"Dori"', '"hero":"Dori Updated"', 1)
if registry_mutation == source:
    raise SystemExit("Hero registry mutation fixture did not apply.")
with tempfile.TemporaryDirectory(prefix="rein-1304-registry-") as directory:
    candidate = Path(directory) / "converter_bridge.py"
    candidate.write_text(registry_mutation, encoding="utf-8")
    verifier.verify_bridge_source(candidate)

# The normalized ZIP writer validates the common output path. A second full
# CRC scan is required only after hero scaling actually rebuilds the ZIP.
import ast
tree = ast.parse(source, filename=str(BRIDGE_PATH))
run_conversion_node = next(
    node for node in tree.body
    if isinstance(node, ast.FunctionDef) and node.name == "run_conversion"
)
run_conversion_source = ast.get_source_segment(source, run_conversion_node) or ""

required_progress_markers = (
    "PROGRESS 1%: Preparing conversion environment...",
    "PROGRESS 2%: One-pass input extraction (no pre-scan)...",
    "PROGRESS 3%: Input accepted; one-pass extraction starts in converter.",
    "ZIP pre-scan disabled: selected package passed directly to one-pass extraction.",
    "TIMING input preparation total:",
    "PROGRESS 4%: Input ready; loading Unity conversion engine...",
)
missing_progress_markers = [
    marker for marker in required_progress_markers
    if marker not in run_conversion_source
]
if missing_progress_markers:
    raise SystemExit(
        "Conversion startup progress/timing diagnostics are incomplete: "
        + ", ".join(missing_progress_markers)
    )
startup_scan_calls = []
for node in ast.walk(run_conversion_node):
    if not isinstance(node, ast.Call):
        continue
    called_name = (
        node.func.id if isinstance(node.func, ast.Name)
        else node.func.attr if isinstance(node.func, ast.Attribute)
        else ""
    )
    if called_name in {
        "_zip_has_nested_archives",
        "_expand_nested_skin_archives",
        "_preflight_ios_input",
        "_validate_unity_bundle_readability",
    }:
        startup_scan_calls.append(called_name)
if startup_scan_calls:
    raise SystemExit(
        "run_conversion still performs a redundant startup scan: "
        + ", ".join(sorted(set(startup_scan_calls)))
    )
scaled_roots_guards = [
    node for node in ast.walk(run_conversion_node)
    if isinstance(node, ast.If)
    and isinstance(node.test, ast.Name)
    and node.test.id == "scaled_roots"
]
crc_checks = [
    node for node in ast.walk(run_conversion_node)
    if isinstance(node, ast.Call)
    and isinstance(node.func, ast.Attribute)
    and node.func.attr == "testzip"
]
# There are two intentional "if scaled_roots" blocks: the first rebuilds the
# archive and the later one validates that rebuilt archive. Do not assume the
# first matching guard owns the CRC call.
crc_validation_guards = [
    guard for guard in scaled_roots_guards
    if crc_checks and any(node is crc_checks[0] for node in ast.walk(guard))
]
rebuild_guards = [
    guard for guard in scaled_roots_guards
    if any(
        isinstance(node, ast.Call)
        and (
            (isinstance(node.func, ast.Name) and node.func.id == "_rebuild_scaled_output_zip")
            or (isinstance(node.func, ast.Attribute) and node.func.attr == "_rebuild_scaled_output_zip")
        )
        for node in ast.walk(guard)
    )
]
if (
    not scaled_roots_guards
    or len(crc_checks) != 1
    or len(crc_validation_guards) != 1
    or len(rebuild_guards) != 1
    or rebuild_guards[0].lineno >= crc_validation_guards[0].lineno
    or "_normalize_converted_output(" not in run_conversion_source
):
    raise SystemExit(
        "Conversion output must reuse the normalization CRC check unless hero scaling rebuilds the ZIP."
    )
mutated = source.replace(
    "def _diagnostic(output_path: str | Path, message: str) -> None:",
    "def _diagnostic(output_path: str | Path, message: str, unexpected: bool = False) -> None:",
    1,
)
if mutated == source:
    raise SystemExit("Protected-function mutation fixture did not apply.")
with tempfile.TemporaryDirectory(prefix="rein-1304-bridge-") as directory:
    candidate = Path(directory) / "converter_bridge.py"
    candidate.write_text(mutated, encoding="utf-8")
    try:
        verifier.verify_bridge_source(candidate)
    except SystemExit as exc:
        if "changed unexpectedly: _diagnostic" not in str(exc):
            raise
    else:
        raise SystemExit("Verifier accepted a modified Build #1304 baseline function.")

# An unreviewed top-level function must also be rejected.
with tempfile.TemporaryDirectory(prefix="rein-1304-inventory-") as directory:
    candidate = Path(directory) / "converter_bridge.py"
    candidate.write_text(source + "\n\ndef unreviewed_runtime_helper():\n    return True\n", encoding="utf-8")
    try:
        verifier.verify_bridge_source(candidate)
    except SystemExit as exc:
        if "function inventory changed" not in str(exc):
            raise
    else:
        raise SystemExit("Verifier accepted an unreviewed runtime bridge function.")

print("BUILD #1304 BRIDGE VERIFIER REGRESSION TESTS PASSED")
