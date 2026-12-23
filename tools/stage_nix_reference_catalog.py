#!/usr/bin/env python3
"""Stage the supplied NIX catalog reference without altering the private asset manifest."""
import json
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

source = Path("ios/Resources/NIXVault/NIX_Vault_catalog_extract.zip")
catalog = Path("ios/Resources/Catalog")
reference = Path("ios/Resources/NIXVault/ReferenceCatalog")
required = {
    "skins_index.json", "mlbb/script_skin_index.json",
    "mlbb/skins_en_US.json", "latest_skins_fallback.json", "loading_intro.json"
}
with ZipFile(source) as archive:
    names = {item.filename for item in archive.infolist() if not item.is_dir()}
    missing = required - names
    if missing:
        raise SystemExit(f"Missing NIX reference files: {sorted(missing)}")
    for name in sorted(names):
        path = PurePosixPath(name)
        if path.is_absolute() or ".." in path.parts:
            raise SystemExit(f"Unsafe archive member: {name}")
        if path.suffix.lower() != ".json":
            continue
        data = archive.read(name)
        json.loads(data)
        target = reference.joinpath(*path.parts)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    # Existing NIX Vault UI consumes these two bundle resource names.
    catalog.mkdir(parents=True, exist_ok=True)
    for src, dest in [
        ("skins_index.json", "nix_skins_index.json"),
        ("mlbb/script_skin_index.json", "nix_script_skin_index.json"),
    ]:
        (catalog / dest).write_bytes(archive.read(src))
print("Staged supplied NIX reference JSON catalog")
