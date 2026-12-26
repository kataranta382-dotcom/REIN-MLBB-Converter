from __future__ import annotations

"""Unity-aware MLBB skin package replacement and conservative ZIP overlay.

Selected donor Art/UI bundles are mapped to the target skin slot. UnityFS
bundles are retargeted through serialized typetrees and AssetBundle containers;
rig, bone, avatar and animation-clip identities are preserved. BNK audio payloads
and unrelated files remain byte-for-byte unchanged. Ambiguous or unreadable
identity-changing bundles fail closed.
"""

import copy
import hashlib
import json
import os
import re
import shutil
import tempfile
import zipfile
from pathlib import Path, PurePosixPath

try:
    from .verde_style_skin_planner import (
        build_skin_replacement_plan,
        collect_split_reference_tokens,
        is_split_path as _is_split_asset_path,
        is_wrapper_path as _is_wrapper_asset_path,
        model_identity as _skin_model_identity,
        rewrite_legacy_effect_name,
    )
    from .rein_skin_resource_database import (
        build_resource_database,
        load_bundled_catalog_rows,
        resource_database_summary,
        validate_resource_database,
    )
except ImportError:
    from verde_style_skin_planner import (
        build_skin_replacement_plan,
        collect_split_reference_tokens,
        is_split_path as _is_split_asset_path,
        is_wrapper_path as _is_wrapper_asset_path,
        model_identity as _skin_model_identity,
        rewrite_legacy_effect_name,
    )
    from rein_skin_resource_database import (
        build_resource_database,
        load_bundled_catalog_rows,
        resource_database_summary,
        validate_resource_database,
    )


class SkinReplacementError(RuntimeError):
    pass


MAX_ZIP_ENTRIES = 2000
MAX_ZIP_EXPANDED_BYTES = 1024 * 1024 * 1024
MAX_SINGLE_ENTRY_BYTES = MAX_ZIP_EXPANDED_BYTES
MAX_UNITY_BUNDLE_BYTES = 128 * 1024 * 1024
MAX_UNITY_TOTAL_BYTES = 512 * 1024 * 1024
MAX_UI_CONTAINER_SCAN_BYTES = 128 * 1024 * 1024


def _safe_name(name: str) -> str:
    normalized = name.replace("\\", "/")
    path = PurePosixPath(normalized)
    if (not normalized or path.is_absolute()
        or any(part in ("", ".", "..") for part in path.parts)
        or (path.parts and path.parts[0].endswith(":"))):
        raise SkinReplacementError(f"Unsafe ZIP path: {name}")
    return path.as_posix()


def _canonical_game_output_path(name: str) -> str:
    """Write case-sensitive MLBB asset folders using the game's directory names."""
    safe = _safe_name(name)
    parts = list(PurePosixPath(safe).parts)
    game_root = any(
        parts[index].casefold() == "documents"
        and index + 1 < len(parts)
        and parts[index + 1].casefold() == "dragon2017"
        for index in range(len(parts))
    )
    folder_case = {
        "documents": "Documents",
        "dragon2017": "dragon2017",
        "art": "Art",
        "ui": "UI",
        "audio": "Audio",
        "document": "Document",
        "ios": "ios",
        "android": "android",
        "astcinpack": "AstcInPack",
    }
    if game_root:
        folder_case["assets"] = "assets"
    for index, part in enumerate(parts[:-1]):
        canonical = folder_case.get(part.casefold())
        if canonical is not None:
            parts[index] = canonical
    return _safe_name(PurePosixPath(*parts).as_posix())


def _archives_have_identical_content(left: Path, right: Path) -> bool:
    """Compare ZIP inputs with bounded memory so duplicate picker selections fail early."""
    try:
        if os.path.samefile(left, right):
            return True
        if left.stat().st_size != right.stat().st_size:
            return False
        digests = []
        for path in (left, right):
            digest = hashlib.sha256()
            with path.open("rb") as stream:
                for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(chunk)
            digests.append(digest.digest())
        return digests[0] == digests[1]
    except OSError:
        return False


def detect_skin_package_platform(zip_path: str) -> dict:
    """Detect Android vs iOS from explicit package paths; never guess on ambiguous ZIPs."""
    source = Path(zip_path)
    if not source.is_file() or not zipfile.is_zipfile(source):
        raise SkinReplacementError("The replacement file is not a readable ZIP archive.")

    with zipfile.ZipFile(source, "r") as archive:
        infos = [info for info in archive.infolist() if not info.is_dir()]
        if not infos:
            raise SkinReplacementError("The replacement ZIP is empty.")
        if len(infos) > 2000:
            raise SkinReplacementError("Replacement ZIP contains more than 2,000 files.")

        android_markers = 0
        ios_markers = 0
        scanned_assets = 0

        for info in infos:
            name = _safe_name(info.filename)
            parts = [part.casefold() for part in PurePosixPath(name).parts]
            if not parts:
                continue
            for index, part in enumerate(parts):
                if part in {"art", "ui", "audio", "document"} and index + 1 < len(parts):
                    following = parts[index + 1]
                    if following == "android":
                        android_markers += 1
                        scanned_assets += 1
                    elif following == "ios":
                        ios_markers += 1
                        scanned_assets += 1

                if part in {"audio-android", "audio-android-bnk"}:
                    android_markers += 1
                    scanned_assets += 1
                elif part in {"audio-ios", "audio-ios-bnk"}:
                    ios_markers += 1
                    scanned_assets += 1

            if "android" in parts and not any(part == "ios" for part in parts):
                android_markers += 1
            if "ios" in parts and not any(part == "android" for part in parts):
                ios_markers += 1

    if android_markers and not ios_markers:
        platform = "android"
    elif ios_markers and not android_markers:
        platform = "ios"
    else:
        raise SkinReplacementError(
            "Hindi matukoy nang ligtas kung Android o iOS ang replacement ZIP. "
            "Kailangan ng malinaw na /Art/android/ o /Art/ios/ asset paths; "
            "walang conversion na sinimulan."
        )

    return {
        "platform": platform,
        "androidMarkers": android_markers,
        "iosMarkers": ios_markers,
        "scannedAssetMarkers": scanned_assets,
    }


def detect_skin_package_platform_json(zip_path: str) -> str:
    try:
        return json.dumps({"ok": True, **detect_skin_package_platform(zip_path)})
    except Exception as exc:
        return json.dumps({"ok": False, "error": str(exc)})


def _group(name: str) -> str | None:
    parts = [part.casefold() for part in PurePosixPath(name).parts]
    for index, part in enumerate(parts):
        if part == "assets" and index + 1 < len(parts):
            folder = parts[index + 1]
            if folder == "art":
                return "art"
            if folder == "ui":
                return "ui"
            if folder == "audio" or folder.startswith("audio-"):
                return "audio"
    if "art" in parts:
        return "art"
    if "ui" in parts:
        return "ui"
    if any(part == "audio" or part.startswith("audio-") for part in parts):
        return "audio"
    return None


def _canonical_art_bundle_name(name: str) -> str:
    """Map recognized numbered donor bundle names to canonical base names."""
    path = PurePosixPath(name)
    if path.suffix.casefold() != ".unity3d":
        return path.name
    stem = path.stem
    match = re.fullmatch(r"(hero_.+?)_skin\d+_high_add", stem, flags=re.IGNORECASE)
    if match:
        return f"{match.group(1)}_high_add{path.suffix}"
    match = re.fullmatch(r"(hero_.+?)_skin\d+_add", stem, flags=re.IGNORECASE)
    if match:
        return f"{match.group(1)}_skin{path.suffix}"
    match = re.fullmatch(r"(.+?)_skin\d+_add", stem, flags=re.IGNORECASE)
    if match:
        return f"{match.group(1)}{path.suffix}"
    match = re.fullmatch(r"(.+?)_skin\d+", stem, flags=re.IGNORECASE)
    if match:
        return f"{match.group(1)}{path.suffix}"
    # The Android hero-show bundle uses a per-skin IP slot. Treat e.g.
    # heroshow_ip08_add and heroshow_ip04_add as aliases of the same base slot.
    match = re.fullmatch(r"(heroshow)_ip\d+_add", stem, flags=re.IGNORECASE)
    if match:
        return f"{match.group(1)}_ip_add{path.suffix}"
    return path.name


def _skin_digits(source_stem: str) -> str | None:
    match = re.search(r"_skin(?P<digits>\d+)(?:_|$)", source_stem, flags=re.IGNORECASE)
    return match.group("digits") if match else None


def _looks_like_skin_asset_reference(value: str, digits: str) -> bool:
    if not value or not re.search(
        rf"_skin{re.escape(digits)}(?=_|/|\\|\.|$)", value, flags=re.IGNORECASE
    ):
        return False
    lowered = value.casefold()
    return (
        "hero_" in lowered or "next_" in lowered
        or "/" in value or "\\" in value
        or lowered.endswith(("_add", "_high_add", ".prefab", ".unity3d"))
    )


def _preserve_alias_token_case(source_token: str, target_token: str) -> str:
    """Keep lowercase/title/uppercase spelling when a hero token is replaced."""
    if source_token.isupper():
        return target_token.upper()
    if source_token.islower():
        return target_token.lower()
    if source_token[:1].isupper() and source_token[1:].islower():
        return target_token[:1].upper() + target_token[1:].lower()
    return target_token


def _skin_alias_family_token(source_stem: str) -> str | None:
    """Return the original-case hero token carried by a skin/effect bundle stem."""
    stem = PurePosixPath(source_stem).stem
    hero = re.match(r"^hero_(?P<hero>.+?)_skin\d*(?:_|$)", stem, re.IGNORECASE)
    if hero:
        return hero.group("hero")
    high_model = re.match(r"^hero_(?P<hero>.+?)_high_add$", stem, re.IGNORECASE)
    if high_model:
        return high_model.group("hero")
    effect = re.match(r"^next_(?P<hero>[A-Za-z0-9]+)_.+?_skin\d*(?:_|$)", stem, re.IGNORECASE)
    if effect:
        return effect.group("hero")
    return None


def _skin_alias_family(source_stem: str) -> str | None:
    """Extract a case-insensitive hero token, including unnumbered target slots."""
    token = _skin_alias_family_token(source_stem)
    return token.casefold() if token else None


def _canonical_hero_role_bundle_key(name: str) -> str | None:
    """Canonicalize a hero bundle role while ignoring only its hero-family token.

    This is a fallback for a one-donor-family -> one-target-family replacement.
    Group and bundle role remain part of the key, so a model cannot map onto an
    effect or a UI bundle. It accepts numbered and unnumbered target slots.
    """
    path = PurePosixPath(name)
    if path.suffix.casefold() != ".unity3d":
        return None
    group = _group(name)
    if group not in {"art", "ui"}:
        return None

    stem = path.stem
    model = re.match(
        r"^hero_.+?(_skin\d*(?:_high)?(?:_add)?)$",
        stem,
        flags=re.IGNORECASE,
    )
    if model:
        suffix = model.group(1).casefold()
        role = "hero_high_add" if "_high" in suffix else "hero_skin"
        return f"{group}:{role}"
    if re.match(r"^hero_.+?_high_add$", stem, re.IGNORECASE):
        return f"{group}:hero_high_add"

    # Skin-specific skill/effect bundles may append _skinNN or _skinNN_add.
    # Normalize only the leading hero token while preserving the skill role.
    without_slot = re.sub(
        r"_skin\d+(?:_add)?$",
        "",
        stem,
        flags=re.IGNORECASE,
    )
    effect = re.match(r"^next_[^_]+_(?P<role>.+)$", without_slot, re.IGNORECASE)
    if effect:
        return f"{group}:next_{effect.group('role').casefold()}"
    return None


def _skin_hero_families(bundle_names: list[str]) -> set[str]:
    """Collect explicit hero identities from numbered hero/effect bundle names."""
    families: set[str] = set()
    for name in bundle_names:
        family = _skin_alias_family(PurePosixPath(name).stem)
        if family:
            families.add(family)
    return families


def _matches_skin_alias_reference(value: str, source_stem: str, digits: str) -> bool:
    """Match only this hero's skin token, including next_<hero> effect names.

    Dependency bundles often have unrelated filenames, so their GameObject and
    effect names still need the skin-slot alias derived from the mapped hero bundle.
    """
    if not _looks_like_skin_asset_reference(value, digits):
        return False
    family = _skin_alias_family(source_stem)
    if not family:
        return True
    return bool(re.search(
        rf"(?:^|[^A-Za-z0-9])(?:hero|next)_{re.escape(family)}(?=_|/|\\\\|\\.|$)",
        value,
        flags=re.IGNORECASE,
    ))


