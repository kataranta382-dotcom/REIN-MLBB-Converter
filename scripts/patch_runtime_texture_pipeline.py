#!/usr/bin/env python3
"""Patch the private iOS converter with validated ASTC texture output and conservative lighting."""
from __future__ import annotations

import argparse
from pathlib import Path

TEXTURE_MARKER = "REIN_ASTC_TEXTURE_PIPELINE_V1"
LIGHTING_MARKER = "PRESERVE_SOURCE_MATERIAL_LIGHTING_FIX_V1"

OPTIONS_OLD = """class ConvertOptions:
    create_zip: bool = True
    full_validation: bool = True
    strict_matching: bool = True
    preserve_shadows: bool = True
"""
OPTIONS_NEW = """class ConvertOptions:
    create_zip: bool = True
    full_validation: bool = True
    strict_matching: bool = True
    preserve_shadows: bool = True
    texture_quality: str = "high"
"""

TEXTURE_USAGE_OLD = """        particle_materials = _rein_find_particle_materials(env)
        suppressed_shadow_materials: set[tuple[int, int]] = set()
        reference_shadow_materials: set[tuple[int, int]] = set()

        unresolved: list[str] = []
        for obj in env.objects:
"""
TEXTURE_USAGE_NEW = """        particle_materials = _rein_find_particle_materials(env)
        suppressed_shadow_materials: set[tuple[int, int]] = set()
        reference_shadow_materials: set[tuple[int, int]] = set()
        texture_usage_by_material = _rein_collect_texture_usage(env)

        unresolved: list[str] = []
        for obj in env.objects:
"""

TEXTURE_OLD = '''            elif obj.type.name == "Texture2D":
                # Tower textures are left untouched so UnityPy does not rewrite
                # the tower bundle's animation/effect resource graph.
                if preserve_tower_animation_data:
                    continue
                try:
                    texture = obj.read()
                    source_format = int(texture.m_TextureFormat)
                    # ASTC is a cross-platform GPU format supported by modern iPhones.
                    # Preserve its compressed bytes instead of decoding a large image on-device.
                    if 48 <= source_format <= 59:
                        self.stats.textures += 1
                        continue
                    image = texture.image.convert("RGBA")
                    texture.set_image(
                        image,
                        target_format=TextureFormat.RGBA32,
                        mipmap_count=1,
                    )
                    obj.save_typetree(texture)
                    self.stats.textures += 1
                except Exception as exc:
                    message = f"Texture conversion failed in {source.name}: {exc}"
                    if self.options.strict_matching:
                        raise ConversionError(message) from exc
                    self.stats.warnings.append(message)
                    self.log("WARNING: " + message)
'''

