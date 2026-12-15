#!/usr/bin/env python3
"""Verify required UnityFS shader bundles in the private REIN iOS runtime."""
from __future__ import annotations

import hashlib
import sys
from pathlib import Path

REQUIRED_BUNDLES = (
    "ShaderVariants_add.pdl",
    "ShaderVariants.unity3d",
    "ShaderVariants_add.unity3d",
    "ShaderVariantsInBattle.unity3d",
)


def audit_shader_bundles(shader_root: Path) -> list[tuple[str, int, str]]:
    """Return name, byte count and SHA-256 for every required UnityFS bundle."""
    rows: list[tuple[str, int, str]] = []
    errors: list[str] = []
    for name in REQUIRED_BUNDLES:
        path = shader_root / name
        if not path.is_file():
            errors.append(f"MISSING: {path}")
            continue
        size = path.stat().st_size
        with path.open("rb") as stream:
            signature = stream.read(7)
        if size < 64:
            errors.append(f"TOO_SMALL: {name} ({size} bytes)")
            continue
        if signature != b"UnityFS":
            errors.append(f"BAD_SIGNATURE: {name} ({signature!r})")
            continue
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        rows.append((name, size, digest.hexdigest()))
    if errors:
        raise RuntimeError("Private iOS shader bundle audit failed:\n" + "\n".join(errors))
    if len(rows) != len(REQUIRED_BUNDLES):
        raise RuntimeError(f"Expected {len(REQUIRED_BUNDLES)} bundles, got {len(rows)}")
    return rows


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: audit_private_runtime_shader_bundles.py SHADER_DIR REPORT_FILE")
    root = Path(sys.argv[1])
    report_path = Path(sys.argv[2])
    try:
        rows = audit_shader_bundles(root)
    except Exception as exc:
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(f"FAILED: {exc}\n", encoding="utf-8")
        print(f"PRIVATE IOS SHADER BUNDLE AUDIT FAILED: {exc}", file=sys.stderr)
        return 1
    output = [
        "PRIVATE_IOS_SHADER_BUNDLE_AUDIT=PASS",
        f"SHADER_DIRECTORY={root}",
    ]
    for name, size, digest in rows:
        output.append(f"BUNDLE|{name}|BYTES={size}|SHA256={digest}")
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text("\n".join(output) + "\n", encoding="utf-8")
    print("\n".join(output))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
