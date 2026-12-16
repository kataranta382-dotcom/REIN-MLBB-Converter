from __future__ import annotations

"""Fail-closed orchestration contract for the AetherFX 2.1 skin pipeline.

The metadata and XML helpers live in aetherfx_skin_system.py. This module
builds the complete per-skin asset work plan and exposes only individually
verified binary stages. It keeps the complete conversion disabled until every
required BattleConfig, Trigger, and asset-switch stage is validated.
"""

from dataclasses import asdict, dataclass
from typing import Any

try:
    from .aetherfx_skin_system import AetherFXSkin, SkinCatalogError, build_transform_plan
    from .aetherfx_mlbb_tables import (
        MLBBTableError, apply_hero_model_split_to_document,
        probe_hero_costume_row_clone_in_document,
    )
except ImportError:  # Support import from the embedded iOS runtime app directory.
    from aetherfx_skin_system import AetherFXSkin, SkinCatalogError, build_transform_plan
    from aetherfx_mlbb_tables import (
        MLBBTableError, apply_hero_model_split_to_document,
        probe_hero_costume_row_clone_in_document,
    )


REQUIRED_BINARY_STAGES = (
    "battle_config_o1il",
    "trigger_o1il",
    "hero_costume",
    "hero_model_split",
    "second_form_asset_switch",
    "radiant_kit_asset_switch",
    "dynamic_portrait_asset_switch",
)


@dataclass(frozen=True, slots=True)
class AetherFXAssetOperation:
    stage: str
    source_id: int
    target_id: int
    model_stems: tuple[str, ...]
    portrait_stems: tuple[str, ...]
    extra_codenames: tuple[str, ...]
    enabled: bool = True


@dataclass(frozen=True, slots=True)
class AetherFXPipelinePlan:
    hero_id: int
    hero_name: str
    catalog_skin_id: int
    rein_skin_id_slot: str | None
    source_default_sid: int
    target_skin_id: int
    target_short_id: str
    second_form_enabled: bool
    radiant_kit_enabled: bool
    dynamic_portrait_enabled: bool
    operations: tuple[AetherFXAssetOperation, ...]
    required_binary_stages: tuple[str, ...]
    binary_ready: bool
    blocked_reason: str

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)


def build_aetherfx_pipeline_plan(
    skin: AetherFXSkin,
    *,
    rein_skin_id_slot: str | int | None = None,
) -> AetherFXPipelinePlan:
    """Build an auditable plan without confusing AetherFX IDs with REIN slots."""
    transform = build_transform_plan(skin, rein_skin_id_slot=rein_skin_id_slot)
    source_id = transform.source_default_sid
    target_id = transform.target_skin_id
    if source_id <= 0:
        raise SkinCatalogError(
            "AetherFX binary replacement requires a positive defSid; "
            "a wiki/catalog skin ID is not a substitute."
        )

    shared = dict(
        source_id=source_id,
        target_id=target_id,
        model_stems=transform.model_stems,
        portrait_stems=transform.portrait_stems,
        extra_codenames=transform.extra_codenames,
    )
    operations = (
        AetherFXAssetOperation("battle_config_o1il", **shared),
        AetherFXAssetOperation("trigger_o1il", **shared),
        AetherFXAssetOperation("hero_costume", **shared),
        AetherFXAssetOperation("hero_model_split", **shared),
        AetherFXAssetOperation(
            "second_form_asset_switch", **shared,
            enabled=transform.second_form_enabled,
        ),
        AetherFXAssetOperation(
            "radiant_kit_asset_switch", **shared,
            enabled=transform.radiant_kit_enabled,
        ),
        AetherFXAssetOperation(
            "dynamic_portrait_asset_switch", **shared,
            enabled=transform.dynamic_portrait_enabled,
        ),
    )
    return AetherFXPipelinePlan(
        hero_id=transform.hero_id,
        hero_name=transform.hero_name,
        catalog_skin_id=transform.catalog_skin_id,
        rein_skin_id_slot=transform.rein_skin_id_slot,
        source_default_sid=source_id,
        target_skin_id=target_id,
        target_short_id=transform.target_short_id,
        second_form_enabled=transform.second_form_enabled,
        radiant_kit_enabled=transform.radiant_kit_enabled,
        dynamic_portrait_enabled=transform.dynamic_portrait_enabled,
        operations=operations,
        required_binary_stages=REQUIRED_BINARY_STAGES,
        # HeroModelSplit and the indexed HeroCostume row envelope now have
        # fixture-tested adapters. Full binary conversion remains disabled
        # until BattleConfig/Trigger O1Il semantics and asset-switch stages pass.
        binary_ready=False,
        blocked_reason=(
            "Binary application is disabled: BattleConfig/Trigger O1Il field semantics, "
            "the 0x31 Trigger-table layout, and second-form, Radiant Kit, and dynamic-portrait "
            "asset switching still require matching-version fixtures and post-write validation. "
            "The built-in Document contains NextTrigger/PerformanceTrigger/SeasonRotationTrigger, "
            "not the separate BattleConfig Trigger.bytes payload."
        ),
    )


