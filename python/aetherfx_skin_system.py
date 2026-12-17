from __future__ import annotations

"""AetherFX 2.1 skin metadata and BattleSystemConfig transformation helpers.

This module keeps AetherFX identifiers separate from REIN Skin ID Slots. It
implements the JSON record contract observed in the AetherFX 2.1 APK and the
XML behavior visible in its BattleSystemConfig patch path. It does not claim to
replace the APK's complete Unity GameTable/BattleConfig pipeline.
"""

from dataclasses import dataclass, field
import json
import math
import xml.etree.ElementTree as ET
from typing import Any, Iterable, Mapping

_STRING_FIELDS = (
    "shortId", "tag", "name", "rawName", "slug", "heroName", "roleName",
    "defShortId", "codename", "defModelStem", "skinModelStem",
    "defPortraitStem", "portraitStem", "replaceShortId", "replaceTag",
    "replaceName", "replaceModelStem", "replacePortraitStem", "tier",
    "skinTag", "skinTagUrl", "landscapeUrl", "portraitUrl", "iconUrl",
    "heroSlug", "wikiTitle", "wikiPageUrl", "heroPortraitUrl", "heroIconUrl",
    "landscapeFile", "landscapeLookup", "verificationStatus",
    "landscapeCategoryApiUrl", "portraitFile", "iconFile", "skinTagFile",
    "skinIconUrl",
)
_INT_FIELDS = ("id", "heroId", "roleId", "defSid", "replaceSid")
_BOOL_FIELDS = (
    "isDefault", "secondFormEnabled", "radiantKitEnabled",
    "dynamicPortraitEnabled",
)
_KNOWN_FIELDS = set(_STRING_FIELDS + _INT_FIELDS + _BOOL_FIELDS + (
    "customScale", "extraCodenames",
))


class SkinCatalogError(ValueError):
    """Raised when an AetherFX catalog or transformation record is unsafe."""


def _as_text(value: Any) -> str:
    if value is None:
        return ""
    if isinstance(value, (dict, list)):
        raise SkinCatalogError("Skin metadata text fields must be scalar strings.")
    return str(value)


def _as_int(value: Any, field_name: str) -> int:
    if value is None or value == "":
        return 0
    if isinstance(value, bool):
        raise SkinCatalogError(f"{field_name} must be an integer, not a boolean.")
    if isinstance(value, float) and not value.is_integer():
        raise SkinCatalogError(f"{field_name} must be an integer.")
    try:
        parsed = int(value)
    except (TypeError, ValueError, OverflowError) as exc:
        raise SkinCatalogError(f"{field_name} must be an integer.") from exc
    if parsed < 0:
        raise SkinCatalogError(f"{field_name} cannot be negative.")
    return parsed


def _as_bool(value: Any, field_name: str) -> bool:
    if value is None:
        return False
    if isinstance(value, bool):
        return value
    if isinstance(value, (int, float)) and value in (0, 1):
        return bool(value)
    if isinstance(value, str):
        normalized = value.strip().casefold()
        if normalized in {"true", "1", "yes"}:
            return True
        if normalized in {"false", "0", "no", ""}:
            return False
    raise SkinCatalogError(f"{field_name} must be a boolean.")


def clamp_custom_scale(value: Any) -> float:
    """Match AetherFX Il010(): finite value clamped to 0.5...1.8."""
    try:
        scale = float(value)
    except (TypeError, ValueError, OverflowError):
        scale = 1.0
    if not math.isfinite(scale):
        scale = 1.0
    return round(min(1.8, max(0.5, scale)), 2)


def _positive_decimal_text(value: str | int) -> str:
    text = str(value).strip()
    if not text.isascii() or not text.isdigit() or not 1 <= len(text) <= 9:
        raise SkinCatalogError("REIN Skin ID Slot must contain 1–9 decimal digits.")
    if int(text) <= 0:
        raise SkinCatalogError("REIN Skin ID Slot must be positive.")
    return text


