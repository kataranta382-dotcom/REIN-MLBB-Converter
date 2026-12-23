from __future__ import annotations

"""File-based Verde-style skin-slot planning primitives.

Only selected ZIP paths and readable Unity typetrees are inspected. Protected
GameRes.bin, IosNames.bin and SkinTags.bin databases are never decoded or edited.
"""

import re
from pathlib import PurePosixPath
from typing import Iterable, Mapping

_MODEL_RE = re.compile(
    r"^hero_(?P<hero>[a-z0-9_]+?)_skin(?P<slot>\d+)?(?:_(?P<lod>high))?(?:_add)?$",
    re.IGNORECASE,
)
_EFFECT_RE = re.compile(r"^next_(?P<hero>[a-z0-9_]+?)_", re.IGNORECASE)
_SPLIT_TOKEN_RE = re.compile(
    r"(?<![A-Za-z0-9])(zzp[12]_[A-Za-z0-9][A-Za-z0-9_.-]*)",
    re.IGNORECASE,
)


def _parts(value: str) -> tuple[str, ...]:
    return tuple(part for part in value.replace("\\", "/").split("/") if part)


def _group(name: str) -> str | None:
    parts = [part.casefold() for part in _parts(name)]
    for index, part in enumerate(parts):
        if part == "assets" and index + 1 < len(parts) and parts[index + 1] in {"art", "ui", "audio"}:
            return parts[index + 1]
    return next((group for group in ("art", "ui", "audio") if group in parts), None)


def is_split_path(name: str) -> bool:
    return (
        any(part.casefold().startswith(("zzp1_", "zzp2_")) for part in _parts(name))
        or PurePosixPath(name).stem.casefold().startswith(("zzp1_", "zzp2_"))
    )


def is_wrapper_path(name: str) -> bool:
    if _group(name) != "art" or is_split_path(name) or not name.casefold().endswith(".unity3d"):
        return False
    parts = [part.casefold() for part in _parts(name)]
    try:
        tail = parts[parts.index("art") + 1:]
    except ValueError:
        return False
    if tail and tail[0] in {"ios", "android"}:
        tail = tail[1:]
    return bool(tail and tail[0] == "h")


def model_identity(name: str) -> tuple[str, str | None, str] | None:
    stem = PurePosixPath(name).stem
    match = _MODEL_RE.fullmatch(stem)
    if not match:
        return None
    return match.group("hero").casefold(), match.group("slot"), stem


def collect_split_reference_tokens(value: object) -> list[str]:
    found: set[str] = set()
    stack = [value]
    while stack:
        current = stack.pop()
        if isinstance(current, str):
            parts = _parts(current)
            split_directories = [
                part for part in parts[:-1]
                if part.casefold().startswith(("zzp1_", "zzp2_"))
            ]
            if split_directories:
                found.update(split_directories)
            else:
                found.update(match.group(1) for match in _SPLIT_TOKEN_RE.finditer(current))
        elif isinstance(current, Mapping):
            stack.extend(current.keys())
            stack.extend(current.values())
        elif isinstance(current, (list, tuple, set)):
            stack.extend(current)
    return sorted(found, key=str.casefold)


def rewrite_legacy_effect_name(value: str, target_stem: str) -> tuple[str, int]:
    """Map known stale newcowboy_ references to clint_ only for Clint targets."""
    if "clint" not in target_stem.casefold():
        return value, 0
    pattern = re.compile(r"(?<![A-Za-z0-9])newcowboy(?=_|/|\\|\.|$)", re.IGNORECASE)

    def replace(match: re.Match[str]) -> str:
        token = match.group(0)
        return "CLINT" if token.isupper() else ("Clint" if token[:1].isupper() else "clint")

    return pattern.subn(replace, value)


def _effect_prefixes(names: Iterable[str]) -> list[str]:
    prefixes: set[str] = set()
    for name in names:
        stem = PurePosixPath(name).stem
        effect = _EFFECT_RE.match(stem)
        if effect:
            prefixes.add("next_" + effect.group("hero").casefold() + "_")
        legacy = re.match(r"^(newcowboy|clint)_", stem, re.IGNORECASE)
        if legacy:
            prefixes.add(legacy.group(1).casefold() + "_")
    return sorted(prefixes)


