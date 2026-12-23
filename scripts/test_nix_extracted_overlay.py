from __future__ import annotations

import gzip
import json
import pathlib
import sys
import tempfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from tools.merge_nix_extracted_assets import merge_extracted_assets

PREFIX = "base/assets/flutter_assets/assets/"


def main() -> None:
    with tempfile.TemporaryDirectory() as temp:
        root = pathlib.Path(temp)
        archive_path = root / "fixture.zip"
        nixvault = root / "NIXVault"
        data_root = nixvault / "NIXVaultData/flutter_assets/data"
        data_root.mkdir(parents=True)
        (nixvault / "nix_vault_manifest.json").write_text(json.dumps({"schema_version": 1, "files": []}))
        plain = json.dumps({"kind": "library", "heroes": {"miya": {}}}).encode()
        with zipfile.ZipFile(archive_path, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(PREFIX + "data/mlbb/library_v2.json", plain)
            archive.writestr(PREFIX + "data/mlbb/library_v2.json.gz", gzip.compress(plain))
            archive.writestr(PREFIX + "images/loadouts/skin.png", b"test-image")
        result = merge_extracted_assets(archive_path, nixvault, strict=False)
        assert result["file_count"] == 3
        assert result["total_bytes"] > len(plain)
        assert (data_root / "mlbb/library_v2.json").read_bytes() == plain
        assert (nixvault / "NIXVaultData/flutter_assets/images/loadouts/skin.png").read_bytes() == b"test-image"
        manifest = json.loads((nixvault / "nix_vault_manifest.json").read_text())
        assert manifest["supplemental_extracted_zip"]["overlay_file_count"] == 3
        overlay = json.loads((nixvault / "nix_extracted_overlay_manifest.json").read_text())
        assert overlay["sha256"] == result["sha256"]

        bad_path = root / "bad.zip"
        with zipfile.ZipFile(bad_path, "w") as archive:
            archive.writestr(PREFIX + "../escape.json", "{}")
        try:
            merge_extracted_assets(bad_path, nixvault, strict=False)
        except ValueError as exc:
            assert "Unsafe NIX asset path" in str(exc)
        else:
            raise AssertionError("Path traversal entry was not rejected")

    print("NIX EXTRACTED OVERLAY TESTS PASSED")


if __name__ == "__main__":
    main()
