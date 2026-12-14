#!/usr/bin/env python3
from __future__ import annotations

import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "python"))

from patch_runtime_shader_bundle_support import patch_shader_discovery

FIXTURE = '''from pathlib import Path
class ConversionError(RuntimeError):
    pass
class ShaderCatalog:
    def __init__(self, shader_source):
        self.shader_source = shader_source
    def _shader_files(self):
        source = self.shader_source
        if source.is_file():
            return sorted(source.parent.glob("*.unity3d"))
        return sorted(source.glob("*.unity3d"))
'''

def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_shader_bundle_support_") as temporary:
        root = Path(temporary)
        runtime_converter = root / "mlbb_ios_converter.py"
        runtime_converter.write_text(FIXTURE, encoding="utf-8")
        assert patch_shader_discovery(runtime_converter) is True
        patched = runtime_converter.read_text(encoding="utf-8")
        compile(patched, str(runtime_converter), "exec")
        assert "_REIN_PDL_SHADER_DISCOVERY_V1" in patched
        namespace = {}
        exec(compile(patched, str(runtime_converter), "exec"), namespace)
        bundled_dir = root / "ios_shaders"
        bundled_dir.mkdir()
        names = (
            "ShaderVariants.unity3d",
            "ShaderVariants_add.unity3d",
            "ShaderVariantsInBattle.unity3d",
            "ShaderVariants_add.pdl",
        )
        for name in names:
            (bundled_dir / name).write_bytes(b"UnityFS\\x00" + bytes(96))
        (bundled_dir / "not-a-shader.txt").write_text("ignore", encoding="utf-8")
        discovered = namespace["ShaderCatalog"](bundled_dir)._shader_files()
        assert {p.name for p in discovered} == set(names)
        assert patch_shader_discovery(runtime_converter) is False

        # Exercise the actual app bridge seeding logic against isolated files.
        import converter_bridge
        fake_app = root / "runtime" / "app"
        bundled = fake_app / "ios_shaders"
        bundled.mkdir(parents=True)
        filenames = (
            "ShaderVariants.unity3d",
            "ShaderVariants_add.unity3d",
            "ShaderVariantsInBattle.unity3d",
            "ShaderVariants_add.pdl",
        )
        for index, name in enumerate(filenames):
            (bundled / name).write_bytes(b"UnityFS\\x00" + bytes([index]) * 80)

        old_file = converter_bridge.__file__
        old_home = os.environ.get("HOME")
        converter_bridge.__file__ = str(fake_app / "converter_bridge.py")
        os.environ["HOME"] = str(root / "home")
        try:
            requested_folder = root / "Documents" / "REIN Converter iOS" / "Shaders"
            result = converter_bridge._ensure_user_shader_folder(requested_folder)
            assert result == requested_folder
            assert {p.name for p in result.iterdir() if p.is_file()} >= set(filenames)
            # v4 migration is one-time; later runs must not overwrite user edits.
            pdl = result / "ShaderVariants_add.pdl"
            pdl.write_bytes(b"user-edited")
            converter_bridge._ensure_user_shader_folder(requested_folder)
            assert pdl.read_bytes() == b"user-edited"
        finally:
            converter_bridge.__file__ = old_file
            if old_home is None:
                os.environ.pop("HOME", None)
            else:
                os.environ["HOME"] = old_home

    bridge_source = (ROOT / "python" / "converter_bridge.py").read_text(encoding="utf-8")
    swift_source = (ROOT / "ios" / "Sources" / "PythonConverter.swift").read_text(encoding="utf-8")
    assert 'shader_source = _ensure_user_shader_folder(shader_path)' in bridge_source
    assert 'Path(shader_source), parent' in bridge_source
    assert 'ShaderVariants_add.pdl' in swift_source
    assert 'shaderFolder.path,' in swift_source
    assert 'shaderFile.path,' not in swift_source
    print("PRIVATE RUNTIME .PDL DISCOVERY AND FOUR-BUNDLE HANDOFF TESTS PASSED")


if __name__ == "__main__":
    main()
