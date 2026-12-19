#!/usr/bin/env python3
"""Self-test for the private iOS shader bundle audit."""
from __future__ import annotations

import tempfile
from pathlib import Path

from audit_private_runtime_shader_bundles import REQUIRED_BUNDLES, audit_shader_bundles
from verify_pre_audited_shader_manifest import (
    AUDITED_BUNDLES,
    AUDITED_METAL_SHADER_TOTAL,
    parse_bundle_report,
    verify_engine_source,
    write_engine_audit,
)
import json

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_MANIFEST = {
    "ShaderVariants.unity3d": ("cd25af33ffbb0cf42a4e972931c9cede878f165d32eb92b43d4336952df85eac", "CAB-c51a95c1f896c430e497cc777a3c7df1"),
    "ShaderVariants_add.unity3d": ("b2ad38b09f08e0be69c8156bf0a6e3e18f8b51c04e6ce977928c5c75bfad639e", "CAB-1e47521cacd95ab7d22feb2afed22e90"),
    "ShaderVariantsInBattle.unity3d": ("36f8db5420d47d512ea02ced4cf072dc9da00f3a6f3a5165939780730a6c94d9", "CAB-cde50eaa06d8bbf7b9e750c64ee1d193"),
    "ShaderVariants_add.pdl": ("7262e7ab20bef72037e39716a0b5d822ce2360509bb7c0fbda5d0521fd54c521", "CAB-1e47521cacd95ab7d22feb2afed22e90"),
}


def test_verified_shader_mapping_manifest() -> None:
    data = json.loads((ROOT / "python" / "verified_shader_mappings.json").read_text(encoding="utf-8"))
    manifest = data["shader_bundle_manifest"]
    assert manifest["format"] == "UnityFS"
    assert manifest["unity_version"] == "2019.4.33f1"
    actual = {row["file"]: (row["sha256"], row["cab"]) for row in manifest["bundles"]}
    assert actual == EXPECTED_MANIFEST
    assert len(data["path_id_mappings"]) == 8
    assert data["embedded_shader_name_mappings"]["Custom/ToonShadowWithBlobOption_Fixed"] == 3758148330624623551
    assert "do not infer new PathIDs" in data["mapping_policy"]["path_id_mappings"]
    assert "Metal platform 14" in data["mapping_policy"]["external_shader_mappings"]



def test_pre_audited_manifest_accepts_only_exact_bundle_hashes() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        report = root / "bundle-audit.txt"
        rows = ["PRIVATE_IOS_SHADER_BUNDLE_AUDIT=PASS", "SHADER_DIRECTORY=ios_shaders"]
        for name, (size, digest, _) in AUDITED_BUNDLES.items():
            rows.append(f"BUNDLE|{name}|BYTES={size}|SHA256={digest}")
        report.write_text("\n".join(rows) + "\n", encoding="utf-8")

        actual = parse_bundle_report(report)
        assert set(actual) == set(AUDITED_BUNDLES)
        assert sum(row[2] for row in AUDITED_BUNDLES.values()) == 2427
        assert AUDITED_METAL_SHADER_TOTAL == 2427

        converter = root / "mlbb_ios_converter.py"
        converter.write_text(
            "class ShaderCatalog:\n"
            "    def _scan(self): pass\n"
            "    def decide(self): pass\n"
            "class Converter:\n"
            "    def convert(self): pass\n",
            encoding="utf-8",
        )
        classes, size = verify_engine_source(converter)
        assert classes == 2 and size > 0

        output = root / "engine-audit.txt"
        write_engine_audit(converter, report, output)
        audit_text = output.read_text(encoding="utf-8")
        assert "PYTHON_AST_VALIDATION=PASS" in audit_text
        assert "METAL_SHADER_TOTAL_COUNT=2427" in audit_text
        assert "SHADER_READ_ERROR_COUNT=0" in audit_text
        assert "BUNDLE_METAL_SHADER_COUNT|ShaderVariants_add.pdl|763" in audit_text

        # Any changed digest must stop the build and request a full deep rescan.
        changed = rows.copy()
        changed[2] = changed[2].replace(AUDITED_BUNDLES["ShaderVariants.unity3d"][1], "0" * 64)
        report.write_text("\n".join(changed) + "\n", encoding="utf-8")
        try:
            parse_bundle_report(report)
        except RuntimeError as error:
            assert "full UnityPy rescan is required" in str(error)
        else:
            raise AssertionError("Changed shader bundle hash was accepted")

        # Missing and duplicated bundle entries must also fail closed.
        report.write_text("\n".join(rows[:-1]) + "\n", encoding="utf-8")
        try:
            parse_bundle_report(report)
        except RuntimeError as error:
            assert "Shader bundle set changed" in str(error)
        else:
            raise AssertionError("Missing shader bundle row was accepted")

        report.write_text("\n".join(rows + [rows[2]]) + "\n", encoding="utf-8")
        try:
            parse_bundle_report(report)
        except RuntimeError as error:
            assert "Duplicate shader bundle row" in str(error)
        else:
            raise AssertionError("Duplicate shader bundle row was accepted")

        converter.write_text(
            "class ShaderCatalog:\n"
            "    def _scan(self): pass\n"
            "class Converter:\n"
            "    def convert(self): pass\n",
            encoding="utf-8",
        )
        try:
            verify_engine_source(converter)
        except RuntimeError as error:
            assert "decide" in str(error)
        else:
            raise AssertionError("Incomplete converter AST contract was accepted")


def main() -> None:
    test_verified_shader_mapping_manifest()
    test_pre_audited_manifest_accepts_only_exact_bundle_hashes()
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        for index, name in enumerate(REQUIRED_BUNDLES):
            (root / name).write_bytes(b"UnityFS\x00" + bytes([index]) * 128)
        rows = audit_shader_bundles(root)
        assert len(rows) == 4
        assert {row[0] for row in rows} == set(REQUIRED_BUNDLES)
        assert all(size > 64 and len(digest) == 64 for _, size, digest in rows)

        # Missing bundles must fail closed.
        (root / REQUIRED_BUNDLES[0]).unlink()
        try:
            audit_shader_bundles(root)
        except RuntimeError as error:
            assert "MISSING:" in str(error)
        else:
            raise AssertionError("Missing shader bundle was not rejected")

        # A non-UnityFS payload must also fail closed.
        (root / REQUIRED_BUNDLES[0]).write_bytes(b"notUnity" + bytes(128))
        try:
            audit_shader_bundles(root)
        except RuntimeError as error:
            assert "BAD_SIGNATURE:" in str(error)
        else:
            raise AssertionError("Invalid shader signature was not rejected")

    print("PRIVATE IOS SHADER BUNDLE AUDIT AND HASH-PINNED METAL MANIFEST TESTS PASSED")


if __name__ == "__main__":
    main()
