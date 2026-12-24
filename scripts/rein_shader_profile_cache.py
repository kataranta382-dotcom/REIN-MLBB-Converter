#!/usr/bin/env python3
"""Build and use a hash-verified precomputed REIN iOS shader catalog."""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
import sys
import tempfile
from pathlib import Path
from types import SimpleNamespace

SCHEMA = "rein.shader-catalog.v1"
MARKER = "REIN_SHADER_PROFILE_CACHE_V1"
METAL_PLATFORM = 14

HELPER = r'''
# REIN_SHADER_PROFILE_CACHE_V1
def _rein_try_load_shader_profile(catalog):
    """Hydrate the shader index only when every selected bundle matches exactly."""
    import hashlib
    import json
    from pathlib import Path

    profile_path = Path(__file__).resolve().parent / "rein_shader_catalog.json"
    if not profile_path.is_file():
        return False
    try:
        profile = json.loads(profile_path.read_text(encoding="utf-8"))
        if profile.get("schema") != "rein.shader-catalog.v1" or int(profile.get("target_platform", -1)) != 14:
            raise ValueError("unsupported or non-Metal profile")
        files = catalog._shader_files()
        expected = profile.get("bundles")
        if not isinstance(expected, list) or not expected or len(files) != len(expected):
            catalog.log("Cached REIN shader profile bundle count mismatch; using live scan.")
            return False
        actual = []
        for path in files:
            digest = hashlib.sha256()
            with path.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(chunk)
            actual.append({"file": path.name, "size": path.stat().st_size, "sha256": digest.hexdigest()})
        key = lambda row: (str(row.get("file", "")), int(row.get("size", -1)), str(row.get("sha256", "")))
        if sorted(actual, key=key) != sorted(expected, key=key):
            catalog.log("Cached REIN shader profile hash mismatch; using live scan.")
            return False
        rows = profile.get("shaders")
        if not isinstance(rows, list) or not rows:
            raise ValueError("profile has no shader records")
        prepared = []
        for row in rows:
            if not isinstance(row, dict):
                raise ValueError("invalid shader record")
            path_id = int(row["path_id"])
            name = str(row["name"])
            platforms = tuple(int(value) for value in row["platforms"])
            cab_uri = str(row["cab_uri"]).lower()
            if not name or 14 not in platforms or not cab_uri.startswith("archive:/cab-"):
                raise ValueError("incomplete or unverified shader record")
            prepared.append(ShaderInfo(
                path_id=path_id,
                name=name,
                properties=frozenset(str(value) for value in row.get("properties", [])),
                property_types={str(key): int(value) for key, value in row.get("property_types", {}).items()},
                platforms=platforms,
                cab_uri=cab_uri,
                source_bundle=str(row["source_bundle"]),
            ))
        # Apply atomically only after the complete profile has passed validation.
        for info in prepared:
            catalog.by_path_id.setdefault(info.path_id, []).append(info)
            catalog.by_name.setdefault(info.name.lower(), []).append(info)
        catalog.log(f"Loaded precomputed REIN shader profile: {len(prepared)} Metal shaders from {len(actual)} exact, hash-verified bundles.")
        return True
    except Exception as exc:
        catalog.log(f"Cached REIN shader profile unavailable ({type(exc).__name__}: {exc}); using live scan.")
        return False
'''


def shader_files(root: Path) -> list[Path]:
    if root.is_file():
        return [root]
    if not root.is_dir():
        raise FileNotFoundError(f"Shader bundle folder does not exist: {root}")
    found = sorted(p for p in root.rglob("*") if p.is_file()
                   and p.suffix.lower() in {".unity3d", ".pdl"}
                   and "shader" in p.name.lower())
    if not found:
        raise ValueError(f"No ShaderVariants .unity3d or .pdl files found in {root}")
    return found


