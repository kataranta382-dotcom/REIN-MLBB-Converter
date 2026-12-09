#!/usr/bin/env python3
"""Compare original and NutCracker-modified MLBB ZIPs at Unity bundle level."""
from __future__ import annotations

import hashlib
import io
import json
import sys
import zipfile
from collections import Counter
from pathlib import PurePosixPath

import UnityPy

UNITY_SUFFIXES = (".unity3d",)
MAX_NESTED_DEPTH = 3


def collect_bundles(path):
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
                lower = name.casefold()
                if lower.endswith(UNITY_SUFFIXES):
                    key = rel.casefold()
                    if key not in found:
                        found[key] = {"path": rel, "bytes": data}
                elif lower.endswith(".zip") and depth < MAX_NESTED_DEPTH:
                    nested_prefix = rel[:-4]
                    walk(data, nested_prefix, depth + 1)

    path = str(path)
    with open(path, "rb") as stream:
        raw = stream.read()
    walk(raw, "", 0)
    return found, archives_seen, members_seen, hashlib.sha256(raw).hexdigest()


def ptr_id(value):
    if isinstance(value, dict):
        return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
    return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)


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

    renderers = {"SkinnedMeshRenderer": 0, "MeshRenderer": 0}
    bone_links = 0
    root_bone_links = 0
    for obj in objects:
        if obj.type.name not in renderers:
            continue
        renderers[obj.type.name] += 1
        if obj.type.name != "SkinnedMeshRenderer":
            continue
        try:
            tree = obj.read_typetree()
            bone_links += len(tree.get("m_Bones") or [])
            root_bone_links += bool(ptr_id(tree.get("m_RootBone", {})))
        except Exception:
            pass

    return {
        "transforms": transforms,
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
    before_t = before["transforms"]
    after_t = after["transforms"]
    changed_scales = []
    changed_positions = []
    changed_rotations = []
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

    return {
        "status": "compared",
        "original_path": original["path"],
        "modified_path": modified["path"],
        "sha256_original_bundle": hashlib.sha256(original["bytes"]).hexdigest(),
        "sha256_modified_bundle": hashlib.sha256(modified["bytes"]).hexdigest(),
        "original_transform_count": len(before_t),
        "modified_transform_count": len(after_t),
        "common_transform_count": len(set(before_t) & set(after_t)),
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
    original, orig_archives, orig_members, orig_hash = collect_bundles(original_path)
    modified, mod_archives, mod_members, mod_hash = collect_bundles(modified_path)
    common = sorted(set(original) & set(modified))
    report = {
        "inputs": {
            "original": {"file": original_path, "sha256": orig_hash, "archives_scanned": orig_archives, "members_scanned": orig_members, "unity_bundles": len(original)},
            "modified": {"file": modified_path, "sha256": mod_hash, "archives_scanned": mod_archives, "members_scanned": mod_members, "unity_bundles": len(modified)},
        },
        "summary": {
            "matching_unity_bundles": len(common),
            "only_in_original": sorted(set(original) - set(modified)),
            "only_in_modified": sorted(set(modified) - set(original)),
            "changed_scale_records": 0,
            "changed_position_records": 0,
            "changed_rotation_records": 0,
        },
        "bundles": [],
    }

    for key in common:
        try:
            row = compare_pair(original[key], modified[key])
        except Exception as exc:
            row = {"status": "parse_failed", "original_path": original[key]["path"], "modified_path": modified[key]["path"], "error": f"{type(exc).__name__}: {exc}"}
        if row["status"] == "compared":
            report["summary"]["changed_scale_records"] += len(row["changed_scale_records"])
            report["summary"]["changed_position_records"] += len(row["changed_position_records"])
            report["summary"]["changed_rotation_records"] += len(row["changed_rotation_records"])
        report["bundles"].append(row)

    with open("nutcracker-reference-diff.json", "w", encoding="utf-8") as stream:
        json.dump(report, stream, indent=2)

    print(json.dumps(report["summary"], indent=2))
    for row in report["bundles"]:
        if row["status"] == "compared" and (row["changed_scale_records"] or row["changed_position_records"]):
            print(
                f'{row["original_path"]}: scale edits={len(row["changed_scale_records"])}; '
                f'position edits={len(row["changed_position_records"])}; '
                f'bones={row["original_bone_links"]}->{row["modified_bone_links"]}'
            )
        elif row["status"] != "compared":
            print(f'{row.get("original_path", "bundle")}: {row["status"]}: {row.get("error", "")}')

    if not common:
        raise SystemExit("No matching .unity3d bundle paths found in orig.zip and modified.zip.")
    if not report["summary"]["changed_scale_records"] and not report["summary"]["changed_position_records"]:
        raise SystemExit("Matching Unity bundles found, but no Transform scale/position edits were detected.")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: compare_nutcracker_reference.py orig.zip modified.zip")
    main(sys.argv[1], sys.argv[2])