@dataclass(frozen=True, slots=True)
class AetherFXSkin:
    id: int = 0
    shortId: str = ""
    tag: str = ""
    name: str = ""
    rawName: str = ""
    slug: str = ""
    isDefault: bool = False
    secondFormEnabled: bool = False
    radiantKitEnabled: bool = False
    dynamicPortraitEnabled: bool = False
    customScale: float = 1.0
    heroId: int = 0
    heroName: str = ""
    roleId: int = 0
    roleName: str = "Fighter"
    defSid: int = 0
    defShortId: str = ""
    codename: str = ""
    defModelStem: str = ""
    skinModelStem: str = ""
    defPortraitStem: str = ""
    portraitStem: str = ""
    replaceSid: int = 0
    replaceShortId: str = ""
    replaceTag: str = ""
    replaceName: str = ""
    replaceModelStem: str = ""
    replacePortraitStem: str = ""
    extraCodenames: tuple[str, ...] = ()
    tier: str = ""
    skinTag: str = ""
    skinTagUrl: str = ""
    landscapeUrl: str = ""
    portraitUrl: str = ""
    iconUrl: str = ""
    heroSlug: str = ""
    wikiTitle: str = ""
    wikiPageUrl: str = ""
    heroPortraitUrl: str = ""
    heroIconUrl: str = ""
    landscapeFile: str = ""
    landscapeLookup: str = ""
    verificationStatus: str = ""
    landscapeCategoryApiUrl: str = ""
    portraitFile: str = ""
    iconFile: str = ""
    skinTagFile: str = ""
    skinIconUrl: str = ""
    extras: Mapping[str, Any] = field(default_factory=dict, compare=False, repr=False)

    @classmethod
    def from_json(cls, raw: Mapping[str, Any]) -> "AetherFXSkin":
        if not isinstance(raw, Mapping):
            raise SkinCatalogError("Each skin catalog entry must be a JSON object.")
        values: dict[str, Any] = {}
        for name in _STRING_FIELDS:
            values[name] = _as_text(raw.get(name))
        for name in _INT_FIELDS:
            values[name] = _as_int(raw.get(name), name)
        for name in _BOOL_FIELDS:
            values[name] = _as_bool(raw.get(name), name)
        values["customScale"] = clamp_custom_scale(raw.get("customScale", 1.0))
        names = raw.get("extraCodenames", [])
        if names is None:
            names = []
        if not isinstance(names, list):
            raise SkinCatalogError("extraCodenames must be a JSON array of strings.")
        cleaned: list[str] = []
        for item in names:
            text = _as_text(item)
            if text:
                if len(text.encode("utf-8")) > 127:
                    raise SkinCatalogError("An extraCodename exceeds AetherFX's 127-byte limit.")
                cleaned.append(text)
        values["extraCodenames"] = tuple(cleaned)
        if not values["roleName"]:
            values["roleName"] = "Fighter"
        values["extras"] = {key: value for key, value in raw.items() if key not in _KNOWN_FIELDS}
        return cls(**values)

    @property
    def identity(self) -> tuple[str, int]:
        # Skin IDs repeat across heroes; manifest identity must be hero-scoped.
        hero_key = self.heroSlug.strip().casefold() or (str(self.heroId) if self.heroId > 0 else self.heroName.strip().casefold())
        return hero_key, self.id

    @property
    def effective_replacement_sid(self) -> int:
        """AetherFX lO0l1(): replaceSid when positive, otherwise defSid."""
        return self.replaceSid if self.replaceSid > 0 else self.defSid

    @property
    def effective_replacement_short_id(self) -> str:
        return self.replaceShortId if self.replaceSid > 0 else self.defShortId

    def to_json(self) -> dict[str, Any]:
        result: dict[str, Any] = {}
        for name in _INT_FIELDS + _STRING_FIELDS + _BOOL_FIELDS:
            result[name] = getattr(self, name)
        result["customScale"] = self.customScale
        result["extraCodenames"] = list(self.extraCodenames)
        result.update(dict(self.extras))
        return result


