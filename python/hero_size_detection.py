"""Transform-aware hero model size inspection for the REIN Skin Size panel."""
from __future__ import annotations

import io
import json
import math
import re
import zipfile
from pathlib import Path, PurePosixPath


def _ptr(value):
    if isinstance(value, dict):
        return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
    return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)


def _vec3(value, default=(0.0, 0.0, 0.0)):
    if isinstance(value, dict):
        result = tuple(float(value.get(k, d)) for k, d in zip(("x", "y", "z"), default))
    elif value is not None:
        result = tuple(float(getattr(value, k, d)) for k, d in zip(("x", "y", "z"), default))
    else:
        result = default
    if not all(math.isfinite(v) for v in result):
        raise ValueError("non-finite Vector3")
    return result


def _quat4(value):
    if isinstance(value, dict):
        q = tuple(float(value.get(k, d)) for k, d in zip(("x", "y", "z", "w"), (0, 0, 0, 1)))
    elif value is not None:
        q = tuple(float(getattr(value, k, d)) for k, d in zip(("x", "y", "z", "w"), (0, 0, 0, 1)))
    else:
        q = (0.0, 0.0, 0.0, 1.0)
    if not all(math.isfinite(v) for v in q):
        raise ValueError("non-finite Quaternion")
    length = math.sqrt(sum(v * v for v in q))
    if length <= 1e-12:
        raise ValueError("zero-length Quaternion")
    return tuple(v / length for v in q)


def _apply_local_transform(point, tree):
    """Apply one Unity Transform's local scale, rotation and translation."""
    sx, sy, sz = _vec3(tree.get("m_LocalScale"), (1.0, 1.0, 1.0))
    px, py, pz = _vec3(tree.get("m_LocalPosition"))
    x, y, z = point[0] * sx, point[1] * sy, point[2] * sz
    qx, qy, qz, qw = _quat4(tree.get("m_LocalRotation"))
    tx, ty, tz = 2.0 * (qy * z - qz * y), 2.0 * (qz * x - qx * z), 2.0 * (qx * y - qy * x)
    rx = x + qw * tx + (qy * tz - qz * ty)
    ry = y + qw * ty + (qz * tx - qx * tz)
    rz = z + qw * tz + (qx * ty - qy * tx)
    return (px + rx, py + ry, pz + rz)


def _transform_chain_to_root(transform_id, root_id, transform_by_id):
    chain, seen = [], set()
    current = int(transform_id or 0)
    while current and current in transform_by_id and current not in seen:
        seen.add(current)
        chain.append(current)
        if current == root_id:
            return chain
        current = int(transform_by_id[current]["parent_id"] or 0)
    return []


def _transform_point_to_root(point, transform_id, root_id, transform_by_id):
    chain = _transform_chain_to_root(transform_id, root_id, transform_by_id)
    if not chain:
        raise ValueError("renderer is outside selected model root")
    result = tuple(float(v) for v in point)
    # A mesh point is first transformed by its renderer Transform, then each
    # parent up to and including the selected model root.
    for transform_id in chain:
        result = _apply_local_transform(result, transform_by_id[transform_id]["tree"])
    return result


def _bounds_corners(center, extent):
    cx, cy, cz = center
    ex, ey, ez = extent
    return [
        (cx + sx * ex, cy + sy * ey, cz + sz * ez)
        for sx in (-1.0, 1.0)
        for sy in (-1.0, 1.0)
        for sz in (-1.0, 1.0)
    ]


def _dimensions_from_points(points):
    if not points:
        raise ValueError("no model-boundary points were measured")
    low = [min(point[i] for point in points) for i in range(3)]
    high = [max(point[i] for point in points) for i in range(3)]
    dimensions = [high[i] - low[i] for i in range(3)]
    if not all(math.isfinite(v) and v > 1e-8 for v in dimensions):
        raise ValueError("model bounds are empty or degenerate")
    return dimensions


