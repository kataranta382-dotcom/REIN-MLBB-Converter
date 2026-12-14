#!/usr/bin/env python3
"""Replace private ShaderCatalog discovery with the verified four-bundle folder scan.

The private runtime's original _shader_files implementation differs from the
public source tree. Replace that one method by AST source range, not by guessing
at its internal suffix predicate.
"""
from __future__ import annotations

import argparse
import ast
from pathlib import Path


METHOD_MARKER = "_REIN_PDL_SHADER_DISCOVERY_V1"

METHOD_SOURCE = '''    def _shader_files(self) -> list[Path]:
        # _REIN_PDL_SHADER_DISCOVERY_V1
        source = self.shader_source
        if source.is_file():
            return [source]
        if not source.is_dir():
            raise ConversionError(f"ShaderVariants path does not exist: {source}")
        preferred = [
            path for path in source.rglob("*")
            if path.is_file()
            and path.suffix.lower() in {".unity3d", ".pdl"}
            and "shader" in path.name.lower()
        ]
        if preferred:
            return sorted(preferred)
        raise ConversionError(
            "No ShaderVariants .unity3d or .pdl UnityFS bundles were found in the selected folder."
        )
'''


def _find_catalog_method(tree: ast.Module):
    classes = [
        node for node in ast.walk(tree)
        if isinstance(node, ast.ClassDef) and node.name == "ShaderCatalog"
    ]
    if len(classes) != 1:
        raise RuntimeError(
            "Expected exactly one ShaderCatalog class; refusing to patch the wrong runtime component."
        )
    catalog = classes[0]
    methods = [
        node for node in catalog.body
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef))
        and node.name == "_shader_files"
    ]
    if len(methods) != 1:
        raise RuntimeError(
            "Expected exactly one ShaderCatalog._shader_files method; refusing a partial patch."
        )
    if not any(
        isinstance(node, ast.Attribute)
        and node.attr == "shader_source"
        and isinstance(node.value, ast.Name)
        and node.value.id == "self"
        for node in ast.walk(catalog)
    ):
        raise RuntimeError(
            "ShaderCatalog no longer exposes self.shader_source; refusing incompatible method replacement."
        )
    method = methods[0]
    if not method.args.args or method.args.args[0].arg != "self":
        raise RuntimeError("ShaderCatalog._shader_files signature changed; refusing unsafe replacement.")
    return method


def _verify_method(method: ast.AST) -> None:
    has_scan = any(
        isinstance(node, ast.Call)
        and isinstance(node.func, ast.Attribute)
        and node.func.attr == "rglob"
        for node in ast.walk(method)
    )
    has_suffix_set = any(
        isinstance(node, ast.Compare)
        and ".suffix." in ast.unparse(node.left)
        and {
            item.value for item in ast.walk(node)
            if isinstance(item, ast.Constant)
            and isinstance(item.value, str)
        } >= {".unity3d", ".pdl"}
        for node in ast.walk(method)
    )
    if not has_scan or not has_suffix_set:
        raise RuntimeError(
            "Private ShaderCatalog method does not recursively discover both .unity3d and .pdl files."
        )


def patch_shader_discovery(path: Path) -> bool:
    source = path.read_text(encoding="utf-8")
    tree = ast.parse(source, filename=str(path))
    method = _find_catalog_method(tree)
    lines = source.splitlines(keepends=True)
    original = "".join(lines[method.lineno - 1:method.end_lineno])

    if METHOD_MARKER in original:
        _verify_method(method)
        return False

    prefix = "".join(lines[:method.lineno - 1])
    suffix = "".join(lines[method.end_lineno:])
    candidate = prefix + METHOD_SOURCE + suffix
    candidate_tree = ast.parse(candidate, filename=str(path))
    candidate_method = _find_catalog_method(candidate_tree)
    _verify_method(candidate_method)
    compile(candidate, str(path), "exec")
    path.write_text(candidate, encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("converter", type=Path)
    args = parser.parse_args()
    changed = patch_shader_discovery(args.converter)
    print(
        "PRIVATE RUNTIME SHADER DISCOVERY NOW RECURSIVELY INCLUDES .unity3d AND .pdl"
        if changed else "PRIVATE RUNTIME SHADER DISCOVERY ALREADY HAS THE VERIFIED PDL SCAN"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
