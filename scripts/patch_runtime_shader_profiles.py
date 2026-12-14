#!/usr/bin/env python3
"""Patch Android-only shader handling while preserving source material appearance.

Particle/effect materials are mapped only when their serialized blend mode has
a matching iOS shader. Other Android-only shaders use property-based matching;
unmatched shaders fail closed instead of being forced onto a generic Unlit shader.
Original material keywords, render queue/type, and lighting values are preserved.
"""
from __future__ import annotations

import argparse
from pathlib import Path

PATCH_MARKER = "REIN_ANDROID_SHADER_PROFILE_PATCH_V1"

HELPERS = r'''
def _rein_choose_compatible_duplicate(catalog, items, material):
    """Choose among reused shader PathIDs using the source material signature."""
    items = list(items or ())
    if not items:
        return None
    if len(items) == 1:
        return items[0]

    identities = {
        (
            str(getattr(shader, "name", "")).casefold(),
            frozenset(getattr(shader, "properties", ()) or ()),
            tuple(sorted(dict(getattr(shader, "property_types", {}) or {}).items())),
        )
        for shader in items
    }
    if len(identities) == 1:
        return catalog._best_duplicate(items)

    used, kinds = material_property_signature(material)
    if len(used) < 4:
        return None

    ranked = []
    for shader in items:
        properties = set(getattr(shader, "properties", ()) or ())
        property_types = dict(getattr(shader, "property_types", {}) or {})
        if not properties:
            continue
        intersection = used & properties
        if len(intersection) < 4:
            continue
        candidate_coverage = len(intersection) / len(properties)
        material_coverage = len(intersection) / len(used)
        type_hits = sum(
            name in property_types and kinds[name] == shader_kind(property_types[name])
            for name in intersection
        )
        type_coverage = type_hits / len(intersection)
        score = (
            0.62 * candidate_coverage
            + 0.28 * material_coverage
            + 0.10 * type_coverage
            + semantic_bonus(material, shader, used)
        )
        ranked.append((
            score, len(intersection), candidate_coverage,
            material_coverage, type_coverage, shader
        ))

    if not ranked:
        return None
    ranked.sort(key=lambda row: (row[0], row[1], row[2]), reverse=True)
    best = ranked[0]
    second_score = ranked[1][0] if len(ranked) > 1 else 0.0
    score, matched, candidate_coverage, material_coverage, type_coverage, shader = best
    confident = (
        candidate_coverage >= 0.80
        and material_coverage >= 0.75
        and matched >= 4
        and type_coverage >= 0.80
        and score >= 0.66
        and (len(ranked) == 1 or score - second_score >= 0.015)
    )
    return shader if confident else None


# REIN_ANDROID_SHADER_PROFILE_PATCH_V1
_REIN_METAL_SHADER_PLATFORM = 14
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
    platforms = tuple(
        int(value) for value in (getattr(shader_data, "platforms", ()) or ())
    )
    return {
        "name": str(getattr(parsed, "m_Name", "")),
        "platforms": platforms,
        "blend_mode": _rein_shader_blend_mode(shader_data),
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


def _rein_catalog_blend_profiles(catalog):
    """Read the actual blend state of every Metal shader in the iOS catalog once."""
    cached = getattr(catalog, "_rein_blend_profiles", None)
    if cached is not None:
        return cached
    profiles = {}
    for shader_path in catalog._shader_files():
        shader_env = UnityPy.load(str(shader_path))
        for shader_obj in shader_env.objects:
            if getattr(getattr(shader_obj, "type", None), "name", "") != "Shader":
                continue
            try:
                shader_data = shader_obj.read()
                platforms = tuple(
                    int(value) for value in (getattr(shader_data, "platforms", ()) or ())
                )
                if _REIN_METAL_SHADER_PLATFORM not in platforms:
                    continue
                cab_uri = str(cab_uri_for_asset_file(shader_obj.assets_file)).lower()
                key = (cab_uri, int(shader_obj.path_id))
                profiles[key] = _rein_shader_blend_mode(shader_data)
            except Exception:
                continue
    catalog._rein_blend_profiles = profiles
    return profiles


def _rein_effect_property_match(catalog, material, source_blend_mode):
    """Only accept an iOS effect shader with matching material properties AND blend state."""
    if source_blend_mode not in {"additive", "alpha_blended", "multiply", "opaque"}:
        return None
    # Add the common texture alias before matching. This duplicates only the
    # PPtr wrapper; the original source texture pointer and property remain intact.
    _rein_alias_diffuse_to_maintex(material)
    candidate = catalog.decide(material, None)
    if candidate is None or getattr(candidate, "method", "") != "property_match":
        return None
    shader = candidate.shader
    profiles = _rein_catalog_blend_profiles(catalog)
    target_key = (str(shader.cab_uri).lower(), int(shader.path_id))
    if profiles.get(target_key) != source_blend_mode:
        return None
    return candidate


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
    """Add only the texture alias required by the iOS shader.

    Do not clear source keywords or rewrite render queue/tags here: those values
    encode cutout, transparency, additive blending and other visible effects.
    """
    if not str(method).startswith("android_"):
        return
    _rein_alias_diffuse_to_maintex(material)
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
                missing_android_shader = False
                if reference_shadow_shader:
                    decision = ShaderDecision(
                        reference_shadow_shader,
                        "reference_character_shadow",
                        1.0,
                    )
                elif android_only_shader and particle_material:
                    blend_mode = source_shader_profile.get("blend_mode", "unknown")
                    effect_match = _rein_effect_property_match(
                        self.catalog, material, blend_mode
                    )
                    if effect_match is not None:
                        decision = ShaderDecision(
                            effect_match.shader,
                            "android_effect_property_match",
                            effect_match.score,
                        )
                    else:
                        # A generic additive/alpha Unlit shader can render a
                        # High-quality effect white or with the wrong tint.
                        # Do not silently substitute it when either the
                        # material signature or the actual blend state differs.
                        decision = None
                        missing_blend_shader = True
                elif android_only_shader:
                    # Prefer the catalog's property/type-aware Metal match. A
                    # generic Unlit replacement discards lighting and effect data.
                    decision = self.catalog.decide(material, embedded_name)
                    missing_android_shader = decision is None
                else:
                    decision = self.catalog.decide(material, embedded_name)
'''