def _retarget_skin_slot_reference(value: str, source_stem: str,
                                 target_stem: str) -> tuple[str, int]:
    """Retarget a hero's skin-slot token in serialized effect/reference names.

    Dependency bundles frequently contain names such as
    next_gusion_skill_skin06_add even though the owning bundle is named
    hero_gusion_skin06_add. Match the hero token and slot independently of
    the owning bundle's filename so cross-bundle references are updated too.
    """
    source_digits = _skin_digits(source_stem)
    target_digits = _skin_digits(target_stem)
    family = _skin_alias_family_token(source_stem)
    if not source_digits or not target_digits or not family:
        return value, 0

    family_pattern = re.compile(
        rf"(?<![A-Za-z0-9])(?:hero|next)_{re.escape(family)}(?=_)",
        re.IGNORECASE,
    )
    if not family_pattern.search(value):
        return value, 0

    slot_pattern = re.compile(
        rf"_skin{re.escape(source_digits)}(?=_|$)",
        re.IGNORECASE,
    )
    return slot_pattern.subn(
        lambda _match: f"_skin{target_digits}",
        value,
    )


def _retarget_skin_variant_text(value: str, source_stem: str, target_stem: str,
                                digits: str | None) -> tuple[str, int]:
    """Retarget bundle, hero-family, and skin-slot names without broad substring edits."""
    result = value
    changes = 0
    result, count = re.subn(
        re.escape(source_stem), lambda _match: target_stem,
        result, flags=re.IGNORECASE,
    )
    changes += count
    result, legacy_effect_changes = rewrite_legacy_effect_name(result, target_stem)
    changes += legacy_effect_changes

    source_ip = re.fullmatch(r"(heroshow)_ip(\d+)_add", source_stem, flags=re.IGNORECASE)
    target_ip = re.fullmatch(r"(heroshow)_ip(\d+)_add", target_stem, flags=re.IGNORECASE)
    if source_ip and target_ip and source_ip.group(1).casefold() == target_ip.group(1).casefold():
        result, count = re.subn(
            rf"_ip{re.escape(source_ip.group(2))}(?=_|/|\\|\.|$)",
            lambda _match: f"_ip{target_ip.group(2)}",
            result,
            flags=re.IGNORECASE,
        )
        changes += count

    if digits:
        target_digits = _skin_digits(target_stem)
        if target_digits:
            if _matches_skin_alias_reference(result, source_stem, digits):
                result, count = re.subn(
                    rf"_skin{re.escape(digits)}(?=_|/|\\|\.|$)",
                    lambda _match: f"_skin{target_digits}",
                    result,
                    flags=re.IGNORECASE,
                )
                changes += count
        else:
            token = rf"_skin{re.escape(digits)}"
            patterns = (
                (rf"(hero_[A-Za-z0-9_]+?){token}_high_add(?=$|[./\\])", r"\1_high_add"),
                (rf"(hero_[A-Za-z0-9_]+?){token}_add(?=$|[./\\])", r"\1_skin"),
                (rf"([A-Za-z0-9_]+?){token}_add(?=$|[./\\])", r"\1"),
                (rf"([A-Za-z0-9_]+?){token}(?=$|[./\\])", r"\1"),
            )
            for pattern, replacement in patterns:
                if _matches_skin_alias_reference(result, source_stem, digits):
                    result, count = re.subn(pattern, replacement, result, flags=re.IGNORECASE)
                    changes += count

    source_family = _skin_alias_family_token(source_stem)
    target_family = _skin_alias_family_token(target_stem)
    if source_family and target_family and source_family.casefold() != target_family.casefold():
        family_pattern = re.compile(
            rf"(?<![A-Za-z0-9]){re.escape(source_family)}(?=_|/|\\|\.|$)",
            re.IGNORECASE,
        )
        result, count = family_pattern.subn(
            lambda match: _preserve_alias_token_case(match.group(0), target_family),
            result,
        )
        changes += count
    return result, changes


def _rewrite_strings(value, source_stem: str, target_stem: str,
                     digits: str | None) -> tuple[object, int]:
    """Retarget a typetree in place to avoid duplicating large Unity object graphs."""
    if isinstance(value, str):
        return _retarget_skin_variant_text(value, source_stem, target_stem, digits)

    changed = 0
    if isinstance(value, list):
        # Preserve list identity and update each slot instead of allocating a
        # second recursively-copied list beside UnityPy's decoded typetree.
        for index, item in enumerate(value):
            updated, count = _rewrite_strings(item, source_stem, target_stem, digits)
            if updated is not item:
                value[index] = updated
            changed += count
        return value, changed

    if isinstance(value, tuple):
        # Unity typetrees rarely use tuples; keep their immutable shape.
        rewritten = []
        for item in value:
            updated, count = _rewrite_strings(item, source_stem, target_stem, digits)
            rewritten.append(updated)
            changed += count
        return tuple(rewritten), changed

    if isinstance(value, dict):
        # Build only a shallow list of key/value references. Nested lists and
        # dictionaries are rewritten in place, avoiding a full duplicate tree.
        rewritten_items = []
        seen_keys = set()
        for key, item in value.items():
            if isinstance(key, str):
                updated_key, key_count = _retarget_skin_variant_text(
                    key, source_stem, target_stem, digits
                )
            else:
                updated_key, key_count = key, 0
            updated_value, value_count = _rewrite_strings(
                item, source_stem, target_stem, digits
            )
            if updated_key in seen_keys:
                raise SkinReplacementError(
                    "Unity typetree retargeting produced a duplicate metadata key."
                )
            seen_keys.add(updated_key)
            rewritten_items.append((updated_key, updated_value))
            changed += key_count + value_count
        value.clear()
        value.update(rewritten_items)
        return value, changed

    return value, 0


# Verde's documented skin-slot behavior is deliberately conservative:
# bundle paths and effect references move to the destination slot, while
# animation clips, avatars, transforms and bone names remain stable.
_RIG_PRESERVED_OBJECT_TYPES = {
    "AnimationClip", "Animator", "AnimatorController", "Avatar", "AvatarMask",
    "HumanDescription", "Skeleton", "Transform", "Motion",
}
_RIG_PRESERVED_FIELD_MARKERS = (
    "bone", "skeleton", "avatar", "animation", "animator", "clip",
    "transform", "human",
)
_ASSET_REFERENCE_FIELD_MARKERS = (
    "effect", "split", "bundle", "assetpath", "resourcepath", "prefab",
    "showpath", "container", "dependenc", "filepath", "file_path",
    "audio", "sound", "bank", "bnk",
)


def _rewrite_unity_object_typetree(
    value,
    type_name: str,
    alias_pairs: list[tuple[str, str]],
    object_path_id: int | None = None,
    rig_gameobject_path_ids: set[int] | None = None,
) -> tuple[object, int]:
    """Retarget only Unity asset identity fields, never animation-rig identity.

    AssetBundle metadata contains paths and container names, so it can be
    retargeted recursively. Other object types are more selective: semantic
    asset-reference fields and path-valued strings are rewritten, while
    AnimationClip/Avatar/Transform data and rig-related fields are preserved.
    GameObject names move only when they are the exact donor root-name token;
    known SkinnedMeshRenderer bone GameObjects are never renamed.
    """
    if type_name in _RIG_PRESERVED_OBJECT_TYPES:
        return value, 0

    aliases = [
        (source, target, _skin_digits(source))
        for source, target in alias_pairs
        if source.casefold() != target.casefold()
    ]
    if not aliases:
        return value, 0

    if type_name == "AssetBundle":
        updated = value
        total = 0
        for source, target, digits in aliases:
            updated, count = _rewrite_strings(updated, source, target, digits)
            total += count
        return updated, total

    rig_ids = rig_gameobject_path_ids or set()
    is_rig_gameobject = (
        type_name == "GameObject"
        and object_path_id is not None
        and int(object_path_id) in rig_ids
    )

    def rewrite_text(text: str, field_name: str) -> tuple[str, int]:
        lowered_field = field_name.casefold()
        if any(marker in lowered_field for marker in _RIG_PRESERVED_FIELD_MARKERS):
            return text, 0

        if lowered_field == "m_name":
            if is_rig_gameobject:
                return text, 0
            if type_name == "GameObject":
                # GameObject names are identities, not generic text references.
                # Retarget only an exact mapped root token here; nested model
                # objects keep their original names. AssetBundle.m_Container
                # alignment below handles the authoritative exported roots.
                for source, _target, _digits in aliases:
                    if text.casefold() == source.casefold():
                        return _retarget_all_aliases(text)
                return text, 0
            if text.casefold().startswith(("next_", "heroshow_")):
                return _retarget_all_aliases(text)
            # Other serialized asset/effect object names may use a hero token
            # without the next_ prefix. Keep this limited to non-GameObject
            # objects so nested model hierarchy names remain stable.
            updated_name, name_changes = _retarget_all_aliases(text)
            if name_changes:
                return updated_name, name_changes
            # Clint's older effect package uses the newcowboy_ internal prefix.
            # Retarget only when this bundle alias explicitly points to Clint;
            # never rename unrelated objects or other heroes' effect names.
            if text.casefold().startswith("newcowboy_"):
                for _source, target, _digits in aliases:
                    updated, count = rewrite_legacy_effect_name(text, target)
                    if count:
                        return updated, count
            return text, 0

        is_reference_field = any(
            marker in lowered_field for marker in _ASSET_REFERENCE_FIELD_MARKERS
        )
        is_path_value = (
            "/" in text or "\\" in text
            or text.casefold().endswith((".unity3d", ".prefab", ".asset", ".bnk"))
        )
        if not is_reference_field and not is_path_value:
            return text, 0
        return _retarget_all_aliases(text)

    def _retarget_all_aliases(text: str) -> tuple[str, int]:
        result = text
        changed = 0
        for source, target, digits in aliases:
            result, count = _retarget_skin_variant_text(result, source, target, digits)
            changed += count
            # The generic filename helper also validates package-like paths.
            # Effect object names in dependency bundles are not paths, so apply
            # the explicit hero-family/skin-slot rule to those serialized names.
            result, slot_count = _retarget_skin_slot_reference(result, source, target)
            changed += slot_count
        return result, changed

    def visit(current, field_name: str = "") -> tuple[object, int]:
        if isinstance(current, str):
            return rewrite_text(current, field_name)
        changed = 0
        if isinstance(current, list):
            for index, item in enumerate(current):
                updated, count = visit(item, field_name)
                if updated is not item:
                    current[index] = updated
                changed += count
            return current, changed
        if isinstance(current, tuple):
            rewritten = []
            for item in current:
                updated, count = visit(item, field_name)
                rewritten.append(updated)
                changed += count
            return tuple(rewritten), changed
        if isinstance(current, dict):
            for key, item in list(current.items()):
                updated, count = visit(item, str(key))
                if updated is not item:
                    current[key] = updated
                changed += count
            return current, changed
        return current, 0

    return visit(value)


def _collect_rig_gameobject_path_ids(objects) -> set[int]:
    """Find GameObjects used as SkinnedMeshRenderer bones and preserve their names."""
    by_asset_and_path: dict[tuple[int, int], object] = {}
    for obj in objects:
        path_id = getattr(obj, "path_id", None)
        if path_id is None:
            continue
        try:
            by_asset_and_path[(id(obj.assets_file), int(path_id))] = obj
        except Exception:
            continue

    rig_gameobjects: set[int] = set()
    for obj in objects:
        if getattr(getattr(obj, "type", None), "name", "") != "SkinnedMeshRenderer":
            continue
        try:
            tree = obj.read_typetree()
        except Exception:
            continue
        pointers = list(tree.get("m_Bones", []) or [])
        root_bone = tree.get("m_RootBone")
        if isinstance(root_bone, dict):
            pointers.append(root_bone)
        for pointer in pointers:
            if not isinstance(pointer, dict):
                continue
            if pointer.get("m_FileID") != 0:
                continue
            transform_path_id = pointer.get("m_PathID")
            if not isinstance(transform_path_id, int) or transform_path_id == 0:
                continue
            transform = by_asset_and_path.get((id(obj.assets_file), transform_path_id))
            if transform is None:
                continue
            try:
                transform_tree = transform.read_typetree()
            except Exception:
                continue
            game_object = transform_tree.get("m_GameObject")
            if not isinstance(game_object, dict) or game_object.get("m_FileID") != 0:
                continue
            game_object_path_id = game_object.get("m_PathID")
            if isinstance(game_object_path_id, int) and game_object_path_id:
                rig_gameobjects.add(game_object_path_id)
    return rig_gameobjects


def _container_asset_pointer(entry: dict) -> dict | None:
    """Find the local/external asset PPtr stored in an AssetBundle container entry."""
    second = entry.get("second")
    if not isinstance(second, dict):
        return None
    asset = second.get("asset")
    if isinstance(asset, dict) and "m_FileID" in asset and "m_PathID" in asset:
        return asset
    stack = [second]
    while stack:
        value = stack.pop()
        if isinstance(value, dict):
            if "m_FileID" in value and "m_PathID" in value:
                return value
            stack.extend(value.values())
        elif isinstance(value, (list, tuple)):
            stack.extend(value)
    return None