def _aabb_from_tree(tree):
    box = tree.get("m_LocalAABB") if isinstance(tree, dict) else None
    if not isinstance(box, dict):
        return None
    center, extent = box.get("m_Center"), box.get("m_Extent")
    if center is None or extent is None:
        return None
    c = _vec3(center)
    e = _vec3(extent)
    if min(e) < 0:
        return None
    return c, e


def _bundle_entries(input_path):
    """Yield (relative_name, bytes) from a Unity bundle, ZIP or nested ZIP."""
    source = Path(input_path)
    if source.is_dir():
        for item in sorted(source.rglob("*.unity3d")):
            yield item.relative_to(source).as_posix(), item.read_bytes()
        return
    if source.suffix.casefold() == ".unity3d":
        yield source.name, source.read_bytes()
        return

    def walk_archive(archive, prefix, depth):
        for info in archive.infolist():
            if info.is_dir():
                continue
            relative = PurePosixPath(info.filename)
            if relative.is_absolute() or ".." in relative.parts:
                continue
            name = (PurePosixPath(prefix) / relative).as_posix()
            suffix = relative.suffix.casefold()
            if suffix == ".unity3d":
                yield name, archive.read(info)
            elif suffix == ".zip" and depth < 2:
                try:
                    nested_data = archive.read(info)
                    with zipfile.ZipFile(io.BytesIO(nested_data)) as nested:
                        yield from walk_archive(nested, name, depth + 1)
                except (zipfile.BadZipFile, OSError):
                    continue

    if not zipfile.is_zipfile(source):
        raise ValueError("Choose a ZIP archive or Unity .unity3d bundle.")
    with zipfile.ZipFile(source) as archive:
        yield from walk_archive(archive, source.name, 0)


