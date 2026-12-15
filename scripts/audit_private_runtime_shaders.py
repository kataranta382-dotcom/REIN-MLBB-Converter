#!/usr/bin/env python3
"""Read-only audit of every private production iOS shader bundle."""
from __future__ import annotations

import ast
import sys
from collections import Counter
from pathlib import Path

source_path = Path(sys.argv[1])
output_path = Path(sys.argv[2])
source = source_path.read_text(encoding="utf-8")
tree = ast.parse(source, filename=str(source_path))
report: list[str] = []


def emit(value: str = "") -> None:
    report.append(value)


emit(f"FILE={source_path.name}")
emit(f"BYTES={source_path.stat().st_size}")
emit(f"CLASSES={sum(isinstance(node, ast.ClassDef) for node in ast.walk(tree))}")
for node in tree.body:
    if isinstance(node, ast.ClassDef):
        methods = [
            child.name for child in node.body
            if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef))
        ]
        emit(f"CLASS|{node.name}|{','.join(methods)}")

shader_root = source_path.parent / "ios_shaders"
required = (
    "ShaderVariants.unity3d",
    "ShaderVariants_add.unity3d",
    "ShaderVariantsInBattle.unity3d",
    "ShaderVariants_add.pdl",
)
missing = [name for name in required if not (shader_root / name).is_file()]
for name in missing:
    emit(f"MISSING_BUNDLE={shader_root / name}")

package_root = source_path.parent.parent / "app_packages"
if package_root.is_dir():
    sys.path.append(str(package_root))

metal_rows: list[tuple[str, int, str, tuple[int, ...], str]] = []
total_objects = 0
object_types: Counter[str] = Counter()
read_errors: list[str] = []
scan_errors: list[str] = []

try:
    import UnityPy  # type: ignore
except Exception as exc:
    emit(f"UNITYPY_IMPORT_ERROR={type(exc).__name__}: {exc}")
    UnityPy = None  # type: ignore

if UnityPy is not None:
    for name in required:
        bundle = shader_root / name
        if not bundle.is_file():
            continue
        emit(f"BUNDLE|{name}|BYTES={bundle.stat().st_size}")
        try:
            env = UnityPy.load(str(bundle))
            objects = list(env.objects)
            total_objects += len(objects)
            object_types.update(str(obj.type.name) for obj in objects)
        except Exception as exc:
            message = f"{name}|{type(exc).__name__}|{exc}"
            scan_errors.append(message)
            emit(f"BUNDLE_SCAN_ERROR={message}")
            continue

        bundle_metal = 0
        for obj in objects:
            if obj.type.name != "Shader":
                continue
            try:
                data = obj.read()
                platforms = tuple(
                    int(value) for value in (getattr(data, "platforms", ()) or ())
                )
                if 14 not in platforms:
                    continue
                parsed = data.m_ParsedForm
                shader_name = str(getattr(parsed, "m_Name", ""))
                metal_rows.append((
                    name, int(obj.path_id), shader_name, platforms,
                    str(obj.assets_file.name),
                ))
                bundle_metal += 1
            except Exception as exc:
                message = (
                    f"{name}|PathID={int(obj.path_id)}|"
                    f"{type(exc).__name__}|{exc}"
                )
                read_errors.append(message)
                emit(f"SHADER_READ_ERROR={message}")
        emit(f"BUNDLE_METAL_SHADER_COUNT|{name}|{bundle_metal}")

emit(f"UNITYPY_OBJECT_COUNT={total_objects}")
for object_type, count in sorted(object_types.items()):
    emit(f"OBJECT_TYPE|{object_type}|{count}")
emit(f"SHADER_READ_ERROR_COUNT={len(read_errors)}")
emit(f"BUNDLE_SCAN_ERROR_COUNT={len(scan_errors)}")
emit(f"METAL_SHADER_COUNT={len(metal_rows)}")
emit(f"METAL_SHADER_TOTAL_COUNT={len(metal_rows)}")
platform_counts = Counter(
    platform
    for _, _, _, platforms, _ in metal_rows
    for platform in platforms
)
for platform, count in sorted(platform_counts.items()):
    label = "Metal" if platform == 14 else ("Vulkan" if platform == 18 else "other")
    emit(f"SHADER_PLATFORM|{platform}|{label}|{count}")
for bundle, path_id, shader_name, platforms, cab in metal_rows:
    if any(token in shader_name.casefold() for token in (
        "particle", "unlit", "mlhero", "effect", "toon", "shadow"
    )):
        emit(
            f"METAL|{bundle}|{path_id}|{shader_name}|"
            f"platforms={platforms}|cab={cab}"
        )

candidates = (
    "Unlit/TextureColor",
    "Unlit/TextureColorAlpha",
    "MLBBBuiltin/Mobile/Particles/Additive",
    "MLBBBuiltin/Mobile/Particles/Alpha Blended",
    "MLBBBuiltin/Mobile/Particles/Multiply",
    "MobileAlphaMultiply",
    "MLBBBuiltin/Legacy Shaders/Particles/Additive",
    "MLBBBuiltin/Legacy Shaders/Particles/Alpha Blended",
    "Mobile/Particles/Additive",
    "Mobile/Particles/Alpha Blended",
    "Mobile/Particles/Multiply",
)
names = {name.casefold() for _, _, name, _, _ in metal_rows}
for candidate in candidates:
    emit(f"CANDIDATE|{candidate}|{'FOUND' if candidate.casefold() in names else 'MISSING'}")

output_path.write_text("\n".join(report) + "\n", encoding="utf-8")
print(f"PRIVATE SHADER ENGINE AUDIT WRITTEN: {output_path}")
print(
    f"Scanned {len(required) - len(missing)} shader bundles; "
    f"found {len(metal_rows)} Metal shaders."
)
if missing or scan_errors or read_errors or UnityPy is None:
    raise SystemExit(1)