def _align_assetbundle_container_root_names(objects, rig_gameobject_path_ids: set[int],
                                             apply: bool = True) -> int:
    """Make a container's root GameObject name match its final asset path.

    This mirrors Verde's file/internal-name correction for skin/effect roots.
    It only touches the GameObject pointed to by the AssetBundle container entry;
    bone GameObjects, avatars and animation clip names remain untouched.
    """
    by_asset_and_path: dict[tuple[int, int], object] = {}
    for obj in objects:
        path_id = getattr(obj, "path_id", None)
        assets_file = getattr(obj, "assets_file", None)
        if path_id is None or assets_file is None:
            continue
        try:
            by_asset_and_path[(id(assets_file), int(path_id))] = obj
        except Exception:
            continue

    # A single root GameObject cannot safely represent two differently named
    # container assets. Detect that ambiguity before mutating either name;
    # otherwise the last entry would silently win and one effect would retain
    # a broken internal identity.
    desired_names_by_root: dict[tuple[int, int], set[str]] = {}
    candidate_entries = []
    for bundle_obj in objects:
        if getattr(getattr(bundle_obj, "type", None), "name", "") != "AssetBundle":
            continue
        try:
            tree = bundle_obj.read_typetree()
        except Exception:
            continue
        assets_file = getattr(bundle_obj, "assets_file", None)
        if assets_file is None:
            continue
        for entry in tree.get("m_Container", []) or []:
            if not isinstance(entry, dict):
                continue
            path = entry.get("first")
            if not isinstance(path, str):
                continue
            normalized = path.replace("\\", "/")
            lowered = normalized.casefold()
            if "/art/" not in lowered:
                continue
            target_name = PurePosixPath(normalized).stem
            if not target_name.casefold().startswith(("hero_", "next_", "heroshow_")):
                continue
            pointer = _container_asset_pointer(entry)
            if not isinstance(pointer, dict) or pointer.get("m_FileID") != 0:
                continue
            path_id = pointer.get("m_PathID")
            if not isinstance(path_id, int) or path_id == 0 or path_id in rig_gameobject_path_ids:
                continue
            root_obj = by_asset_and_path.get((id(assets_file), path_id))
            if root_obj is None:
                continue
            if getattr(getattr(root_obj, "type", None), "name", "") != "GameObject":
                continue
            root_key = (id(assets_file), path_id)
            desired_names_by_root.setdefault(root_key, set()).add(target_name)
            candidate_entries.append((root_obj, target_name))

    conflicts = [
        (path_id, sorted(names))
        for (_asset_id, path_id), names in desired_names_by_root.items()
        if len(names) > 1
    ]
    if conflicts:
        path_id, names = conflicts[0]
        raise SkinReplacementError(
            "Cannot safely retarget AssetBundle.m_Container: one GameObject "
            f"(pathID {path_id}) is exported under multiple internal names "
            f"({', '.join(names)}). The effect roots must be separate Unity objects."
        )

    changed = 0
    visited_roots: set[tuple[int, int]] = set()
    for root_obj, target_name in candidate_entries:
        assets_file = getattr(root_obj, "assets_file", None)
        path_id = getattr(root_obj, "path_id", None)
        root_key = (id(assets_file), int(path_id)) if assets_file is not None and path_id is not None else None
        if root_key is not None and root_key in visited_roots:
            continue
        if root_key is not None:
            visited_roots.add(root_key)
        try:
            root_tree = root_obj.read_typetree()
        except Exception:
            continue
        old_name = root_tree.get("m_Name")
        if not isinstance(old_name, str) or old_name == target_name:
            continue
        if apply:
            root_tree["m_Name"] = target_name
            root_obj.save_typetree(root_tree)
        changed += 1
    return changed


def _retarget_external_table(assets_file, alias_pairs: list[tuple[str, str]]) -> int:
    """Rewrite CAB/path labels without reordering externals or changing PPtr fileIDs."""
    changed = 0
    for external in getattr(assets_file, "externals", None) or []:
        path = getattr(external, "path", None)
        if not isinstance(path, str):
            continue
        updated = path
        for source, target in alias_pairs:
            updated, count = _retarget_skin_variant_text(
                updated, source, target, _skin_digits(source)
            )
            changed += count
        if updated != path:
            external.path = updated
    return changed


def _remaining_external_aliases(assets_file, alias_pairs: list[tuple[str, str]]) -> int:
    remaining = 0
    for external in getattr(assets_file, "externals", None) or []:
        path = getattr(external, "path", None)
        if not isinstance(path, str):
            continue
        for source, target in alias_pairs:
            _updated, count = _retarget_skin_variant_text(
                path, source, target, _skin_digits(source)
            )
            remaining += count
    return remaining


def _audit_typetree_pptrs(value, assets_file) -> dict:
    """Validate local PPtr targets and external-file indices without rewriting IDs."""
    object_table = getattr(assets_file, "objects", None)
    local_ids = None
    if object_table is not None:
        try:
            local_ids = {int(path_id) for path_id in object_table.keys()}
        except Exception:
            local_ids = None

    externals = getattr(assets_file, "externals", None) or []
    try:
        external_count = len(externals)
    except Exception:
        external_count = 0

    counts = {"local": 0, "external": 0, "null": 0}
    invalid = []
    stack = [value]
    while stack:
        current = stack.pop()
        if isinstance(current, dict):
            file_id = current.get("m_FileID")
            path_id = current.get("m_PathID")
            if isinstance(file_id, int) and isinstance(path_id, int):
                if path_id == 0:
                    counts["null"] += 1
                elif file_id == 0:
                    counts["local"] += 1
                    if local_ids is None:
                        invalid.append("local object table is unavailable")
                    elif path_id not in local_ids:
                        invalid.append(f"local PPtr pathID {path_id} does not exist")
                elif file_id > 0:
                    counts["external"] += 1
                    if file_id - 1 >= external_count:
                        invalid.append(
                            f"external PPtr fileID {file_id} exceeds {external_count} externals"
                        )
                else:
                    invalid.append(f"negative PPtr fileID {file_id}")
            stack.extend(current.values())
        elif isinstance(current, (list, tuple)):
            stack.extend(current)
    return {**counts, "invalid": invalid}


def _writable_roots(env) -> list[object]:
    roots: dict[int, object] = {}
    for obj in env.objects:
        node = obj.assets_file
        while True:
            parent = getattr(node, "parent", None)
            if parent is None or parent is env:
                break
            node = parent
        if callable(getattr(node, "save", None)):
            roots[id(node)] = node
    direct = getattr(env, "file", None)
    if callable(getattr(direct, "save", None)):
        roots[id(direct)] = direct
    return list(roots.values())


def _retarget_unity_bundle(
    source_path: Path,
    output_path: Path,
    source_stem: str,
    target_stem: str,
    alias_pairs: list[tuple[str, str]] | None = None,
    allow_no_changes: bool = False,
) -> dict:
    """Edit serialized Unity typetrees, including cross-bundle slot references.

    alias_pairs maps donor bundle stems to base-package stems. Android mode
    passes the full alias set to every mapped bundle so a common bundle can
    update references to a renamed hero-show/skin bundle even when its own
    filename is unchanged.
    """
    bundle_size = source_path.stat().st_size
    if bundle_size <= 0 or bundle_size > MAX_UNITY_BUNDLE_BYTES:
        raise SkinReplacementError(
            f"Cannot safely retarget '{source_path.name}': bundle size is outside the "
            "128 MiB iOS memory-safety limit."
        )

    aliases = list(alias_pairs or [])
    own_pair = (source_stem, target_stem)
    if source_stem.casefold() != target_stem.casefold() and not any(
        source.casefold() == source_stem.casefold()
        and target.casefold() == target_stem.casefold()
        for source, target in aliases
    ):
        aliases.append(own_pair)
    aliases = [
        (source, target) for source, target in aliases
        if source.casefold() != target.casefold()
    ]
    # Even when the external donor/target stems already match, inspect the
    # AssetBundle container and align top-level model/effect root names. Verde's
    # effect-root fix is required independently of a filename alias.

    with source_path.open("rb") as stream:
        header = stream.read(8)
    if not header.startswith(b"UnityFS"):
        raise SkinReplacementError(
            f"Cannot safely retarget references in '{source_path.name}': not a readable "
            "UnityFS bundle; opaque .unity3d companions cannot be inspected."
        )

    env = None
    objects = None
    obj = None
    tree = None
    updated = None
    assets_file = None
    roots = None
    rebuilt = None
    try:
        import UnityPy
        env = UnityPy.load(str(source_path))
        objects = env.objects
        if not objects:
            raise SkinReplacementError(
                f"Cannot safely retarget '{source_path.name}': no editable serialized objects were found."
            )
        own_digits = _skin_digits(source_stem)
        named_types = {
            "GameObject", "MonoBehaviour", "ParticleSystem", "ParticleSystemRenderer",
            "AnimationClip", "Animator", "Transform", "MeshRenderer",
            "SkinnedMeshRenderer", "Sprite", "Material", "Texture2D",
        }
        changed_strings = 0
        changed_objects = 0
        changed_assetbundle = 0
        changed_named_objects = 0
        assetbundle_objects = 0
        changed_by_type: dict[str, int] = {}
        decode_failures = []
        pptr_totals = {"local": 0, "external": 0, "null": 0}
        pptr_failures = []
        split_references: set[str] = set()

        def add_pptr_audit(tree, assets_file, label: str):
            audit = _audit_typetree_pptrs(tree, assets_file)
            for key in ("local", "external", "null"):
                pptr_totals[key] += audit[key]
            pptr_failures.extend(
                f"{label}: {message}" for message in audit["invalid"][:8]
            )

        rig_gameobject_path_ids = _collect_rig_gameobject_path_ids(objects)
        changed_external_paths = 0
        scanned_asset_files: set[int] = set()
        for obj in objects:
            assets_file = getattr(obj, "assets_file", None)
            if assets_file is not None and id(assets_file) not in scanned_asset_files:
                scanned_asset_files.add(id(assets_file))
                changed_external_paths += _retarget_external_table(assets_file, aliases)

        def rewrite_aliases(tree, type_name: str, object_path_id, rig_ids):
            return _rewrite_unity_object_typetree(
                tree, type_name, aliases, object_path_id, rig_ids
            )

        for obj in objects:
            type_name = getattr(getattr(obj, "type", None), "name", "")
            try:
                tree = obj.read_typetree()
            except Exception as exc:
                if type_name == "AssetBundle" or type_name in named_types:
                    decode_failures.append(f"{type_name}: {type(exc).__name__}")
                continue
            add_pptr_audit(tree, getattr(obj, "assets_file", None), type_name or "Unknown")
            if type_name == "AssetBundle":
                assetbundle_objects += 1
            updated, count = rewrite_aliases(
                tree, type_name, getattr(obj, "path_id", None), rig_gameobject_path_ids
            )
            split_references.update(collect_split_reference_tokens(updated))
            if not count:
                continue
            obj.save_typetree(updated)
            changed_strings += count
            changed_objects += 1
            changed_by_type[type_name or "Unknown"] = changed_by_type.get(type_name or "Unknown", 0) + 1
            if type_name == "AssetBundle":
                changed_assetbundle += 1
            elif type_name in named_types:
                changed_named_objects += 1

        # AssetBundle.m_Container is the authoritative path-to-root-object map.
        # Align each exported root model/effect's top-level GameObject name with
        # its final container path, without touching the rig hierarchy.
        changed_container_roots = _align_assetbundle_container_root_names(
            objects, rig_gameobject_path_ids, apply=True
        )
        if changed_container_roots:
            changed_objects += changed_container_roots
            changed_named_objects += changed_container_roots
            changed_by_type["GameObject"] = (
                changed_by_type.get("GameObject", 0) + changed_container_roots
            )

        if decode_failures:
            raise SkinReplacementError(
                f"Cannot safely inspect '{source_path.name}': serialized Unity metadata "
                f"could not be decoded ({', '.join(decode_failures[:4])})."
            )
        if pptr_failures:
            raise SkinReplacementError(
                f"Cannot safely inspect references in '{source_path.name}': "
                + "; ".join(pptr_failures[:4])
            )

        if changed_strings == 0 and changed_external_paths == 0 and changed_container_roots == 0:
            if allow_no_changes:
                shutil.copyfile(source_path, output_path)
                return {
                    "changedStrings": 0,
                    "changedObjects": 0,
                    "assetBundleObjects": assetbundle_objects,
                    "namedObjectsUpdated": 0,
                    "pptrAudit": pptr_totals,
                    "changedExternalPaths": changed_external_paths,
                    "retargeted": False,
                    "splitReferences": sorted(split_references, key=str.casefold),
                    "splitReferencesScanned": True,
                }
            raise SkinReplacementError(
                f"Cannot safely retarget '{source_path.name}': AssetBundle name/container metadata "
                "did not contain a donor identifier."
            )

        if not allow_no_changes:
            if assetbundle_objects == 0 or changed_assetbundle == 0:
                raise SkinReplacementError(
                    f"Cannot safely retarget '{source_path.name}': AssetBundle name/container metadata "
                    "did not contain a donor identifier."
                )
            if changed_named_objects == 0:
                raise SkinReplacementError(
                    f"Cannot safely retarget '{source_path.name}': AssetBundle metadata changed, "
                    "but no serialized GameObject/effect-name reference was updated."
                )

        roots = _writable_roots(env)
        if len(roots) != 1:
            raise SkinReplacementError(
                f"Cannot safely save '{source_path.name}': expected one writable Unity bundle root, "
                f"found {len(roots)}."
            )
        rebuilt = roots[0].save(packer="lz4")
        if not isinstance(rebuilt, (bytes, bytearray)) or not rebuilt:
            raise SkinReplacementError(f"Unity bundle rebuild returned no data for '{source_path.name}'.")
        output_path.write_bytes(rebuilt)

        # Release UnityPy's decoded object graph before reopening the rebuilt
        # file; holding both graphs can exceed the iOS app's memory budget.
        tree = None
        updated = None
        obj = None
        rebuilt = None
        roots = None
        objects = None
        env = None
        obj = None
        tree = None
        updated = None
        assets_file = None
        try:
            import gc
            gc.collect()
        except Exception:
            pass

        def validate_rebuilt_bundle(path: Path) -> tuple[int, int, dict, list[str]]:
            check_env = None
            check_objects = None
            check_obj = None
            check_tree = None
            check_assets_file = None
            try:
                check_env = UnityPy.load(str(path))
                check_objects = check_env.objects
                remaining_references = 0
                readable_objects = 0
                audit_totals = {"local": 0, "external": 0, "null": 0}
                invalid = []
                check_rig_gameobjects = _collect_rig_gameobject_path_ids(check_objects)
                remaining_container_roots = _align_assetbundle_container_root_names(
                    check_objects, check_rig_gameobjects, apply=False
                )
                checked_asset_files: set[int] = set()
                remaining_external_references = 0
                for check_obj in check_objects:
                    try:
                        check_tree = check_obj.read_typetree()
                    except Exception:
                        continue
                    readable_objects += 1
                    check_assets_file = getattr(check_obj, "assets_file", None)
                    audit = _audit_typetree_pptrs(check_tree, check_assets_file)
                    for key in audit_totals:
                        audit_totals[key] += audit[key]
                    invalid.extend(
                        f"{getattr(getattr(check_obj, 'type', None), 'name', 'Unknown')}: {message}"
                        for message in audit["invalid"][:8]
                    )
                    check_type_name = getattr(getattr(check_obj, "type", None), "name", "Unknown")
                    _unchanged, count = rewrite_aliases(
                        check_tree, check_type_name, getattr(check_obj, "path_id", None),
                        check_rig_gameobjects
                    )
                    remaining_references += count
                    if check_assets_file is not None and id(check_assets_file) not in checked_asset_files:
                        checked_asset_files.add(id(check_assets_file))
                        remaining_external_references += _remaining_external_aliases(
                            check_assets_file, aliases
                        )
                return (
                    readable_objects,
                    remaining_references + remaining_external_references + remaining_container_roots,
                    audit_totals,
                    invalid,
                )
            finally:
                check_tree = None
                check_obj = None
                check_assets_file = None
                check_objects = None
                check_env = None
                try:
                    import gc
                    gc.collect()
                except Exception:
                    pass

        reopened_objects, remaining, reopened_pptrs, reopened_pptr_failures = validate_rebuilt_bundle(output_path)
        if reopened_objects == 0 or remaining or reopened_pptr_failures:
            raise SkinReplacementError(
                f"Retargeted bundle '{source_path.name}' failed read-back validation "
                f"(remaining donor-name occurrences: {remaining}; "
                f"invalid PPtr references: {len(reopened_pptr_failures)})."
            )
        try:
            import gc
            gc.collect()
        except Exception:
            pass
        return {
            "changedStrings": changed_strings,
            "changedObjects": changed_objects,
            "changedByType": changed_by_type,
            "assetBundleObjects": assetbundle_objects,
            "namedObjectsUpdated": changed_named_objects,
            "pptrAudit": reopened_pptrs,
            "changedExternalPaths": changed_external_paths,
            "skinToken": f"skin{own_digits}" if own_digits else None,
            "retargeted": True,
            "splitReferences": sorted(split_references, key=str.casefold),
            "splitReferencesScanned": True,
        }
    except SkinReplacementError:
        raise
    except Exception as exc:
        raise SkinReplacementError(
            f"Unity serialized edit failed for '{source_path.name}': {type(exc).__name__}: {exc}"
        ) from exc
    finally:
        tree = None
        updated = None
        obj = None
        assets_file = None
        roots = None
        rebuilt = None
        objects = None
        env = None
        try:
            import gc
            gc.collect()
        except Exception:
            pass