def _measure_bundle(bundle_path, relative_name):
    import UnityPy
    from converter_bridge import (
        _is_hero_model_bundle,
        _lowest_common_transform_ancestor,
        _select_hero_scale_roots,
        _select_structural_hero_scale_roots,
        _transform_chain,
    )

    if not _is_hero_model_bundle(Path(relative_name)):
        return []

    env = UnityPy.load(str(bundle_path))
    objects = list(env.objects)
    game_names, game_to_transform, transform_by_id = {}, {}, {}
    for obj in objects:
        if obj.type.name == "GameObject":
            try:
                game_names[obj.path_id] = str(obj.read_typetree().get("m_Name", "")).strip()
            except Exception:
                pass
    for obj in objects:
        if obj.type.name != "Transform":
            continue
        try:
            tree = obj.read_typetree()
            game_id = _ptr(tree.get("m_GameObject"))
            transform_by_id[obj.path_id] = {
                "tree": tree,
                "parent_id": _ptr(tree.get("m_Father")),
                "name": game_names.get(game_id, ""),
            }
            if game_id:
                game_to_transform[game_id] = obj.path_id
        except Exception:
            pass

    mesh_filter_by_game = {}
    for obj in objects:
        if obj.type.name == "MeshFilter":
            try:
                tree = obj.read_typetree()
                mesh_filter_by_game[_ptr(tree.get("m_GameObject"))] = _ptr(tree.get("m_Mesh"))
            except Exception:
                pass

    object_by_id = {obj.path_id: obj for obj in objects}
    skinned_rows, static_rows, renderer_rows = [], [], []
    for obj in objects:
        if obj.type.name not in {"SkinnedMeshRenderer", "MeshRenderer"}:
            continue
        try:
            tree = obj.read_typetree()
            game_id = _ptr(tree.get("m_GameObject"))
            renderer_transform_id = game_to_transform.get(game_id, 0)
            if not renderer_transform_id:
                continue
            if obj.type.name == "SkinnedMeshRenderer":
                mesh_id = _ptr(tree.get("m_Mesh"))
                skinned_rows.append({
                    "renderer_transform_id": renderer_transform_id,
                    "root_bone_id": _ptr(tree.get("m_RootBone")),
                    "bone_ids": [_ptr(v) for v in tree.get("m_Bones", []) if _ptr(v)],
                })
            else:
                mesh_id = mesh_filter_by_game.get(game_id, 0)
                static_rows.append({"renderer_transform_id": renderer_transform_id})
            if not mesh_id or mesh_id not in object_by_id:
                continue

            bounds = _aabb_from_tree(tree) if obj.type.name == "SkinnedMeshRenderer" else None
            if bounds is None:
                try:
                    mesh_tree = object_by_id[mesh_id].read_typetree()
                    bounds = _aabb_from_tree(mesh_tree)
                except Exception:
                    bounds = None
            if bounds is not None:
                renderer_rows.append({
                    "renderer_transform_id": renderer_transform_id,
                    "bounds": bounds,
                    "kind": obj.type.name,
                })
        except Exception:
            continue

    roots = _select_hero_scale_roots(transform_by_id, skinned_rows, static_rows)
    if not roots and skinned_rows:
        anchors = []
        for row in skinned_rows:
            for key in ("renderer_transform_id", "root_bone_id"):
                value = int(row.get(key, 0) or 0)
                if value in transform_by_id:
                    anchors.append(value)
        fallback = _lowest_common_transform_ancestor(list(dict.fromkeys(anchors)), transform_by_id)
        if fallback is not None:
            roots = [fallback]
    if not roots:
        roots = _select_structural_hero_scale_roots(transform_by_id)

    measurements = []
    for root_id in roots:
        points, used = [], []
        for renderer in renderer_rows:
            tid = renderer["renderer_transform_id"]
            if root_id not in _transform_chain(tid, transform_by_id):
                continue
            center, extent = renderer["bounds"]
            try:
                for corner in _bounds_corners(center, extent):
                    points.append(_transform_point_to_root(corner, tid, root_id, transform_by_id))
                used.append(renderer["kind"])
            except (TypeError, ValueError, OverflowError):
                continue
        if not points:
            continue
        try:
            dimensions = _dimensions_from_points(points)
        except ValueError:
            continue
        measurements.append({
            "bundle": relative_name,
            "root_id": int(root_id),
            "dimensions_xyz": dimensions,
            "width_x": dimensions[0],
            "height_y": dimensions[1],
            "depth_z": dimensions[2],
            "renderer_count": len(used),
            "skinned_renderer_count": used.count("SkinnedMeshRenderer"),
            "static_renderer_count": used.count("MeshRenderer"),
            "transform_count": sum(1 for tid in transform_by_id if root_id in _transform_chain(tid, transform_by_id)),
        })
    return measurements


def _hero_key(bundle_name):
    name = Path(bundle_name).name.casefold()
    if "cowboy" in name or "clint" in name:
        return "clint"
    match = re.search(r"hero_([a-z0-9]+)(?:_skin|\.unity3d$)", name)
    return match.group(1) if match else None


def _profile_percentages(hero_key, dimensions, profiles):
    profile = profiles.get(hero_key or "")
    if not isinstance(profile, dict):
        return None, None
    reference = profile.get("big_dimensions_xyz")
    if not isinstance(reference, list) or len(reference) != 3:
        return None, None
    try:
        ratios = [100.0 * float(dimensions[i]) / float(reference[i]) for i in range(3)]
    except (TypeError, ValueError, ZeroDivisionError):
        return None, None
    if not all(math.isfinite(v) and v > 0 for v in ratios):
        return None, None
    return ratios, str(profile.get("reference_label") or "Hero reference")


