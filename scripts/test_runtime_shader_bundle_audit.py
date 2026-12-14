#!/usr/bin/env python3
"""Self-test for the private iOS shader bundle audit."""
from __future__ import annotations

import tempfile
from pathlib import Path

from audit_private_runtime_shader_bundles import REQUIRED_BUNDLES, audit_shader_bundles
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



def main() -> None:
    test_verified_shader_mapping_manifest()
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

    print("PRIVATE IOS SHADER BUNDLE AUDIT TESTS PASSED")


if __name__ == "__main__":
    main()
