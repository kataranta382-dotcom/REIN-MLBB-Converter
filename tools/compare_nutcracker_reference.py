#!/usr/bin/env python3
"""Compare original and NutCracker-modified MLBB ZIPs at file and Unity-object level."""
from __future__ import annotations

import hashlib
import io
import json
import sys
import zipfile
from collections import Counter
from pathlib import PurePosixPath

import UnityPy

MAX_NESTED_DEPTH = 3


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def collect_files(path):
    found = {}
    archives_seen = 0
    members_seen = 0

    def walk(blob: bytes, prefix: str, depth: int):
        nonlocal archives_seen, members_seen
        if depth > MAX_NESTED_DEPTH:
            return
        try:
            archive = zipfile.ZipFile(io.BytesIO(blob))
        except (zipfile.BadZipFile, OSError):
            return
        archives_seen += 1
        with archive:
            for info in archive.infolist():
                if info.is_dir():
                    continue
                members_seen += 1
                name = info.filename.replace("\\", "/")
                if name.startswith("__MACOSX/"):
                    continue
                data = archive.read(info)
                rel = f"{prefix}/{name}" if prefix else name
                rel = str(PurePosixPath(rel))
                key = rel.casefold()
                found.setdefault(key, {"path": rel, "bytes": data, "sha256": sha(data)})
                if name.casefold().endswith(".zip") and depth < MAX_NESTED_DEPTH:
                    walk(data, rel[:-4], depth + 1)

    with open(path, "rb") as stream:
        raw = stream.read()
    walk(raw, "", 0)
    return found, archives_seen, members_seen, sha(raw)


def ptr_id(value):
    if isinstance(value, dict):
        return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
    return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)


def mesh_summary(obj):
    try:
        tree = obj.read_typetree()
        vertex = tree.get("m_VertexData") or {}
        return {
            "vertex_count": vertex.get("m_VertexCount"),
            "vertex_data_size": vertex.get("m_DataSize"),
            "channel_count": len(vertex.get("m_Channels") or []),
            "index_buffer_size": len(tree.get("m_IndexBuffer") or []),
            "submesh_count": len(tree.get("m_SubMeshes") or []),
            "bind_pose_count": len(tree.get("m_BindPose") or []),
            "blend_shape_count": len(tree.get("m_Shapes") or []),
        }
    except Exception as exc:
        return {"parse_error": f"{type(exc).__name__}: {exc}"}


def inspect_bundle(blob: bytes):
    env = UnityPy.load(blob)
    objects = list(env.objects)
    game_names = {}
    for obj in objects:
        if obj.type.name == "GameObject":
            try:
                game_names[obj.path_id] = str(obj.read_typetree().get("m_Name", "")).strip()
            except Exception:
                pass

    transforms = {}
    object_rows = {}
    type_counts = Counter()
    renderers = {"SkinnedMeshRenderer": 0, "MeshRenderer": 0}
    bone_links = 0
    root_bone_links = 0
    for obj in objects:
        type_name = obj.type.name
        type_counts[type_name] += 1
        raw_hash = None
        raw_size = None
        try:
            raw = obj.get_raw_data()
            raw_hash = sha(raw)
            raw_size = len(raw)
        except Exception:
            pass
        row = {
            "type": type_name,
            "raw_sha256": raw_hash,
            "raw_size": raw_size,
            "name": game_names.get(obj.path_id, ""),
        }
        if type_name == "Mesh":
            row["mesh"] = mesh_summary(obj)
        object_rows[int(obj.path_id)] = row

        if type_name in renderers:
            renderers[type_name] += 1
            if type_name == "SkinnedMeshRenderer":
                try:
                    tree = obj.read_typetree()
                    bone_links += len(tree.get("m_Bones") or [])
                    root_bone_links += bool(ptr_id(tree.get("m_RootBone", {})))
                except Exception:
                    pass

    for obj in objects:
        if obj.type.name not in ("Transform", "RectTransform"):
            continue
        try:
            tree = obj.read_typetree()
            scale = tree.get("m_LocalScale") or {}
            position = tree.get("m_LocalPosition") or {}
            rotation = tree.get("m_LocalRotation") or {}
            game_id = ptr_id(tree.get("m_GameObject", {}))
            transforms[int(obj.path_id)] = {
                "name": game_names.get(game_id, ""),
                "game_object_id": game_id,
                "parent_id": ptr_id(tree.get("m_Father", {})),
                "child_count": len(tree.get("m_Children") or []),
                "scale": {a: float(scale.get(a, 0.0)) for a in ("x", "y", "z")},
                "position": {a: float(position.get(a, 0.0)) for a in ("x", "y", "z")},
                "rotation": {a: float(rotation.get(a, 0.0)) for a in ("x", "y", "z", "w")},
            }
        except Exception as exc:
            transforms[int(obj.path_id)] = {"parse_error": f"{type(exc).__name__}: {exc}"}

    return {
        "transforms": transforms,
        "objects": object_rows,
        "object_type_counts": dict(type_counts),
        "object_count": len(objects),
        "renderers": renderers,
        "bone_links": bone_links,
        "root_bone_links": root_bone_links,
    }


