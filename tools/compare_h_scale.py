#!/usr/bin/env python3
"""Compare Unity Transform data in the BIG/SMALL reference ZIPs.

Expected archive layout:
  Dalawang h/Pasok dito/Big.zip
  Dalawang h/Pasok dito/Small.zip
"""
from __future__ import annotations
import json, sys, zipfile
from pathlib import PurePosixPath
from collections import defaultdict

import UnityPy


def read_pair(outer_bytes: bytes):
    import io
    result = {}
    with zipfile.ZipFile(io.BytesIO(outer_bytes)) as outer:
        for info in outer.infolist():
            base = PurePosixPath(info.filename).name.lower()
            if base not in {"big.zip", "small.zip"}:
                continue
            label = base[:-4].upper()
            nested = zipfile.ZipFile(io.BytesIO(outer.read(info)))
            result[label] = {
                PurePosixPath(item.filename).as_posix(): nested.read(item)
                for item in nested.infolist()
                if not item.is_dir() and item.filename.lower().endswith(".unity3d")
            }
    if set(result) != {"BIG", "SMALL"}:
        raise RuntimeError("Expected both Big.zip and Small.zip inside the uploaded archive.")
    return result


def ptr_id(value):
    if isinstance(value, dict):
        return int(value.get("m_PathID", 0) or 0)
    return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)


def read_bundle(data: bytes):
    env = UnityPy.load(data)
    objects = list(env.objects)
    game_names = {}
    for obj in objects:
        if obj.type.name == "GameObject":
            try:
                tree = obj.read_typetree()
                game_names[obj.path_id] = str(tree.get("m_Name", ""))
            except Exception:
                pass
    transforms = {}
    for obj in objects:
        if obj.type.name not in ("Transform", "RectTransform"):
            continue
        try:
            tree = obj.read_typetree()
            scale = tree.get("m_LocalScale") or {}
            game_id = ptr_id(tree.get("m_GameObject", {}))
            father_id = ptr_id(tree.get("m_Father", {}))
            children = tree.get("m_Children") or []
            transforms[obj.path_id] = {
                "path_id": int(obj.path_id),
                "type": obj.type.name,
                "game_object_path_id": game_id,
                "name": game_names.get(game_id, ""),
                "father_path_id": father_id,
                "child_count": len(children),
                "scale": {axis: float(scale.get(axis, 0.0)) for axis in ("x", "y", "z")},
            }
        except Exception as exc:
            transforms[obj.path_id] = {"path_id": int(obj.path_id), "parse_error": str(exc)}
    return transforms


def main(path):
    with open(path, "rb") as stream:
        pairs = read_pair(stream.read())
    report = {"files": [], "summary": {}}
    totals = defaultdict(int)
    for name in sorted(set(pairs["BIG"]) | set(pairs["SMALL"])):
        big_data = pairs["BIG"].get(name)
        small_data = pairs["SMALL"].get(name)
        if big_data is None or small_data is None:
            report["files"].append({"file": name, "status": "missing_in_one_archive"})
            continue
        try:
            big = read_bundle(big_data)
            small = read_bundle(small_data)
        except Exception as exc:
            report["files"].append({"file": name, "status": "bundle_parse_failed", "error": str(exc)})
            continue
        rows = []
        for path_id in sorted(set(big) & set(small)):
            b, s = big[path_id], small[path_id]
            if "scale" not in b or "scale" not in s:
                continue
            changed = any(abs(b["scale"][a] - s["scale"][a]) > 1e-5 for a in ("x", "y", "z"))
            if changed:
                rows.append({
                    "path_id": path_id,
                    "name_big": b.get("name", ""),
                    "name_small": s.get("name", ""),
                    "parent_big": b.get("father_path_id"),
                    "parent_small": s.get("father_path_id"),
                    "children_big": b.get("child_count"),
                    "children_small": s.get("child_count"),
                    "scale_big": b["scale"],
                    "scale_small": s["scale"],
                })
        totals["files_compared"] += 1
        totals["transform_count_big"] += len(big)
        totals["transform_count_small"] += len(small)
        totals["changed_scale_records"] += len(rows)
        report["files"].append({
            "file": name,
            "status": "compared",
            "transform_count_big": len(big),
            "transform_count_small": len(small),
            "changed_scale_records": rows,
        })
    report["summary"] = dict(totals)
    with open("h-scale-diff.json", "w", encoding="utf-8") as stream:
        json.dump(report, stream, indent=2)
    print(json.dumps(report["summary"], indent=2))
    for item in report["files"]:
        print(f'{item["file"]}: {item["status"]}; changed scales={len(item.get("changed_scale_records", []))}')
    if not totals["files_compared"]:
        raise SystemExit("No matching UnityFS bundle pairs could be compared; inspect h-scale-diff.json")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: compare_h_scale.py <uploaded-archive.zip>")
    main(sys.argv[1])
