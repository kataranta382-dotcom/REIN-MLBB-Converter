#!/usr/bin/env python3
from __future__ import annotations

import copy
import sys
import tempfile
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import patch_runtime_shader_profiles as patcher


def blend_shader(src: int, dst: int):
    blend = SimpleNamespace(
        srcBlend=SimpleNamespace(val=src),
        destBlend=SimpleNamespace(val=dst),
    )
    state = SimpleNamespace(rtSeparateBlend=False, rtBlend0=blend)
    shader_pass = SimpleNamespace(m_State=state)
    return SimpleNamespace(
        platforms=[5],
        m_ParsedForm=SimpleNamespace(
            m_Name="Custom/AndroidShader",
            m_SubShaders=[SimpleNamespace(m_Passes=[shader_pass])],
        ),
    )


def make_fixture() -> str:
    # Build a minimal production-shaped method from the exact anchors used by
    # the runtime patcher. This verifies every replacement still matches and
    # produces syntactically valid Python without shipping private runtime code.
    source = "import copy\nclass Converter:\n"
    source += "    def _convert_bundle(self, source, target):\n"
    source += patcher.EMBEDDED_OLD
    source += "\n" + patcher.PARTICLE_OLD
    source += "\n        for obj in env.objects:\n"
    source += "            if obj.type.name == 'Material':\n"
    source += patcher.DECISION_OLD
    source += patcher.FALLBACK_OLD
    # The fallback anchor intentionally ends inside "if decision:"; provide
    # a minimal body so the isolated fixture remains syntactically complete.
    source += " " * 24 + "pass" + chr(10)
    source += patcher.PREPARE_OLD
    source += (
        '                if decision.method == "exact_path_id":\n'
        "                    pass\n"
        '                elif decision.method == "property_match":\n'
        "                    pass\n"
        '                elif decision.method == "reference_character_shadow":\n'
        "                    pass\n"
    )
    source += patcher.STATS_OLD
    return source


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_shader_profile_patch_") as tmp:
        runtime = Path(tmp) / "mlbb_ios_converter.py"
        runtime.write_text(make_fixture(), encoding="utf-8")

        assert patcher.patch_shader_profiles(runtime) is True
        patched = runtime.read_text(encoding="utf-8")
        compile(patched, str(runtime), "exec")
        assert patcher.PATCH_MARKER in patched
        assert "embedded_shader_profiles" in patched
        assert "particle_materials = _rein_find_particle_materials(env)" in patched
        assert "Android-only effect shader=" in patched
        assert "no compatible iOS shader matched material properties" in patched
        assert "Mapped Android-only shader" in patched
        assert '"mlhero/ml_nhero_l1_t2"' in patched
        assert 'if decision.shader.name.strip().lower() in {' in patched
        assert patcher.patch_shader_profiles(runtime) is False

    namespace = {"copy": copy}
    exec(patcher.HELPERS, namespace)

    classify = namespace["_rein_shader_blend_mode"]
    assert classify(blend_shader(5, 1)) == "additive"
    assert classify(blend_shader(5, 10)) == "alpha_blended"
    assert classify(blend_shader(2, 0)) == "multiply"
    assert classify(blend_shader(1, 0)) == "opaque"
    assert classify(SimpleNamespace(m_ParsedForm=SimpleNamespace(m_SubShaders=[]))) == "unknown"

    class FakeCatalog:
        def __init__(self):
            self.asked = []

        def by_exact_name(self, name):
            self.asked.append(name)
            return SimpleNamespace(name=name) if (
                name.endswith("/Additive") or name == "MobileAlphaMultiply"
            ) else None

    catalog = FakeCatalog()
    selected = namespace["_rein_particle_shader"](catalog, "additive")
    assert selected is not None and selected.name.endswith("/Additive")
    assert catalog.asked[0] == "MLBBBuiltin/Mobile/Particles/Additive"
    multiply = namespace["_rein_particle_shader"](catalog, "multiply")
    assert multiply is not None and multiply.name == "MobileAlphaMultiply"

    pointer = SimpleNamespace(path_id=77, file_id=0)
    texture_env = SimpleNamespace(m_Texture=pointer)
    material = SimpleNamespace(
        m_SavedProperties=SimpleNamespace(m_TexEnvs=[("_Diffuse", texture_env)]),
        m_ShaderKeywords="ANDROID_KEYWORD _GLOW_ON",
        m_CustomRenderQueue=2450,
        stringTagMap=[("RenderType", "TransparentCutout"), ("Queue", "AlphaTest")],
    )
    alias = namespace["_rein_alias_diffuse_to_maintex"]
    assert alias(material) is True
    maintex = dict(material.m_SavedProperties.m_TexEnvs)["_MainTex"]
    assert maintex.m_Texture.path_id == 77
    assert maintex.m_Texture is not pointer
    assert alias(material) is False

    apply_material = namespace["_rein_apply_android_shader_material"]
    original_keywords = material.m_ShaderKeywords
    original_queue = material.m_CustomRenderQueue
    original_tags = list(material.stringTagMap)
    apply_material(material, "android_particle_additive")
    assert material.m_ShaderKeywords == original_keywords
    assert material.m_CustomRenderQueue == original_queue
    assert material.stringTagMap == original_tags
    apply_material(material, "android_shader_match")
    assert material.m_ShaderKeywords == original_keywords
    assert material.m_CustomRenderQueue == original_queue
    assert material.stringTagMap == original_tags

    assets = object()
    renderer = SimpleNamespace(
        type=SimpleNamespace(name="ParticleSystemRenderer"),
        assets_file=assets,
        path_id=1,
        read=lambda: SimpleNamespace(m_Materials=[SimpleNamespace(file_id=0, path_id=77)]),
    )
    refs = namespace["_rein_find_particle_materials"](
        SimpleNamespace(objects=[renderer])
    )
    assert (id(assets), 77) in refs

    print("PRIVATE RUNTIME ANDROID SHADER PROFILE PATCH TESTS PASSED")


if __name__ == "__main__":
    main()