def apply_verified_hero_model_split_stage(
    document: bytes,
    plan: AetherFXPipelinePlan,
    *,
    model_stem: str,
) -> bytes:
    """Apply only the verified HeroModelSplit part of an AetherFX plan.

    The model stem must be explicitly present in the selected catalog plan.
    This stage does not enable the complete seven-stage pipeline, and it does
    not modify HeroCostume, BattleConfig, Trigger, portraits, or UnityFS assets.
    """
    if not isinstance(document, bytes) or not document:
        raise MLBBTableError("A non-empty MLBB Document byte payload is required.")
    if not isinstance(plan, AetherFXPipelinePlan):
        raise SkinCatalogError("A validated AetherFX pipeline plan is required.")
    if not isinstance(model_stem, str) or not model_stem:
        raise SkinCatalogError("Select an explicit model stem from the AetherFX catalog entry.")
    operation = next(
        (item for item in plan.operations if item.stage == "hero_model_split"),
        None,
    )
    if operation is None:
        raise SkinCatalogError("The AetherFX plan has no HeroModelSplit operation.")
    if model_stem not in operation.model_stems:
        raise SkinCatalogError(
            "The selected model stem is not one of this skin's declared AetherFX model stems."
        )
    if operation.source_id <= 0 or operation.target_id <= 0:
        raise SkinCatalogError("AetherFX source and target Skin IDs must both be positive.")
    if operation.source_id == operation.target_id:
        raise SkinCatalogError("HeroModelSplit replacement requires distinct source and target IDs.")
    return apply_hero_model_split_to_document(
        document,
        ({
            "source_id": operation.source_id,
            "target_id": operation.target_id,
            "model_stem": model_stem,
        },),
    )



def probe_hero_costume_row_clone_stage(
    document: bytes,
    plan: AetherFXPipelinePlan,
) -> bytes:
    """Probe 0x33 row-index mechanics only; never use the output for deployment.

    The source row is copied byte-for-byte under the target index key. This
    does not decode or rewrite HeroCostume's 97 field values or its embedded
    skin-specific references, so it is not a valid skin replacement. It also
    does not enable the full AetherFX pipeline.
    """
    if not isinstance(document, bytes) or not document:
        raise MLBBTableError("A non-empty MLBB Document byte payload is required.")
    if not isinstance(plan, AetherFXPipelinePlan):
        raise SkinCatalogError("A validated AetherFX pipeline plan is required.")
    operation = next(
        (item for item in plan.operations if item.stage == "hero_costume"),
        None,
    )
    if operation is None:
        raise SkinCatalogError("The AetherFX plan has no HeroCostume operation.")
    if operation.source_id <= 0 or operation.target_id <= 0:
        raise SkinCatalogError("AetherFX source and target Skin IDs must both be positive.")
    if operation.source_id == operation.target_id:
        raise SkinCatalogError("HeroCostume row cloning requires distinct source and target IDs.")
    return probe_hero_costume_row_clone_in_document(
        document,
        source_id=operation.source_id,
        target_id=operation.target_id,
    )


def require_binary_ready(plan: AetherFXPipelinePlan, adapter: Any | None) -> None:
    """Refuse to imply binary transformation succeeded without a real adapter."""
    if adapter is None or not plan.binary_ready:
        raise RuntimeError(plan.blocked_reason)
    missing = [
        stage for stage in plan.required_binary_stages
        if not callable(getattr(adapter, stage, None))
    ]
    if missing:
        raise RuntimeError(
            "Binary adapter is incomplete; missing verified stages: "
            + ", ".join(missing)
        )
