from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Resources/Catalog/aetherfx44_package_findings.json"
MODEL = ROOT / "ios/Sources/REINAetherFX44PackageFindings.swift"
VIEW = ROOT / "ios/Sources/REINAetherFXView.swift"


def main() -> None:
    data = json.loads(CATALOG.read_text(encoding="utf-8"))
    assert data["source"]["file"] == "Aether.FX_4.4.apks"
    assert data["source"]["sha256"] == "324c2ea865fccf4fe0dee3635914d2899064e336afcfeee5106c98936c6cbdb3"
    assert data["source"]["nested_apk_count"] == 4
    assert len(data["json_names_referenced_by_app_code"]) == 9
    assert len(data["packaged_json_files"]) == 1
    assert data["packaged_json_files"][0]["skin_catalog"] is False
    assert all(item["downloadable_direct_url_found"] is False for item in data["json_names_referenced_by_app_code"])
    assert data["cloud_vault_transport"]["requires_official_app_session"] is True
    assert data["cloud_vault_transport"]["direct_rein_sync_enabled"] is False
    assert any("stock_backup" in item for item in data["backup_restore_markers"])
    assert any("2nd Form" in item for item in data["custom_action_and_transformation_markers"])
    assert "variant_form.afx" in data["module_or_package_names_referenced_by_app_code"]
    assert "skin_tag_url" in data["metadata_fields"]

    model = MODEL.read_text(encoding="utf-8")
    view = VIEW.read_text(encoding="utf-8")
    for token in ("cloud_vault_transport", "backup_restore_markers", "custom_action_and_transformation_markers"):
        assert token in CATALOG.read_text(encoding="utf-8")
    assert "REINAetherFX44PackageFindings.loadBundled()" in view
    assert "AETHERFX 4.4 CLOUD VAULT FINDINGS" in view
    assert "EXPORT METADATA BACKUP" in view
    assert "metadata backup only" in view.lower()
    assert "AetherFX4.4PackageFindings" in model or "REINAetherFX44PackageFindings" in model
    assert "direct_REINSyncEnabled" in model or "directREINSyncEnabled" in model
    print("AETHERFX 4.4 PACKAGE FINDINGS AND METADATA BACKUP CONTRACT PASSED")


if __name__ == "__main__":
    main()
