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
