#!/usr/bin/env python3
"""Inventory the APK splits and embedded asset payloads in an AetherFX .apks file."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import io
import json
from pathlib import Path
import re
import sys
import zipfile
from typing import Any

KEYS = (
    b"defSid", b"replaceSid", b"skinTag", b"replaceTag", b"heroId",
    b"skinId", b"skin_id", b"downloadUrl", b"extraCodenames",
    b"radiantKitEnabled", b"secondFormEnabled",
)
URL_RE = re.compile(rb"https?://[^\x00\s\"'<>]{5,500}", re.IGNORECASE)
TEXT_EXTENSIONS = {
    ".json", ".xml", ".txt", ".yaml", ".yml", ".csv", ".toml",
    ".plist", ".manifest", ".ini", ".config", ".md", ".html",
    ".dart", ".js", ".bin", ".dat", ".bytes", ".db", ".sqlite",
}
ASSET_PREFIXES = ("assets/", "res/raw/", "resources/")


def sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def is_probably_text(payload: bytes) -> bool:
    if not payload:
        return False
    sample = payload[:4096]
    printable = sum(byte in (9, 10, 13) or 32 <= byte < 127 or byte >= 0xC2 for byte in sample)
    return printable / len(sample) >= 0.82


def inspect_apks(input_path: Path, assets_output: Path | None = None) -> dict[str, Any]:
    package = input_path.read_bytes()
    outer_digest = sha256(package)
    splits: list[dict[str, Any]] = []
    assets_archive = io.BytesIO()
    assets_written = 0

    with zipfile.ZipFile(io.BytesIO(package)) as outer:
        apk_members = [
            name for name in outer.namelist()
            if name.lower().endswith(".apk") and not name.endswith("/")
        ]
        if not apk_members:
            raise ValueError("No .apk split members found in the outer .apks bundle.")

        for apk_name in sorted(apk_members):
            apk_payload = outer.read(apk_name)
            split: dict[str, Any] = {
                "name": apk_name,
                "size": len(apk_payload),
                "sha256": sha256(apk_payload),
                "member_count": 0,
                "extension_counts": {},
                "members": [],
            }
            extension_counts: Counter[str] = Counter()
            try:
                apk = zipfile.ZipFile(io.BytesIO(apk_payload))
            except zipfile.BadZipFile:
                split["invalid_zip_split"] = True
                splits.append(split)
                continue

            with apk:
                members = [item for item in apk.infolist() if not item.is_dir()]
                split["member_count"] = len(members)
                split["extension_counts"] = {}
                for info in members:
                    name = info.filename.replace("\\", "/")
                    extension = Path(name).suffix.lower() or "<no extension>"
                    extension_counts[extension] += 1
                    member_row: dict[str, Any] = {
                        "path": name,
                        "size": info.file_size,
                        "compressed_size": info.compress_size,
                        "extension": extension,
                    }

                    if name.startswith(ASSET_PREFIXES) and assets_output is not None:
                        # Export non-code app assets for a follow-up binary/schema inspection.
                        if info.file_size <= 64 * 1024 * 1024:
                            payload = apk.read(info)
                            with zipfile.ZipFile(assets_archive, "a", compression=zipfile.ZIP_DEFLATED) as exported:
                                exported.writestr(f"{apk_name}/{name}", payload)
                            assets_written += 1
                            member_row["sha256"] = sha256(payload)

                    if extension in TEXT_EXTENSIONS and info.file_size <= 16 * 1024 * 1024:
                        payload = apk.read(info)
                        member_row["sha256"] = sha256(payload)
                        member_row["key_hits"] = {
                            key.decode("ascii"): payload.count(key)
                            for key in KEYS if key in payload
                        }
                        member_row["url_count"] = len(URL_RE.findall(payload))
                        if is_probably_text(payload):
                            member_row["text_preview"] = payload[:4096].decode("utf-8", errors="replace")
                        elif payload[:4]:
                            member_row["header_hex"] = payload[:64].hex()

                    split["members"].append(member_row)

                split["extension_counts"] = dict(sorted(extension_counts.items()))
            splits.append(split)

    inventory = {
        "source": input_path.name,
        "package_size": len(package),
        "package_sha256": outer_digest,
        "apk_split_count": len(splits),
        "asset_members_exported": assets_written,
        "splits": splits,
    }

    if assets_output is not None:
        assets_output.parent.mkdir(parents=True, exist_ok=True)
        assets_output.write_bytes(assets_archive.getvalue())

    return inventory


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_apks", type=Path)
    parser.add_argument("output_json", type=Path)
    parser.add_argument("--assets-output", type=Path)
    args = parser.parse_args()
    try:
        inventory = inspect_apks(args.input_apks, args.assets_output)
        args.output_json.parent.mkdir(parents=True, exist_ok=True)
        args.output_json.write_text(json.dumps(inventory, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    except (OSError, zipfile.BadZipFile, ValueError) as exc:
        print(f"AetherFX APK inventory failed: {exc}", file=sys.stderr)
        return 2

    extensions = Counter()
    for split in inventory["splits"]:
        extensions.update(split["extension_counts"])
        print(f"Split {split['name']}: {split['member_count']} files, {split['size']} bytes")
    print("Extensions:", dict(extensions.most_common(30)))
    print(f"Inventory: {args.output_json}")
    if args.assets_output:
        print(f"Assets archive: {args.assets_output} ({inventory['asset_members_exported']} files)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
