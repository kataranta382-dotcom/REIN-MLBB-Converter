#!/usr/bin/env python3
"""Fail-closed patch: include .pdl UnityFS files in the private iOS shader catalog."""
from __future__ import annotations

import argparse
import ast
import re
from pathlib import Path


def patch_shader_discovery(path: Path) -> bool:
    source = path.read_text(encoding="utf-8")
    tree = ast.parse(source, filename=str(path))
    classes = [
        node for node in ast.walk(tree)
        if isinstance(node, ast.ClassDef) and node.name == "ShaderCatalog"
    ]
    if len(classes) != 1:
        raise RuntimeError("Expected exactly one ShaderCatalog class; refusing unsafe private-runtime patch.")
    methods = [
        node for node in classes[0].body
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
        and node.name == "_shader_files"
    ]
    if len(methods) != 1:
        raise RuntimeError("Expected exactly one ShaderCatalog._shader_files method; refusing unsafe patch.")

    method = methods[0]
    lines = source.splitlines(keepends=True)
    original = "".join(lines[method.lineno - 1:method.end_lineno])
    def has_pdl_suffix_filter(function: ast.AST) -> bool:
        for candidate in ast.walk(function):
            if not isinstance(candidate, ast.Compare):
                continue
            left = ast.unparse(candidate.left)
            compared_values = [
                node.value for node in ast.walk(candidate)
                if isinstance(node, ast.Constant) and isinstance(node.value, str)
            ]
            if ".suffix." in left and ".pdl" in compared_values and ".unity3d" in compared_values:
                return True
        return False

    if has_pdl_suffix_filter(method):
        return False

    patched = re.sub(
        r"""([A-Za-z_]\w*\.suffix\.(?:lower|casefold)\(\))\s*==\s*(["'])\.unity3d\2""",
        r'\1 in {".unity3d", ".pdl"}',
        original,
    )
    if patched == original:
        patched = re.sub(
            r"""([A-Za-z_]\w*\.suffix\.(?:lower|casefold)\(\))\s+in\s+\{([^}]*)\}""",
            lambda match: (
                match.group(0) if '".pdl"' in match.group(2) or "' .pdl '" in match.group(2)
                else match.group(1) + " in {" + match.group(2).rstrip() + ', ".pdl"}'
            ),
            original,
        )
    if patched == original or ".pdl" not in patched:
        raise RuntimeError(
            "ShaderCatalog._shader_files does not contain a recognized .unity3d suffix filter; "
            "refusing to claim .pdl support without changing the real discovery predicate."
        )

    candidate = source.replace(original, patched, 1)
    candidate_tree = ast.parse(candidate, filename=str(path))
    candidate_class = next(
        node for node in candidate_tree.body
        if isinstance(node, ast.ClassDef) and node.name == "ShaderCatalog"
    )
    candidate_method = next(
        node for node in candidate_class.body
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
        and node.name == "_shader_files"
    )
    if not any(
        isinstance(node, ast.Compare)
        and ".suffix." in ast.unparse(node.left)
        and {value for value in (
            item.value for item in ast.walk(node)
            if isinstance(item, ast.Constant) and isinstance(item.value, str)
        )} >= {".unity3d", ".pdl"}
        for node in ast.walk(candidate_method)
    ):
        raise RuntimeError("Patched ShaderCatalog._shader_files does not filter both .unity3d and .pdl suffixes.")
    compile(candidate, str(path), "exec")
    path.write_text(candidate, encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("converter", type=Path)
    args = parser.parse_args()
    changed = patch_shader_discovery(args.converter)
    print(
        "PRIVATE RUNTIME SHADER DISCOVERY NOW INCLUDES .unity3d AND .pdl"
        if changed else "PRIVATE RUNTIME SHADER DISCOVERY ALREADY INCLUDES .pdl"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
