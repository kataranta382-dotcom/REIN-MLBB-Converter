#!/usr/bin/env python3
"""Patch Android-only embedded shader handling in the private iOS converter.

The patch reads the embedded Shader's actual serialized blend state. It maps
particle/effect materials to a matching iOS particle shader and maps unsupported
body shaders to the iOS textured body shader. Texture pointers are preserved;
_Diffuse is mirrored to _MainTex when the chosen iOS shader expects it.
"""
from __future__ import annotations

import argparse
from pathlib import Path

PATCH_MARKER = "REIN_ANDROID_SHADER_PROFILE_PATCH_V2"

HELPERS = r'''
# REIN_ANDROID_SHADER_PROFILE_PATCH_V2
_REIN_METAL_SHADER_PLATFORM = 14
# Verified from the Argus 45 Android source profile. The serialized shader
# variant does not expose RT0 blend state through UnityPy on this asset, so
# use this exact-name profile only; never generalize unknown blend modes.
_REIN_VERIFIED_ANDROID_SHADER_BLEND_PROFILES = {
    "piloto studio/uberfxsgv2": "additive",
}
_REIN_PARTICLE_SHADER_CANDIDATES = {
    "additive": (
        "MLBBBuiltin/Mobile/Particles/Additive",
        "Mobile/Particles/Additive",
        "MLBBBuiltin/Legacy Shaders/Particles/Additive",
        "Legacy Shaders/Particles/Additive",
    ),
    "alpha_blended": (
        "MLBBBuiltin/Mobile/Particles/Alpha Blended",
        "Mobile/Particles/Alpha Blended",
        "MLBBBuiltin/Legacy Shaders/Particles/Alpha Blended",
        "Legacy Shaders/Particles/Alpha Blended",
    ),
    "multiply": (
        "MobileAlphaMultiply",
        "MLBBBuiltin/Mobile/Particles/Multiply",
        "Mobile/Particles/Multiply",
        "MLBBBuiltin/Legacy Shaders/Particles/Multiply",
        "Legacy Shaders/Particles/Multiply",
    ),
    "opaque": (
        "Unlit/TextureColor",
        "MLBBBuiltin/Mobile/Unlit (Supports Lightmap)",
        "Mobile/Unlit (Supports Lightmap)",
    ),
}


def _rein_shader_number(value):
    if value is None:
        return None
    value = getattr(value, "val", value)
    try:
        return int(round(float(value)))
    except (TypeError, ValueError, OverflowError):
        return None


def _rein_shader_blend_mode(shader_data):
    """Read the first meaningful RT blend states from the embedded Shader."""
    parsed = getattr(shader_data, "m_ParsedForm", None)
    pairs = []
    for subshader in getattr(parsed, "m_SubShaders", ()) or ():
        for shader_pass in getattr(subshader, "m_Passes", ()) or ():
            state = getattr(shader_pass, "m_State", None)
            if state is None:
                continue
            # RT0 is the primary color output used by the visible material.
            # Additional MRT states may be inactive/default and must not make
            # a valid additive/alpha profile look like a mixed shader.
            for index in range(1):
                blend = getattr(state, "rtBlend" + str(index), None)
                if blend is None:
                    continue
                src = _rein_shader_number(getattr(blend, "srcBlend", None))
                dst = _rein_shader_number(getattr(blend, "destBlend", None))
                if src is None or dst is None:
                    continue
                pairs.append((src, dst))
    if not pairs:
        return "unknown"

    # Unity BlendMode values: One=1, DstColor=2, SrcColor=3,
    # OneMinusDstColor=4, SrcAlpha=5, OneMinusSrcColor=6,
    # DstAlpha=7, OneMinusDstAlpha=8, SrcAlphaSaturate=9,
    # OneMinusSrcAlpha=10.
    if any(dst == 1 and src in {1, 5, 9} for src, dst in pairs):
        return "additive"
    if any(src in {2, 3, 4, 6, 7, 8} or dst in {2, 3, 4, 6, 7, 8}
           for src, dst in pairs):
        return "multiply"
    if any(dst == 10 or src == 10 or (src == 5 and dst == 0)
           for src, dst in pairs):
        return "alpha_blended"
    if any(src == 1 and dst == 0 for src, dst in pairs):
        return "opaque"
    return "unknown"


def _rein_embedded_shader_profile(shader_data):
    parsed = getattr(shader_data, "m_ParsedForm", None)
    name = str(getattr(parsed, "m_Name", "")).strip()
    normalized_name = " ".join(name.replace("\\", "/").split()).casefold()
    platforms = tuple(
        int(value) for value in (getattr(shader_data, "platforms", ()) or ())
    )
    blend_mode = _rein_shader_blend_mode(shader_data)
    profile_source = "serialized_shader_state"
    if blend_mode == "unknown":
        verified = _REIN_VERIFIED_ANDROID_SHADER_BLEND_PROFILES.get(normalized_name)
        if verified is not None:
            blend_mode = verified
            profile_source = "verified_exact_shader_name_profile"
    return {
        "name": name,
        "platforms": platforms,
        "blend_mode": blend_mode,
        "blend_profile_source": profile_source,
    }


def _rein_looks_like_particle_name(value):
    normalized = str(value or "").casefold()
    return any(
        token in normalized
        for token in (
            "particle", "effect", "trail", "skill", "bullet",
            "explosion", "projectile", "slash", "hit_", "_hit",
            "muzzle", "fx_", "_fx", "impact",
        )
    )


def _rein_find_particle_materials(env):
    """Find materials used by particle/trail renderers and named skill effects."""
    result = set()
    direct_types = {"ParticleSystemRenderer", "TrailRenderer", "LineRenderer"}
    renderer_types = direct_types | {"MeshRenderer", "SkinnedMeshRenderer"}
    for obj in env.objects:
        object_type = getattr(getattr(obj, "type", None), "name", "")
        if object_type not in renderer_types:
            continue
        try:
            renderer = obj.read()
            is_effect_renderer = object_type in direct_types
            if not is_effect_renderer:
                game_object = renderer.m_GameObject.deref().read()
                is_effect_renderer = _rein_looks_like_particle_name(
                    getattr(game_object, "m_Name", "")
                )
            if not is_effect_renderer:
                continue
            for pointer in getattr(renderer, "m_Materials", ()) or ():
                if int(pointer.file_id) == 0 and int(pointer.path_id) != 0:
                    result.add((id(obj.assets_file), int(pointer.path_id)))
        except (AttributeError, FileNotFoundError, KeyError, ValueError, TypeError):
            continue
    return result


def _rein_particle_shader(catalog, blend_mode):
    exact_lookup = getattr(catalog, "by_exact_name", None)
    compatibility_lookup = getattr(catalog, "exact", None)
    for shader_name in _REIN_PARTICLE_SHADER_CANDIDATES.get(blend_mode, ()):
        shader = exact_lookup(shader_name) if callable(exact_lookup) else None
        if shader is None and callable(compatibility_lookup):
            shader = compatibility_lookup(shader_name)
        if shader is not None:
            return shader
    return None


def _rein_alias_diffuse_to_maintex(material):
    """Preserve the existing texture PPtr while giving iOS shaders _MainTex."""
    saved = getattr(material, "m_SavedProperties", None)
    tex_envs = getattr(saved, "m_TexEnvs", None)
    if tex_envs is None:
        return False

    def valid_texture(env):
        pointer = getattr(env, "m_Texture", None)
        return pointer is not None and int(getattr(pointer, "path_id", 0)) != 0

    existing_index = next(
        (index for index, (name, _) in enumerate(tex_envs) if name == "_MainTex"),
        None,
    )
    if existing_index is not None and valid_texture(tex_envs[existing_index][1]):
        return False

    source = None
    for candidate in ("_Diffuse", "_BaseMap", "_MainTexture", "_Texture"):
        for name, env in tex_envs:
            if name == candidate and valid_texture(env):
                source = env
                break
        if source is not None:
            break
    if source is None:
        return False

    alias = copy.copy(source)
    alias.m_Texture = copy.copy(source.m_Texture)
    if existing_index is None:
        tex_envs.append(("_MainTex", alias))
    else:
        tex_envs[existing_index] = ("_MainTex", alias)
    return True


def _rein_apply_android_shader_material(material, method):
    if not str(method).startswith("android_"):
        return
    _rein_alias_diffuse_to_maintex(material)
    material.m_ShaderKeywords = ""
    if method == "android_only_body_unlit" or method.endswith("_opaque"):
        material.m_CustomRenderQueue = 2000
        render_type = "Opaque"
    else:
        material.m_CustomRenderQueue = 3000
        render_type = "Transparent"
    if hasattr(material, "stringTagMap"):
        tags = [
            (key, value)
            for key, value in material.stringTagMap
            if str(key) != "RenderType"
        ]
        tags.append(("RenderType", render_type))
        material.stringTagMap = tags
'''


