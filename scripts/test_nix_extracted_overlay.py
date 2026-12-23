from __future__ import annotations

import json
import pathlib
import sys
import tempfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from tools.merge_nix_extracted_assets import extract_and_validate

def main() -> None:
    with tempfile.TemporaryDirectory() as temp:
        root = pathlib.Path(temp)
        archive_path = root / "fixture.zip"
        vault = root / "Resources" / "NIXVault"
        entries = {
            "base/assets/flutter_assets/assets/data/skins_index.json": b'{"skins":[]}',
            "base/assets/flutter_assets/assets/data/mlbb/script_skin_index.json": b'{"records":[]}',
            "base/assets/restoration/restore.zip": b"restore",
            "base/assets/flyingvehicle/301.zip": b"vehicle",
            "base/com/nixhub/guide/guide.zip": b"guide",
        }
        with zipfile.ZipFile(archive_path, "w", zipfile.ZIP_DEFLATED) as archive:
            for name, payload in entries.items():
                archive.writestr(name, payload)

        result = extract_and_validate(archive_path, vault, strict=False)
        assert result["file_count"] == 5
        assert result["flutter_asset_file_count"] == 2
        assert result["other_asset_file_count"] == 3
        assert (vault / "NIXVaultData/restoration/restore.zip").read_bytes() == b"restore"
        assert (vault / "NIXVaultData/flyingvehicle/301.zip").read_bytes() == b"vehicle"
        assert (vault / "NIXVaultData/guide/guide.zip").read_bytes() == b"guide"
        assert (root / "Resources/Catalog/nix_skins_index.json").read_bytes() == b'{"skins":[]}'
        assert (root / "Resources/Catalog/nix_script_skin_index.json").read_bytes() == b'{"records":[]}'

        bad_path = root / "bad.zip"
        with zipfile.ZipFile(bad_path, "w") as archive:
            archive.writestr("base/assets/restoration/../escape.zip", b"bad")
        try:
            extract_and_validate(bad_path, vault, strict=False)
        except ValueError as exc:
            assert "Unsafe NIX asset path" in str(exc)
        else:
            raise AssertionError("Path traversal entry was not rejected")

    print("NIX EXTRACTED OVERLAY TESTS PASSED")


if __name__ == "__main__":
    main()
