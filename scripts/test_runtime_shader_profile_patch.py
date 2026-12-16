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
        assert "Android-only skill shader=" in patched
        assert "Mapped Android-only shader" in patched
        assert patcher.patch_shader_profiles(runtime) is False

    namespace = {"copy": copy}
    exec(patcher.HELPERS, namespace)

    # Argus 45 regression: the source shader is Android-only and the two
    # affected FX materials must be recognized as renderer-linked particles.
    argus_shader = blend_shader(5, 1)
    argus_shader.m_ParsedForm.m_Name = "Piloto Studio/UberFXSGv2"
    profile = namespace["_rein_embedded_shader_profile"](argus_shader)
    assert profile["name"] == "Piloto Studio/UberFXSGv2"
    assert profile["platforms"] == (5,)
    assert profile["blend_mode"] == "additive"
    assert profile["blend_profile_source"] == "serialized_shader_state"

    # Production Argus bundles expose the shader name/platform but UnityPy
    # does not surface an RT0 blend-state pair. Resolve only this exact,
    # previously verified Android shader as additive; unknown names stay unknown.
    argus_without_blend = SimpleNamespace(
        platforms=[5],
        m_ParsedForm=SimpleNamespace(
            m_Name="Piloto Studio/UberFXSGv2",
            m_SubShaders=[],
        ),
    )
    verified_profile = namespace["_rein_embedded_shader_profile"](argus_without_blend)
    assert verified_profile["blend_mode"] == "additive"
    assert verified_profile["blend_profile_source"] == "verified_exact_shader_name_profile"
    # Some UnityPy builds preserve trailing whitespace in serialized shader names.
    argus_without_blend.m_ParsedForm.m_Name = "  Piloto Studio/UberFXSGv2  "
    normalized_verified_profile = namespace["_rein_embedded_shader_profile"](argus_without_blend)
    assert normalized_verified_profile["name"] == "Piloto Studio/UberFXSGv2"
    assert normalized_verified_profile["blend_mode"] == "additive"
    unknown_profile = namespace["_rein_embedded_shader_profile"](
        SimpleNamespace(platforms=[5], m_ParsedForm=SimpleNamespace(
            m_Name="Some/Unknown/AndroidShader", m_SubShaders=[]
        ))
    )
    assert unknown_profile["blend_mode"] == "unknown"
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

    class ExactFallbackCatalog:
        def by_exact_name(self, name):
            return None

        def exact(self, name):
            if name == "MLBBBuiltin/Legacy Shaders/Particles/Additive":
                return SimpleNamespace(name=name)
            return None

    # The verified production iOS shader audit contains this exact Metal
    # variant in ShaderVariants.unity3d, even when the primary lookup misses.
    fallback_particle = namespace["_rein_particle_shader"](ExactFallbackCatalog(), "additive")
    assert fallback_particle is not None
    assert fallback_particle.name == "MLBBBuiltin/Legacy Shaders/Particles/Additive"

    pointer = SimpleNamespace(path_id=77, file_id=0)
    texture_env = SimpleNamespace(m_Texture=pointer)
    material = SimpleNamespace(
        m_SavedProperties=SimpleNamespace(m_TexEnvs=[("_Diffuse", texture_env)])
    )
    alias = namespace["_rein_alias_diffuse_to_maintex"]
    assert alias(material) is True
    maintex = dict(material.m_SavedProperties.m_TexEnvs)["_MainTex"]
    assert maintex.m_Texture.path_id == 77
    assert maintex.m_Texture is not pointer
    assert alias(material) is False

    apply_material = namespace["_rein_apply_android_shader_material"]
    material.m_ShaderKeywords = "ANDROID_KEYWORD"
    material.m_CustomRenderQueue = -1
    material.stringTagMap = [("RenderType", "TransparentCutout"), ("Queue", "Geometry")]
    apply_material(material, "android_particle_additive")
    assert material.m_ShaderKeywords == ""
    assert material.m_CustomRenderQueue == 3000
    assert dict(material.stringTagMap)["RenderType"] == "Transparent"
    apply_material(material, "android_only_body_unlit")
    assert material.m_CustomRenderQueue == 2000
    assert dict(material.stringTagMap)["RenderType"] == "Opaque"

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

    argus_assets = object()
    argus_renderers = []
    for object_id, object_name, material_path_id in (
        (45, "FX_M_45_skin01_Bzy_13", 45013),
        (46, "FX_M_45_skin01_Bzy_10", 45010),
    ):
        game_object_data = SimpleNamespace(m_Name=object_name)
        game_object = SimpleNamespace(read=lambda value=game_object_data: value)
        game_object_ptr = SimpleNamespace(deref=lambda value=game_object: value)
        material_pointer = SimpleNamespace(file_id=0, path_id=material_path_id)
        renderer_data = SimpleNamespace(
            m_GameObject=game_object_ptr,
            m_Materials=[material_pointer],
        )
        argus_renderers.append(SimpleNamespace(
            type=SimpleNamespace(name="MeshRenderer"),
            assets_file=argus_assets,
            path_id=object_id,
            read=lambda value=renderer_data: value,
        ))
    argus_refs = namespace["_rein_find_particle_materials"](
        SimpleNamespace(objects=argus_renderers)
    )
    assert (id(argus_assets), 45013) in argus_refs
    assert (id(argus_assets), 45010) in argus_refs

    print("PRIVATE RUNTIME ANDROID SHADER PROFILE PATCH TESTS PASSED")


if __name__ == "__main__":
    main()