def changed_vector(before, after, axes, epsilon=1e-5):
    return any(abs(float(before.get(a, 0.0)) - float(after.get(a, 0.0))) > epsilon for a in axes)


def compare_pair(original, modified):
    before = inspect_bundle(original["bytes"])
    after = inspect_bundle(modified["bytes"])
    before_t, after_t = before["transforms"], after["transforms"]
    changed_scales, changed_positions, changed_rotations = [], [], []
    for path_id in sorted(set(before_t) & set(after_t)):
        b, m = before_t[path_id], after_t[path_id]
        if "scale" not in b or "scale" not in m:
            continue
        row = {
            "path_id": path_id,
            "name_original": b["name"],
            "name_modified": m["name"],
            "parent_original": b["parent_id"],
            "parent_modified": m["parent_id"],
            "scale_original": b["scale"],
            "scale_modified": m["scale"],
        }
        if changed_vector(b["scale"], m["scale"], ("x", "y", "z")):
            row["scale_ratio_modified_over_original"] = {
                a: (m["scale"][a] / b["scale"][a]) if abs(b["scale"][a]) > 1e-12 else None
                for a in ("x", "y", "z")
            }
            changed_scales.append(row)
        if changed_vector(b["position"], m["position"], ("x", "y", "z")):
            changed_positions.append({
                "path_id": path_id, "name": b["name"],
                "position_original": b["position"], "position_modified": m["position"],
            })
        if changed_vector(b["rotation"], m["rotation"], ("x", "y", "z", "w")):
            changed_rotations.append({
                "path_id": path_id, "name": b["name"],
                "rotation_original": b["rotation"], "rotation_modified": m["rotation"],
            })

    changed_objects = []
    changed_types = Counter()
    common_ids = set(before["objects"]) & set(after["objects"])
    for path_id in sorted(common_ids):
        b, m = before["objects"][path_id], after["objects"][path_id]
        if b["type"] != m["type"] or b["raw_sha256"] != m["raw_sha256"]:
            changed_types[m["type"]] += 1
            changed_objects.append({
                "path_id": path_id,
                "type_original": b["type"],
                "type_modified": m["type"],
                "name": m.get("name") or b.get("name") or "",
                "raw_size_original": b.get("raw_size"),
                "raw_size_modified": m.get("raw_size"),
                "mesh_original": b.get("mesh"),
                "mesh_modified": m.get("mesh"),
            })

    original_hash = sha(original["bytes"])
    modified_hash = sha(modified["bytes"])
    return {
        "status": "compared",
        "original_path": original["path"],
        "modified_path": modified["path"],
        "bundle_bytes_equal": original_hash == modified_hash,
        "sha256_original_bundle": original_hash,
        "sha256_modified_bundle": modified_hash,
        "original_transform_count": len(before_t),
        "modified_transform_count": len(after_t),
        "common_transform_count": len(set(before_t) & set(after_t)),
        "original_object_count": before["object_count"],
        "modified_object_count": after["object_count"],
        "original_object_type_counts": before["object_type_counts"],
        "modified_object_type_counts": after["object_type_counts"],
        "changed_object_count": len(changed_objects),
        "changed_object_type_counts": dict(changed_types),
        "changed_objects": changed_objects[:500],
        "original_renderers": before["renderers"],
        "modified_renderers": after["renderers"],
        "original_bone_links": before["bone_links"],
        "modified_bone_links": after["bone_links"],
        "original_root_bone_links": before["root_bone_links"],
        "modified_root_bone_links": after["root_bone_links"],
        "changed_scale_records": changed_scales,
        "changed_position_records": changed_positions,
        "changed_rotation_records": changed_rotations,
    }


