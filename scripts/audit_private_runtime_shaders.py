#!/usr/bin/env python3
"""Read-only audit of the private production converter's iOS shader path.

This runs only inside the existing GitHub Actions build after the private
runtime archive has been extracted. It does not modify the runtime engine.
"""
from __future__ import annotations

import ast
import re
import sys
from pathlib import Path

source_path = Path(sys.argv[1])
output_path = Path(sys.argv[2])
source = source_path.read_text(encoding="utf-8")
lines = source.splitlines()
tree = ast.parse(source, filename=str(source_path))
report: list[str] = []

def emit(value: str = "") -> None:
    report.append(value)

emit(f"FILE={source_path.name}")
emit(f"BYTES={source_path.stat().st_size}")
emit(f"SHA256_SOURCE_LINES={len(lines)}")
emit("CLASSES_AND_METHODS:")
for node in tree.body:
    if isinstance(node, ast.ClassDef):
        names = [
            child.name for child in node.body
            if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef))
        ]
        emit(f"  class {node.name}: {', '.join(names)}")

needles = re.compile(
    r"shader|material|shader.?variant|metal|cab-|external|pptr|file.?id|"
    r"path.?id|shadow|m_shader|render.?pipeline",
    re.IGNORECASE,
)
interesting_names = re.compile(
    r"shader|material|convert_bundle|convert_file|external|shadow|"
    r"validate|dependency|reference",
    re.IGNORECASE,
)

emit("")
emit("RELEVANT_METHOD_SOURCE:")
classes = [node for node in ast.walk(tree) if isinstance(node, ast.ClassDef)]
selected: list[ast.AST] = []

# Include both class methods and module-level helpers. The production converter
# routes shader PPtrs and CAB dependencies through top-level functions too.
for parent in [tree, *classes]:
    for child in parent.body:
        if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef)):
            segment = lines[child.lineno - 1:child.end_lineno]
            joined = "\n".join(segment)
            if interesting_names.search(child.name) or needles.search(joined):
                selected.append(child)

seen: set[tuple[int, int]] = set()
for node in sorted(selected, key=lambda item: item.lineno):
    key = (node.lineno, node.end_lineno)
    if key in seen:
        continue
    seen.add(key)
    segment = lines[node.lineno - 1:node.end_lineno]
    emit(f"--- lines {node.lineno}-{node.end_lineno}: {getattr(node, 'name', '<function>')} ---")
    # Keep complete shader/conversion bodies: the middle of _convert_bundle
    # contains the actual Material shader-decision and CAB rewrite path.
    emit("\n".join(segment))

emit("")
emit("OTHER_SHADER_REFERENCE_LINES:")
matches = [i for i, line in enumerate(lines) if needles.search(line)]
merged: list[tuple[int, int]] = []
for idx in matches:
    start, end = max(0, idx - 2), min(len(lines), idx + 3)
    if merged and start <= merged[-1][1]:
        merged[-1] = (merged[-1][0], max(merged[-1][1], end))
    else:
        merged.append((start, end))
for start, end in merged[:100]:
    emit(f"--- lines {start + 1}-{end} ---")
    emit("\n".join(lines[start:end]))

# Inspect the actual bundled iOS ShaderVariants CAB, not only converter source.
# app_packages is the UnityPy dependency root in REIN-runtime.zip. The audit is
# best-effort so a package ABI mismatch is recorded instead of blocking builds.
shader_bundle = source_path.parent / "ios_shaders" / "ShaderVariants.unity3d"
emit("")
emit("IOS_SHADER_VARIANTS_BUNDLE:")
if not shader_bundle.is_file():
    emit(f"MISSING: {shader_bundle}")
