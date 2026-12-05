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

        logs: list[str] = []
        changed = _apply_hero_scale_to_converted_tree(root, 0.5, logs)
        if changed < 27:
            raise SystemExit(
                "FAIL: expected at least 27 reference rig Transform changes at 0.50x; "
                f"got {changed} total rig/animation scale edits.\n" + "\n".join(logs)
            )

        env = UnityPy.load(str(target))
        objects = list(env.objects)
        game_names = {}
        for obj in objects:
            if obj.type.name == "GameObject":
                try:
                    game_names[obj.path_id] = str(obj.read_typetree().get("m_Name", ""))
                except Exception:
                    pass

        scaled = []
        for obj in objects:
            if obj.type.name != "Transform":
                continue
            tree = obj.read_typetree()
            scale = tree.get("m_LocalScale") or {}
            if all(abs(float(scale.get(axis, 0.0)) - 0.5) < 1e-5 for axis in ("x", "y", "z")):
                game_id = pointer_id(tree.get("m_GameObject", {}))
                scaled.append(game_names.get(game_id, ""))

        if len(scaled) != 27:
            raise SystemExit(
                f"FAIL: expected 27 serialized Transform scales at 0.50x; got {len(scaled)}"
            )

        print(json.dumps({
            "status": "passed",
            "requested_factor": 0.5,
            "changed_transform_count": changed,
            "verified_serialized_transform_count": len(scaled),
            "scaled_gameobject_names": sorted(scaled),
            "diagnostics": logs,
        }, indent=2))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: test_hero_scale_reference.py <Dalawang.h.zip>")
    main(Path(sys.argv[1]))