def _scan_unity_split_references(source_path: Path) -> list[str]:
    """Inspect a wrapper UnityFS bundle for zzp1/zzp2 split references."""
    size = source_path.stat().st_size
    if size <= 0 or size > MAX_UNITY_BUNDLE_BYTES:
        raise SkinReplacementError(
            f"Cannot inspect wrapper '{source_path.name}': bundle size exceeds the 128 MiB scan limit."
        )
    with source_path.open("rb") as stream:
        if not stream.read(8).startswith(b"UnityFS"):
            raise SkinReplacementError(
                f"Cannot inspect wrapper '{source_path.name}': not a readable UnityFS bundle."
            )
    env = None
    objects = None
    obj = None
    tree = None
    assets_file = None
    audit = None
    try:
        import UnityPy
        env = UnityPy.load(str(source_path))
        objects = env.objects
        if not objects:
            raise SkinReplacementError(
                f"Cannot inspect wrapper '{source_path.name}': no serialized Unity objects were found."
            )
        references: set[str] = set()
        readable = 0
        failures = []
        pptr_failures = []
        required_types = {
            "AssetBundle", "GameObject", "MonoBehaviour", "ParticleSystem",
            "ParticleSystemRenderer", "Animator", "SkinnedMeshRenderer",
        }
        for obj in objects:
            type_name = getattr(getattr(obj, "type", None), "name", "Unknown")
            try:
                tree = obj.read_typetree()
            except Exception as exc:
                if type_name in required_types:
                    failures.append(f"{type_name}:{type(exc).__name__}")
                continue
            readable += 1
            references.update(collect_split_reference_tokens(tree))
            audit = _audit_typetree_pptrs(tree, getattr(obj, "assets_file", None))
            pptr_failures.extend(audit["invalid"][:4])
        if readable == 0 or failures:
            raise SkinReplacementError(
                f"Cannot fully inspect wrapper '{source_path.name}': "
                f"{', '.join(failures[:4]) or 'no readable typetrees'}."
            )
        if pptr_failures:
            raise SkinReplacementError(
                f"Wrapper '{source_path.name}' has invalid Unity references: "
                + "; ".join(pptr_failures[:4])
            )
        return sorted(references, key=str.casefold)
    except SkinReplacementError:
        raise
    except Exception as exc:
        raise SkinReplacementError(
            f"Wrapper split scan failed for '{source_path.name}': {type(exc).__name__}: {exc}"
        ) from exc
    finally:
        audit = None
        tree = None
        obj = None
        assets_file = None
        objects = None
        env = None
        try:
            import gc
            gc.collect()
        except Exception:
            pass


def _preflight_replacement_archive(archive: zipfile.ZipFile, label: str,
                                   infos: list[zipfile.ZipInfo]) -> dict:
    """Validate ZIP metadata and memory bounds before UnityPy or output allocation."""
    if len(infos) > MAX_ZIP_ENTRIES:
        raise SkinReplacementError(
            f"{label} ZIP contains more than {MAX_ZIP_ENTRIES} files."
        )
    total_bytes = 0
    unity_bytes = 0
    unity_count = 0
    normalized_names = set()

    for info in infos:
        if info.file_size < 0 or info.compress_size < 0:
            raise SkinReplacementError(f"{label} ZIP has invalid size metadata: {info.filename}")
        if info.flag_bits & 0x1:
            raise SkinReplacementError(f"Encrypted ZIP entries are not supported: {info.filename}")
        name = _safe_name(info.filename)
        key = name.casefold()
        if key in normalized_names:
            raise SkinReplacementError(f"{label} ZIP contains duplicate paths: {name}")
        normalized_names.add(key)

        total_bytes += info.file_size
        if total_bytes > MAX_ZIP_EXPANDED_BYTES:
            raise SkinReplacementError(
                f"{label} ZIP expands beyond the safe 1 GiB processing limit."
            )
        if info.file_size > MAX_SINGLE_ENTRY_BYTES:
            raise SkinReplacementError(
                f"{label} ZIP entry '{name}' exceeds the 1 GiB archive expansion limit."
            )
        if (
            info.file_size > 1024 * 1024
            and info.compress_size > 0
            and info.file_size / info.compress_size > 200
        ):
            raise SkinReplacementError(
                f"{label} ZIP entry '{name}' has a suspicious compression ratio."
            )

        if name.casefold().endswith(".unity3d") and _group(name) in {"art", "ui"}:
            if info.file_size <= 0:
                raise SkinReplacementError(f"{label} Unity bundle is empty: {name}")
            # All selected Unity bundles are handled as opaque byte streams in
            # The preflight only inventories Unity bundles. Selected donor bundles
            # are deserialized and retargeted later when a skin-slot alias exists.
            unity_count += 1
            unity_bytes += info.file_size

    return {
        "entries": len(infos),
        "expandedBytes": total_bytes,
        "unityBundles": unity_count,
        "unityBytes": unity_bytes,
    }


def _choose_base_target(source: str, base_index: dict[str, list[str]],
                        base_by_basename: dict[str, list[str]],
                        enabled: set[str]) -> tuple[str, bool]:
    exact = base_index.get(source.casefold(), [])
    if len(exact) == 1:
        return exact[0], False
    if len(exact) > 1:
        raise SkinReplacementError(f"Duplicate base bundle path: {source}")
    basename = PurePosixPath(source).name.casefold()
    candidates = base_by_basename.get(basename, [])
    if len(candidates) == 1:
        return candidates[0], False
    if len(candidates) > 1:
        raise SkinReplacementError(f"Cannot map {source}: base bundle basename is ambiguous.")
    if "art" not in enabled or _group(source) != "art":
        raise SkinReplacementError(
            f"Cannot map {source}: no exact base path or unique basename match."
        )
    canonical = _canonical_art_bundle_name(source)
    if canonical.casefold() == basename:
        raise SkinReplacementError(
            f"Cannot map {source}: no exact match and no recognized numbered-skin suffix."
        )
    parent = PurePosixPath(source).parent.as_posix().casefold()
    same_parent = [
        name for name in base_by_basename.get(canonical.casefold(), [])
        if PurePosixPath(name).parent.as_posix().casefold() == parent
    ]
    if len(same_parent) == 1:
        return same_parent[0], True
    if len(same_parent) > 1:
        raise SkinReplacementError(f"Cannot map {source}: canonical target path is ambiguous.")
    candidates = base_by_basename.get(canonical.casefold(), [])
    if len(candidates) == 1:
        return candidates[0], True
    if len(candidates) > 1:
        raise SkinReplacementError(f"Cannot map {source}: canonical target basename is ambiguous.")
    raise SkinReplacementError(
        f"Cannot map {source}: expected canonical base bundle '{canonical}' is absent."
    )


def _bundle_index(archive: zipfile.ZipFile, enabled: set[str],
                  infos: list[zipfile.ZipInfo] | None = None) -> dict[str, list[str]]:
    result: dict[str, list[str]] = {}
    for info in infos if infos is not None else archive.infolist():
        if info.is_dir():
            continue
        name = _safe_name(info.filename)
        group = _group(name)
        if name.casefold().endswith(".unity3d") and group in enabled:
            result.setdefault(name.casefold(), []).append(name)
    return result