@dataclass(frozen=True, slots=True)
class SkinTransformPlan:
    hero_id: int
    hero_name: str
    catalog_skin_id: int
    source_default_sid: int
    target_skin_id: int
    target_short_id: str
    source_tag: str
    skin_tag: str
    replacement_tag: str
    tier: str
    second_form_enabled: bool
    radiant_kit_enabled: bool
    dynamic_portrait_enabled: bool
    custom_scale: float
    model_stems: tuple[str, ...]
    portrait_stems: tuple[str, ...]
    extra_codenames: tuple[str, ...]
    rein_skin_id_slot: str | None = None


def build_transform_plan(
    skin: AetherFXSkin, *, rein_skin_id_slot: str | int | None = None,
) -> SkinTransformPlan:
    """Build a plan without substituting AetherFX IDs for REIN's slot ID."""
    target_id = skin.effective_replacement_sid
    if skin.defSid <= 0:
        raise SkinCatalogError(
            f"{skin.heroName or skin.heroId} / {skin.name or skin.id}: "
            "AetherFX binary replacement requires a positive defSid source ID."
        )
    if target_id <= 0:
        raise SkinCatalogError(
            f"{skin.heroName or skin.heroId} / {skin.name or skin.id}: "
            "neither replaceSid nor defSid supplies a usable AetherFX target ID."
        )
    # REIN's Skin ID Slot is a separate namespace used by SSkinScale only.
    slot_text = _positive_decimal_text(rein_skin_id_slot) if rein_skin_id_slot is not None else None
    model_stems = tuple(dict.fromkeys(
        value for value in (
            skin.defModelStem, skin.skinModelStem, skin.replaceModelStem, skin.codename
        ) if value
    ))
    portrait_stems = tuple(dict.fromkeys(
        value for value in (
            skin.defPortraitStem, skin.portraitStem, skin.replacePortraitStem
        ) if value
    ))
    return SkinTransformPlan(
        hero_id=skin.heroId, hero_name=skin.heroName,
        catalog_skin_id=skin.id, source_default_sid=skin.defSid,
        target_skin_id=target_id, target_short_id=skin.effective_replacement_short_id,
        source_tag=skin.tag, skin_tag=skin.skinTag,
        replacement_tag=skin.replaceTag, tier=skin.tier,
        second_form_enabled=skin.secondFormEnabled,
        radiant_kit_enabled=skin.radiantKitEnabled,
        dynamic_portrait_enabled=skin.dynamicPortraitEnabled,
        custom_scale=skin.customScale, model_stems=model_stems,
        portrait_stems=portrait_stems, extra_codenames=skin.extraCodenames,
        rein_skin_id_slot=slot_text,
    )