def main(original_path, modified_path):
    original_files, orig_archives, orig_members, orig_hash = collect_files(original_path)
    modified_files, mod_archives, mod_members, mod_hash = collect_files(modified_path)
    common = sorted(set(original_files) & set(modified_files))
    unity_common = [key for key in common if key.endswith(".unity3d")]
    changed_files = [
        {"path_original": original_files[k]["path"], "path_modified": modified_files[k]["path"],
         "sha256_original": original_files[k]["sha256"], "sha256_modified": modified_files[k]["sha256"],
         "size_original": len(original_files[k]["bytes"]), "size_modified": len(modified_files[k]["bytes"])}
        for k in common if original_files[k]["sha256"] != modified_files[k]["sha256"]
    ]
    ext_counts = Counter(PurePosixPath(row["path_original"]).suffix.casefold() or "<no extension>" for row in changed_files)

    report = {
        "inputs": {
            "original": {"file": original_path, "sha256": orig_hash, "archives_scanned": orig_archives, "members_scanned": orig_members, "file_count": len(original_files)},
            "modified": {"file": modified_path, "sha256": mod_hash, "archives_scanned": mod_archives, "members_scanned": mod_members, "file_count": len(modified_files)},
        },
        "summary": {
            "matching_files": len(common),
            "changed_file_count": len(changed_files),
            "changed_file_extensions": dict(ext_counts),
            "changed_unity_bundle_count": sum(1 for row in changed_files if row["path_original"].casefold().endswith(".unity3d")),
            "only_in_original": sorted(set(original_files) - set(modified_files)),
            "only_in_modified": sorted(set(modified_files) - set(original_files)),
            "matching_unity_bundles": len(unity_common),
            "changed_unity_object_count": 0,
            "changed_object_type_counts": {},
            "changed_scale_records": 0,
            "changed_position_records": 0,
            "changed_rotation_records": 0,
        },
        "changed_non_unity_files": [row for row in changed_files if not row["path_original"].casefold().endswith(".unity3d")][:500],
        "bundles": [],
    }

    for key in unity_common:
        try:
            row = compare_pair(original_files[key], modified_files[key])
        except Exception as exc:
            row = {"status": "parse_failed", "original_path": original_files[key]["path"], "modified_path": modified_files[key]["path"], "error": f"{type(exc).__name__}: {exc}"}
        if row["status"] == "compared":
            report["summary"]["changed_unity_object_count"] += row["changed_object_count"]
            report["summary"]["changed_scale_records"] += len(row["changed_scale_records"])
            report["summary"]["changed_position_records"] += len(row["changed_position_records"])
            report["summary"]["changed_rotation_records"] += len(row["changed_rotation_records"])
            for type_name, count in row["changed_object_type_counts"].items():
                report["summary"]["changed_object_type_counts"][type_name] = report["summary"]["changed_object_type_counts"].get(type_name, 0) + count
        report["bundles"].append(row)

    with open("nutcracker-reference-diff.json", "w", encoding="utf-8") as stream:
        json.dump(report, stream, indent=2)

    print(json.dumps(report["summary"], indent=2))
    for row in report["bundles"]:
        if row["status"] == "compared" and (row["changed_object_count"] or row["changed_scale_records"] or row["changed_position_records"]):
            print(
                f'{row["original_path"]}: changed Unity objects={row["changed_object_count"]} '
                f'{row["changed_object_type_counts"]}; scale edits={len(row["changed_scale_records"])}; '
                f'position edits={len(row["changed_position_records"])}'
            )
        elif row["status"] != "compared":
            print(f'{row.get("original_path", "bundle")}: {row["status"]}: {row.get("error", "")}')

    if not unity_common:
        raise SystemExit("No matching .unity3d bundle paths found in orig.zip and modified.zip.")
    if not changed_files:
        raise SystemExit("All matching files are byte-identical; no modified asset data was found.")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: compare_nutcracker_reference.py orig.zip modified.zip")
    main(sys.argv[1], sys.argv[2])
