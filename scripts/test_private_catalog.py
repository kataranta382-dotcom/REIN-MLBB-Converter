#!/usr/bin/env python3
"""Fast unit checks for private catalog packaging and URL exposure rules."""
from __future__ import annotations

import json
import tempfile
import zipfile
import zlib
from pathlib import Path

from package_private_catalog import build_archive, validate_archive_urls, validate_resources

ROOT = Path(__file__).resolve().parents[1]


def must_reject(value: object, label: str) -> None:
    try:
        validate_archive_urls(value, label)
    except SystemExit:
        return
    raise AssertionError(f"Untrusted archive URL was accepted: {label}")


def main() -> None:
    accepted = {
        "skin": "https://raw.githubusercontent.com/example/repo/main/skin.zip",
        "release": "https://objects.githubusercontent.com/release/skin.zip?download=1",
        "supabase": "https://lilrcrtxkiefvdbrxozl.supabase.co/storage/v1/object/public/skins/hero.zip",
        "artwork": "https://example.org/skin.png",
    }
    assert validate_archive_urls(accepted, "trusted-test.json") == 3

    must_reject({"url": "http://raw.githubusercontent.com/example/repo/skin.zip"}, "http-source.json")
    must_reject({"url": "https://evil.example/skin.zip"}, "untrusted-host.json")
    must_reject({"url": "https://user:pass@github.com/example/repo/skin.zip"}, "credential-url.json")

    # The app consumes this JSON, which the Edge Function synthesizes from the
    # ten protected compressed chunks after rewriting every archive URL.
    edge_source = (ROOT / "supabase/functions/rein-catalog/index.ts").read_text(encoding="utf-8")
    assert 'protectedFiles["Catalog/rein_nutcracker_catalog.json"]' in edge_source
    assert "JSON.stringify(replaced)" in edge_source

    with tempfile.TemporaryDirectory(prefix="rein-private-catalog-test-") as temp:
        root = Path(temp)
        items: list[tuple[str, Path]] = []

        json_resources = (
            ("Catalog/skins.json", {"heroes": []}),
            ("Catalog/skin_upgrades.json", {"skin_upgrades": []}),
            ("Catalog/nix_extra_packs.json", {"packs": []}),
        )
        for name, payload in json_resources:
            path = root / Path(name).name
            path.write_text(json.dumps(payload), encoding="utf-8")
            items.append((name, path))

        compressed = zlib.compress(json.dumps({
            "heroes": [{
                "heroId": 1,
                "skins": [{
                    "skinId": 11,
                    "category": 0,
                    "name": "Default",
                    "backupArchive": "https://raw.githubusercontent.com/example/repo/main/backup.zip",
                    "upgrades": [],
                }],
            }]
        }).encode("utf-8"))
        chunk_size = (len(compressed) + 9) // 10
        for index in range(10):
            chunk = compressed[index * chunk_size:(index + 1) * chunk_size]
            name = f"Catalog/rein_skins_3_catalog_part_{index + 1:02d}.bin"
            path = root / Path(name).name
            path.write_bytes(chunk)
            items.append((name, path))

        validate_resources(items)
        output = root / "catalog-source.zip"
        build_archive(items, output)
        with zipfile.ZipFile(output, "r") as archive:
            assert archive.testzip() is None
            names = set(archive.namelist())
            assert "Catalog/skins.json" in names
            assert "Catalog/skin_upgrades.json" in names
            assert "Catalog/nix_extra_packs.json" in names
            assert all(
                f"Catalog/rein_skins_3_catalog_part_{i:02d}.bin" in names
                for i in range(1, 11)
            )
            # The server generates the decoded JSON only after link protection.
            assert "Catalog/rein_nutcracker_catalog.json" not in names

        missing = [(name, path) for name, path in items
                   if Path(name).name != "rein_skins_3_catalog_part_10.bin"]
        try:
            validate_resources(missing)
        except SystemExit:
            pass
        else:
            raise AssertionError("Incomplete NutCracker catalog was accepted.")

    print("PRIVATE CATALOG PACKAGER AND EDGE CONTRACT TESTS PASSED.")


if __name__ == "__main__":
    main()
