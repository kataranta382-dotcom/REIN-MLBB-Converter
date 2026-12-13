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

output_path.write_text("\n".join(report) + "\n", encoding="utf-8")
print(f"PRIVATE SHADER ENGINE AUDIT WRITTEN: {output_path}")
print(f"Found {len(classes)} classes, {len(selected)} relevant methods, {len(matches)} shader/reference lines.")
