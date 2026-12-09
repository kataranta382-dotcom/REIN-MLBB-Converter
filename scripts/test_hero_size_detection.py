#!/usr/bin/env python3
"""Unit tests for automatic hero size detection and reference calibration."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
import hero_size_detection as detector


def test_transform_chain_includes_renderer_and_model_root_scale():
    hierarchy = {
        1: {
            "parent_id": 0,
            "tree": {
                "m_LocalScale": {"x": 2, "y": 2, "z": 2},
                "m_LocalRotation": {"x": 0, "y": 0, "z": 0, "w": 1},
                "m_LocalPosition": {"x": 0, "y": 0, "z": 0},
            },
        },
        2: {
            "parent_id": 1,
            "tree": {
                "m_LocalScale": {"x": 1, "y": 1, "z": 1},
                "m_LocalRotation": {"x": 0, "y": 0, "z": 0, "w": 1},
                "m_LocalPosition": {"x": 1, "y": 0, "z": 0},
            },
        },
    }
    point = detector._transform_point_to_root((1, 0, 0), 2, 1, hierarchy)
    assert point == (4.0, 0.0, 0.0)


def test_rotation_is_applied_to_local_mesh_bounds():
    rotated = {
        "m_LocalScale": {"x": 1, "y": 1, "z": 1},
        "m_LocalRotation": {"x": 0, "y": 0, "z": 0.7071067811865475, "w": 0.7071067811865476},
        "m_LocalPosition": {"x": 0, "y": 0, "z": 0},
    }
    result = detector._apply_local_transform((1, 0, 0), rotated)
    assert abs(result[0]) < 1e-6
    assert abs(result[1] - 1.0) < 1e-6
    assert abs(result[2]) < 1e-6


def test_clint_reference_profile_reproduces_small_reference_percentage():
    profile_path = ROOT / "python" / "hero_size_profiles.json"
    profiles = json.loads(profile_path.read_text(encoding="utf-8"))["profiles"]
    small = profiles["clint"]["small_dimensions_xyz"]
    percentages, label = detector._profile_percentages("clint", small, profiles)
    assert label == "BIG Clint reference"
    assert percentages is not None
    for value in percentages:
        assert abs(value - 77.47) < 0.02, percentages


def test_unknown_hero_does_not_invent_a_percentage():
    profiles = json.loads(
        (ROOT / "python" / "hero_size_profiles.json").read_text(encoding="utf-8")
    )["profiles"]
    percentages, label = detector._profile_percentages("unknown_hero", [1, 1, 1], profiles)
    assert percentages is None
    assert label is None


if __name__ == "__main__":
    test_transform_chain_includes_renderer_and_model_root_scale()
    test_rotation_is_applied_to_local_mesh_bounds()
    test_clint_reference_profile_reproduces_small_reference_percentage()
    test_unknown_hero_does_not_invent_a_percentage()
    print("AUTOMATIC HERO SIZE DETECTION TESTS PASSED")
