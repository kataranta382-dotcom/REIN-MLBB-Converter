#!/usr/bin/env python3
"""Fast unit checks for private catalog packaging and URL exposure rules."""
from __future__ import annotations

import json
import tempfile
import zipfile
from pathlib import Path

from package_private_catalog import build_archive, validate_archive_urls, validate_resources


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

    with tempfile.TemporaryDirectory(prefix="rein-private-catalog-test-") as temp:
        root = Path(temp)
        items = []
        for name, payload in (
            ("Catalog/skins.json", {"heroes": []}),
            ("Catalog/skin_upgrades.json", {"items": []}),
            ("Catalog/rein_nutcracker_catalog.json", {"heroes": []}),
        ):
            path = root / Path(name).name
            path.write_text(json.dumps(payload), encoding="utf-8")
            items.append((name, path))

        validate_resources(items)
        output = root / "catalog-source.zip"
        build_archive(items, output)
        with zipfile.ZipFile(output, "r") as archive:
            assert archive.testzip() is None
            names = set(archive.namelist())
            assert "Catalog/skins.json" in names
            assert "Catalog/skin_upgrades.json" in names
            assert "Catalog/rein_nutcracker_catalog.json" in names

    print("PRIVATE CATALOG PACKAGER TESTS PASSED.")


if __name__ == "__main__":
    main()