EMBEDDED_OLD = '''        embedded_names: dict[int, str] = {}
        shader_cabs_by_asset: dict[int, set[str]] = {}
        for obj in env.objects:
            if obj.type.name == "Shader":
                data = obj.read()
                embedded_names[obj.path_id] = str(data.m_ParsedForm.m_Name)
'''

EMBEDDED_NEW = '''        embedded_names: dict[int, str] = {}
        embedded_shader_profiles: dict[int, dict] = {}
        shader_cabs_by_asset: dict[int, set[str]] = {}
        for obj in env.objects:
            if obj.type.name == "Shader":
                data = obj.read()
                embedded_names[obj.path_id] = str(data.m_ParsedForm.m_Name)
                try:
                    embedded_shader_profiles[obj.path_id] = _rein_embedded_shader_profile(data)
                except Exception as exc:
                    self.log(
                        f"Could not read embedded shader blend profile "
                        f"{data.m_ParsedForm.m_Name}: {exc}"
                    )
'''

PARTICLE_OLD = '''        shadow_helper_materials = find_shadow_helper_materials(env)
        suppressed_shadow_materials: set[tuple[int, int]] = set()
        reference_shadow_materials: set[tuple[int, int]] = set()
'''

PARTICLE_NEW = '''        shadow_helper_materials = find_shadow_helper_materials(env)
        particle_materials = _rein_find_particle_materials(env)
        suppressed_shadow_materials: set[tuple[int, int]] = set()
        reference_shadow_materials: set[tuple[int, int]] = set()
'''

