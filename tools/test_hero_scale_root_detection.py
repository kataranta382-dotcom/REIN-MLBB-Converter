#!/usr/bin/env python3
"""Unit tests for renderer-independent hero rig root detection."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from converter_bridge import _select_hero_scale_roots


def row(parent_id: int) -> dict:
    return {"parent_id": parent_id}


def test_renderer_transform_does_not_pull_root_into_scene_container() -> None:
    # scene(1) -> rig(2) -> spine(3) -> {arm(4), leg(5)}
    # scene(1) -> mesh attachment(6), where the SkinnedMeshRenderer lives.
    transforms = {
        1: row(0),
        2: row(1),
        3: row(2),
        4: row(3),
        5: row(3),
        6: row(1),
    }
    renderers = [{
        "renderer_transform_id": 6,
        "root_bone_id": 2,
        "bone_ids": [3, 4, 5],
    }]
    assert _select_hero_scale_roots(transforms, renderers) == [2]


def test_missing_root_bone_uses_bone_cohort_lca() -> None:
    transforms = {
        1: row(0),
        2: row(1),
        3: row(2),
        4: row(2),
        5: row(1),
    }
    renderers = [{
        "renderer_transform_id": 5,
        "root_bone_id": 999,
        "bone_ids": [3, 4],
    }]
    assert _select_hero_scale_roots(transforms, renderers) == [2]


def test_root_bone_is_fallback_when_bone_array_is_missing() -> None:
    transforms = {1: row(0), 2: row(1), 3: row(2)}
    renderers = [{
        "renderer_transform_id": 3,
        "root_bone_id": 2,
        "bone_ids": [],
    }]
    assert _select_hero_scale_roots(transforms, renderers) == [2]


def test_renderer_transform_is_last_resort_only() -> None:
    transforms = {1: row(0), 2: row(1)}
    renderers = [{
        "renderer_transform_id": 2,
        "root_bone_id": 0,
        "bone_ids": [],
    }]
    assert _select_hero_scale_roots(transforms, renderers) == [2]


if __name__ == "__main__":
    test_renderer_transform_does_not_pull_root_into_scene_container()
    test_missing_root_bone_uses_bone_cohort_lca()
    test_root_bone_is_fallback_when_bone_array_is_missing()
    test_renderer_transform_is_last_resort_only()
    print("PASS: 4 hero rig root-detection tests")
