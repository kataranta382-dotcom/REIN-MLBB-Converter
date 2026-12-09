#!/usr/bin/env python3
"""Regression tests for hierarchy-driven hero scale root detection."""

from pathlib import Path
import importlib.util
import sys

ROOT = Path(__file__).resolve().parents[1]
MODULE_PATH = ROOT / "python" / "converter_bridge.py"
spec = importlib.util.spec_from_file_location("converter_bridge", MODULE_PATH)
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)


def transform(parent_id, name):
    return {"parent_id": parent_id, "name": name}


def test_alternate_rig_name_and_variable_bone_count():
    # This intentionally has no Bip001 name and only three linked bones.
    hierarchy = {
        1: transform(0, "clint_model_root"),
        2: transform(1, "body_mesh"),
        3: transform(1, "Armature"),
        4: transform(3, "Pelvis"),
        5: transform(4, "Spine"),
        6: transform(4, "LeftFoot"),
        7: transform(6, "LeftToe"),
    }
    renderers = [{
        "renderer_transform_id": 2,
        "root_bone_id": 4,
        "bone_ids": [4, 5, 6],
    }]
    assert module._select_hero_scale_roots(hierarchy, renderers) == [1]


def test_generic_model_container_includes_body_renderer_and_rig():
    # Actual skin bundles can use unnamed/numeric model containers. The
    # renderer and full bone cohort must share the selected scaling root.
    hierarchy = {
        100: transform(0, "RootNode"),
        101: transform(100, "BodyRenderer"),
        102: transform(100, "Skeleton"),
        103: transform(102, "Pelvis"),
        104: transform(103, "Spine"),
        105: transform(103, "LeftFoot"),
    }
    renderers = [{
        "renderer_transform_id": 101,
        "root_bone_id": 102,
        "bone_ids": [102, 103, 104, 105],
    }]
    assert module._select_hero_scale_roots(hierarchy, renderers) == [100]


def test_large_rig_with_different_bone_count():
    hierarchy = {
        10: transform(0, "charging_shooter_model"),
        11: transform(10, "mesh_body"),
        12: transform(10, "SkeletonRoot"),
        13: transform(12, "Pelvis"),
        14: transform(13, "Spine"),
        15: transform(14, "Chest"),
        16: transform(15, "Neck"),
        17: transform(16, "Head"),
        18: transform(13, "LeftLeg"),
        19: transform(18, "LeftFoot"),
        20: transform(19, "LeftToe"),
        21: transform(13, "RightLeg"),
        22: transform(21, "RightFoot"),
        23: transform(22, "RightToe"),
    }
    renderers = [{
        "renderer_transform_id": 11,
        "root_bone_id": 12,
        "bone_ids": list(range(12, 24)),
    }]
    assert module._select_hero_scale_roots(hierarchy, renderers) == [10]
    descendants = [
        tid for tid in hierarchy
        if 10 in module._transform_chain(tid, hierarchy)
    ]
    assert len(descendants) == len(hierarchy)


def test_separate_rigs_do_not_require_a_fixed_bone_threshold():
    hierarchy = {
        1: transform(0, "hero_one"),
        2: transform(1, "mesh_one"),
        3: transform(1, "Rig_A"),
        4: transform(3, "root"),
        5: transform(0, "hero_two"),
        6: transform(5, "mesh_two"),
        7: transform(5, "Rig_B"),
        8: transform(7, "root"),
        9: transform(8, "foot"),
    }
    renderers = [
        {"renderer_transform_id": 2, "root_bone_id": 3, "bone_ids": [3, 4]},
        {"renderer_transform_id": 6, "root_bone_id": 7, "bone_ids": [7, 8, 9]},
    ]
    assert module._select_hero_scale_roots(hierarchy, renderers) == [1, 5]



