#!/usr/bin/env python3
"""Regression-test the live hero scaler against the supplied BIG H-folder."""
from __future__ import annotations

import io
import json
import sys
import tempfile
import zipfile
from pathlib import Path, PurePosixPath

import UnityPy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from converter_bridge import _apply_hero_scale_to_converted_tree


def pointer_id(value):
    if isinstance(value, dict):
        return int(value.get("m_PathID", value.get("path_id", 0)) or 0)
    return int(getattr(value, "path_id", getattr(value, "m_PathID", 0)) or 0)


def main(outer_zip: Path) -> None:
    with zipfile.ZipFile(outer_zip) as outer:
        nested_name = next(
            name for name in outer.namelist()
            if PurePosixPath(name).name.casefold() == "big.zip"
        )
        with zipfile.ZipFile(io.BytesIO(outer.read(nested_name))) as big:
            target_name = next(
                name for name in big.namelist()
                if PurePosixPath(name).as_posix().casefold()
                == "h/hero_cowboy_skin.unity3d"
            )
            bundle_bytes = big.read(target_name)

    with tempfile.TemporaryDirectory(prefix="rein-scale-regression-") as temp:
        root = Path(temp)
        target = root / "h" / "hero_cowboy_skin.unity3d"
        target.parent.mkdir(parents=True)
        target.write_bytes(bundle_bytes)
        before_path = root / "before.bundle"
        before_path.write_bytes(bundle_bytes)

        def read_transform_data(path: Path):
            env = UnityPy.load(str(path))
            scales = {}
            parents = {}
            for obj in env.objects:
                if obj.type.name != "Transform":
                    continue
                tree = obj.read_typetree()
                scales[obj.path_id] = dict(tree.get("m_LocalScale") or {})
                parents[obj.path_id] = pointer_id(tree.get("m_Father", {}))
            return scales, parents

        before_scales, before_parents = read_transform_data(before_path)
        logs: list[str] = []
        changed = _apply_hero_scale_to_converted_tree(root, 0.5, 0.5, logs, depth_factor=0.5)
        if changed < 1:
            raise SystemExit(
                "FAIL: expected at least one renderer-linked model root to be scaled at 0.50x.\\n"
                + "\\n".join(logs)
            )

        after_scales, _ = read_transform_data(target)
        scaled_ids = []
        for path_id, before in before_scales.items():
            after = after_scales.get(path_id, {})
            if all(
                axis in before and axis in after
                and abs(float(after[axis]) - float(before[axis]) * 0.5) < 1e-5
                for axis in ("x", "y", "z")
            ):
                scaled_ids.append(path_id)

        root_ids = []
        for line in logs:
            if "applied at model root" in line:
                try:
                    root_token = line.split("model root", 1)[1].split(":", 1)[0].split("(", 1)[0].strip()
                    root_ids.append(int(root_token))
                except (ValueError, IndexError):
                    pass
        if not root_ids or not set(root_ids).intersection(scaled_ids):
            raise SystemExit(
                "FAIL: no detected renderer-linked model root has all XYZ components scaled.\\n"
                + "\\n".join(logs)
            )

        def is_descendant(path_id: int, ancestor_id: int) -> bool:
            seen = set()
            current = path_id
            while current and current not in seen:
                if current == ancestor_id:
                    return True
                seen.add(current)
                current = before_parents.get(current, 0)
            return False

        verified_descendants = max(
            (sum(1 for path_id in before_parents if is_descendant(path_id, root_id)) for root_id in root_ids),
            default=0,
        )
        if verified_descendants < 27:
            raise SystemExit(
                "FAIL: expected the scaled model root to cover the 27-transform reference rig; "
                f"found {verified_descendants}.\\n" + "\\n".join(logs)
            )

        print(json.dumps({
            "status": "passed",
            "requested_factor_xyz": [0.5, 0.5, 0.5],
            "changed_model_root_count": changed,
            "verified_scaled_root_ids": sorted(set(root_ids).intersection(scaled_ids)),
            "verified_descendant_transform_count": verified_descendants,
            "diagnostics": logs,
        }, indent=2))

if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: test_hero_scale_reference.py <Dalawang.h.zip>")
    main(Path(sys.argv[1]))