def digest_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build_profile(root: Path, output: Path, packages: Path | None = None, unitypy=None) -> dict:
    """Build once at archive time from the exact iOS shader bundles."""
    if packages is not None:
        sys.path.insert(0, str(packages))
    if unitypy is None:
        import UnityPy as unitypy
    files = shader_files(root)
    bundles = [{"file": p.name, "size": p.stat().st_size, "sha256": digest_file(p)} for p in files]
    shaders = []
    for path in files:
        env = unitypy.load(str(path))
        for obj in env.objects:
            if getattr(getattr(obj, "type", None), "name", "") != "Shader":
                continue
            data = obj.read()
            platforms = tuple(int(v) for v in (getattr(data, "platforms", ()) or ()))
            if METAL_PLATFORM not in platforms:
                continue
            parsed = data.m_ParsedForm
            prop_info = getattr(parsed, "m_PropInfo", None)
            props = tuple(getattr(prop_info, "m_Props", ()) or ()) if prop_info else ()
            cab = str(getattr(obj.assets_file, "name", "")).strip().lower()
            name = str(parsed.m_Name)
            if not cab.startswith("cab-") or not name:
                raise ValueError(f"Shader in {path.name} has no usable name/CAB identity.")
            shaders.append({
                "path_id": int(obj.path_id), "name": name,
                "properties": [str(p.m_Name) for p in props],
                "property_types": {str(p.m_Name): int(p.m_Type) for p in props},
                "platforms": list(platforms),
                "cab_uri": f"archive:/{cab}/{cab}", "source_bundle": path.name,
            })
        del env
    if not shaders:
        raise ValueError("The selected bundles contain no iOS Metal shader records.")
    profile = {"schema": SCHEMA, "target_platform": METAL_PLATFORM,
               "bundle_count": len(bundles), "shader_count": len(shaders),
               "bundles": bundles, "shaders": shaders}
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(profile, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return profile


def patch_converter(path: Path) -> bool:
    source = path.read_text(encoding="utf-8")
    if MARKER in source:
        if "if _rein_try_load_shader_profile(self):" not in source:
            raise RuntimeError("Profile cache marker exists without the loader hook.")
        compile(source, str(path), "exec")
        return False
    tree = ast.parse(source, filename=str(path))
    classes = [n for n in tree.body if isinstance(n, ast.ClassDef) and n.name == "ShaderCatalog"]
    if len(classes) != 1:
        raise RuntimeError("Expected one ShaderCatalog; refusing unsafe patch.")
    scans = [n for n in classes[0].body if isinstance(n, ast.FunctionDef) and n.name == "_scan"]
    if len(scans) != 1 or not scans[0].args.args or scans[0].args.args[0].arg != "self":
        raise RuntimeError("Expected ShaderCatalog._scan(self); refusing unsafe patch.")
    if not any(isinstance(n, ast.ClassDef) and n.name == "ShaderInfo" for n in tree.body):
        raise RuntimeError("ShaderInfo class missing; cannot load cached records.")
    lines = source.splitlines(keepends=True)
    lines.insert(classes[0].lineno - 1, HELPER.strip("\n") + "\n")
    candidate = "".join(lines)
    parsed = ast.parse(candidate, filename=str(path))
    catalog = next(n for n in parsed.body if isinstance(n, ast.ClassDef) and n.name == "ShaderCatalog")
    scan = next(n for n in catalog.body if isinstance(n, ast.FunctionDef) and n.name == "_scan")
    after = scan.body[0].end_lineno if (
        isinstance(scan.body[0], ast.Expr) and isinstance(scan.body[0].value, ast.Constant)
        and isinstance(scan.body[0].value.value, str)
    ) else scan.lineno
    lines = candidate.splitlines(keepends=True)
    lines.insert(after, "        if _rein_try_load_shader_profile(self):\n            return\n")
    patched = "".join(lines)
    compile(patched, str(path), "exec")
    path.write_text(patched, encoding="utf-8")
    return True


def self_test() -> None:
    with tempfile.TemporaryDirectory(prefix="rein-shader-profile-test-") as tmp:
        root = Path(tmp)
        shader_dir = root / "shaders"
        shader_dir.mkdir()
        bundle = shader_dir / "ShaderVariants.unity3d"
        bundle.write_bytes(b"profile fixture")
        prop = SimpleNamespace(m_Name="_MainTex", m_Type=4)
        shader = SimpleNamespace(
            type=SimpleNamespace(name="Shader"), path_id=12345,
            assets_file=SimpleNamespace(name="CAB-abc123"),
            read=lambda: SimpleNamespace(platforms=[14], m_ParsedForm=SimpleNamespace(
                m_Name="Unlit/Test", m_PropInfo=SimpleNamespace(m_Props=[prop]))))
        fake_unitypy = SimpleNamespace(load=lambda _: SimpleNamespace(objects=[shader]))
        profile_path = root / "app" / "rein_shader_catalog.json"
        profile = build_profile(shader_dir, profile_path, unitypy=fake_unitypy)
        assert profile["shader_count"] == 1 and profile["shaders"][0]["property_types"] == {"_MainTex": 4}
        converter = root / "app" / "mlbb_ios_converter.py"
        converter.parent.mkdir(parents=True, exist_ok=True)
        converter.write_text(
            "from pathlib import Path\n"
            "class ShaderInfo:\n"
            "    def __init__(self, **v): self.__dict__.update(v)\n"
            "class ShaderCatalog:\n"
            "    def __init__(self, root): self.root=Path(root); self.by_path_id={}; self.by_name={}; self.logs=[]; self.live=False\n"
            "    def _shader_files(self): return sorted(self.root.glob('*.unity3d'))\n"
            "    def log(self, s): self.logs.append(s)\n"
            "    def _scan(self):\n"
            "        self.live=True\n")
        assert patch_converter(converter)
        assert not patch_converter(converter)
        ns = {"__file__": str(converter)}
        exec(compile(converter.read_text(), str(converter), "exec"), ns)
        catalog = ns["ShaderCatalog"](shader_dir)
        catalog._scan()
        assert not catalog.live and 12345 in catalog.by_path_id and "unlit/test" in catalog.by_name
        bundle.write_bytes(b"changed fixture")
        stale = ns["ShaderCatalog"](shader_dir)
        stale._scan()
        assert stale.live and not stale.by_path_id
        assert any("hash mismatch" in s for s in stale.logs)
    print("REIN PRECOMPUTED SHADER PROFILE CACHE TEST PASSED")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    build = sub.add_parser("build")
    build.add_argument("--shader-root", type=Path, required=True)
    build.add_argument("--output", type=Path, required=True)
    build.add_argument("--packages", type=Path)
    patch = sub.add_parser("patch")
    patch.add_argument("--converter", type=Path, required=True)
    sub.add_parser("test")
    args = parser.parse_args()
    if args.command == "build":
        profile = build_profile(args.shader_root, args.output, args.packages)
        print(f"REIN SHADER PROFILE BUILT: {profile['shader_count']} Metal shaders from {profile['bundle_count']} exact bundles.")
    elif args.command == "patch":
        changed = patch_converter(args.converter)
        print("REIN SHADER PROFILE CACHE PATCHED" if changed else "REIN SHADER PROFILE CACHE ALREADY PRESENT")
    else:
        self_test()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