class AetherFXSkinCatalog:
    def __init__(self, skins: Iterable[AetherFXSkin], skin_tags: Mapping[str, Mapping[str, Any]] | None = None):
        self.skins = tuple(skins)
        self.skin_tags = {str(key): dict(value) for key, value in (skin_tags or {}).items()}
        seen: set[tuple[str, int]] = set()
        for skin in self.skins:
            if skin.identity in seen:
                raise SkinCatalogError(
                    f"Duplicate AetherFX skin identity heroId={skin.heroId}, id={skin.id}."
                )
            seen.add(skin.identity)
        self._by_identity = {skin.identity: skin for skin in self.skins}

    @classmethod
    def from_json(cls, payload: str | bytes | Mapping[str, Any] | list[Any]) -> "AetherFXSkinCatalog":
        try:
            root = json.loads(payload) if isinstance(payload, (str, bytes)) else payload
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            raise SkinCatalogError(f"Invalid skin catalog JSON: {exc}") from exc
        if isinstance(root, Mapping) and isinstance(root.get("heroes"), list):
            # Native AetherFX 2.1 wiki manifest: root-level tag registry and hero-scoped skin rows.
            # Never infer replaceSid/defSid from wiki skin IDs.
            manifest_skins: list[AetherFXSkin] = []
            for hero in root["heroes"]:
                if not isinstance(hero, Mapping):
                    raise SkinCatalogError("Every manifest hero must be a JSON object.")
                hero_name = _as_text(hero.get("hero"))
                hero_slug = _as_text(hero.get("slug"))
                hero_id = _as_int(hero.get("hero_id"), "hero_id")
                for row in hero.get("skins", []):
                    if not isinstance(row, Mapping):
                        raise SkinCatalogError(f"Every skin row for {hero_name} must be a JSON object.")
                    mapped = {
                        "id": row.get("skin_id"),
                        "shortId": row.get("wiki_skin_id"),
                        "name": row.get("skin_name"),
                        "rawName": row.get("skin_name"),
                        "slug": hero_slug,
                        "heroSlug": hero_slug,
                        "heroId": hero_id,
                        "heroName": hero_name,
                        "roleName": hero.get("role") or "Fighter",
                        "isDefault": row.get("is_default", False),
                        "tier": row.get("tier"),
                        "skinTag": row.get("skin_tag"),
                        "skinTagFile": row.get("skin_tag_file"),
                        "skinTagUrl": row.get("skin_tag_url"),
                        "landscapeFile": row.get("landscape_file"),
                        "landscapeUrl": row.get("landscape_url"),
                        "portraitFile": row.get("portrait_file"),
                        "portraitUrl": row.get("portrait_url"),
                        "iconFile": row.get("icon_file"),
                        "iconUrl": row.get("icon_url"),
                        "skinIconUrl": row.get("skin_icon_url"),
                        "wikiTitle": hero.get("wiki_title"),
                        "wikiPageUrl": hero.get("wiki_page_url"),
                        "heroPortraitUrl": hero.get("portrait_url"),
                        "heroIconUrl": hero.get("hero_icon_url"),
                        "landscapeLookup": hero.get("landscape_lookup"),
                        "verificationStatus": hero.get("verification_status"),
                        "landscapeCategoryApiUrl": hero.get("landscape_category_api_url"),
                    }
                    manifest_skins.append(AetherFXSkin.from_json(mapped))
            tags = root.get("skin_tags") if isinstance(root.get("skin_tags"), Mapping) else {}
            return cls(manifest_skins, skin_tags=tags)
        if isinstance(root, list):
            rows = root
        elif isinstance(root, Mapping):
            rows = root.get("skins")
            if rows is None:
                rows = root.get("data")
            if rows is None:
                rows = root.get("catalog")
            if isinstance(rows, Mapping):
                rows = rows.get("skins")
        else:
            rows = None
        if not isinstance(rows, list):
            raise SkinCatalogError("Catalog must be an array, contain a skins/data/catalog array, or use the AetherFX heroes manifest.")
        return cls(AetherFXSkin.from_json(row) for row in rows)

    def get_for_hero(self, hero_slug_or_name: str, catalog_skin_id: int) -> AetherFXSkin | None:
        return self._by_identity.get((str(hero_slug_or_name).strip().casefold(), int(catalog_skin_id)))

    def get(self, hero_id: int, catalog_skin_id: int) -> AetherFXSkin | None:
        return next((
            skin for skin in self.skins
            if skin.heroId == int(hero_id) and skin.id == int(catalog_skin_id)
        ), None)

    def filter_by(self, field_name: str, value: str) -> tuple[AetherFXSkin, ...]:
        """Filter one exact field; tag fields remain independent."""
        if field_name not in {"tag", "skinTag", "replaceTag", "tier"}:
            raise SkinCatalogError("Filter field must be tag, skinTag, replaceTag, or tier.")
        expected = value.strip().casefold()
        return tuple(
            skin for skin in self.skins
            if getattr(skin, field_name).strip().casefold() == expected
        )


@dataclass(frozen=True, slots=True)
class BattleConfigPatchReport:
    changed: bool
    target_skin_id: int
    custom_scale: float
    ss_skin_scale_added: bool
    transformation_entries_updated: int


