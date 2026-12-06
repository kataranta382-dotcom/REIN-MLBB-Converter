#!/usr/bin/env python3
"""Unit-test uniform XYZ animation curve editing without requiring a Unity bundle."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from converter_bridge import _ground_contact_parent_offset, _scale_animation_clip_typetree, _transform_origin_y_in_ancestor


def main() -> None:
    clip = {
        "m_Name": "Skill_Test",
        "m_ScaleCurves": [{
            "path": "Bip001",
            "curve": {"m_Curve": [
                {"time": 0.0, "value": {"x": 1.0, "y": 1.0, "z": 1.0},
                 "inSlope": {"x": 0.0, "y": 0.0, "z": 0.0},
                 "outSlope": {"x": 2.0, "y": 2.0, "z": 2.0}}
            ]}
        }],
        "m_FloatCurves": [
            {"attribute": "m_LocalScale.x", "curve": {"m_Curve": [
                {"time": 0.0, "value": 1.0, "inSlope": 2.0, "outSlope": 4.0}
            ]}},
            {"attribute": "m_LocalScale.y", "curve": {"m_Curve": [
                {"time": 0.0, "value": 1.0, "inSlope": 2.0, "outSlope": 4.0}
            ]}},
            {"attribute": "m_LocalScale.z", "curve": {"m_Curve": [
                {"time": 0.0, "value": 1.0, "inSlope": 2.0, "outSlope": 4.0}
            ]}},
            {"attribute": "m_LocalPosition.x", "curve": {"m_Curve": [
                {"time": 0.0, "value": 9.0}
            ]}},
        ],
    }

    changed = _scale_animation_clip_typetree(clip, 0.5, 0.5)
    assert changed == 4, f"expected 4 uniform XYZ scale keys (vector and X/Y/Z), got {changed}"

    vector_key = clip["m_ScaleCurves"][0]["curve"]["m_Curve"][0]
    assert vector_key["value"] == {"x": 0.5, "y": 0.5, "z": 0.5}
    assert vector_key["outSlope"] == {"x": 1.0, "y": 1.0, "z": 1.0}

    for row in clip["m_FloatCurves"][:3]:
        key = row["curve"]["m_Curve"][0]
        if row["attribute"].endswith(".x"):
            assert key["value"] == 0.5
            assert key["inSlope"] == 1.0
            assert key["outSlope"] == 2.0
        elif row["attribute"].endswith(".y"):
            assert key["value"] == 0.5
            assert key["inSlope"] == 1.0
            assert key["outSlope"] == 2.0
        else:
            assert key["value"] == 0.5
            assert key["inSlope"] == 1.0
            assert key["outSlope"] == 2.0

    # Translation is deliberately untouched.
    position_key = clip["m_FloatCurves"][3]["curve"]["m_Curve"][0]
    assert position_key["value"] == 9.0

    # Scaling around the rig pivot must compensate the parent so the foot anchor
    # stays at its original ground height for both enlargement and reduction.
    assert abs(_ground_contact_parent_offset(-0.8, 2.0) - 0.8) < 1e-9
    assert abs(_ground_contact_parent_offset(-0.8, 0.5) + 0.4) < 1e-9

    # Resolve a foot anchor through its actual Transform parent chain, not
    # merely its own local Y value.
    transform_chain = {
        10: {
            "parent_id": 0,
            "tree": {
                "m_LocalPosition": {"x": 0.0, "y": 0.0, "z": 0.0},
                "m_LocalRotation": {"x": 0.0, "y": 0.0, "z": 0.0, "w": 1.0},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
            },
        },
        11: {
            "parent_id": 10,
            "tree": {
                "m_LocalPosition": {"x": 0.0, "y": -0.8, "z": 0.0},
                "m_LocalRotation": {"x": 0.0, "y": 0.0, "z": 0.0, "w": 1.0},
                "m_LocalScale": {"x": 1.0, "y": 1.0, "z": 1.0},
            },
        },
    }
    assert abs(_transform_origin_y_in_ancestor(11, 10, transform_chain) + 0.8) < 1e-9

    print("UNIFORM XYZ ANIMATION SCALE AND FOOT-GROUND TEST PASSED")


if __name__ == "__main__":
    main()
