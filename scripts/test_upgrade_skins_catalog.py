#!/usr/bin/env python3
"""Regression checks for the bundled Upgrade Skins catalogue and app handoff."""

from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Resources/Catalog/skin_upgrades.json"
SKINS_CATALOG = ROOT / "ios/Resources/Catalog/skins.json"
VIEW = ROOT / "ios/Sources/REINUpgradeSkinsView.swift"
APP = ROOT / "ios/Sources/REINConverterApp.swift"
REPLACEMENT = ROOT / "ios/Sources/REINSkinLabPackageReplacementView.swift"
PROJECT = ROOT / "project.yml"


def is_zip_url(value: object) -> bool:
    if not isinstance(value, str):
        return False
    parsed = urlparse(value)
    return parsed.scheme == "https" and bool(parsed.netloc) and parsed.path.lower().endswith(".zip")


def normalize(value: str) -> str:
    return "".join(character for character in value.lower() if character.isalnum())


def main() -> None:
    data = json.loads(CATALOG.read_text(encoding="utf-8"))
    skins_data = json.loads(SKINS_CATALOG.read_text(encoding="utf-8"))
    assert data.get("type") == "skin_upgrades", "unexpected upgrade catalogue type"
    assert data.get("version") == 1, "unsupported upgrade catalogue version"

    bases = data.get("skin_upgrades")
    assert isinstance(bases, list) and len(bases) >= 300, "upgrade source-skin catalogue is incomplete"

    backup_scripts: dict[str, str] = {}
    for hero in skins_data.get("heroes", []):
        candidates = hero.get("skins", [])
        backup = next(
            (
                item for item in candidates
                if normalize(item.get("skin_name", "")) == "backup"
                or any(
                    normalize(tag.get("id", "")) == "backup" or normalize(tag.get("name", "")) == "backup"
                    for tag in item.get("tags", [])
                )
            ),
            None,
        )
        if backup and is_zip_url(backup.get("script")):
            backup_scripts[normalize(hero.get("name", ""))] = backup["script"]

    base_ids: set[str] = set()
    target_ids: set[str] = set()
    target_names: dict[str, str] = {}
    heroes: set[str] = set()
    target_count = 0
    target_zip_count = 0
    pair_count = 0
    resolved_base_count = 0

    for base in bases:
        assert isinstance(base, dict)
        assert isinstance(base.get("id"), str) and base["id"] not in base_ids, "missing/duplicate base id"
        base_ids.add(base["id"])
        assert isinstance(base.get("hero"), str) and base["hero"].strip(), "missing hero name"
        heroes.add(base["hero"])
        assert isinstance(base.get("base_name"), str) and base["base_name"].strip(), "missing base skin name"
        targets = base.get("targets")
        assert isinstance(targets, list), f"targets missing for {base['id']}"
        if base.get("enabled", True) is False:
            continue

        base_backup = base.get("backup_script")
        if not is_zip_url(base_backup):
            base_backup = backup_scripts.get(normalize(base["hero"]))
        has_base_zip = is_zip_url(base_backup)
        resolved_base_count += int(has_base_zip)

        for target in targets:
            assert isinstance(target, dict)
            assert isinstance(target.get("id"), str) and target["id"].strip(), "missing target id"
            assert isinstance(target.get("name"), str) and target["name"].strip(), "missing target skin name"
            scoped_target_id = f"{base['id']}::{target['id']}"
            previous_name = target_names.get(scoped_target_id)
            assert previous_name is None or previous_name == target["name"], "conflicting duplicate target identity"
            target_names[scoped_target_id] = target["name"]
            target_ids.add(scoped_target_id)
            if target.get("enabled", True) is False or target.get("type") == "backup":
                continue
            target_count += 1
            has_target_zip = is_zip_url(target.get("script"))
            target_zip_count += int(has_target_zip)
            pair_count += int(has_base_zip and has_target_zip)

    assert len(heroes) >= 100, f"hero coverage unexpectedly low: {len(heroes)}"
    assert resolved_base_count >= 360, f"resolved base backup coverage unexpectedly low: {resolved_base_count}"
    assert target_count >= 900, f"upgrade target coverage unexpectedly low: {target_count}"
    assert target_zip_count >= 670, f"target package links unexpectedly low: {target_zip_count}"
    assert pair_count >= 670, f"complete base/donor package pairs unexpectedly low: {pair_count}"

    view = VIEW.read_text(encoding="utf-8")
    app = APP.read_text(encoding="utf-8")
    replacement = REPLACEMENT.read_text(encoding="utf-8")
    project = PROJECT.read_text(encoding="utf-8")

    for token in (
        "base.backup_script",
        "target.script",
        "downloadArchive",
        "onReplacementReady",
        "ZIP signature preflight",
        "REINSkinZIPPreflight.inspect(at: temporaryURL)",
        "REINDownloads",
        'target.type != "backup"',
        "backupScriptsByHero",
        "basePackageURL",
        'REINProtectedCatalogStore.shared.data(named: "skin_upgrades")',
        'REINProtectedCatalogStore.shared.data(named: "skins")',
    ):
        assert token in view, f"Upgrade Skins flow missing: {token}"

    assert 'subdirectory: "Catalog"' not in view, "catalog lookup incorrectly assumes a Catalog subfolder"
    assert 'path: ios/Resources/Document.unity3d' in project, "built-in Document asset is not bundled"
    assert "do not bundle them" in project.lower(), "catalog resources are not explicitly excluded from the app bundle"
    assert 'path: ios/Resources/Catalog\n' not in project, "catalog directory must not be added as an app resource"
    assert 'case "Upgrades":' in app, "Upgrades tab is not routed by the app"
    assert "REINSkinLabPackageReplacementView(" in app, "catalog handoff is not connected to Skin Replacement"
    assert "replacementZIP: upgradeDonorZIP" in app, "donor ZIP is not preselected"
    assert "baseZIP: upgradeBaseZIP" in app, "base backup ZIP is not preselected"
    assert "init(baseZIP: URL? = nil, replacementZIP: URL? = nil" in replacement, "replacement view cannot accept catalog ZIPs"

    print(
        "UPGRADE SKINS CATALOG/HANDOFF PASSED: "
        f"{len(heroes)} heroes, {len(bases)} source skins, "
        f"{target_count} enabled targets, {target_zip_count} target ZIP links, "
        f"{pair_count} complete base/donor ZIP pairs."
    )


if __name__ == "__main__":
    main()