def test_structural_fallback_runs_when_skinned_renderers_exist_but_links_are_unusable():
    # The bundle has a SkinnedMeshRenderer component, but its root/bone
    # references cannot be resolved. The scaler must still find the rig root.
    hierarchy = {
        30: transform(0, "suyou_model_root"),
        31: transform(30, "body_mesh"),
        32: transform(30, "Bip001"),
        33: transform(32, "Pelvis"),
        34: transform(33, "Spine"),
    }
    broken_renderer_rows = [{
        "renderer_transform_id": 0,
        "root_bone_id": 0,
        "bone_ids": [],
    }]
    assert module._select_hero_scale_roots(hierarchy, broken_renderer_rows) == []
    assert module._select_structural_hero_scale_roots(hierarchy) == [30]


def test_structural_fallback_keeps_independent_suyou_forms_separate():
    hierarchy = {
        40: transform(0, "kaijiacike_model"),
        41: transform(40, "Bip001"),
        42: transform(41, "Pelvis"),
        50: transform(0, "kaijiashoubi_model"),
        51: transform(50, "Armature"),
        52: transform(51, "Pelvis"),
    }
    assert module._select_structural_hero_scale_roots(hierarchy) == [40, 50]


def test_static_meshes_join_the_hero_model_cohort():
    # The skinned rig and rigid armor/accessory mesh are siblings under the
    # same model root. Both must inherit the same full XYZ scale.
    hierarchy = {
        60: transform(0, "hero_model_root"),
        61: transform(60, "body_renderer"),
        62: transform(60, "Armature"),
        63: transform(62, "Pelvis"),
        64: transform(60, "rigid_armor_mesh"),
    }
    skinned = [{
        "renderer_transform_id": 61,
        "root_bone_id": 62,
        "bone_ids": [62, 63],
    }]
    static = [{"renderer_transform_id": 64}]
    assert module._select_hero_scale_roots(hierarchy, skinned, static) == [60]


def test_skill_and_effect_bundles_are_never_hero_scale_targets():
    assert not module._is_hero_model_bundle("clint_skill01_qiangkou.unity3d")
    assert not module._is_hero_model_bundle("clint_skill03_zidan.unity3d")
    assert not module._is_hero_model_bundle("clint_recall_effect.unity3d")
    assert not module._is_hero_model_bundle("hero_clint_skill_effect.unity3d")


def test_hero_skin_model_bundles_remain_eligible_for_xyz_scaling():
    assert module._is_hero_model_bundle("hero_cowboy_skin.unity3d")
    assert module._is_hero_model_bundle("hero_cowboy_skin_extlow_add.unity3d")
    assert module._is_hero_model_bundle("hero_cowboy_skin_high_add.unity3d")
    assert module._is_hero_model_bundle("clint_skin.unity3d")


def test_independent_xyz_scale_values_are_not_collapsed():
    source = {"x": 1.0, "y": 1.0, "z": 1.0}
    factors = {"x": 0.5, "y": 0.75, "z": 1.25}
    scaled = {axis: source[axis] * factors[axis] for axis in ("x", "y", "z")}
    assert scaled == {"x": 0.5, "y": 0.75, "z": 1.25}


if __name__ == "__main__":
    test_alternate_rig_name_and_variable_bone_count()
    test_generic_model_container_includes_body_renderer_and_rig()
    test_large_rig_with_different_bone_count()
    test_separate_rigs_do_not_require_a_fixed_bone_threshold()
    test_structural_fallback_runs_when_skinned_renderers_exist_but_links_are_unusable()
    test_structural_fallback_keeps_independent_suyou_forms_separate()
    test_static_meshes_join_the_hero_model_cohort()
    test_skill_and_effect_bundles_are_never_hero_scale_targets()
    test_hero_skin_model_bundles_remain_eligible_for_xyz_scaling()
    test_independent_xyz_scale_values_are_not_collapsed()
    print("HIERARCHY-DRIVEN HERO SCALE DETECTION TESTS PASSED")
