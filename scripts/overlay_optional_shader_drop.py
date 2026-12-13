#!/usr/bin/env python3
"""Overlay repo-managed shader bundles onto the private iOS runtime."""
from __future__ import annotations
import argparse
import hashlib
import shutil
from pathlib import Path

ALLOWED = (
    "ShaderVariants.unity3d",
    "ShaderVariants_add.unity3d",
    "ShaderVariantsInBattle.unity3d",
)

def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("drop_dir", type=Path)
    parser.add_argument("runtime_shader_dir", type=Path)
    args = parser.parse_args()
    drop_dir, runtime_dir = args.drop_dir, args.runtime_shader_dir
    if not drop_dir.exists():
        print(f"No shader drop folder at {drop_dir}; using verified runtime shaders unchanged.")
        return 0
    if not drop_dir.is_dir():
        raise SystemExit(f"ERROR: shader drop path is not a directory: {drop_dir}")
    unexpected = sorted(
        p.name for p in drop_dir.iterdir()
        if p.is_file() and p.suffix.lower() == ".unity3d" and p.name not in ALLOWED
    )
    if unexpected:
        raise SystemExit("ERROR: unsupported shader bundle filename(s): " + ", ".join(unexpected))
    selected = [drop_dir / name for name in ALLOWED if (drop_dir / name).is_file()]
    if not selected:
        print(f"No .unity3d overrides found in {drop_dir}; using verified runtime shaders unchanged.")
        return 0
    runtime_dir.mkdir(parents=True, exist_ok=True)
    for source in selected:
        if source.stat().st_size == 0:
            raise SystemExit(f"ERROR: empty shader bundle: {source}")
        destination = runtime_dir / source.name
        shutil.copy2(source, destination)
        print(f"OVERLAY {source.name} size={destination.stat().st_size} sha256={sha256(destination)}")
    missing = [
        name for name in ALLOWED
        if not (runtime_dir / name).is_file() or (runtime_dir / name).stat().st_size == 0
    ]
    if missing:
        raise SystemExit("ERROR: required runtime shader bundle(s) missing after overlay: " + ", ".join(missing))
    print(f"Shader overlay complete: {len(selected)} bundle(s) replaced; all 3 required bundles are present.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
