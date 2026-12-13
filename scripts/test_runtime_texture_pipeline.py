#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import patch_runtime_texture_pipeline as patcher


def fixture() -> str:
    return (
        "import re\n"
        "from dataclasses import dataclass\n"
        "class ConversionError(Exception): pass\n"
        "class TextureFormat: ASTC_RGBA_4x4=48; ASTC_RGBA_6x6=49; ASTC_RGBA_8x8=50\n"
        "class ColorRGBA: pass\n"
        "@dataclass\n"
        + patcher.OPTIONS_OLD
        + "\n"
        + "def normalize_ios_lighting(material, shader_name: str):\n    pass\n"
        + "def prepare_material_for_shader(material, decision, preserve_shadows, asset_file=None):\n    pass\n"
        + "def _rein_find_particle_materials(env): return set()\n"
        + "class Converter:\n"
        + "    def _convert_bundle(self, source, target):\n"
        + "        shadow_helper_materials = find_shadow_helper_materials(env)\n"
        + patcher.TEXTURE_USAGE_OLD
        + "            if obj.type.name == 'Material':\n                pass\n"
        + patcher.TEXTURE_OLD
        + "            else:\n                pass\n"
    )


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_texture_pipeline_") as tmp:
        path = Path(tmp) / "mlbb_ios_converter.py"
        path.write_text(fixture(), encoding="utf-8")
        assert patcher.patch_converter(path) is True
        first = path.read_text(encoding="utf-8")
        compile(first, str(path), "exec")
        assert patcher.TEXTURE_MARKER in first
        assert patcher.LIGHTING_MARKER in first
        assert 'texture_quality: str = "high"' in first
        assert "TextureFormat.ASTC_RGBA_4x4" in first
        assert "mipmap_count=source_mip_count" in first
        assert "Texture did not reach requested ASTC format" in first
        assert "Texture still references external stream data" in first
        assert "_rein_collect_texture_usage(env)" in first
        assert "PRESERVE_SOURCE_MATERIAL_LIGHTING_FIX_V1" in first
        assert patcher.patch_converter(path) is False

    namespace = {}
    exec(patcher.HELPERS, namespace)
    is_linear = namespace["_rein_texture_is_linear"]
    assert is_linear("clint_normal_01", set())
    assert is_linear("texture_001", {"_NormalTex"})
    assert is_linear("mask_ao", set())
    assert not is_linear("clint_albedo", {"_MainTex"})
    print("PASS: ASTC conversion, mip preservation, stream checks and lighting guard are patched.")
    print("PASS: linear maps are classified separately from color textures.")


if __name__ == "__main__":
    main()