DECISION_OLD = '''                decision = (
                    ShaderDecision(
                        reference_shadow_shader,
                        "reference_character_shadow",
                        1.0,
                    )
                    if reference_shadow_shader
                    else self.catalog.decide(material, embedded_name)
                )
'''

DECISION_NEW = '''                source_shader_profile = (
                    embedded_shader_profiles.get(old_path_id)
                    if old_file_id == 0 else None
                )
                source_platforms = (
                    source_shader_profile.get("platforms", ())
                    if source_shader_profile else ()
                )
                android_only_shader = bool(
                    source_shader_profile
                    and source_platforms
                    and _REIN_METAL_SHADER_PLATFORM not in source_platforms
                    and self.catalog.by_exact_name(embedded_name or "") is None
                )
                particle_material = (
                    (id(obj.assets_file), obj.path_id) in particle_materials
                )
                missing_blend_shader = False
                if reference_shadow_shader:
                    decision = ShaderDecision(
                        reference_shadow_shader,
                        "reference_character_shadow",
                        1.0,
                    )
                elif android_only_shader and particle_material:
                    blend_mode = source_shader_profile.get("blend_mode", "unknown")
                    particle_shader = _rein_particle_shader(self.catalog, blend_mode)
                    if particle_shader is not None:
                        decision = ShaderDecision(
                            particle_shader,
                            "android_particle_" + blend_mode,
                            0.94,
                        )
                    else:
                        decision = None
                        missing_blend_shader = True
                elif android_only_shader:
                    body_shader = self.catalog.by_exact_name("Unlit/TextureColor")
                    if body_shader is not None:
                        decision = ShaderDecision(
                            body_shader,
                            "android_only_body_unlit",
                            0.94,
                        )
                    else:
                        decision = self.catalog.decide(material, embedded_name)
                else:
                    decision = self.catalog.decide(material, embedded_name)
'''