TEXTURE_NEW = '''            elif obj.type.name == "Texture2D":
                # Tower textures stay byte-for-byte untouched so UnityPy does not
                # rewrite the tower bundle's animation/effect resource graph.
                if preserve_tower_animation_data:
                    continue
                try:
                    # REIN_ASTC_TEXTURE_PIPELINE_V1
                    texture = obj.read()
                    source_format = int(texture.m_TextureFormat)
                    source_format_name = str(
                        getattr(texture.m_TextureFormat, "name", "")
                    )
                    if 48 <= source_format <= 59:
                        # Existing ASTC LDR payloads are already GPU-ready.
                        # Preserve their original bytes and mip chain.
                        self.stats.textures += 1
                        continue
                    if source_format_name.startswith("ASTC_HDR_"):
                        # The local encoder is ASTC LDR, not HDR. Decoding an
                        # HDR block to 8-bit RGBA and re-encoding as LDR clips
                        # high-range values and can turn effects white. Preserve
                        # HDR payloads byte-for-byte until an HDR transcode path
                        # with an explicit tone-map policy is available.
                        self.stats.textures += 1
                        self.log(
                            f"Preserved ASTC HDR texture without LDR transcode: "
                            f"{getattr(texture, 'm_Name', '')} ({source_format_name})"
                        )
                        continue

                    source_width = int(texture.m_Width)
                    source_height = int(texture.m_Height)
                    source_size = (source_width, source_height)
                    if source_width <= 0 or source_height <= 0 or source_width * source_height > 32 * 1024 * 1024:
                        raise ConversionError(
                            f"Unsafe source texture dimensions: {texture.m_Name} "
                            f"({source_width}x{source_height})"
                        )
                    source_mip_count = max(
                        1, int(getattr(texture, "m_MipCount", 1) or 1)
                    )

                    image = texture.image
                    if image.size != source_size:
                        raise ConversionError(
                            f"Decoded source texture dimensions mismatch: "
                            f"{texture.m_Name}: expected {source_size}, got {image.size}"
                        )
                    image = image.convert("RGBA")
                    if image.mode != "RGBA" or image.size != source_size:
                        raise ConversionError(
                            f"Source RGBA normalization failed: {texture.m_Name}"
                        )

                    target_texture_format = {
                        "high": TextureFormat.ASTC_RGBA_4x4,
                        "balanced": TextureFormat.ASTC_RGBA_6x6,
                        "small": TextureFormat.ASTC_RGBA_8x8,
                    }[self.options.texture_quality]

                    # UnityPy stops generating mips once the next level becomes
                    # smaller than one ASTC block. Match that documented chain
                    # instead of falsely requiring source mips that cannot exist.
                    expected_mip_count = source_mip_count
                    mip_width, mip_height = source_size
                    for mip_index in range(source_mip_count - 1):
                        mip_width //= 2
                        mip_height //= 2
                        if mip_width < 4 or mip_height < 4:
                            expected_mip_count = mip_index + 1
                            break

                    linear_profile = _rein_texture_is_linear(
                        str(getattr(texture, "m_Name", "")),
                        texture_usage_by_material.get(
                            (id(obj.assets_file), int(obj.path_id)), set()
                        ),
                    )
                    _rein_set_astc_color_profile(linear_profile)
                    try:
                        texture.set_image(
                            image,
                            target_format=target_texture_format,
                            mipmap_count=source_mip_count,
                        )
                    finally:
                        _rein_set_astc_color_profile(False)

                    if (int(texture.m_Width), int(texture.m_Height)) != source_size:
                        raise ConversionError(
                            f"Encoded texture dimensions changed: {texture.m_Name}"
                        )
                    if int(texture.m_TextureFormat) != int(target_texture_format):
                        raise ConversionError(
                            f"Texture did not reach requested ASTC format: {texture.m_Name}"
                        )
                    image_data = getattr(texture, "image_data", None)
                    if not image_data:
                        raise ConversionError(
                            f"Encoded texture has no inline image data: {texture.m_Name}"
                        )
                    complete_size = getattr(texture, "m_CompleteImageSize", None)
                    if complete_size is not None and int(complete_size) != len(image_data):
                        raise ConversionError(
                            f"Texture data size metadata mismatch: {texture.m_Name}"
                        )
                    actual_mip_count = getattr(texture, "m_MipCount", None)
                    if actual_mip_count is not None and int(actual_mip_count) != expected_mip_count:
                        raise ConversionError(
                            f"Texture mip count mismatch: {texture.m_Name}: "
                            f"expected={expected_mip_count}, output={actual_mip_count}"
                        )
                    stream_data = getattr(texture, "m_StreamData", None)
                    if stream_data is not None and (
                        getattr(stream_data, "path", "")
                        or int(getattr(stream_data, "size", 0) or 0) != 0
                    ):
                        raise ConversionError(
                            f"Texture still references external stream data: {texture.m_Name}"
                        )

                    roundtrip = texture.image
                    if roundtrip.size != source_size or roundtrip.mode != "RGBA":
                        raise ConversionError(
                            f"ASTC round-trip validation failed: {texture.m_Name}"
                        )

                    obj.save_typetree(texture)
                    self.stats.textures += 1
                except Exception as exc:
                    message = f"Texture conversion failed in {source.name}: {exc}"
                    if self.options.strict_matching:
                        raise ConversionError(message) from exc
                    self.stats.warnings.append(message)
                    self.log("WARNING: " + message)
'''

HELPERS = r'''
# REIN_ASTC_TEXTURE_PIPELINE_V1
_REIN_LINEAR_TEXTURE_HINTS = (
    "normal", "bump", "metallic", "roughness", "occlusion", "ambientocclusion",
    "shadowmask", "lightmap", "litmap", "mask", "specular", "gloss", "alpha",
    "opacity", "heightmap", "parallax", "detailmask",
)


def _rein_collect_texture_usage(env):
    """Map local Texture2D PPtrs to material texture-property names."""
    result = {}
    for material_obj in env.objects:
        if getattr(getattr(material_obj, "type", None), "name", "") != "Material":
            continue
        try:
            material = material_obj.read()
            tex_envs = getattr(getattr(material, "m_SavedProperties", None), "m_TexEnvs", ()) or ()
            for property_name, texture_env in tex_envs:
                pointer = getattr(texture_env, "m_Texture", None)
                if pointer is None:
                    continue
                file_id = int(getattr(pointer, "file_id", getattr(pointer, "m_FileID", 0)))
                path_id = int(getattr(pointer, "path_id", getattr(pointer, "m_PathID", 0)))
                if file_id != 0 or path_id == 0:
                    continue
                key = (id(material_obj.assets_file), path_id)
                result.setdefault(key, set()).add(str(property_name).casefold())
        except (AttributeError, FileNotFoundError, KeyError, TypeError, ValueError):
            continue
    return result


def _rein_texture_is_linear(texture_name, usages):
    evidence = " ".join([str(texture_name).casefold(), *[str(x).casefold() for x in usages]])
    return any(hint in evidence for hint in _REIN_LINEAR_TEXTURE_HINTS)


def _rein_set_astc_color_profile(linear_profile):
    """Tell the ASTC FFI whether the current texture stores linear data maps."""
    import sys
    module = sys.modules.get("UnityPy.export.Texture2DConverter")
    if module is not None:
        module._rein_astc_linear_profile = bool(linear_profile)
'''