else:
    emit(f"PATH={shader_bundle}")
    emit(f"BYTES={shader_bundle.stat().st_size}")
    package_root = source_path.parent.parent / "app_packages"
    if package_root.is_dir():
        # Keep host-installed compression extensions ahead of the trimmed iOS package tree.
        # UnityPy itself is resolved from app_packages after standard Python paths.
        sys.path.append(str(package_root))
    try:
        import UnityPy  # type: ignore
        env = UnityPy.load(str(shader_bundle))
        shader_rows = []
        for obj in env.objects:
            if obj.type.name != "Shader":
                continue
            data = obj.read()
            platforms = tuple(int(value) for value in getattr(data, "platforms", ()))
            if 14 not in platforms:
                continue
            parsed = data.m_ParsedForm
            name = str(getattr(parsed, "m_Name", ""))
            blend_mode = "unknown"
            subshaders = getattr(parsed, "m_SubShaders", ()) or ()
            for subshader in subshaders:
                passes = getattr(subshader, "m_Passes", ()) or ()
                if not passes:
                    continue
                state = getattr(passes[0], "m_State", None)
                blend = getattr(state, "rtBlend0", None) if state is not None else None
                if blend is None:
                    continue
                src_value = getattr(getattr(blend, "srcBlend", None), "val", None)
                dst_value = getattr(getattr(blend, "destBlend", None), "val", None)
                try:
                    src_value = int(round(float(src_value)))
                    dst_value = int(round(float(dst_value)))
                except (TypeError, ValueError, OverflowError):
                    continue
                if dst_value == 1 and src_value in {1, 5, 9}:
                    blend_mode = "additive"
                elif (src_value in {2, 3, 4, 6, 7, 8}
                      or dst_value in {2, 3, 4, 6, 7, 8}):
                    blend_mode = "multiply"
                elif (dst_value == 10 or src_value == 10
                      or (src_value == 5 and dst_value == 0)):
                    blend_mode = "alpha_blended"
                elif src_value == 1 and dst_value == 0:
                    blend_mode = "opaque"
                else:
                    blend_mode = "unknown"
                break
            shader_rows.append((int(obj.path_id), name, platforms, str(obj.assets_file.name), blend_mode))
        emit(f"METAL_SHADER_COUNT={len(shader_rows)}")
        for mode in ("additive", "alpha_blended", "multiply", "opaque"):
            candidates = [name for _, name, _, _, kind in shader_rows if kind == mode]
            emit(f"BLEND_SHADER_COUNT|{mode}|{len(candidates)}")
            for name in candidates[:80]:
                emit(f"BLEND_SHADER|{mode}|{name}")
        wanted = ("particle", "unlit", "mlhero", "effect", "toon", "shadow")
        for path_id, name, platforms, cab, blend_mode in shader_rows:
            if any(token in name.casefold() for token in wanted):
                emit(f"METAL|{path_id}|{name}|platforms={platforms}|cab={cab}")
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
        names = {name.casefold(): path_id for path_id, name, _, _, _ in shader_rows}
        for candidate in candidates:
            emit(f"CANDIDATE|{candidate}|{'FOUND' if candidate.casefold() in names else 'MISSING'}")
    except Exception as exc:
        emit(f"SCAN_ERROR={type(exc).__name__}: {exc}")


# Independent diagnostic pass: show every UnityPy object type and shader platform.
# This reveals whether zero Metal results mean absent shader objects, read errors,
# or a platform mismatch; do not guess based on the file signature alone.
if shader_bundle.is_file():
    try:
        env_diag = UnityPy.load(str(shader_bundle))
        diagnostic_objects = list(env_diag.objects)
        from collections import Counter
        type_counts = Counter(str(obj.type.name) for obj in diagnostic_objects)
        emit(f"UNITYPY_OBJECT_COUNT={len(diagnostic_objects)}")
        for type_name, count in sorted(type_counts.items()):
            emit(f"OBJECT_TYPE|{type_name}|{count}")
        platform_counts = Counter()
        diagnostic_shader_count = 0
        diagnostic_read_errors = 0
        for obj in diagnostic_objects:
            if obj.type.name != "Shader":
                continue
            diagnostic_shader_count += 1
            try:
                data = obj.read()
                for platform in getattr(data, "platforms", ()):
                    platform_counts[int(platform)] += 1
            except Exception as exc:
                diagnostic_read_errors += 1
                emit(f"SHADER_READ_ERROR|{int(obj.path_id)}|{type(exc).__name__}|{exc}")
        emit(f"SHADER_OBJECT_COUNT={diagnostic_shader_count}")
        emit(f"SHADER_READ_ERRORS={diagnostic_read_errors}")
        for platform, count in sorted(platform_counts.items()):
            label = "Metal" if platform == 14 else ("Vulkan" if platform == 18 else "other")
            emit(f"SHADER_PLATFORM|{platform}|{label}|{count}")
    except Exception as exc:
        emit(f"UNITYPY_DIAGNOSTIC_ERROR={type(exc).__name__}: {exc}")

output_path.write_text("\n".join(report) + "\n", encoding="utf-8")
print(f"PRIVATE SHADER ENGINE AUDIT WRITTEN: {output_path}")
print(f"Found {len(classes)} classes, {len(selected)} relevant methods, {len(matches)} shader/reference lines.")