FALLBACK_OLD = '''                if decision is None:
                    decision = self.catalog.safe_similar_fallback(material)
                    if decision:
'''

FALLBACK_NEW = '''                if decision is None and missing_blend_shader:
                    blend_mode = (
                        source_shader_profile.get("blend_mode", "unknown")
                        if source_shader_profile else "unknown"
                    )
                    unresolved.append(
                        f"{material.m_Name} (FileID={old_file_id}, PathID={old_path_id}; "
                        f"Android-only skill shader={embedded_name!r}, "
                        f"blend={blend_mode!r}, "
                        f"profile={source_shader_profile.get('blend_profile_source', 'unknown')!r}, "
                        f"no matching iOS particle shader)"
                    )
                    continue
                if decision is None:
                    decision = self.catalog.safe_similar_fallback(material)
                    if decision:
'''

PREPARE_OLD = '''                prepare_material_for_shader(
                    material,
                    decision,
                    self.options.preserve_shadows,
                    obj.assets_file,
                )
                normalize_ios_lighting(material, decision.shader.name)
'''

PREPARE_NEW = '''                prepare_material_for_shader(
                    material,
                    decision,
                    self.options.preserve_shadows,
                    obj.assets_file,
                )
                _rein_apply_android_shader_material(material, decision.method)
                if decision.method.startswith("android_"):
                    self.log(
                        f"Mapped Android-only shader {embedded_name!r} on "
                        f"{material_name!r} to {decision.shader.name!r} "
                        f"({decision.method}; blendProfile="
                        f"{source_shader_profile.get('blend_profile_source', 'not_applicable')})"
                    )
                normalize_ios_lighting(material, decision.shader.name)
'''

STATS_OLD = '''                elif decision.method in {
                    "null_shader_fallback",
                    "null_default_invisible",
                    "shadow_box_guard",
                    "similar_safe_fallback",
                }:
                    self.stats.fallback_shaders += 1
'''

STATS_NEW = '''                elif decision.method in {
                    "null_shader_fallback",
                    "null_default_invisible",
                    "shadow_box_guard",
                    "similar_safe_fallback",
                } or decision.method.startswith("android_"):
                    self.stats.fallback_shaders += 1
'''


def patch_shader_profiles(path: Path) -> bool:
    source = path.read_text(encoding="utf-8")
    if PATCH_MARKER in source:
        return False

    anchors = (
        ("embedded shader inventory", EMBEDDED_OLD, EMBEDDED_NEW),
        ("particle renderer inventory", PARTICLE_OLD, PARTICLE_NEW),
        ("shader decision", DECISION_OLD, DECISION_NEW),
        ("unknown shader fallback", FALLBACK_OLD, FALLBACK_NEW),
        ("material normalization", PREPARE_OLD, PREPARE_NEW),
        ("shader decision stats", STATS_OLD, STATS_NEW),
    )
    for label, old, _ in anchors:
        if source.count(old) != 1:
            raise RuntimeError(
                f"Private converter {label} anchor changed or is ambiguous; "
                "refusing a partial shader patch."
            )
    if source.count("class Converter:") != 1:
        raise RuntimeError("Private converter class anchor changed or is ambiguous.")

    patched = source
    for _, old, new in anchors:
        patched = patched.replace(old, new, 1)
    patched = patched.replace("class Converter:", HELPERS + "\n\nclass Converter:", 1)
    compile(patched, str(path), "exec")
    path.write_text(patched, encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("converter", type=Path)
    args = parser.parse_args()
    changed = patch_shader_profiles(args.converter)
    compile(args.converter.read_text(encoding="utf-8"), str(args.converter), "exec")
    print(
        "PRIVATE RUNTIME ANDROID SHADER PROFILE PATCHED"
        if changed else "PRIVATE RUNTIME ANDROID SHADER PROFILE PATCH ALREADY PRESENT"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
