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


def test_static_mesh_sibling_is_included_only_under_named_model_container() -> None:
    # Scene -> HeroModel -> {Rig -> bones, rigid armor MeshRenderer}.
    transforms = {
        1: {"parent_id": 0, "name": "Scene"},
        2: {"parent_id": 1, "name": "HeroModel"},
        3: {"parent_id": 2, "name": "RigRoot"},
        4: {"parent_id": 3, "name": "Spine"},
        5: {"parent_id": 2, "name": "ArmorMesh"},
        6: {"parent_id": 1, "name": "SceneEffect"},
    }
    skinned = [{"renderer_transform_id": 3, "root_bone_id": 3, "bone_ids": [3, 4]}]
    assert _select_hero_scale_roots(
        transforms, skinned, [{"renderer_transform_id": 5}, {"renderer_transform_id": 6}]
    ) == [2]


def test_static_mesh_does_not_pull_root_to_unnamed_scene_parent() -> None:
    transforms = {
        1: {"parent_id": 0, "name": "Scene"},
        2: {"parent_id": 1, "name": "RigRoot"},
        3: {"parent_id": 2, "name": "Spine"},
        4: {"parent_id": 1, "name": "ParticleEffect"},
    }
    skinned = [{"renderer_transform_id": 2, "root_bone_id": 2, "bone_ids": [2, 3]}]
    assert _select_hero_scale_roots(
        transforms, skinned, [{"renderer_transform_id": 4}]
    ) == [2]


def test_static_mesh_promotion_is_disabled_for_multiple_rigs() -> None:
    transforms = {
        1: {"parent_id": 0, "name": "HeroModel"},
        2: {"parent_id": 1, "name": "RigA"},
        3: {"parent_id": 2, "name": "BoneA"},
        4: {"parent_id": 1, "name": "RigB"},
        5: {"parent_id": 4, "name": "BoneB"},
        6: {"parent_id": 1, "name": "ArmorMesh"},
    }
    skinned = [
        {"renderer_transform_id": 2, "root_bone_id": 2, "bone_ids": [2, 3]},
        {"renderer_transform_id": 4, "root_bone_id": 4, "bone_ids": [4, 5]},
    ]
    assert _select_hero_scale_roots(
        transforms, skinned, [{"renderer_transform_id": 6}]
    ) == [2, 4]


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
    test_static_mesh_sibling_is_included_only_under_named_model_container()
    test_static_mesh_does_not_pull_root_to_unnamed_scene_parent()
    test_static_mesh_promotion_is_disabled_for_multiple_rigs()
    print("PASS: 7 hero rig root-detection tests")