def analyze_hero_size(input_path):
    """Return measured model bounds and calibrated size percentages when available."""
    import tempfile
    from pathlib import Path

    profile_path = Path(__file__).with_name("hero_size_profiles.json")
    try:
        profiles = json.loads(profile_path.read_text(encoding="utf-8")).get("profiles", {})
    except Exception:
        profiles = {}

    results = []
    found_bundle = False
    import gc
    with tempfile.TemporaryDirectory(prefix="rein-hero-size-") as temp:
        temp_root = Path(temp)
        for index, (relative_name, data) in enumerate(_bundle_entries(input_path)):
            if Path(relative_name).suffix.casefold() != ".unity3d":
                continue
            found_bundle = True
            bundle_path = temp_root / f"{index:05d}.unity3d"
            bundle_path.write_bytes(data)
            try:
                results.extend(_measure_bundle(bundle_path, relative_name))
            except Exception:
                continue
            finally:
                bundle_path.unlink(missing_ok=True)
                del data
                gc.collect()

    if not found_bundle:
        return {"ok": False, "error": "No Unity .unity3d bundles were found in the selected file."}

    if not results:
        return {
            "ok": False,
            "error": "No renderer-linked hero model bounds could be measured. The selected ZIP may not contain a supported hero skin model.",
        }

    # Prefer the main skin bundle over extlow/high/shadow/add variants, then
    # choose the most complete measured renderer cohort.
    def rank(item):
        name = Path(item["bundle"]).name.casefold()
        variant_penalty = 1 if any(token in name for token in ("extlow", "high_add", "shadow", "show", "effect", "skill")) else 0
        main_skin_bonus = 0 if re.search(r"_skin\.unity3d$", name) else 1
        return (variant_penalty, main_skin_bonus, -item["renderer_count"], -item["transform_count"])

    selected = sorted(results, key=rank)[0]
    hero_key = _hero_key(selected["bundle"])

    # When the uploaded package contains both a skin model and its matching
    # unskinned hero model, use that model as the per-hero baseline. This avoids
    # comparing unrelated heroes against a Clint-only calibration.
    base_model = None
    if hero_key:
        expected_base = f"hero_{hero_key}.unity3d"
        base_candidates = [
            item for item in results
            if Path(item["bundle"]).name.casefold() == expected_base
            and item["bundle"] != selected["bundle"]
        ]
        if base_candidates:
            base_model = sorted(
                base_candidates,
                key=lambda item: (-item["renderer_count"], -item["transform_count"])
            )[0]

    if base_model:
        percentages = [
            100.0 * float(selected["dimensions_xyz"][i]) / float(base_model["dimensions_xyz"][i])
            for i in range(3)
        ]
        reference_label = f"matching base hero model ({base_model['bundle']})"
    else:
        percentages, reference_label = _profile_percentages(
            hero_key, selected["dimensions_xyz"], profiles
        )

    return {
        "ok": True,
        "hero_key": hero_key,
        "bundle": selected["bundle"],
        "dimensions_xyz": selected["dimensions_xyz"],
        "renderer_count": selected["renderer_count"],
        "transform_count": selected["transform_count"],
        "detected_percent_xyz": percentages,
        "detected_percent": percentages[1] if percentages else None,
        "reference_label": reference_label,
        "calibrated": percentages is not None,
        "message": (
            f"Measured against {reference_label}."
            if percentages else
            "Model dimensions measured. No matching hero reference profile is available yet."
        ),
    }


def _test_transform_math():
    root = {
        "tree": {
            "m_LocalScale": {"x": 2, "y": 2, "z": 2},
            "m_LocalRotation": {"x": 0, "y": 0, "z": 0, "w": 1},
            "m_LocalPosition": {"x": 0, "y": 0, "z": 0},
        },
        "parent_id": 0,
    }
    child = {
        "tree": {
            "m_LocalScale": {"x": 1, "y": 1, "z": 1},
            "m_LocalRotation": {"x": 0, "y": 0, "z": 0, "w": 1},
            "m_LocalPosition": {"x": 1, "y": 0, "z": 0},
        },
        "parent_id": 1,
    }
    hierarchy = {1: root, 2: child}
    assert _transform_point_to_root((1, 0, 0), 2, 1, hierarchy) == (4.0, 0.0, 0.0)