def _split_matches(reference: str, path: str) -> bool:
    ref = reference.casefold().replace("\\", "/")
    parts = [part.casefold() for part in _parts(path)]
    stem = PurePosixPath(path).stem.casefold()
    leaf = PurePosixPath(path).name.casefold()
    ref_leaf = PurePosixPath(ref).name.casefold()
    ref_stem = PurePosixPath(ref).stem.casefold()
    return (
        ref == path.casefold()
        or ref_leaf == leaf
        or ref_stem == stem
        or any(part in {ref, ref_leaf, ref_stem} for part in parts)
        or stem.startswith(ref_stem)
        or ref_stem.startswith(stem)
    )


def build_skin_replacement_plan(
    base_names: Iterable[str],
    donor_names: Iterable[str],
    mapping: Mapping[str, str],
    added_dependencies: Mapping[str, str] | None = None,
    audio_mapping: Mapping[str, str] | None = None,
    internal_reports: Iterable[Mapping[str, object]] = (),
) -> dict:
    """Build deterministic target-slot, effect-prefix, wrapper/split and redirect plans."""
    base = sorted(set(base_names), key=str.casefold)
    donor = sorted(set(donor_names), key=str.casefold)
    base_models = [(name, model_identity(name)) for name in base]
    donor_models = [(name, model_identity(name)) for name in donor]
    base_models = [(name, identity) for name, identity in base_models if identity]
    donor_models = [(name, identity) for name, identity in donor_models if identity]

    # Prefer the target/source hero identities explicitly connected by a
    # mapped model bundle. These identities may differ during cross-hero
    # replacement (for example donor Freya -> owned target Freya2).
    mapped_model_pairs: list[tuple[tuple[str, str | None, str], tuple[str, str | None, str]]] = []
    for target, source in mapping.items():
        target_identity, source_identity = model_identity(target), model_identity(source)
        if target_identity and source_identity:
            mapped_model_pairs.append((target_identity, source_identity))

    mapped_target_heroes = {target[0] for target, _source in mapped_model_pairs}
    mapped_source_heroes = {source[0] for _target, source in mapped_model_pairs}
    common_heroes = sorted(
        {identity[0] for _, identity in base_models}
        & {identity[0] for _, identity in donor_models}
    )
    target_hero = next(iter(mapped_target_heroes)) if len(mapped_target_heroes) == 1 else None
    source_hero = next(iter(mapped_source_heroes)) if len(mapped_source_heroes) == 1 else None

    # When no explicit mapped model pair exists, retain the previous unique
    # common-hero fallback for path-only/legacy packages.
    if target_hero is None and not mapped_model_pairs and len(common_heroes) == 1:
        target_hero = common_heroes[0]
    if source_hero is None and not mapped_model_pairs and len(common_heroes) == 1:
        source_hero = common_heroes[0]
    hero = target_hero or (common_heroes[0] if len(common_heroes) == 1 else None)

    target_candidates = [
        (name, identity) for name, identity in base_models
        if target_hero is None or identity[0] == target_hero
    ]
    source_candidates = [
        (name, identity) for name, identity in donor_models
        if source_hero is None or identity[0] == source_hero
    ]
    target_slots = sorted({identity[1] for _, identity in target_candidates}, key=lambda value: (value is None, value or ""))
    source_slots = sorted({identity[1] for _, identity in source_candidates}, key=lambda value: (value is None, value or ""))
    target_slot = target_slots[0] if len(target_slots) == 1 else None
    source_slot = source_slots[0] if len(source_slots) == 1 else None
    target_model = next((name for name, identity in target_candidates if identity[1] == target_slot), None) if len(target_slots) == 1 else None
    source_model = next((name for name, identity in source_candidates if identity[1] == source_slot), None) if len(source_slots) == 1 else None

    donor_wrappers = [name for name in donor if is_wrapper_path(name)]
    donor_splits = [name for name in donor if is_split_path(name)]
    base_splits = [name for name in base if is_split_path(name)]
    wrapper_reports: dict[str, list[str]] = {}
    for report in internal_reports:
        source, refs = report.get("replacement"), report.get("splitReferences")
        if isinstance(source, str) and isinstance(refs, list) and is_wrapper_path(source):
            wrapper_reports[source] = [str(value) for value in refs]

    resolved: list[dict[str, str]] = []
    unresolved: list[dict[str, str]] = []
    for wrapper, references in sorted(wrapper_reports.items(), key=lambda item: item[0].casefold()):
        for reference in references:
            donor_matches = sorted(
                {name for name in donor_splits if _split_matches(reference, name)},
                key=str.casefold,
            )
            base_matches = sorted(
                {name for name in base_splits if _split_matches(reference, name)},
                key=str.casefold,
            )
            # Prefer one exact/unique donor split. Directory-only references
            # can match several bundles in zzp1/zzp2; never silently select
            # the first candidate because Unity may load a different CAB.
            if len(donor_matches) == 1:
                resolved.append({
                    "wrapper": wrapper,
                    "reference": reference,
                    "resolvedTo": donor_matches[0],
                    "source": "donor",
                })
            elif len(donor_matches) > 1:
                unresolved.append({"wrapper": wrapper, "reference": reference})
            elif len(base_matches) == 1:
                resolved.append({
                    "wrapper": wrapper,
                    "reference": reference,
                    "resolvedTo": base_matches[0],
                    "source": "base",
                })
            else:
                unresolved.append({"wrapper": wrapper, "reference": reference})

    donor_prefixes = _effect_prefixes(donor)
    base_prefixes = _effect_prefixes(base)
    legacy_aliases = []
    if any("newcowboy_" in PurePosixPath(name).stem.casefold() for name in donor) and "clint" in {identity[0] for _, identity in base_models}:
        legacy_aliases.append({
            "from": "newcowboy_",
            "to": "clint_",
            "reason": "known-stale-Clint-effect-prefix",
        })

    redirects = []
    def add_redirects(rows: Mapping[str, str], forced_group: str | None = None) -> None:
        for target, source in rows.items():
            redirects.append({
                "from": source,
                "to": target,
                "group": forced_group or _group(target) or "other",
            })
    add_redirects(mapping)
    add_redirects(added_dependencies or {})
    add_redirects(audio_mapping or {}, "audio")
    redirects.sort(key=lambda row: (row["group"], row["to"].casefold(), row["from"].casefold()))

    return {
        "skinSlot": {
            "hero": hero,
            "sourceHero": source_hero,
            "targetHero": target_hero,
            "heroFamilies": common_heroes,
            "sourceSkinSlot": source_slot,
            "targetSkinSlot": target_slot,
            "sourceModelKey": source_model,
            "targetModelKey": target_model,
            "targetIsDefault": target_model is not None and target_slot is None,
            "sourceSlotAmbiguous": len(source_slots) > 1,
            "targetSlotAmbiguous": len(target_slots) > 1,
            "mappingBasis": "mapped-model-bundle" if mapped_model_pairs else "bundle-model-names",
        },
        "effectNames": {
            "sourcePrefixes": donor_prefixes,
            "targetPrefixes": base_prefixes,
            "legacyAliases": legacy_aliases,
            "crossBundleAliasCount": len(mapping),
        },
        "wrapperSplit": {
            "donorWrappers": donor_wrappers,
            "donorSplits": donor_splits,
            "baseSplits": base_splits,
            "wrapperCount": len(donor_wrappers),
            "splitCount": len(donor_splits),
            "scannedWrapperCount": len(wrapper_reports),
            "referencedSplitCount": len(resolved) + len(unresolved),
            "resolvedReferences": resolved,
            "unresolvedReferences": unresolved,
            "warnings": [
                f"{len(unresolved)} wrapper split reference(s) were not found in either selected ZIP; they may be game-owned."
            ] if unresolved else [],
        },
        "resourceRedirects": redirects,
    }