FALLBACK_OLD = '''                if decision is None:
                    decision = self.catalog.safe_similar_fallback(material)
                    if decision:
'''

FALLBACK_NEW = '''                if decision is None and (missing_blend_shader or missing_android_shader):
                    if missing_blend_shader:
                        blend_mode = (
                            source_shader_profile.get("blend_mode", "unknown")
                            if source_shader_profile else "unknown"
                        )
                        reason = (
                            f"Android-only effect shader={embedded_name!r}, "
                            f"blend={blend_mode!r}, no iOS shader matched material properties and blend state"
                        )
                    else:
                        reason = (
                            f"Android-only shader={embedded_name!r}; "
                            "no compatible iOS shader matched material properties"
                        )
                    unresolved.append(
                        f"{material.m_Name} (FileID={old_file_id}, PathID={old_path_id}; {reason})"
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
                if android_only_shader or decision.method.startswith("android_"):
                    _rein_apply_android_shader_material(material, "android_shader_match")
                if decision.method.startswith("android_"):
                    self.log(
                        f"Mapped Android-only shader {embedded_name!r} on "
                        f"{material_name!r} to {decision.shader.name!r} "
                        f"({decision.method})"
                    )
                # Only shader families with a verified profile are passed to
                # the conservative lighting guard. ML_NHero is narrowed to the
                # Lancelot material name inside normalize_ios_lighting().
                if decision.shader.name.strip().lower() in {
                    "mlhero/ml_nmonster_l1_t2",
                    "mlhero/ml_nhero_l1_t2",
                }:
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


CATALOG_EXACT_OLD = '''        exact = self.exact(old_path_id)
        if exact:
            return ShaderDecision(exact, "exact_path_id")
'''

CATALOG_EXACT_NEW = '''        exact_items = self.by_path_id.get(old_path_id, ())
        exact = _rein_choose_compatible_duplicate(self, exact_items, material)
        if exact:
            return ShaderDecision(exact, "exact_path_id")
        if exact_items:
            self.log(
                f"Ambiguous duplicate shader PathID={old_path_id}; "
                "checking material properties before selecting an iOS shader."
            )
'''

CATALOG_VERIFIED_OLD = '''        verified_path_id = self.verified_mappings.get(old_path_id)
        if verified_path_id is not None:
            shader = self.exact(verified_path_id)
            if shader:
                return ShaderDecision(shader, "verified_mapping")
'''

CATALOG_VERIFIED_NEW = '''        verified_path_id = self.verified_mappings.get(old_path_id)
        if verified_path_id is not None:
            verified_items = self.by_path_id.get(verified_path_id, ())
            shader = _rein_choose_compatible_duplicate(self, verified_items, material)
            if shader:
                return ShaderDecision(shader, "verified_mapping")
'''

CATALOG_NAME_OLD = '''        if embedded_shader_name:
            exact_name = self.by_exact_name(embedded_shader_name)
            if exact_name:
                return ShaderDecision(exact_name, "embedded_exact_name")
'''

CATALOG_NAME_NEW = '''        if embedded_shader_name:
            exact_name_items = self.by_name.get(embedded_shader_name.lower(), ())
            exact_name = _rein_choose_compatible_duplicate(self, exact_name_items, material)
            if exact_name:
                return ShaderDecision(exact_name, "embedded_exact_name")
'''

CATALOG_MAPPED_OLD = '''            mapped = self.embedded_name_mappings.get(embedded_shader_name)
            if mapped is not None and self.exact(mapped):
                return ShaderDecision(self.exact(mapped), "embedded_verified_mapping")
'''

CATALOG_MAPPED_NEW = '''            mapped = self.embedded_name_mappings.get(embedded_shader_name)
            if mapped is not None:
                mapped_items = self.by_path_id.get(mapped, ())
                mapped_shader = _rein_choose_compatible_duplicate(self, mapped_items, material)
                if mapped_shader:
                    return ShaderDecision(mapped_shader, "embedded_verified_mapping")
'''

ALL_SHADERS_OLD = '''        all_shaders = (
            self._best_duplicate(items) for items in self.by_path_id.values()
        )
'''

ALL_SHADERS_NEW = '''        # Evaluate all CAB-local duplicates; do not collapse PathID variants
        # before comparing their actual properties with the source material.
        all_shaders = (
            shader
            for items in self.by_path_id.values()
            for shader in items
        )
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
        ("shader catalog exact PathID", CATALOG_EXACT_OLD, CATALOG_EXACT_NEW),
        ("shader catalog verified PathID", CATALOG_VERIFIED_OLD, CATALOG_VERIFIED_NEW),
        ("shader catalog embedded name", CATALOG_NAME_OLD, CATALOG_NAME_NEW),
        ("shader catalog embedded mapping", CATALOG_MAPPED_OLD, CATALOG_MAPPED_NEW),
        ("shader catalog property candidates", ALL_SHADERS_OLD, ALL_SHADERS_NEW),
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
