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
    source = "import copy\\nclass ShaderCatalog:\\n    def decide(self, material, embedded_shader_name):\\n"
    source += patcher.CATALOG_EXACT_OLD
    source += "        external_mapping = self.external_shader_mappings.get(old_path_id)\\n"
    source += "        if external_mapping:\\n            return ShaderDecision(external_mapping, \"verified_external_reference\")\\n\\n"
    source += patcher.CATALOG_VERIFIED_OLD
    source += patcher.CATALOG_NAME_OLD
    source += patcher.CATALOG_MAPPED_OLD
    source += "        return None\\n"
    source += patcher.ALL_SHADERS_OLD
    source += "\\nclass Converter:\\n"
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
        assert "no iOS shader matched material properties and blend state" in patched
        assert "Mapped Android-only shader" in patched
        assert '"mlhero/ml_nhero_l1_t2"' in patched
        assert 'if decision.shader.name.strip().lower() in {' in patched
        assert patcher.patch_shader_profiles(runtime) is False

    def test_material_property_signature(material):
        saved = material.m_SavedProperties
        names = {}
        for name, _ in saved.m_TexEnvs:
            names[name] = "texture"
        for name, _ in saved.m_Floats:
            names[name] = "number"
        for name, _ in saved.m_Colors:
            names[name] = "vector"
        return set(names), names

    def test_shader_kind(value):
        return "texture" if value == 4 else ("vector" if value in (0, 1) else "number")

    namespace = {
        "copy": copy,
        "material_property_signature": test_material_property_signature,
        "shader_kind": test_shader_kind,
        "semantic_bonus": lambda _material, _shader, _used: 0.0,
    }
    exec(patcher.HELPERS, namespace)

    classify = namespace["_rein_shader_blend_mode"]
    assert classify(blend_shader(5, 1)) == "additive"
    assert classify(blend_shader(5, 10)) == "alpha_blended"
    assert classify(blend_shader(2, 0)) == "multiply"
    assert classify(blend_shader(1, 0)) == "opaque"
    assert classify(SimpleNamespace(m_ParsedForm=SimpleNamespace(m_SubShaders=[]))) == "unknown"

    # Reused PathID regression: match the original material schema rather than
    # selecting an unrelated shader variant because its property list is longer.
    source_material = SimpleNamespace(
        m_SavedProperties=SimpleNamespace(
            m_TexEnvs=[("_MainTex", object())],
            m_Floats=[("_Cutoff", 0.35)],
            m_Colors=[("_Color", (0.7, 0.2, 0.1, 1.0)), ("_TintColor", (0.2, 0.4, 0.8, 0.7))],
        ),
        m_ShaderKeywords="",
    )
    wanted_props = frozenset({"_MainTex", "_Cutoff", "_Color", "_TintColor"})
    wanted_types = {"_MainTex": 4, "_Cutoff": 2, "_Color": 0, "_TintColor": 0}
    compatible = SimpleNamespace(
        path_id=9001, name="Effect/HighTinted", properties=wanted_props,
        property_types=wanted_types, source_bundle="ShaderVariantsInBattle.unity3d",
    )
    oversized_wrong = SimpleNamespace(
        path_id=9001, name="Unlit/GenericWhite",
        properties=wanted_props | frozenset({f"_Unused{i}" for i in range(12)}),
        property_types={**wanted_types, **{f"_Unused{i}": 2 for i in range(12)}},
        source_bundle="ShaderVariants_add.unity3d",
    )

    class DuplicateCatalog:
        @staticmethod
        def _best_duplicate(items):
            return sorted(items, key=lambda item: len(item.properties), reverse=True)[0]

    choose_duplicate = namespace["_rein_choose_compatible_duplicate"]
    assert DuplicateCatalog._best_duplicate([compatible, oversized_wrong]) is oversized_wrong
    assert choose_duplicate(DuplicateCatalog(), [compatible, oversized_wrong], source_material) is compatible
    ambiguous = SimpleNamespace(
        path_id=9001, name="Different/ShaderSameSignature", properties=wanted_props,
        property_types=wanted_types, source_bundle="ShaderVariants_add.unity3d",
    )
    assert choose_duplicate(DuplicateCatalog(), [compatible, ambiguous], source_material) is None
    assert choose_duplicate(DuplicateCatalog(), [compatible], source_material) is compatible
    assert dict(source_material.m_SavedProperties.m_Colors)["_TintColor"] == (0.2, 0.4, 0.8, 0.7)

    candidate_shader = SimpleNamespace(
        name="Effect/ParticleFx_Pa_Add_ND",
        cab_uri="archive:/cab-test/cab-test",
        path_id=1234,
    )
    candidate = SimpleNamespace(
        shader=candidate_shader,
        method="property_match",
        score=0.91,
    )

    class FakeCatalog:
        def __init__(self, target_blend):
            self._rein_blend_profiles = {
                ("archive:/cab-test/cab-test", 1234): target_blend
            }
            self.asked = []

        def decide(self, _material, _embedded_name):
            self.asked.append("property_match")
            return candidate

    pointer = SimpleNamespace(path_id=77, file_id=0)
    texture_env = SimpleNamespace(m_Texture=pointer)
    material = SimpleNamespace(
        m_SavedProperties=SimpleNamespace(
            m_TexEnvs=[("_Diffuse", texture_env)],
            m_Floats=[("_Cutoff", 0.35)],
            m_Colors=[("_TintColor", (0.2, 0.4, 0.8, 0.7))],
        ),
        m_ShaderKeywords="ANDROID_KEYWORD _GLOW_ON",
        m_CustomRenderQueue=2450,
        stringTagMap=[("RenderType", "TransparentCutout"), ("Queue", "AlphaTest")],
    )

    select_effect = namespace["_rein_effect_property_match"]
    selected = select_effect(FakeCatalog("additive"), material, "additive")
    assert selected is candidate
    assert dict(material.m_SavedProperties.m_TexEnvs)["_MainTex"].m_Texture.path_id == 77
    assert dict(material.m_SavedProperties.m_Colors)["_TintColor"] == (0.2, 0.4, 0.8, 0.7)
    assert dict(material.m_SavedProperties.m_Floats)["_Cutoff"] == 0.35
    assert select_effect(FakeCatalog("alpha_blended"), material, "additive") is None
    assert select_effect(FakeCatalog("additive"), material, "unknown") is None


    alias = namespace["_rein_alias_diffuse_to_maintex"]
    assert alias(material) is False
    maintex = dict(material.m_SavedProperties.m_TexEnvs)["_MainTex"]
    assert maintex.m_Texture.path_id == 77
    assert maintex.m_Texture is not pointer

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