def _zip_assetbundle_container_hero_keys(
    archive: zipfile.ZipFile, info: zipfile.ZipInfo
) -> set[str]:
    """Read the stable hero identity exposed by AssetBundle.m_Container.

    Some MLBB UI icon bundles use skin-ID-based filenames (for example
    Hero107910_add.unity3d), while their second container entry retains the
    common hero prefab path under tempprefabs/heroskin/hero<ID>_add.prefab.
    That internal container identity is safer for matching icons than guessing
    from the UI bundle filename.
    """
    if info.file_size <= 0 or info.file_size > MAX_UNITY_BUNDLE_BYTES:
        return set()
    with tempfile.TemporaryDirectory(prefix="rein-ui-container-index-") as work:
        bundle_path = Path(work) / "bundle.unity3d"
        with archive.open(info, "r") as incoming, bundle_path.open("wb") as outgoing:
            shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
        with bundle_path.open("rb") as stream:
            if not stream.read(8).startswith(b"UnityFS"):
                return set()
        env = None
        obj = None
        tree = None
        try:
            import UnityPy
            env = UnityPy.load(str(bundle_path))
            hero_keys: set[str] = set()
            for obj in env.objects:
                if getattr(getattr(obj, "type", None), "name", "") != "AssetBundle":
                    continue
                tree = obj.read_typetree()
                for entry in tree.get("m_Container", []) or []:
                    if not isinstance(entry, dict):
                        continue
                    container_path = entry.get("first")
                    if not isinstance(container_path, str):
                        continue
                    normalized = container_path.replace("\\", "/").casefold()
                    match = re.search(
                        r"(?:^|/)tempprefabs/heroskin/hero(?P<hero>[a-z0-9_]+)_add(?:\.prefab)?$",
                        normalized,
                        flags=re.IGNORECASE,
                    )
                    if match:
                        hero_keys.add(match.group("hero"))
            return hero_keys
        except Exception as exc:
            raise SkinReplacementError(
                f"Cannot inspect AssetBundle.m_Container in '{info.filename}': "
                f"{type(exc).__name__}: {exc}"
            ) from exc
        finally:
            # UnityPy may retain cyclic references to decoded object graphs.
            # Release the last typetree/object/environment before the next UI bundle loads.
            tree = None
            obj = None
            env = None
            try:
                import gc
                gc.collect()
            except Exception:
                pass

def _find_ui_container_hero_target(
    source: str,
    donor_archive: zipfile.ZipFile,
    donor_info_by_key: dict[str, zipfile.ZipInfo],
    base_archive: zipfile.ZipFile,
    base_infos: list[zipfile.ZipInfo],
    index_cache: dict[str, dict[str, list[str]]],
) -> str | None:
    """Match skin-ID-named UI portrait bundles by their internal hero prefab.

    UI portrait ZIP paths often use numeric names such as Hero107910_add while
    the stable hero identity is stored in AssetBundle.m_Container as
    tempprefabs/heroskin/hero791_add.prefab. Only one same-folder identity match
    is accepted; ambiguous or over-budget scans fail closed.
    """
    source_name = _safe_name(source)
    source_parts = _package_group_parts(source_name)
    if not source_parts or source_parts[0] != "ui":
        return None
    donor_info = donor_info_by_key.get(source_name.casefold())
    if donor_info is None:
        return None

    donor_keys = _zip_assetbundle_container_hero_keys(donor_archive, donor_info)
    if len(donor_keys) != 1:
        return None
    hero_key = next(iter(donor_keys))
    relative_parent = PurePosixPath(source_parts[1]).parent.as_posix().casefold()

    index = index_cache.get(relative_parent)
    if index is None:
        index = {}
        scanned_bytes = 0
        for base_info in base_infos:
            if base_info.is_dir():
                continue
            base_name = _safe_name(base_info.filename)
            base_parts = _package_group_parts(base_name)
            if not base_parts or base_parts[0] != "ui":
                continue
            if PurePosixPath(base_parts[1]).parent.as_posix().casefold() != relative_parent:
                continue
            if not base_name.casefold().endswith(".unity3d"):
                continue
            if not re.fullmatch(
                r"hero[0-9]+_add",
                PurePosixPath(base_name).stem,
                flags=re.IGNORECASE,
            ):
                continue
            if base_info.file_size > MAX_UI_CONTAINER_SCAN_BYTES - scanned_bytes:
                raise SkinReplacementError(
                    "Cannot safely map UI portrait bundles by internal hero identity: "
                    f"the {relative_parent} scan exceeds the "
                    f"{MAX_UI_CONTAINER_SCAN_BYTES // (1024 * 1024)} MiB safety limit."
                )
            scanned_bytes += base_info.file_size
            for base_hero_key in _zip_assetbundle_container_hero_keys(base_archive, base_info):
                index.setdefault(base_hero_key, []).append(base_name)
        index_cache[relative_parent] = index

    candidates = sorted(set(index.get(hero_key, [])), key=str.casefold)
    if len(candidates) > 1:
        raise SkinReplacementError(
            f"Cannot safely map UI portrait {source_name}: internal hero identity "
            "matches multiple base bundles."
        )
    return candidates[0] if candidates else None


def _audio_index(archive: zipfile.ZipFile,
                 infos: list[zipfile.ZipInfo] | None = None) -> dict[str, list[str]]:
    """Index standalone BNK files without decoding or rewriting their payloads."""
    result: dict[str, list[str]] = {}
    for info in infos if infos is not None else archive.infolist():
        if info.is_dir():
            continue
        name = _safe_name(info.filename)
        if name.casefold().endswith(".bnk") and _group(name) == "audio":
            result.setdefault(name.casefold(), []).append(name)
    return result


def _package_group_parts(name: str) -> tuple[str, str, str] | None:
    """Return (group, relative group path, prefix before group) for ZIP entries."""
    parts = list(PurePosixPath(_safe_name(name)).parts)
    for index, part in enumerate(parts):
        group = part.casefold()
        if group in {"art", "ui", "audio"} and index + 1 < len(parts):
            relative = PurePosixPath(*parts[index:]).as_posix()
            prefix = PurePosixPath(*parts[:index]).as_posix() if index else ""
            return group, relative, prefix
    return None


def _retarget_package_entry_path(path: str, alias_pairs: list[tuple[str, str]]) -> tuple[str, int]:
    """Apply donor->target hero/skin aliases to every path component of a ZIP entry."""
    safe = _safe_name(path)
    updated = safe
    changed = 0
    for source, target in alias_pairs:
        updated, count = _retarget_skin_variant_text(
            updated, source, target, _skin_digits(source)
        )
        changed += count
    return _safe_name(updated), changed


def _android_relative_asset_key(name: str) -> str | None:
    """Return an Android asset identity while retaining meaningful bundle namespaces.

    Ignore only package-root prefixes. Keep AstcInPack distinct from UI so ASTC
    companions cannot accidentally overwrite the regular UI bundle with the
    same basename.
    """
    parts = list(PurePosixPath(_safe_name(name)).parts)
    for index, part in enumerate(parts):
        lowered = part.casefold()
        if lowered in {"art", "ui", "audio"} and index + 1 < len(parts):
            if parts[index + 1].casefold() == "android":
                start = index - 1 if index > 0 and parts[index - 1].casefold() == "astcinpack" else index
                return PurePosixPath(*parts[start:]).as_posix().casefold()
        if lowered in {"audio-android", "audio-android-bnk"}:
            return PurePosixPath("Audio", "android", *parts[index + 1:]).as_posix().casefold()
    return None


def _android_canonical_asset_key(name: str) -> str | None:
    """Return an Android Art/UI path with numbered skin slots normalized."""
    relative = _android_relative_asset_key(name)
    if relative is None:
        return None
    path = PurePosixPath(relative)
    canonical_name = _canonical_art_bundle_name(path.name)
    if canonical_name.casefold() == path.name.casefold():
        return path.as_posix().casefold()
    return PurePosixPath(path.parent, canonical_name).as_posix().casefold()


def _retarget_android_dependency_path(
    path: str, alias_pairs: list[tuple[str, str]]
) -> tuple[str, int]:
    """Retarget donor hero/skin tokens in the entire dependency ZIP path."""
    return _retarget_package_entry_path(path, alias_pairs)


def _android_alias_pairs(mapping: dict[str, str]) -> list[tuple[str, str]]:
    """Build a deterministic donor-stem -> target-stem alias table."""
    aliases: dict[str, tuple[str, str]] = {}
    for target, source in mapping.items():
        source_stem = PurePosixPath(source).stem
        target_stem = PurePosixPath(target).stem
        if source_stem.casefold() == target_stem.casefold():
            continue
        key = source_stem.casefold()
        previous = aliases.get(key)
        if previous and previous[1].casefold() != target_stem.casefold():
            raise SkinReplacementError(
                f"Ambiguous Android Unity alias '{source_stem}' maps to "
                f"both '{previous[1]}' and '{target_stem}'."
            )
        aliases[key] = (source_stem, target_stem)
    return [aliases[key] for key in sorted(aliases)]


def _choose_audio_target(source: str, base_index: dict[str, list[str]],
                         base_by_basename: dict[str, list[str]],
                         base_audio_names: list[str]) -> str:
    """Use an exact/unique existing BNK slot, otherwise add it under Audio/ios."""
    exact = base_index.get(source.casefold(), [])
    if len(exact) == 1:
        return exact[0]
    if len(exact) > 1:
        raise SkinReplacementError(f"Duplicate base audio path: {source}")
    candidates = base_by_basename.get(PurePosixPath(source).name.casefold(), [])
    if len(candidates) == 1:
        return candidates[0]
    if len(candidates) > 1:
        raise SkinReplacementError(f"Cannot map audio {source}: base BNK basename is ambiguous.")

    source_parts = list(PurePosixPath(_safe_name(source)).parts)
    audio_index = next(
        (index for index, part in enumerate(source_parts)
         if part.casefold() == "audio" or part.casefold().startswith("audio-")),
        None,
    )
    if audio_index is None:
        raise SkinReplacementError(f"Cannot add audio {source}: no Audio folder was found.")
    tail = source_parts[audio_index + 1:]
    if tail and (
        tail[0].casefold() in {"android", "ios", "audio-android-bnk", "audio-ios-bnk"}
        or tail[0].casefold().startswith("audio-")
    ):
        tail = tail[1:]
    if not tail:
        raise SkinReplacementError(f"Cannot add audio {source}: the Audio folder has no filename.")

    base_roots = set()
    for base_name in base_audio_names:
        parts = list(PurePosixPath(base_name).parts)
        index = next(
            (i for i, part in enumerate(parts)
             if part.casefold() == "audio" or part.casefold().startswith("audio-")),
            None,
        )
        if index is not None:
            base_roots.add(tuple(parts[:index]))
    if len(base_roots) > 1:
        raise SkinReplacementError(
            f"Cannot add audio {source}: base ZIP has multiple Audio package roots."
        )
    root_parts = list(next(iter(base_roots))) if base_roots else source_parts[:audio_index]
    target = PurePosixPath(*root_parts, "Audio", "ios", *tail).as_posix()
    return _safe_name(target)


