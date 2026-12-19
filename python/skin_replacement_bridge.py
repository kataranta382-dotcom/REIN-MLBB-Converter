from __future__ import annotations

"""Verde-style MLBB skin-slot replacement and conservative ZIP overlay.

UnityPy is used only to read and write serialized Unity objects. The replacement
flow maps the donor model/effect identity onto the owned target slot, repairs
AssetBundle container roots and external references, preserves rig identities,
and audits wrapper/split dependencies before accepting the output ZIP.
Audio and non-selected files remain unchanged; ambiguous mappings fail closed.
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
except ImportError:
    from verde_style_skin_planner import (
        build_skin_replacement_plan,
        collect_split_reference_tokens,
        is_split_path as _is_split_asset_path,
        is_wrapper_path as _is_wrapper_asset_path,
        model_identity as _skin_model_identity,
        rewrite_legacy_effect_name,
    )


class SkinReplacementError(RuntimeError):
    pass


MAX_ZIP_ENTRIES = 2000
MAX_ZIP_EXPANDED_BYTES = 1024 * 1024 * 1024
MAX_SINGLE_ENTRY_BYTES = MAX_ZIP_EXPANDED_BYTES
MAX_UNITY_BUNDLE_BYTES = 128 * 1024 * 1024
MAX_UNITY_TOTAL_BYTES = 512 * 1024 * 1024
MAX_UNITY_OBJECTS = 250_000


def _append_skin_diagnostics(output_path: str | Path, messages: list[str]) -> None:
    """Append durable Skin Replacement checkpoints beside the generated ZIP."""
    from datetime import datetime
    import os

    try:
        log_path = Path(output_path).parent / "conversion_diagnostics.log"
        log_path.parent.mkdir(parents=True, exist_ok=True)
        with log_path.open("a", encoding="utf-8") as stream:
            for message in messages:
                stream.write(
                    f"{datetime.now().isoformat(timespec='seconds')} SKIN_REPLACEMENT: {message}\n"
                )
            stream.flush()
            os.fsync(stream.fileno())
    except Exception:
        # Logging must never turn a valid replacement into a failure.
        pass


def _validate_unityfs_declared_size(path: Path) -> None:
    """Reject truncated UnityFS headers before passing a donor bundle to UnityPy."""
    import struct

    actual_size = path.stat().st_size
    with path.open("rb") as stream:
        signature = stream.read(8)
        if signature != b"UnityFS\x00":
            return

        def read_exact(count: int, field: str) -> bytes:
            value = stream.read(count)
            if len(value) != count:
                raise SkinReplacementError(
                    f"Truncated UnityFS bundle '{path.name}': incomplete {field} in the header."
                )
            return value

        def read_cstring(field: str) -> bool:
            for _ in range(4096):
                byte = stream.read(1)
                if not byte:
                    # Legacy companion payloads may begin with the UnityFS
                    # marker without containing a standalone UnityFS header.
                    # Leave those to UnityPy; only validate complete headers.
                    return False
                if byte == b"\x00":
                    return True
            raise SkinReplacementError(
                f"Invalid UnityFS bundle '{path.name}': {field} exceeds 4096 bytes."
            )

        version_bytes = stream.read(4)
        if len(version_bytes) != 4:
            return
        version = struct.unpack(">I", version_bytes)[0]
        if not read_cstring("Unity player version"):
            return
        if not read_cstring("Unity engine revision"):
            return
        size_width = 8 if version >= 6 else 4
        declared_size = int.from_bytes(
            read_exact(size_width, "declared bundle size"), "big"
        )
        if declared_size and declared_size > actual_size:
            raise SkinReplacementError(
                f"Truncated UnityFS bundle '{path.name}': "
                f"header declares {declared_size} bytes, but file contains only {actual_size} bytes."
            )


def _safe_name(name: str) -> str:
    normalized = name.replace("\\", "/")
    path = PurePosixPath(normalized)
    if (not normalized or path.is_absolute()
        or any(part in ("", ".", "..") for part in path.parts)
        or (path.parts and path.parts[0].endswith(":"))):
        raise SkinReplacementError(f"Unsafe ZIP path: {name}")
    return path.as_posix()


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


def _skin_alias_family(source_stem: str) -> str | None:
    """Extract the hero token used to scope skin-slot aliases across bundles."""
    stem = PurePosixPath(source_stem).stem
    hero = re.match(r"^hero_(?P<hero>.+?)_skin(?:\d+)?(?:_|$)", stem, re.IGNORECASE)
    if hero:
        return hero.group("hero").casefold()
    effect = re.match(r"^next_(?P<hero>[A-Za-z0-9]+)_.+?_skin\d+(?:_|$)", stem, re.IGNORECASE)
    if effect:
        return effect.group("hero").casefold()
    return None


def _skin_hero_families(bundle_names: list[str]) -> set[str]:
    """Collect hero identities from numbered and default hero/effect bundle names."""
    families: set[str] = set()
    for name in bundle_names:
        family = _skin_alias_family(PurePosixPath(name).stem)
        if family:
            families.add(family)
    return families


def _catalog_hero_key(value: str) -> str:
    return re.sub(r"[^a-z0-9]", "", value.casefold())


def _load_donor_catalog_identity(
    metadata_path: str | None,
    base_names: list[str],
    donor_names: list[str],
) -> dict | None:
    """Read Skin Browser metadata and bind its Hero ID/Skin ID to ZIP identity."""
    if not metadata_path:
        return None

    path = Path(metadata_path)
    if not path.is_file():
        raise SkinReplacementError(
            "Skin Browser metadata sidecar is missing. Re-download the donor from Skin Browser."
        )
    if path.stat().st_size <= 0 or path.stat().st_size > 64 * 1024:
        raise SkinReplacementError("Skin Browser metadata sidecar is empty or exceeds the 64 KiB safety limit.")

    try:
        with path.open("r", encoding="utf-8") as stream:
            raw = json.load(stream)
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise SkinReplacementError(f"Cannot read Skin Browser metadata: {exc}") from exc

    if not isinstance(raw, dict):
        raise SkinReplacementError("Skin Browser metadata must be a JSON object.")

    hero = raw.get("hero")
    skin = raw.get("skin")
    skin_id = raw.get("skin_id")
    hero_id = raw.get("hero_id")
    script_id = raw.get("script_id")
    if not isinstance(hero, str) or not hero.strip():
        raise SkinReplacementError("Skin Browser metadata is missing the donor hero name.")
    if not isinstance(skin, str) or not skin.strip():
        raise SkinReplacementError("Skin Browser metadata is missing the donor skin name.")
    if isinstance(skin_id, bool) or not isinstance(skin_id, (str, int)) or not str(skin_id).strip():
        raise SkinReplacementError("Skin Browser metadata is missing a valid donor Skin ID.")
    if isinstance(hero_id, bool) or not isinstance(hero_id, int) or hero_id <= 0:
        raise SkinReplacementError("Skin Browser metadata is missing a valid donor Hero ID.")
    if isinstance(script_id, bool) or not isinstance(script_id, int) or script_id <= 0:
        raise SkinReplacementError("Skin Browser metadata is missing a valid Browser Script ID.")

    hero_key = _catalog_hero_key(hero)
    donor_families = _skin_hero_families(donor_names)
    base_families = _skin_hero_families(base_names)
    donor_matches = {family for family in donor_families if _catalog_hero_key(family) == hero_key}
    base_matches = {family for family in base_families if _catalog_hero_key(family) == hero_key}

    if donor_families and not donor_matches:
        raise SkinReplacementError(
            f"Skin Browser metadata says '{hero}' (Hero ID {hero_id}), "
            f"but the donor ZIP contains different hero assets: {', '.join(sorted(donor_families))}. "
            "No replacement was performed."
        )
    if base_families and not base_matches:
        raise SkinReplacementError(
            f"Skin Browser donor is '{hero}' (Hero ID {hero_id}), "
            f"but the selected target ZIP does not contain that hero: {', '.join(sorted(base_families))}. "
            "Pumili ng target ZIP para sa parehong hero."
        )
    if not donor_matches or not base_matches:
        raise SkinReplacementError(
            "Cannot bind Skin Browser Hero ID to both ZIPs because their hero model filenames are not identifiable. "
            "No automatic ID mapping was applied."
        )

    return {
        "hero": hero.strip(),
        "heroKey": hero_key,
        "heroID": hero_id,
        "skin": skin.strip(),
        "skinID": str(skin_id).strip(),
        "scriptID": script_id,
        "archiveName": str(raw.get("archive_name") or ""),
        "repository": str(raw.get("repository") or ""),
        "source": "REIN Skin Browser",
    }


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


def _retarget_skin_variant_text(value: str, source_stem: str, target_stem: str,
                                digits: str | None) -> tuple[str, int]:
    """Rewrite the donor bundle identity and same-skin asset/effect identifiers."""
    result = value
    changes = 0
    result, count = re.subn(
        re.escape(source_stem), lambda _match: target_stem,
        result, flags=re.IGNORECASE,
    )
    changes += count
    result, legacy_effect_changes = rewrite_legacy_effect_name(result, target_stem)
    changes += legacy_effect_changes

    # Some Android bundles use a numbered hero-show IP slot instead of a
    # _skinNN token. Retarget that slot to the base package's corresponding
    # IP slot (for example donor ip08 -> target ip04).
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

    if not digits:
        return result, changes

    target_digits = _skin_digits(target_stem)
    if target_digits:
        # When both packages have numbered slots, preserve the target slot
        # number rather than stripping it to a generic skin bundle name.
        if _matches_skin_alias_reference(result, source_stem, digits):
            result, count = re.subn(
                rf"_skin{re.escape(digits)}(?=_|/|\\|\.|$)",
                lambda _match: f"_skin{target_digits}",
                result,
                flags=re.IGNORECASE,
            )
            changes += count
        return result, changes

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
            for source, _target, _digits in aliases:
                if type_name == "GameObject" and text.casefold() == source.casefold():
                    return _retarget_all_aliases(text)
            if text.casefold().startswith(("next_", "heroshow_")):
                return _retarget_all_aliases(text)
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
    if not aliases:
        shutil.copyfile(source_path, output_path)
        return {
            "changedStrings": 0,
            "changedObjects": 0,
            "retargeted": False,
            "splitReferences": [],
            "splitReferencesScanned": False,
        }

    with source_path.open("rb") as stream:
        header = stream.read(8)
    if not header.startswith(b"UnityFS"):
        raise SkinReplacementError(
            f"Cannot safely retarget references in '{source_path.name}': not a readable "
            "UnityFS bundle; opaque .unity3d companions cannot be inspected."
        )

    _validate_unityfs_declared_size(source_path)
    try:
        import gc
        gc.collect()
        import UnityPy
        env = UnityPy.load(str(source_path))
        objects = env.objects
        try:
            object_count = len(objects)
        except Exception:
            object_count = 0
        if object_count > MAX_UNITY_OBJECTS:
            raise SkinReplacementError(
                f"Cannot safely retarget '{source_path.name}': Unity bundle contains "
                f"{object_count:,} serialized objects, above the {MAX_UNITY_OBJECTS:,}-object safety limit."
            )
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

        if changed_strings == 0 and changed_external_paths == 0:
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
        del rebuilt, roots, objects, env
        try:
            import gc
            gc.collect()
        except Exception:
            pass

        def validate_rebuilt_bundle(path: Path) -> tuple[int, int, dict, list[str]]:
            _validate_unityfs_declared_size(path)
            gc.collect()
            check_env = UnityPy.load(str(path))
            if len(check_env.objects) > MAX_UNITY_OBJECTS:
                raise SkinReplacementError(
                    f"Rebuilt bundle '{path.name}' exceeds the {MAX_UNITY_OBJECTS:,}-object read-back safety limit."
                )
            remaining_references = 0
            readable_objects = 0
            audit_totals = {"local": 0, "external": 0, "null": 0}
            invalid = []
            check_rig_gameobjects = _collect_rig_gameobject_path_ids(check_env.objects)
            remaining_container_roots = _align_assetbundle_container_root_names(
                check_env.objects, check_rig_gameobjects, apply=False
            )
            checked_asset_files: set[int] = set()
            remaining_external_references = 0
            for check_obj in check_env.objects:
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
    _validate_unityfs_declared_size(source_path)
    try:
        import gc
        gc.collect()
        import UnityPy
        env = UnityPy.load(str(source_path))
        objects = env.objects
        if len(objects) > MAX_UNITY_OBJECTS:
            raise SkinReplacementError(
                f"Cannot inspect wrapper '{source_path.name}': object count exceeds "
                f"the {MAX_UNITY_OBJECTS:,}-object safety limit."
            )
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
        result = sorted(references, key=str.casefold)
        del objects, env
        try:
            import gc
            gc.collect()
        except Exception:
            pass
        return result
    except SkinReplacementError:
        raise
    except Exception as exc:
        raise SkinReplacementError(
            f"Wrapper split scan failed for '{source_path.name}': {type(exc).__name__}: {exc}"
        ) from exc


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
            # Exact path/name matches are streamed directly from donor ZIP to
            # output and never loaded by UnityPy. Apply the stricter UnityPy
            # memory cap only inside _retarget_unity_bundle() for bundles whose
            # numbered-skin identifiers actually need serialized editing.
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
        _validate_unityfs_declared_size(bundle_path)
        try:
            import gc
            gc.collect()
            import UnityPy
            env = UnityPy.load(str(bundle_path))
            objects = env.objects
            if len(objects) > MAX_UNITY_OBJECTS:
                raise SkinReplacementError(
                    f"AssetBundle.m_Container scan for '{info.filename}' exceeds "
                    f"the {MAX_UNITY_OBJECTS:,}-object safety limit."
                )
            hero_keys: set[str] = set()
            for obj in objects:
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
            del objects, env
            gc.collect()
            return hero_keys
        except Exception as exc:
            raise SkinReplacementError(
                f"Cannot inspect AssetBundle.m_Container in '{info.filename}': "
                f"{type(exc).__name__}: {exc}"
            ) from exc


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
    """Move a donor-only skin dependency filename to the selected target slot.

    Keep its Android namespace and exact directory casing; only retarget a
    recognized hero/effect skin token in the final bundle stem.
    """
    safe = _safe_name(path)
    item = PurePosixPath(safe)
    stem = item.stem
    updated = stem
    changed = 0
    for source, target in alias_pairs:
        updated, count = _retarget_skin_variant_text(
            updated, source, target, _skin_digits(source)
        )
        changed += count
    if updated == stem:
        return safe, 0
    return PurePosixPath(item.parent, updated + item.suffix).as_posix(), changed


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
                        include_audio: bool = False,
                        catalog_metadata_path: str | None = None) -> dict:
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
    _append_skin_diagnostics(
        output_path,
        [f"Started replacement. Base={base_path.name}; donor={replacement_path.name}."],
    )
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
            base_preflight = _preflight_replacement_archive(base, "Base", base_all_infos)
            replacement_preflight = _preflight_replacement_archive(replacement, "Replacement", replacement_all_infos)
            _append_skin_diagnostics(
                output_path,
                [
                    "ZIP preflight passed: "
                    f"base={base_preflight['entries']} entries/{base_preflight['expandedBytes']} bytes; "
                    f"donor={replacement_preflight['entries']} entries/{replacement_preflight['expandedBytes']} bytes."
                ],
            )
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
            catalog_identity = (
                _load_donor_catalog_identity(catalog_metadata_path, base_names, replacement_names)
                if include_art else None
            )
            if (
                base_hero_families
                and replacement_hero_families
                and not (base_hero_families & replacement_hero_families)
            ):
                raise SkinReplacementError(
                    "The base and replacement ZIPs identify different heroes "
                    f"(base: {', '.join(sorted(base_hero_families))}; "
                    f"replacement: {', '.join(sorted(replacement_hero_families))}). "
                    "No files were replaced."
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

            donor_ui_names = [
                name for name in replacement_names
                if _group(name) == "ui"
                or PurePosixPath(name).stem.casefold().startswith("atlas_skilliconadd")
            ]
            donor_effect_names = [
                name for name in replacement_names
                if PurePosixPath(name).stem.casefold().startswith("next_")
            ]
            validation_warnings: list[str] = []
            if include_ui and not donor_ui_names:
                validation_warnings.append(
                    "Optional UI icon/portrait bundles were not supplied; the base package UI files were preserved."
                )
            if include_audio and not replacement_audio_names:
                validation_warnings.append(
                    "Optional Audio BNK files were not supplied; the base package audio files were preserved."
                )
            if include_art and replacement_hero_families and not donor_effect_names:
                validation_warnings.append(
                    "No donor next_<hero> effect bundles were detected; existing target effect bundles were preserved."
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

            if android_mode:
                base_info_by_key_for_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in base_all_infos if not info.is_dir()
                }
                replacement_info_by_key_for_ui = {
                    _safe_name(info.filename).casefold(): info
                    for info in replacement_all_infos if not info.is_dir()
                }
                base_ui_container_index: dict[str, list[str]] | None = None
                base_ui_container_scan_bytes = 0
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
                for name in base_names:
                    relative_key = _android_relative_asset_key(name)
                    if relative_key:
                        base_relative_index.setdefault(relative_key, []).append(name)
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

                    # UI hero icons may be stored in bundles whose names encode
                    # the skin ID (Hero107910_add). Use the common hero prefab
                    # path in AssetBundle.m_Container as a semantic fallback.
                    if not candidates and _group(source) == "ui":
                        source_info = replacement_info_by_key_for_ui.get(source.casefold())
                        donor_hero_keys = (
                            _zip_assetbundle_container_hero_keys(replacement, source_info)
                            if source_info is not None else set()
                        )
                        if donor_hero_keys:
                            if base_ui_container_index is None:
                                base_ui_container_index = {}
                                for base_ui_name in base_names:
                                    if _group(base_ui_name) != "ui":
                                        continue
                                    base_info = base_info_by_key_for_ui.get(base_ui_name.casefold())
                                    if base_info is None:
                                        continue
                                    base_ui_container_scan_bytes += base_info.file_size
                                    if base_ui_container_scan_bytes > MAX_UNITY_TOTAL_BYTES:
                                        raise SkinReplacementError(
                                            "Android UI AssetBundle.m_Container indexing exceeds "
                                            "the safe 512 MiB scan limit."
                                        )
                                    for hero_key in _zip_assetbundle_container_hero_keys(base, base_info):
                                        base_ui_container_index.setdefault(hero_key, []).append(base_ui_name)
                            semantic_candidates = sorted({
                                name
                                for hero_key in donor_hero_keys
                                for name in base_ui_container_index.get(hero_key, [])
                            }, key=str.casefold)
                            if len(semantic_candidates) > 1:
                                raise SkinReplacementError(
                                    f"Cannot safely map UI bundle {source}: "
                                    "AssetBundle.m_Container hero identity matches multiple base icon bundles."
                                )
                            if len(semantic_candidates) == 1:
                                candidates = semantic_candidates
                                needs_retarget = (
                                    PurePosixPath(source).stem.casefold()
                                    != PurePosixPath(candidates[0]).stem.casefold()
                                )
                                match_reason = "assetbundle-container-heroskin-prefab"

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
                for base_name in base_names:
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
                base_ios_ui_container_index: dict[str, list[str]] | None = None
                base_ios_ui_container_scan_bytes = 0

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
                        if _group(source) == "ui":
                            # Native iOS portrait bundles can encode skin IDs in
                            # their filenames. Resolve them through the stable
                            # hero prefab path inside AssetBundle.m_Container,
                            # exactly as the Android package path does. Require
                            # one unique base icon bundle; never guess on ties.
                            source_info = replacement_info_by_key_for_ios_ui.get(source.casefold())
                            donor_hero_keys = (
                                _zip_assetbundle_container_hero_keys(replacement, source_info)
                                if source_info is not None else set()
                            )
                            if donor_hero_keys:
                                if base_ios_ui_container_index is None:
                                    base_ios_ui_container_index = {}
                                    for base_ui_name in base_names:
                                        if _group(base_ui_name) != "ui":
                                            continue
                                        base_info = base_info_by_key_for_ios_ui.get(base_ui_name.casefold())
                                        if base_info is None:
                                            continue
                                        base_ios_ui_container_scan_bytes += base_info.file_size
                                        if base_ios_ui_container_scan_bytes > MAX_UNITY_TOTAL_BYTES:
                                            raise SkinReplacementError(
                                                "iOS UI AssetBundle.m_Container indexing exceeds "
                                                "the safe 512 MiB scan limit."
                                            )
                                        for hero_key in _zip_assetbundle_container_hero_keys(base, base_info):
                                            base_ios_ui_container_index.setdefault(hero_key, []).append(base_ui_name)
                                semantic_candidates = sorted({
                                    name
                                    for hero_key in donor_hero_keys
                                    for name in base_ios_ui_container_index.get(hero_key, [])
                                }, key=str.casefold)
                                if len(semantic_candidates) > 1:
                                    raise SkinReplacementError(
                                        f"Cannot safely map iOS UI bundle {source}: "
                                        "AssetBundle.m_Container hero identity matches multiple base portrait bundles."
                                    )
                                if len(semantic_candidates) == 1:
                                    target = semantic_candidates[0]
                                    needs_retarget = (
                                        PurePosixPath(source).stem.casefold()
                                        != PurePosixPath(target).stem.casefold()
                                    )
                                    mapping_reason = "assetbundle-container-heroskin-prefab"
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

            required_model_bundle_count = 0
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
                    if (
                        (target_identity := _skin_model_identity(PurePosixPath(target).name))
                        is not None
                    )
                    and (
                        (source_identity := _skin_model_identity(PurePosixPath(source).name))
                        is not None
                    )
                    and target_identity[0] == source_identity[0]
                ]
                required_model_bundle_count = len(mapped_hero_models)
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
                catalog_identity=catalog_identity,
            )
            planned_slot = initial_skin_plan.get("skinSlot", {})
            target_model_key = planned_slot.get("targetModelKey")
            if (
                include_art
                and not android_mode
                and planned_slot.get("targetIsDefault")
                and isinstance(target_model_key, str)
            ):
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

            with tempfile.TemporaryDirectory(prefix="rein-verde-retarget-") as work:
                prepared: dict[str, Path] = {}
                internal_reports = []
                retargeted_targets: set[str] = set()
                skin_alias_pairs = _android_alias_pairs(mapping)
                android_alias_pairs = skin_alias_pairs if android_mode else []
                retargeted_dependency_keys: set[str] = set()
                # Retarget donor-only split/dependency bundle paths as well as
                # serialized CAB/effect references. Otherwise a target slot may
                # request skin04 while the added ZIP entry still carries skin06.
                if skin_alias_pairs and added_bundle_mapping:
                    remapped_dependencies: dict[str, str] = {}
                    dependency_sources: dict[str, str] = {}
                    mapping_target_keys = {name.casefold() for name in mapping}
                    for old_target, source in added_bundle_mapping.items():
                        new_target, _path_changes = _retarget_android_dependency_path(
                            old_target, skin_alias_pairs
                        )
                        new_key = new_target.casefold()
                        if new_target != old_target:
                            retargeted_dependency_keys.add(new_key)
                        if new_key in mapping_target_keys:
                            raise SkinReplacementError(
                                f"Retargeted donor dependency collides with a mapped skin bundle: {new_target}."
                            )
                        if new_key in dependency_sources:
                            raise SkinReplacementError(
                                f"Two donor dependencies map to the same target path: {new_target}."
                            )
                        if new_key in base_archive_path_keys:
                            raise SkinReplacementError(
                                f"Retargeted donor dependency collides with an existing base ZIP entry: {new_target}."
                            )
                        dependency_sources[new_key] = source
                        remapped_dependencies[new_target] = source
                    added_bundle_mapping = remapped_dependencies
                prepared_added: dict[str, Path] = {}
                unscanned_dependencies: list[dict[str, str]] = []
                if skin_alias_pairs:
                    scan_sources = list(dict.fromkeys([
                        *mapping.values(),
                        *added_bundle_mapping.values(),
                    ]))
                    scan_bytes = sum(
                        replacement_infos[source.casefold()].file_size
                        for source in scan_sources
                        if source.casefold() in replacement_infos
                    )
                    if scan_bytes > MAX_UNITY_TOTAL_BYTES:
                        raise SkinReplacementError(
                            "Cross-bundle reference scan (including new donor dependencies) "
                            "exceeds the safe 512 MiB total Unity bundle processing limit."
                        )

                for index, (target, source) in enumerate(mapping.items()):
                    scan_cross_bundle_references = bool(skin_alias_pairs)
                    if not retargeted[target] and not scan_cross_bundle_references:
                        continue
                    source_info = replacement_infos.get(source.casefold())
                    if source_info is None:
                        raise SkinReplacementError(f"Replacement bundle missing: {source}")
                    source_file = Path(work) / f"source_{index}.unity3d"
                    output_file = Path(work) / f"edited_{index}.unity3d"
                    with replacement.open(source_info, "r") as incoming, source_file.open("wb") as outgoing:
                        shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
                    _append_skin_diagnostics(
                        output_path,
                        [f"UnityPy edit starting: {source} ({source_info.file_size} bytes)."],
                    )
                    report = _retarget_unity_bundle(
                        source_file,
                        output_file,
                        PurePosixPath(source).stem,
                        PurePosixPath(target).stem,
                        alias_pairs=skin_alias_pairs if scan_cross_bundle_references else None,
                        allow_no_changes=scan_cross_bundle_references,
                    )
                    _append_skin_diagnostics(
                        output_path,
                        [f"UnityPy edit completed: {source}; changed={bool(report.get('retargeted'))}."],
                    )
                    if report.get("retargeted"):
                        prepared[target.casefold()] = output_file
                        retargeted_targets.add(target.casefold())
                        internal_reports.append(
                            {"base": target, "replacement": source, **report}
                        )

                # New donor-only Android bundles are dependencies of the mapped
                # skin/effect bundles. They must receive the same hero-specific
                # reference retargeting; previously they were copied byte-for-byte,
                # leaving next_<hero>_*_skinNN identifiers pointed at the donor slot.
                if skin_alias_pairs:
                    dependency_index = 0
                    for target, source in added_bundle_mapping.items():
                        source_info = replacement_infos.get(source.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Replacement dependency missing: {source}")
                        if source_info.file_size > MAX_UNITY_BUNDLE_BYTES:
                            if target.casefold() in retargeted_dependency_keys:
                                raise SkinReplacementError(
                                    f"Cannot safely move dependency '{source}' to '{target}': "
                                    "it exceeds the 128 MiB inspection limit, so internal "
                                    "CAB/object references cannot be verified."
                                )
                            unscanned_dependencies.append({
                                "bundle": source,
                                "reason": "exceeds the 128 MiB UnityPy edit limit; path unchanged",
                            })
                            continue
                        source_file = Path(work) / f"dependency_source_{dependency_index}.unity3d"
                        output_file = Path(work) / f"dependency_edited_{dependency_index}.unity3d"
                        dependency_index += 1
                        with replacement.open(source_info, "r") as incoming, source_file.open("wb") as outgoing:
                            shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
                        with source_file.open("rb") as stream:
                            is_unityfs = stream.read(8).startswith(b"UnityFS")
                        if not is_unityfs:
                            if target.casefold() in retargeted_dependency_keys:
                                raise SkinReplacementError(
                                    f"Cannot safely move dependency '{source}' to '{target}': "
                                    "it is not a readable UnityFS bundle, so internal "
                                    "CAB/object references cannot be retargeted."
                                )
                            unscanned_dependencies.append({
                                "bundle": source,
                                "reason": "opaque companion is not a readable UnityFS bundle; path unchanged",
                            })
                            continue
                        report = _retarget_unity_bundle(
                            source_file,
                            output_file,
                            PurePosixPath(source).stem,
                            PurePosixPath(target).stem,
                            alias_pairs=skin_alias_pairs,
                            allow_no_changes=True,
                        )
                        if report.get("retargeted"):
                            prepared_added[target.casefold()] = output_file
                        internal_reports.append({
                            "base": target,
                            "replacement": source,
                            "dependencyBundle": True,
                            **report,
                        })

                # Wrapper/split planning is independent from filename matching.
                # Scan only donor bundles that were actually selected/mapped, with
                # a bounded aggregate budget and the same PPtr safety audit.
                wrapper_sources = (
                    list(dict.fromkeys([
                        *mapping.values(),
                        *added_bundle_mapping.values(),
                    ]))
                    if skin_alias_pairs else []
                )
                wrapper_sources = [
                    source for source in wrapper_sources
                    if _is_wrapper_asset_path(source)
                ]
                wrapper_scan_bytes = sum(
                    replacement_infos[source.casefold()].file_size
                    for source in wrapper_sources
                    if source.casefold() in replacement_infos
                )
                if wrapper_scan_bytes > MAX_UNITY_TOTAL_BYTES:
                    raise SkinReplacementError(
                        "Wrapper/split reference scan exceeds the safe 512 MiB aggregate limit."
                    )
                scanned_wrappers = {
                    report.get("replacement")
                    for report in internal_reports
                    if report.get("splitReferencesScanned") is True
                }
                for wrapper_index, source in enumerate(wrapper_sources):
                    if source in scanned_wrappers:
                        continue
                    source_info = replacement_infos.get(source.casefold())
                    if source_info is None:
                        raise SkinReplacementError(f"Replacement wrapper missing: {source}")
                    wrapper_file = Path(work) / f"wrapper_scan_{wrapper_index}.unity3d"
                    with replacement.open(source_info, "r") as incoming, wrapper_file.open("wb") as outgoing:
                        shutil.copyfileobj(incoming, outgoing, length=1024 * 1024)
                    split_references = _scan_unity_split_references(wrapper_file)
                    internal_reports.append({
                        "base": next((target for target, donor in mapping.items() if donor == source), source),
                        "replacement": source,
                        "wrapperBundle": True,
                        "retargeted": False,
                        "splitReferences": split_references,
                        "splitReferencesScanned": True,
                    })

                base_name_keys = {name.casefold() for name in normalized}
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
                if estimated_output_bytes > MAX_ZIP_EXPANDED_BYTES:
                    raise SkinReplacementError(
                        "Merged output ZIP would exceed the safe 1 GiB expanded-size limit."
                    )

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
                        output_info = copy.copy(source_info if source_info is not None else info)
                        output_info.filename = name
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
                        output_info.filename = target
                        edited_dependency = prepared_added.get(target.casefold())
                        with output.open(output_info, "w", force_zip64=True) as output_stream:
                            if edited_dependency is not None:
                                with edited_dependency.open("rb") as source_stream:
                                    shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)
                            else:
                                with replacement.open(source_info, "r") as source_stream:
                                    shutil.copyfileobj(source_stream, output_stream, length=1024 * 1024)

                    # New donor BNKs are byte-preserved. Android mode keeps them
                    # under Audio/android; the existing iOS path is retained for
                    # already-converted iOS packages.
                    for target, source in added_audio_mapping.items():
                        source_info = replacement_infos.get(source.casefold())
                        if source_info is None:
                            raise SkinReplacementError(f"Replacement audio file missing: {source}")
                        output_info = copy.copy(source_info)
                        output_info.filename = target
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
                target for target in [*mapping.keys(), *added_bundle_mapping.keys(), *audio_mapping.keys()]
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
            catalog_identity=catalog_identity,
        )
        unresolved_split_count = len(
            final_skin_plan.get("wrapperSplit", {}).get("unresolvedReferences", [])
        )
        if unresolved_split_count:
            validation_warnings.append(
                f"{unresolved_split_count} wrapper split reference(s) were unresolved; base/game-owned dependencies were left unchanged."
            )
        if unscanned_dependencies:
            validation_warnings.append(
                f"{len(unscanned_dependencies)} oversized or opaque dependency bundle(s) were preserved without editing."
            )
        completeness = {
            "status": "passed_with_warnings" if validation_warnings else "passed",
            "requiredModelBundles": required_model_bundle_count,
            "optionalUiBundles": len(donor_ui_names),
            "optionalEffectBundles": len(donor_effect_names),
            "optionalAudioBNKs": len(replacement_audio_names),
        }
        _append_skin_diagnostics(
            output_path,
            [
                f"Replacement validation {completeness['status']}: "
                f"requiredModels={required_model_bundle_count}; optionalUI={len(donor_ui_names)}; "
                f"optionalEffects={len(donor_effect_names)}; optionalAudioBNK={len(replacement_audio_names)}.",
                *[f"WARNING: {warning}" for warning in validation_warnings],
                "Replacement ZIP CRC verified; original base package restore copy verified.",
            ],
        )
        final_skin_plan["skinSlot"]["defaultTargetModelOnly"] = bool(
            planned_slot.get("defaultTargetModelOnly", False)
        )
        if final_skin_plan["skinSlot"]["defaultTargetModelOnly"]:
            final_skin_plan["skinSlot"]["defaultTargetModelKey"] = target_model_key
        counts = {"art": 0, "ui": 0}
        if include_audio:
            counts["audio"] = 0
        for target in mapping:
            counts[_group(target)] += 1
        for target in added_bundle_mapping:
            counts[_group(target)] += 1
        for target in audio_mapping:
            counts["audio"] += 1
        # Release temporary ZIP/UnityPy allocations before the caller starts
        # the much heavier iOS conversion stage in the same embedded Python process.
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
            "retargetedAudioPaths": retargeted_audio_paths,
            "detectedHeroFamilies": {
                "base": sorted(base_hero_families),
                "replacement": sorted(replacement_hero_families),
            },
            "counts": counts,
            "completeness": completeness,
            "validationWarnings": validation_warnings,
            "skinReplacementPlan": final_skin_plan,
            "mapping": [
                {
                    "base": target,
                    "replacement": source,
                    "unityAssetRetargeted": target.casefold() in retargeted_targets,
                    "matchReason": mapping_reasons.get(target, "mapped"),
                }
                for target, source in sorted(mapping.items())
            ],
            "addedBundleMapping": [
                {
                    "base": target,
                    "replacement": source,
                    "bytePreserved": target.casefold() not in prepared_added,
                    "unityAssetRetargeted": target.casefold() in prepared_added,
                }
                for target, source in sorted(added_bundle_mapping.items())
            ],
            "retargetedDependencyCount": len(prepared_added),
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
    except Exception as exc:
        _append_skin_diagnostics(
            output_path,
            [f"FAILED: {type(exc).__name__}: {exc}", "No partial replacement ZIP was accepted."],
        )
        raise
    finally:
        temp.unlink(missing_ok=True)


def merge_skin_packages_json(base_zip: str, replacement_zip: str, output_zip: str,
                             include_art: bool = True, include_ui: bool = True,
                             include_audio: bool = False,
                             catalog_metadata_path: str | None = None) -> str:
    return json.dumps(
        merge_skin_packages(
            base_zip, replacement_zip, output_zip, include_art, include_ui,
            include_audio, catalog_metadata_path or None,
        )
    )
