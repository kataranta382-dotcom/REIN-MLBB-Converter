#!/usr/bin/env python3
"""Smoke-test the exact top-level module import path used by PythonKit on iOS."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PYTHON_DIR = ROOT / "python"
sys.path.insert(0, str(PYTHON_DIR))

import skin_replacement_bridge  # noqa: E402

assert callable(skin_replacement_bridge.load_bundled_catalog_rows), (
    "The iOS top-level import path must expose load_bundled_catalog_rows."
)

response = skin_replacement_bridge.merge_skin_packages_json(
    str(ROOT / "missing-base.zip"),
    str(ROOT / "missing-donor.zip"),
    str(ROOT / "missing-output.zip"),
)
result = json.loads(response)
assert result.get("ok") is False, result
assert "error" in result and result["error"], result

print("PASS: iOS top-level Skin Replacement module import and structured error response.")