def _format_scale(value: float) -> str:
    if not math.isfinite(value):
        raise SkinCatalogError("Scale values must be finite.")
    text = f"{value:.6f}".rstrip("0").rstrip(".")
    return text if "." in text else text + ".0"


def apply_battle_system_transform(
    xml_text: str, skin: AetherFXSkin, *,
    transformation_model_names: Iterable[str] = (),
    rein_skin_id_slot: str | int | None = None,
) -> tuple[str, BattleConfigPatchReport]:
    """Apply AetherFX's SSkinScale and STransformationScale XML edits.

    The exact model-name set is supplied by the caller. This function does not
    guess which model rows belong to a skin.
    """
    plan = build_transform_plan(skin, rein_skin_id_slot=rein_skin_id_slot)
    if rein_skin_id_slot is None:
        raise SkinCatalogError(
            "Select a REIN Skin ID Slot before writing BattleSystemConfig SSkinScale."
        )
    slot_text = _positive_decimal_text(rein_skin_id_slot)
    scale_skin_id = int(slot_text)
    scale = clamp_custom_scale(skin.customScale)
    try:
        parser = ET.XMLParser(target=ET.TreeBuilder(insert_comments=True))
        root = ET.fromstring(xml_text, parser=parser)
    except ET.ParseError as exc:
        raise SkinCatalogError(f"BattleSystemConfig XML is invalid: {exc}") from exc

    model_blocks = [
        node for node in list(root)
        if isinstance(node.tag, str) and node.tag.rsplit("}", 1)[-1] == "AModelScale"
    ]
    if len(model_blocks) != 1:
        raise SkinCatalogError(
            f"Expected exactly one root AModelScale block; found {len(model_blocks)}."
        )

    changed = False
    added = False
    transformation_updates = 0
    # AetherFX II0O() skips scale work when the clamped value is effectively 1.
    if abs(scale - 1.0) > 1e-4:
        block = model_blocks[0]
        selected = [
            node for node in list(block)
            if isinstance(node.tag, str)
            and node.tag.rsplit("}", 1)[-1] == "SSkinScale"
            and node.attrib.get("iSkinID", "").strip() == slot_text
        ]
        if len(selected) > 1:
            raise SkinCatalogError(
                f"Duplicate SSkinScale nodes found for iSkinID={scale_skin_id}."
            )
        if selected:
            node = selected[0]
            desired = _format_scale(scale)
            if node.attrib.get("fScale", "").strip() != desired:
                node.set("fScale", desired)
                changed = True
        else:
            block.append(ET.Element("SSkinScale", {
                "iSkinID": slot_text, "fScale": _format_scale(scale),
            }))
            added = True
            changed = True

        names = {str(name).strip().casefold() for name in transformation_model_names if str(name).strip()}
        for node in list(root):
            if not isinstance(node.tag, str) or node.tag.rsplit("}", 1)[-1] != "STransformationScale":
                continue
            model_name = node.attrib.get("sModelName", "").strip().casefold()
            if model_name not in names:
                continue
            current_text = node.attrib.get("fScale", "").strip()
            try:
                current = float(current_text)
            except (TypeError, ValueError, OverflowError) as exc:
                raise SkinCatalogError(
                    f"Invalid fScale on STransformationScale sModelName={model_name!r}."
                ) from exc
            if not math.isfinite(current):
                raise SkinCatalogError(
                    f"Non-finite fScale on STransformationScale sModelName={model_name!r}."
                )
            updated = _format_scale(current * scale)
            if current_text != updated:
                node.set("fScale", updated)
                transformation_updates += 1
                changed = True

    output = ET.tostring(root, encoding="unicode", short_empty_elements=True)
    try:
        ET.fromstring(output)
    except ET.ParseError as exc:
        raise SkinCatalogError(f"Patched BattleSystemConfig did not reparse: {exc}") from exc
    return output, BattleConfigPatchReport(
        changed=changed, target_skin_id=scale_skin_id,
        custom_scale=scale, ss_skin_scale_added=added,
        transformation_entries_updated=transformation_updates,
    )