def merge_skin_packages(base_zip: str, replacement_zip: str, output_zip: str,
                        include_art: bool = True, include_ui: bool = True,
                        include_audio: bool = False) -> dict:
    base_path, replacement_path, output_path = map(Path, (base_zip, replacement_zip, output_zip))
    if not base_path.is_file() or not replacement_path.is_file():
        raise SkinReplacementError("Both base and replacement ZIP packages are required.")
    if base_path.resolve() == output_path.resolve() or replacement_path.resolve() == output_path.resolve():
        raise SkinReplacementError("Output must be different from both input packages.")
    if _archives_have_identical_content(base_path, replacement_path):
        raise SkinReplacementError(
            "The selected base and donor ZIPs are identical. Choose the target/base skin ZIP first "
            "and a different donor/source skin ZIP second."
        )
    enabled = set()
    if include_art:
        enabled.add("art")
    if include_ui:
        enabled.add("ui")
    if include_audio:
        enabled.add("audio")
    if not enabled:
        raise SkinReplacementError("Select Art, UI, Audio BNK files, or at least one supported group.")

    output_path.parent.mkdir(parents=True, exist_ok=True)
    temp = output_path.with_name(output_path.name + ".tmp")
    try:
        with zipfile.ZipFile(base_path) as base, zipfile.ZipFile(replacement_path) as replacement:
            bundle_enabled = enabled & {"art", "ui"}
            # Confirm both inputs use the same package platform before overlaying.
            base_platform = detect_skin_package_platform(str(base_path))["platform"]
            replacement_platform = detect_skin_package_platform(str(replacement_path))["platform"]
            android_mode = (
                base_platform == "android" and replacement_platform == "android"
            )

            # Cache each central-directory listing once; all path indexes and
            # output-copy metadata reuse these ZipInfo objects.
            base_all_infos = base.infolist()
            replacement_all_infos = replacement.infolist()
            _preflight_replacement_archive(base, "Base", base_all_infos)
            _preflight_replacement_archive(replacement, "Replacement", replacement_all_infos)
            base_index = _bundle_index(base, bundle_enabled, base_all_infos)
            replacement_index = _bundle_index(replacement, bundle_enabled, replacement_all_infos)
            replacement_names = [name for names in replacement_index.values() for name in names]
            if base_platform != replacement_platform and replacement_names:
                raise SkinReplacementError(
                    "Base and replacement Art/UI bundles must use the same platform. "
                    "Convert Android donor assets to iOS before replacing an iOS package."
                )
            base_names = [name for names in base_index.values() for name in names]
            base_hero_families = _skin_hero_families(base_names)
            replacement_hero_families = _skin_hero_families(replacement_names)
            cross_hero_family_alias = bool(
                base_hero_families
                and replacement_hero_families
                and not (base_hero_families & replacement_hero_families)
            )
            if cross_hero_family_alias and (
                len(base_hero_families) != 1 or len(replacement_hero_families) != 1
            ):
                raise SkinReplacementError(
                    "Cannot safely retarget different hero families when either ZIP "
                    "contains multiple possible hero identities. Select one unambiguous "
                    "donor hero family and one target hero family."
                )
            base_by_basename: dict[str, list[str]] = {}
            for name in base_names:
                base_by_basename.setdefault(PurePosixPath(name).name.casefold(), []).append(name)

            base_audio_index = _audio_index(base, base_all_infos) if include_audio else {}
            replacement_audio_index = _audio_index(replacement, replacement_all_infos) if include_audio else {}
            replacement_audio_names = [
                name for names in replacement_audio_index.values() for name in names
            ]
            base_audio_names = [
                name for names in base_audio_index.values() for name in names
            ]
            base_audio_package_paths = [
                _safe_name(info.filename)
                for info in base_all_infos
                if not info.is_dir() and _group(_safe_name(info.filename)) == "audio"
            ]
            base_audio_by_basename: dict[str, list[str]] = {}
            for name in base_audio_names:
                base_audio_by_basename.setdefault(PurePosixPath(name).name.casefold(), []).append(name)

            if not replacement_names and not replacement_audio_names:
                raise SkinReplacementError(
                    "Replacement ZIP has no selected Art/UI Unity bundles or Audio BNK files."
                )

            mapping: dict[str, str] = {}
            retargeted: dict[str, bool] = {}
            mapping_reasons: dict[str, str] = {}
            added_bundle_mapping: dict[str, str] = {}
            used: set[str] = set()
            base_archive_path_keys = {
                _safe_name(info.filename).casefold()
                for info in base_all_infos if not info.is_dir()
            }
            ui_container_index_cache: dict[str, dict[str, list[str]]] = {}

            if android_mode:
                base_info_by_key_for_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in base_all_infos if not info.is_dir()
                }
                replacement_info_by_key_for_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in replacement_all_infos if not info.is_dir()
                }
                # Android scripts can ship a different numbered bundle for the
                # same target slot (e.g. donor hero_gusion_skin06_add -> base
                # hero_gusion_skin04_add, or heroshow_ip08_add -> ip04). First
                # prefer exact Android paths; then resolve a unique canonical
                # slot alias and retarget its serialized Unity references.
                # Truly new dependencies (zzp1_n/zzp2_n, ASTC companions, etc.)
                # remain at their donor paths so replacement bundles can resolve
                # them without creating duplicate ZIP targets.
                base_relative_index: dict[str, list[str]] = {}
                base_canonical_index: dict[str, list[str]] = {}
                base_role_index: dict[str, list[str]] = {}
                for name in base_names:
                    relative_key = _android_relative_asset_key(name)
                    if relative_key:
                        base_relative_index.setdefault(relative_key, []).append(name)
                        role_key = _canonical_hero_role_bundle_key(relative_key)
                        if role_key:
                            base_role_index.setdefault(role_key, []).append(name)
                    canonical_key = _android_canonical_asset_key(name)
                    if canonical_key:
                        base_canonical_index.setdefault(canonical_key, []).append(name)

                for source in replacement_names:
                    relative_key = _android_relative_asset_key(source)
                    candidates = base_relative_index.get(relative_key, []) if relative_key else []
                    needs_retarget = False
                    match_reason = "exact-android-path" if candidates else ""
                    if not candidates:
                        canonical_key = _android_canonical_asset_key(source)
                        candidates = (
                            base_canonical_index.get(canonical_key, [])
                            if canonical_key else []
                        )
                        if candidates:
                            match_reason = "canonical-skin-bundle-slot"
                        if len(candidates) == 1:
                            needs_retarget = (
                                PurePosixPath(source).stem.casefold()
                                != PurePosixPath(candidates[0]).stem.casefold()
                            )
                        if not candidates and cross_hero_family_alias:
                            relative_role_key = _canonical_hero_role_bundle_key(relative_key or source)
                            role_candidates = base_role_index.get(relative_role_key, []) if relative_role_key else []
                            if len(role_candidates) > 1:
                                same_parent = [
                                    item for item in role_candidates
                                    if PurePosixPath(_android_relative_asset_key(item) or item).parent.as_posix().casefold()
                                    == PurePosixPath(relative_key or source).parent.as_posix().casefold()
                                ]
                                role_candidates = same_parent or role_candidates
                            if len(role_candidates) == 1:
                                candidates = role_candidates
                                needs_retarget = True
                                match_reason = "unique-cross-hero-role-alias"

                    if not candidates and _group(source) == "ui":
                        ui_target = _find_ui_container_hero_target(
                            source,
                            replacement,
                            replacement_info_by_key_for_ui,
                            base,
                            base_all_infos,
                            ui_container_index_cache,
                        )
                        if ui_target:
                            candidates = [ui_target]
                            needs_retarget = (
                                PurePosixPath(source).stem.casefold()
                                != PurePosixPath(ui_target).stem.casefold()
                            )
                            match_reason = "assetbundle-container-heroskin-prefab"

                    # Bundle paths are matched by exact path, same-family slot,
                    # a unique cross-hero role alias, or a unique UI container hero identity.
                    # Ambiguity always fails closed.
                    # Unmatched UI bundles must match a unique archive path/name
                    # or fail closed rather than inferring identity from typetrees.
                    if len(candidates) > 1:
                        raise SkinReplacementError(
                            f"Cannot safely map Android bundle {source}: its exact or canonical "
                            "skin-slot path matches multiple base bundles."
                        )
                    if len(candidates) == 1:
                        target = candidates[0]
                        key = target.casefold()
                        if key in used:
                            raise SkinReplacementError(
                                f"Multiple replacement bundles map to the same Android target: {target}."
                            )
                        used.add(key)
                        mapping[target] = source
                        retargeted[target] = needs_retarget
                        mapping_reasons[target] = match_reason or "unique-android-match"
                    else:
                        target = _safe_name(source)
                        key = target.casefold()
                        if key in base_archive_path_keys:
                            raise SkinReplacementError(
                                f"Android dependency path collides with a non-bundle base entry: {target}."
                            )
                        if key in used:
                            raise SkinReplacementError(
                                f"Duplicate Android dependency target: {target}."
                            )
                        used.add(key)
                        added_bundle_mapping[target] = source
            else:
                # On iOS packages, a numbered donor and target skin may use
                # different _skinNN suffixes. Match the canonical same-hero
                # bundle name, prefer the same directory, and require uniqueness.
                base_canonical_index: dict[str, list[str]] = {}
                base_role_index: dict[str, list[str]] = {}
                for base_name in base_names:
                    role_key = _canonical_hero_role_bundle_key(base_name)
                    if role_key:
                        base_role_index.setdefault(role_key, []).append(base_name)
                    if _group(base_name) != "art":
                        continue
                    canonical = _canonical_art_bundle_name(base_name)
                    if canonical.casefold() != PurePosixPath(base_name).name.casefold():
                        base_canonical_index.setdefault(canonical.casefold(), []).append(base_name)

                base_info_by_key_for_ios_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in base_all_infos if not info.is_dir()
                }
                replacement_info_by_key_for_ios_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in replacement_all_infos if not info.is_dir()
                }

                for source in replacement_names:
                    try:
                        target, needs_retarget = _choose_base_target(
                            source, base_index, base_by_basename, bundle_enabled
                        )
                        mapping_reason = "unique-ios-path-or-basename"
                    except SkinReplacementError as mapping_error:
                        target = ""
                        needs_retarget = False
                        mapping_reason = ""
                        # Path matching does not inspect AssetBundle containers.
                        # If the UI filename/path is not uniquely mappable,
                        # use the scoped role index or fail closed.
                        if not target and _group(source) == "art":
                            canonical = _canonical_art_bundle_name(source)
                            if canonical.casefold() != PurePosixPath(source).name.casefold():
                                candidates = base_canonical_index.get(canonical.casefold(), [])
                                same_parent = [
                                    name for name in candidates
                                    if PurePosixPath(name).parent.as_posix().casefold()
                                    == PurePosixPath(source).parent.as_posix().casefold()
                                ]
                                candidates = same_parent or candidates
                                candidates = sorted(set(candidates), key=str.casefold)
                                if len(candidates) > 1:
                                    raise SkinReplacementError(
                                        f"Cannot safely map iOS bundle {source}: canonical skin-slot "
                                        "name matches multiple base bundles."
                                    )
                                if len(candidates) == 1:
                                    target = candidates[0]
                                    needs_retarget = (
                                        PurePosixPath(source).stem.casefold()
                                        != PurePosixPath(target).stem.casefold()
                                    )
                                    mapping_reason = "canonical-ios-skin-slot"
                        if not target and _group(source) == "ui":
                            ui_target = _find_ui_container_hero_target(
                                source,
                                replacement,
                                replacement_info_by_key_for_ios_ui,
                                base,
                                base_all_infos,
                                ui_container_index_cache,
                            )
                            if ui_target:
                                target = ui_target
                                needs_retarget = (
                                    PurePosixPath(source).stem.casefold()
                                    != PurePosixPath(ui_target).stem.casefold()
                                )
                                mapping_reason = "assetbundle-container-heroskin-prefab"
                        if not target and cross_hero_family_alias:
                            role_key = _canonical_hero_role_bundle_key(source)
                            role_candidates = base_role_index.get(role_key, []) if role_key else []
                            same_parent = [
                                name for name in role_candidates
                                if PurePosixPath(name).parent.as_posix().casefold()
                                == PurePosixPath(source).parent.as_posix().casefold()
                            ]
                            role_candidates = same_parent or role_candidates
                            role_candidates = sorted(set(role_candidates), key=str.casefold)
                            if len(role_candidates) > 1:
                                raise SkinReplacementError(
                                    f"Cannot safely cross-map {source}: the hero-independent bundle role "
                                    "matches multiple target assets."
                                )
                            if len(role_candidates) == 1:
                                target = role_candidates[0]
                                needs_retarget = True
                                mapping_reason = "unique-cross-hero-role-alias"
                        if not target:
                            # Native iOS donor packages may carry split-only zzp1/zzp2
                            # bundles that do not have a same-named base counterpart.
                            # Preserve these at their package paths so wrapper refs can
                            # still resolve; reject collisions rather than guessing.
                            if not _is_split_asset_path(source):
                                raise mapping_error
                            target = _safe_name(source)
                            key = target.casefold()
                            if key in base_archive_path_keys:
                                raise SkinReplacementError(
                                    f"Native iOS split dependency collides with an existing base entry: {target}."
                                )
                            if key in used:
                                raise SkinReplacementError(
                                    f"Duplicate native iOS split dependency target: {target}."
                                )
                            used.add(key)
                            added_bundle_mapping[target] = source
                            continue
                    key = target.casefold()
                    if key in used:
                        raise SkinReplacementError(f"Multiple replacement bundles map to {target}.")
                    used.add(key)
                    mapping[target] = source
                    retargeted[target] = needs_retarget
                    mapping_reasons[target] = mapping_reason

            if include_art:
                # A replacement must overlay an existing Art slot, not merely
                # append donor-only dependencies. For recognizable numbered skin
                # packages, also require the actual hero model to map to the base
                # slot so a dependency/effect-only ZIP cannot report false success.
                mapped_art_bundles = [
                    (target, source)
                    for target, source in mapping.items()
                    if _group(target) == "art"
                ]
                if not mapped_art_bundles:
                    raise SkinReplacementError(
                        "Skin replacement has no mapped Art bundle in the target/base ZIP. "
                        "The donor contains only unmatched dependencies or uses a different slot layout. "
                        "No replacement output was written."
                    )
                mapped_hero_models = [
                    (target, source)
                    for target, source in mapped_art_bundles
                    if re.match(
                        r"^hero_.+_skin(?:\d+)?(?:_|$)",
                        PurePosixPath(source).stem,
                        flags=re.IGNORECASE,
                    )
                ]
                if replacement_hero_families and not mapped_hero_models:
                    raise SkinReplacementError(
                        "Skin replacement has no mapped hero model bundle in Art. "
                        "Select the target/base skin ZIP first and the donor/source skin ZIP second; "
                        "both must contain the same hero, and the donor must include its "
                        "hero_<id>_skinNN model bundle. No replacement output was written."
                    )

            audio_mapping: dict[str, str] = {}
            used_audio: set[str] = set()
            retargeted_audio_paths: list[dict[str, str]] = []
            if android_mode and include_audio:
                audio_alias_pairs = _android_alias_pairs(mapping)
                base_audio_relative_index: dict[str, list[str]] = {}
                for name in base_audio_names:
                    relative_key = _android_relative_asset_key(name)
                    if relative_key:
                        base_audio_relative_index.setdefault(relative_key, []).append(name)
                for source in replacement_audio_names:
                    retargeted_source, _path_changes = _retarget_android_dependency_path(
                        source, audio_alias_pairs
                    )
                    relative_key = _android_relative_asset_key(retargeted_source)
                    candidates = base_audio_relative_index.get(relative_key, []) if relative_key else []
                    if len(candidates) > 1:
                        raise SkinReplacementError(
                            f"Cannot safely map Android BNK {source}: its retargeted slot path "
                            "matches multiple base files."
                        )
                    target = candidates[0] if candidates else retargeted_source
                    key = target.casefold()
                    if not candidates and key in base_archive_path_keys:
                        raise SkinReplacementError(
                            f"Android audio path collides with an existing base entry: {target}."
                        )
                    if key in used_audio:
                        raise SkinReplacementError(f"Multiple replacement BNK files map to {target}.")
                    used_audio.add(key)
                    audio_mapping[target] = source
                    if target != source:
                        retargeted_audio_paths.append({"from": source, "to": target})
            elif include_audio:
                # Native iOS donor packages can also carry slot-specific BNK
                # names. Retarget the donor filename to the selected target
                # skin before exact/basename matching, then preserve the donor
                # BNK payload byte-for-byte in the target path.
                audio_alias_pairs = _android_alias_pairs(mapping)
                for source in replacement_audio_names:
                    retargeted_source, _path_changes = _retarget_android_dependency_path(
                        source, audio_alias_pairs
                    )
                    target = _choose_audio_target(
                        retargeted_source,
                        base_audio_index,
                        base_audio_by_basename,
                        base_audio_package_paths,
                    )
                    key = target.casefold()
                    if key in used_audio:
                        raise SkinReplacementError(f"Multiple replacement BNK files map to {target}.")
                    used_audio.add(key)
                    audio_mapping[target] = source
                    if target != source:
                        retargeted_audio_paths.append({"from": source, "to": target})

            # Plan the target slot before editing. A verified default target uses
            # its model bundle; default-skin effects stay game-owned rather than
            # being redirected into a slot that has no owned-skin effect package.
            base_package_names = [
                _safe_name(info.filename) for info in base_all_infos if not info.is_dir()
            ]
            donor_package_names = [
                _safe_name(info.filename) for info in replacement_all_infos if not info.is_dir()
            ]
            initial_skin_plan = build_skin_replacement_plan(
                base_package_names,
                donor_package_names,
                mapping,
                added_bundle_mapping,
                audio_mapping,
            )
            planned_slot = initial_skin_plan.get("skinSlot", {})
            target_model_key = planned_slot.get("targetModelKey")
            default_target_model_only = bool(
                include_art
                and not android_mode
                and planned_slot.get("targetIsDefault")
                and isinstance(target_model_key, str)
            )
            if default_target_model_only:
                def is_default_model_companion(path: str) -> bool:
                    parts = [part.casefold() for part in PurePosixPath(path).parts]
                    try:
                        art_index = parts.index("art")
                    except ValueError:
                        return False
                    tail = parts[art_index + 1:]
                    if tail and tail[0] in {"ios", "android"}:
                        tail = tail[1:]
                    return bool(tail and (
                        tail[0] == "c"
                        or (tail[0].startswith(("zzp1_", "zzp2_")) and tail[0].endswith("_c"))
                    ))

                kept_mapping = {}
                for target, source in mapping.items():
                    if _group(target) != "art" or target.casefold() == target_model_key.casefold():
                        kept_mapping[target] = source
                mapping = kept_mapping
                retargeted = {target: value for target, value in retargeted.items() if target in mapping}
                mapping_reasons = {target: value for target, value in mapping_reasons.items() if target in mapping}
                added_bundle_mapping = {
                    target: source for target, source in added_bundle_mapping.items()
                    if is_default_model_companion(target) and is_default_model_companion(source)
                }
                initial_skin_plan["skinSlot"]["defaultTargetModelOnly"] = True
                initial_skin_plan["skinSlot"]["defaultTargetModelKey"] = target_model_key
            else:
                initial_skin_plan["skinSlot"]["defaultTargetModelOnly"] = False

            base_infos = [info for info in base_all_infos if not info.is_dir()]
            normalized = [_safe_name(info.filename) for info in base_infos]
            if len({name.casefold() for name in normalized}) != len(normalized):
                raise SkinReplacementError("Base ZIP contains duplicate paths; refusing unsafe rewrite.")
            replacement_infos = {
                _safe_name(info.filename).casefold(): info
                for info in replacement_all_infos if not info.is_dir()
            }

            # Internal Unity retargeting mirrors Verde's documented fix set:
            # update AssetBundle/container names, top-level model/effect roots,
            # external asset paths and effect references, while preserving bone,
            # Avatar, Transform and AnimationClip identities.
            with tempfile.TemporaryDirectory(prefix="rein-unity-retarget-") as _work:
                prepared: dict[str, Path] = {}
                prepared_added: dict[str, Path] = {}
                internal_reports: list[dict] = []
                uninspected_unity_bundles: list[dict[str, str]] = []
                retargeted_targets: set[str] = set()
                skin_alias_pairs = _android_alias_pairs(mapping)
                # UnityFS bundles are inspected for internal AssetBundle/root-name
                # consistency. Opaque .unity3d companions may pass through only
                # when no internal donor-to-target alias is required.
                unscanned_dependencies: list[dict[str, str]] = []

                if skin_alias_pairs and added_bundle_mapping:
                    remapped_dependencies: dict[str, str] = {}
                    dependency_sources: dict[str, str] = {}
                    mapping_target_keys = {name.casefold() for name in mapping}
                    for old_target, source in added_bundle_mapping.items():
                        new_target, _path_changes = _retarget_android_dependency_path(
                            old_target, skin_alias_pairs
                        )
                        new_key = new_target.casefold()
                        if new_key in mapping_target_keys:
                            raise SkinReplacementError(
                                f"Retargeted donor dependency collides with a mapped skin bundle: {new_target}."
                            )
                        if new_key in dependency_sources:
                            raise SkinReplacementError(
                                f"Two donor dependencies retarget to the same path: {new_target}."
                            )
                        if new_key in base_archive_path_keys:
                            raise SkinReplacementError(
                                f"Retargeted donor dependency collides with an existing base ZIP entry: {new_target}."
                            )
                        dependency_sources[new_key] = source
                        remapped_dependencies[new_target] = source
                    added_bundle_mapping = remapped_dependencies

                def prepare_internal_bundle(target: str, source: str, added: bool) -> Path:
                    source_info = replacement_infos.get(source.casefold())
                    if source_info is None:
                        raise SkinReplacementError(f"Missing donor bundle while retargeting internal names: {source}")
                    index = len(internal_reports)
                    source_path = Path(_work) / f"donor-{index:04d}.unity3d"
                    output_path_internal = Path(_work) / f"retargeted-{index:04d}.unity3d"
                    with replacement.open(source_info, "r") as incoming, source_path.open("wb") as outgoing:
                        shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
                    with source_path.open("rb") as donor_stream:
                        unityfs_header = donor_stream.read(8).startswith(b"UnityFS")
                    source_stem = PurePosixPath(source).stem
                    target_stem = PurePosixPath(target).stem
                    path_alias_required = source_stem.casefold() != target_stem.casefold()
                    opaque_passthrough_allowed = (
                        not unityfs_header
                        and not path_alias_required
                        and (not skin_alias_pairs or added)
                    )
                    if opaque_passthrough_allowed:
                        shutil.copyfile(source_path, output_path_internal)
                        reason = (
                            "opaque .unity3d payload is not UnityFS; its package path does not require "
                            "a rename, so donor bytes were preserved without claiming internal inspection"
                        )
                        internal_reports.append({
                            "target": target,
                            "replacement": source,
                            "addedDependency": added,
                            "changedStrings": 0,
                            "changedObjects": 0,
                            "retargeted": False,
                            "inspected": False,
                            "opaquePreserved": True,
                            "reason": reason,
                        })
                        uninspected_unity_bundles.append({"target": target, "replacement": source, "reason": reason})
                        return output_path_internal
                    if not unityfs_header:
                        raise SkinReplacementError(
                            f"Cannot safely retarget opaque bundle '{source}': a filename or internal "
                            "hero/skin alias may be required, but the payload is not readable UnityFS."
                        )
                    report = _retarget_unity_bundle(
                        source_path,
                        output_path_internal,
                        PurePosixPath(source).stem,
                        PurePosixPath(target).stem,
                        alias_pairs=skin_alias_pairs,
                        allow_no_changes=True,
                    )
                    if not output_path_internal.is_file() or output_path_internal.stat().st_size <= 0:
                        raise SkinReplacementError(
                            f"Unity internal retargeting produced no output for '{source}'."
                        )
                    internal_reports.append({
                        "target": target,
                        "replacement": source,
                        "addedDependency": added,
                        "inspected": True,
                        **report,
                    })
                    if report.get("retargeted"):
                        retargeted_targets.add(target.casefold())
                    return output_path_internal

                for target, source in mapping.items():
                    if not source.casefold().endswith(".unity3d"):
                        raise SkinReplacementError(f"Mapped Unity asset has an unsupported extension: {source}")
                    prepared[target.casefold()] = prepare_internal_bundle(target, source, False)
                for target, source in added_bundle_mapping.items():
                    if not source.casefold().endswith(".unity3d"):
                        raise SkinReplacementError(f"Unity dependency has an unsupported extension: {source}")
                    prepared_added[target.casefold()] = prepare_internal_bundle(target, source, True)

                base_name_keys = {name.casefold() for name in normalized}

                # Retarget every donor ZIP path that still carries the selected
                # hero identity, including UI/Art sidecar files that are not
                # themselves .unity3d bundles. The payload is copied unchanged.
                global_path_mapping: dict[str, str] = {}
                if skin_alias_pairs:
                    enabled_path_groups = set()
                    if include_art:
                        enabled_path_groups.add("art")
                    if include_ui:
                        enabled_path_groups.add("ui")
                    if include_audio:
                        enabled_path_groups.add("audio")
                    base_relative_entries: dict[str, list[str]] = {}
                    base_group_roots: dict[str, set[str]] = {}
                    for base_info in base_all_infos:
                        if base_info.is_dir():
                            continue
                        base_name = _safe_name(base_info.filename)
                        group_parts = _package_group_parts(base_name)
                        if not group_parts:
                            continue
                        group, relative, prefix = group_parts
                        base_relative_entries.setdefault(relative.casefold(), []).append(base_name)
                        base_group_roots.setdefault(group, set()).add(prefix)

                    occupied_targets = {
                        name.casefold()
                        for name in [*mapping.keys(), *added_bundle_mapping.keys(), *audio_mapping.keys()]
                    }
                    handled_sources = {
                        source.casefold()
                        for source in [
                            *mapping.values(), *added_bundle_mapping.values(), *audio_mapping.values()
                        ]
                    }
                    for donor_info in replacement_all_infos:
                        if donor_info.is_dir():
                            continue
                        source_name = _safe_name(donor_info.filename)
                        group_parts = _package_group_parts(source_name)
                        if not group_parts:
                            continue
                        group, _relative, _prefix = group_parts
                        if group not in enabled_path_groups:
                            continue
                        # A default-skin target owns no numbered skill/effect
                        # slot. Carry only its model folder/split companions;
                        # never re-add donor Art effects through the sidecar
                        # path mapper after the mapped-bundle filter above.
                        if (
                            default_target_model_only
                            and group == "art"
                            and not is_default_model_companion(source_name)
                        ):
                            continue
                        if source_name.casefold() in handled_sources:
                            continue
                        rewritten_path, path_changes = _retarget_package_entry_path(
                            source_name, skin_alias_pairs
                        )
                        if not path_changes or rewritten_path.casefold() == source_name.casefold():
                            continue
                        rewritten_parts = _package_group_parts(rewritten_path)
                        if not rewritten_parts:
                            raise SkinReplacementError(
                                f"Retargeted package path lost its Art/UI group: {source_name}"
                            )
                        target_group, target_relative, _target_prefix = rewritten_parts
                        if target_group != group:
                            raise SkinReplacementError(
                                f"Retargeted package path changed asset group unexpectedly: {source_name}"
                            )
                        base_matches = base_relative_entries.get(target_relative.casefold(), [])
                        if len(base_matches) > 1:
                            raise SkinReplacementError(
                                f"Retargeted package path matches multiple base entries: {rewritten_path}"
                            )
                        if base_matches:
                            target_path = base_matches[0]
                        else:
                            roots = base_group_roots.get(group, set())
                            if not roots:
                                roots = set().union(*base_group_roots.values()) if base_group_roots else set()
                            if len(roots) > 1:
                                raise SkinReplacementError(
                                    f"Cannot safely add retargeted {group.upper()} sidecar {rewritten_path}: "
                                    "the base ZIP has multiple package roots."
                                )
                            root = next(iter(roots)) if roots else ""
                            target_path = (
                                PurePosixPath(root, target_relative).as_posix()
                                if root else target_relative
                            )
                        target_key = target_path.casefold()
                        if target_key in occupied_targets:
                            raise SkinReplacementError(
                                f"Retargeted package path collides with another replacement target: {target_path}"
                            )
                        occupied_targets.add(target_key)
                        global_path_mapping[target_path] = source_name
                        handled_sources.add(source_name.casefold())

                added_audio_mapping = {
                    target: source for target, source in audio_mapping.items()
                    if target.casefold() not in base_name_keys
                }
                added_target_keys = set()
                for target in [*added_bundle_mapping.keys(), *added_audio_mapping.keys()]:
                    key = target.casefold()
                    if key in base_name_keys or key in added_target_keys:
                        raise SkinReplacementError(
                            f"New dependency target collides with an existing ZIP path: {target}"
                        )
                    added_target_keys.add(key)

                # Bound the expanded output size before writing a potentially
                # larger merged package; avoid a valid pair of ZIPs producing
                # an oversized output archive.
                base_info_by_name = {name.casefold(): info for name, info in zip(normalized, base_infos)}
                estimated_output_bytes = sum(info.file_size for info in base_infos)
                for target, source in mapping.items():
                    donor_info = replacement_infos.get(source.casefold())
                    base_info = base_info_by_name.get(target.casefold())
                    if donor_info is None or base_info is None:
                        raise SkinReplacementError(f"Missing bundle metadata while sizing output: {target}")
                    estimated_output_bytes += donor_info.file_size - base_info.file_size
                for target, source in audio_mapping.items():
                    donor_info = replacement_infos.get(source.casefold())
                    base_info = base_info_by_name.get(target.casefold())
                    if donor_info is None:
                        raise SkinReplacementError(f"Missing donor BNK metadata while sizing output: {source}")
                    if base_info is not None:
                        estimated_output_bytes += donor_info.file_size - base_info.file_size
                for source in [*added_bundle_mapping.values(), *added_audio_mapping.values()]:
                    donor_info = replacement_infos.get(source.casefold())
                    if donor_info is None:
                        raise SkinReplacementError(f"Missing added dependency metadata: {source}")
                    estimated_output_bytes += donor_info.file_size
                for target, source in global_path_mapping.items():
                    donor_info = replacement_infos.get(source.casefold())
                    if donor_info is None:
                        raise SkinReplacementError(f"Missing retargeted package path metadata: {source}")
                    base_info = base_info_by_name.get(target.casefold())
                    estimated_output_bytes += donor_info.file_size - (base_info.file_size if base_info else 0)
                if estimated_output_bytes > MAX_ZIP_EXPANDED_BYTES:
                    raise SkinReplacementError(
                        "Merged output ZIP would exceed the safe 1 GiB expanded-size limit."
                    )

                written_output_names: set[str] = set()

                def reserve_output_name(name: str) -> str:
                    canonical = _canonical_game_output_path(name)
                    key = canonical.casefold()
                    if key in written_output_names:
                        raise SkinReplacementError(
                            f"Output folder-case normalization creates a path collision: {canonical}"
                        )
                    written_output_names.add(key)
                    return canonical

                with zipfile.ZipFile(temp, "w", allowZip64=True) as output:
                    for info, name in zip(base_infos, normalized):
                        replacement_name = mapping.get(name)
                        audio_source_name = audio_mapping.get(name)
                        source_archive = base
                        source_info = info
                        prepared_file = prepared.get(name.casefold())
                        if replacement_name is not None:
                            source_info = replacement_infos.get(replacement_name.casefold())
                            if source_info is None and prepared_file is None:
                                raise SkinReplacementError(
                                    f"Replacement bundle missing: {replacement_name}"
                                )
                            if prepared_file is None:
                                source_archive = replacement
                        elif audio_source_name is not None:
                            source_info = replacement_infos.get(audio_source_name.casefold())
                            if source_info is None:
                                raise SkinReplacementError(
                                    f"Replacement audio file missing: {audio_source_name}"
                                )
                            source_archive = replacement
                        else:
                            global_source_name = global_path_mapping.get(name)
                            if global_source_name is not None:
                                source_info = replacement_infos.get(global_source_name.casefold())
                                if source_info is None:
                                    raise SkinReplacementError(
                                        f"Retargeted package sidecar is missing: {global_source_name}"
                                    )
                                source_archive = replacement
                        output_info = copy.copy(source_info if source_info is not None else info)
                        output_info.filename = reserve_output_name(name)
                        with output.open(output_info, "w", force_zip64=True) as output_stream:
                            if prepared_file is not None:
                                with prepared_file.open("rb") as edited_stream:
                                    shutil.copyfileobj(edited_stream, output_stream, length=1024 * 1024)
                            else:
                                with source_archive.open(source_info, "r") as source_stream:
                                    shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

                    # Android-only dependency bundles retain their original
                    # Art/UI Android paths and bytes; these are referenced by the
                    # donor's replaced common bundles and must not be canonicalized.
                    for target, source in added_bundle_mapping.items():
                        source_info = replacement_infos.get(source.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Replacement dependency bundle missing: {source}")
                        output_info = copy.copy(source_info)
                        output_info.filename = reserve_output_name(target)
                        edited_dependency = prepared_added.get(target.casefold())
                        with output.open(output_info, "w", force_zip64=True) as output_stream:
                            if edited_dependency is not None:
                                with edited_dependency.open("rb") as source_stream:
                                    shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)
                            else:
                                with replacement.open(source_info, "r") as source_stream:
                                    shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

                    # Add donor sidecar paths that have no existing base entry.
                    for target, source in global_path_mapping.items():
                        if target.casefold() in base_name_keys:
                            continue
                        source_info = replacement_infos.get(source.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Retargeted package sidecar is missing: {source}")
                        output_info = copy.copy(source_info)
                        output_info.filename = reserve_output_name(target)
                        with replacement.open(source_info, "r") as source_stream:
                            with output.open(output_info, "w", force_zip64=True) as output_stream:
                                shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

                    # New donor BNKs are byte-preserved. Android mode keeps them
                    # under Audio/android; the existing iOS path is retained for
                    # already-converted iOS packages.
                    for target, source in added_audio_mapping.items():
                        source_info = replacement_infos.get(source.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Replacement audio file missing: {source}")
                        output_info = copy.copy(source_info)
                        output_info.filename = reserve_output_name(target)
                        with replacement.open(source_info, "r") as source_stream:
                            with output.open(output_info, "w", force_zip64=True) as output_stream:
                                shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

        with zipfile.ZipFile(temp) as check:
            bad = check.testzip()
            if bad:
                raise SkinReplacementError(f"Output ZIP CRC check failed: {bad}")
            output_names = {
                _safe_name(info.filename).casefold()
                for info in check.infolist() if not info.is_dir()
            }
            missing = [
                target for target in [*mapping.keys(), *added_bundle_mapping.keys(), *audio_mapping.keys(), *global_path_mapping.keys()]
                if target.casefold() not in output_names
            ]
            if missing:
                raise SkinReplacementError(
                    f"Output ZIP is missing replacement target(s): {', '.join(missing[:4])}"
                )
        os.replace(temp, output_path)
        restore_path = output_path.with_name(output_path.stem + "-Restore.zip")
        if restore_path.resolve() in {base_path.resolve(), replacement_path.resolve(), output_path.resolve()}:
            raise SkinReplacementError("Restore ZIP path collides with an input or replacement output.")
        shutil.copy2(base_path, restore_path)
        with zipfile.ZipFile(restore_path, "r") as restore_check:
            bad_restore = restore_check.testzip()
            if bad_restore:
                raise SkinReplacementError(f"Restore ZIP CRC check failed: {bad_restore}")
        final_skin_plan = build_skin_replacement_plan(
            base_package_names,
            donor_package_names,
            mapping,
            added_bundle_mapping,
            audio_mapping,
            internal_reports,
        )
        final_skin_plan["skinSlot"]["defaultTargetModelOnly"] = bool(
            planned_slot.get("defaultTargetModelOnly", False)
        )
        if final_skin_plan["skinSlot"]["defaultTargetModelOnly"]:
            final_skin_plan["skinSlot"]["defaultTargetModelKey"] = target_model_key

        # Build REIN-owned resource indexes from the selected package manifests.
        # The indexes are validation metadata; they are never inserted into the
        # game ZIP and do not alter the converter's original asset payloads.
        rein_resource_database = build_resource_database(
            [
                {"path": _safe_name(info.filename), "size": info.file_size, "crc32": info.CRC}
                for info in base_all_infos if not info.is_dir()
            ],
            [
                {"path": _safe_name(info.filename), "size": info.file_size, "crc32": info.CRC}
                for info in replacement_all_infos if not info.is_dir()
            ],
            platform=base_platform,
            catalog_rows=load_bundled_catalog_rows(),
        )
        rein_resource_validation = validate_resource_database(
            rein_resource_database, final_skin_plan
        )
        rein_resource_summary = resource_database_summary(
            rein_resource_database, rein_resource_validation
        )
        final_skin_plan["resourceDatabase"] = rein_resource_summary

        counts = {"art": 0, "ui": 0}
        if include_audio:
            counts["audio"] = 0
        for target in mapping:
            counts[_group(target)] += 1
        for target in added_bundle_mapping:
            counts[_group(target)] += 1
        for target in audio_mapping:
            counts["audio"] += 1
        # Release temporary ZIP allocations before the caller starts the
        # iOS conversion stage in the same embedded Python process.
        try:
            import gc
            gc.collect()
        except Exception:
            pass
        return {
            "ok": True,
            "output": str(output_path),
            "restoreOutput": str(restore_path),
            "replacedBundles": len(mapping),
            "addedBundleCount": len(added_bundle_mapping),
            "replacedAudioFiles": len(audio_mapping),
            "addedAudioFiles": len(added_audio_mapping),
            "replacementMode": (
                "unity-internal-retarget"
                if any(bool(item.get("inspected")) for item in internal_reports)
                else "path-map-only"
            ),
            "bundlePayloadModified": any(bool(item.get("retargeted")) for item in internal_reports),
            "bundlePayloadInspected": any(bool(item.get("inspected")) for item in internal_reports),
            "internalRetargetedBundleCount": sum(bool(item.get("retargeted")) for item in internal_reports),
            "internalInspectedBundleCount": sum(bool(item.get("inspected")) for item in internal_reports),
            "uninspectedUnityBundleCount": len(uninspected_unity_bundles),
            "uninspectedUnityBundles": uninspected_unity_bundles,
            "internalAliasPairs": [{"from": source, "to": target} for source, target in skin_alias_pairs],
            "renamedDependencyCount": sum(
                target.casefold() != source.casefold()
                for target, source in added_bundle_mapping.items()
            ),
            "renamedAudioPathCount": len(retargeted_audio_paths),
            "renamedPackagePathCount": len(global_path_mapping),
            "packagePathMapping": [
                {"base": target, "replacement": source, "bytePreserved": True}
                for target, source in sorted(global_path_mapping.items())
            ],
            "retargetedAudioPaths": retargeted_audio_paths,
            "detectedHeroFamilies": {
                "base": sorted(base_hero_families),
                "replacement": sorted(replacement_hero_families),
            },
            "heroFamilyAlias": (
                {
                    "from": next(iter(replacement_hero_families)),
                    "to": next(iter(base_hero_families)),
                }
                if cross_hero_family_alias else None
            ),
            "counts": counts,
            "skinReplacementPlan": final_skin_plan,
            "skinResourceDatabase": rein_resource_summary,
            "mapping": [
                {
                    "base": target,
                    "replacement": source,
                    "renamed": target.casefold() != source.casefold(),
                    "uabeRetargeted": False,
                    "internalRetargeted": target.casefold() in retargeted_targets,
                    "matchReason": mapping_reasons.get(target, "mapped"),
                }
                for target, source in sorted(mapping.items())
            ],
            "addedBundleMapping": [
                {
                    "base": target,
                    "replacement": source,
                    "bytePreserved": target.casefold() not in retargeted_targets,
                    "renamed": target.casefold() != source.casefold(),
                    "uabeRetargeted": False,
                    "internalRetargeted": target.casefold() in retargeted_targets,
                }
                for target, source in sorted(added_bundle_mapping.items())
            ],
            "retargetedDependencyCount": sum(bool(item.get("retargeted")) for item in internal_reports if item.get("addedDependency")),
            "unscannedDependencyCount": len(unscanned_dependencies),
            "unscannedDependencies": unscanned_dependencies,
            "audioMapping": [
                {
                    "base": target,
                    "replacement": source,
                    "bytePreserved": True,
                    "added": target in added_audio_mapping,
                }
                for target, source in sorted(audio_mapping.items())
            ],
            "internalEdits": internal_reports,
        }
    finally:
        temp.unlink(missing_ok=True)


def merge_skin_packages_json(base_zip: str, replacement_zip: str, output_zip: str,
                             include_art: bool = True, include_ui: bool = True,
                             include_audio: bool = False) -> str:
    """Serialize both success and failure so the iOS caller never sees an uncaught Python error."""
    try:
        result = merge_skin_packages(
            base_zip, replacement_zip, output_zip,
            include_art, include_ui, include_audio
        )
        return json.dumps(result)
    except Exception as exc:
        return json.dumps({
            "ok": False,
            "error": f"{type(exc).__name__}: {exc}",
        })
