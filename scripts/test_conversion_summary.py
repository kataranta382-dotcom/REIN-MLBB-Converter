#!/usr/bin/env python3
from __future__ import annotations
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("rein_converter_bridge", ROOT / "python" / "converter_bridge.py")
bridge = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(bridge)
summary = bridge._build_conversion_summary({"unityBundles": 201, "opaqueUnityCompanions": 1}, 201)
assert summary == {"totalFiles": 202, "mappedFiles": 201, "unsupportedFiles": 1, "unsupportedPolicy": "preserved_unchanged"}
empty = bridge._build_conversion_summary({"unityBundles": 0, "opaqueUnityCompanions": 0}, 0)
assert empty["totalFiles"] == empty["mappedFiles"] == empty["unsupportedFiles"] == 0
fast_path = bridge._build_conversion_summary(None, 201)
assert fast_path == {"totalFiles": 201, "mappedFiles": 201, "unsupportedFiles": 0, "unsupportedPolicy": "preserved_unchanged"}
print("CONVERSION SUMMARY COUNTS AND PRESERVED COMPANION REGRESSION PASSED")