def _replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise RuntimeError(
            f"Private converter {label} anchor is not unique (found {count}); "
            "refusing a partial texture patch."
        )
    return source.replace(old, new, 1)


def patch_lighting(source: str) -> str:
    if LIGHTING_MARKER in source:
        return source
    start_anchor = "def normalize_ios_lighting(material, shader_name: str):"
    end_anchor = "\ndef prepare_material_for_shader("
    start = source.find(start_anchor)
    end = source.find(end_anchor, start + len(start_anchor))
    if start < 0 or end < 0:
        raise RuntimeError("Private converter lighting function boundary changed.")
    replacement = '''def normalize_ios_lighting(material, shader_name: str):
    """PRESERVE_SOURCE_MATERIAL_LIGHTING_FIX_V1: preserve source values by default.

    A shader remap to Metal does not prove that source material values should
    change. ML_FightOutline is shared by different material families, so a
    global monster adjustment can darken hero skins. Keep only the verified,
    material-specific Lancelot exception.
    """
    name = str(shader_name).strip().lower()

    if name == "mlhero/ml_nmonster_l1_t2":
        normalize_monster_material(material)
        return

    if name == "mlhero/ml_nhero_l1_t2":
        material_name = str(getattr(material, "m_Name", "")).strip().lower()
        is_verified_lancelot = (
            "lancelot" in material_name
            or material_name.startswith("txt_lancelot")
        )
        if not is_verified_lancelot:
            return
        set_saved_float(material, "_LightScale", 2.0)
        set_saved_float(material, "_LitMult", 1.6)
        set_saved_float(material, "_B_Pw", 0.5)
        set_saved_float(material, "_G_Pw", 0.5)
        set_saved_float(material, "_RimIntensity", 0.0)
        set_saved_float(material, "_Fresmel", 0.0)
        set_saved_color(material, "_Sp_Color", ColorRGBA(0.46572232, 0.5482192, 0.86764705, 1.0))
        set_saved_color(material, "_RimColor", ColorRGBA(0.0, 0.0, 0.0, 0.0))
        for prop in ("_Gloss_R", "_Gloss_G", "_Gloss_B"):
            set_saved_float(material, prop, 0.0)
        set_saved_float(material, "_Crystal_UseCustomColor", 0.0)
        return

    if name == "mlhero/ml_fightoutline":
        # Preserve source _LitMult, _RimLit, and crystal settings.
        return

    # Unknown shader families remain pass-through until verified.
'''
    return source[:start] + replacement + source[end:]


def patch_converter(path: Path) -> bool:
    source = path.read_text(encoding="utf-8")
    if TEXTURE_MARKER in source and LIGHTING_MARKER in source:
        compile(source, str(path), "exec")
        return False

    if TEXTURE_MARKER not in source:
        source = _replace_once(source, OPTIONS_OLD, OPTIONS_NEW, "ConvertOptions")
        source = _replace_once(
            source, TEXTURE_USAGE_OLD, TEXTURE_USAGE_NEW, "texture usage inventory"
        )
        source = _replace_once(
            source, TEXTURE_OLD, TEXTURE_NEW, "Texture2D conversion"
        )
        if source.count("class Converter:") != 1:
            raise RuntimeError("Private converter class anchor changed or is ambiguous.")
        source = source.replace("class Converter:", HELPERS + "\n\nclass Converter:", 1)

    source = patch_lighting(source)
    compile(source, str(path), "exec")
    path.write_text(source, encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("converter", type=Path)
    args = parser.parse_args()
    changed = patch_converter(args.converter)
    print(
        "PRIVATE ASTC TEXTURE PIPELINE AND SOURCE LIGHTING PRESERVATION PATCHED"
        if changed else "PRIVATE ASTC TEXTURE PIPELINE PATCH ALREADY PRESENT"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
