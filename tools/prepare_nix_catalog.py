#!/usr/bin/env python3
"""Extract the two verified NIX catalog JSON files from the private .apks release."""
from __future__ import annotations

import hashlib
import io
import json
import pathlib
import sys
import zipfile

EXPECTED_SHA256 = "b1e29bcf2a726481ae389ff82ff3a55c0379c438b7e6f674233e2530d5bbe1cc"
SKIN_PATH = "assets/flutter_assets/assets/data/skins_index.json"
SCRIPT_PATH = "assets/flutter_assets/assets/data/mlbb/script_skin_index.json"


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare_nix_catalog.py INPUT.apks OUTPUT_DIRECTORY")
    source = pathlib.Path(sys.argv[1])
    output = pathlib.Path(sys.argv[2])
    payload = source.read_bytes()
    digest = hashlib.sha256(payload).hexdigest()
    if digest != EXPECTED_SHA256:
        raise SystemExit(f"NIX APKS checksum mismatch: {digest}")
    output.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(io.BytesIO(payload)) as bundle:
        apk_names = [name for name in bundle.namelist() if name.endswith("base.apk")]
        if not apk_names:
            raise SystemExit("base.apk not found in the NIX split package")
        with zipfile.ZipFile(io.BytesIO(bundle.read(apk_names[0]))) as apk:
            for source_path, target_name, expected_key, expected_count in (
                (SKIN_PATH, "nix_skins_index.json", "skins", 1554),
                (SCRIPT_PATH, "nix_script_skin_index.json", "records", 973),
            ):
                try:
                    data = apk.read(source_path)
                except KeyError as exc:
                    raise SystemExit(f"Missing NIX catalog resource: {source_path}") from exc
                parsed = json.loads(data)
                records = parsed.get(expected_key)
                if not isinstance(records, list) or len(records) != expected_count:
                    raise SystemExit(
                        f"{target_name} count mismatch: expected {expected_count}, "
                        f"got {len(records) if isinstance(records, list) else 'invalid'}"
                    )
                if expected_key == "skins":
                    artwork_count = sum(
                        isinstance(record, dict)
                        and isinstance(record.get("image"), str)
                        and record["image"].strip().lower().startswith("https://")
                        for record in records
                    )
                    if artwork_count == 0:
                        raise SystemExit(
                            "NIX skin index has no HTTPS artwork URLs; refusing to build a name-only catalog"
                        )
                    print(f"{target_name}: {artwork_count}/{len(records)} records have HTTPS artwork")
                (output / target_name).write_bytes(
                    json.dumps(parsed, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
                )
                print(f"{target_name}: {len(records)} records verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
