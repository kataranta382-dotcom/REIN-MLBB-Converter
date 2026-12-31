#!/usr/bin/env python3
"""Validate every bundled Custom Skins feed has usable names and direct HTTPS ZIP links."""
from __future__ import annotations

import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG_DIR = ROOT / "ios" / "Resources" / "Catalog"
SOURCES = {
    "missnapokita_hero_skins1.json": ("array",),
    "missnapokita_hero_customSkins.json": ("array",),
    "missnapokita_hero_customSkins_merged.json": ("array",),
    "missnapokita_hero_suggested.json": ("array",),
    "unreleased.json": ("items",),
}


def records(filename: str, shape: tuple[str, ...]) -> list[dict]:
    data = json.loads((CATALOG_DIR / filename).read_text(encoding="utf-8"))
    if shape == ("array",):
        assert isinstance(data, list), f"{filename} must be a JSON array."
        return data
    rows = data.get(shape[0], [])
    assert isinstance(rows, list), f"{filename}.{shape[0]} must be a JSON array."
    return rows


def main() -> None:
    totals: dict[str, int] = {}
    for filename, shape in SOURCES.items():
        rows = records(filename, shape)
        assert rows, f"{filename} unexpectedly contains no entries."
        for index, item in enumerate(rows):
            hero = item.get("hero_name") or item.get("hero") or item.get("name")
            skin = item.get("skin_name") or item.get("skin") or item.get("name")
            script = item.get("script") or item.get("url")
            assert isinstance(hero, str) and hero.strip(), f"{filename}[{index}] has no hero label."
            assert isinstance(skin, str) and skin.strip(), f"{filename}[{index}] has no skin label."
            assert isinstance(script, str) and script.strip(), f"{filename}[{index}] has no package URL."
            parsed = urlparse(script)
            assert parsed.scheme == "https" and parsed.hostname, (
                f"{filename}[{index}] has an invalid HTTPS URL: {script}"
            )
            assert parsed.path.lower().endswith(".zip"), (
                f"{filename}[{index}] is not a direct ZIP URL: {script}"
            )
        totals[filename] = len(rows)

    skins = records("missnapokita_hero_skins1.json", ("array",))
    selena_virus = next(
        (item for item in skins if item.get("name") == "Selena" and item.get("skin_name") == "Virus"),
        None,
    )
    assert selena_virus is not None
    assert selena_virus["script"] == (
        "https://github.com/tin0521/mge/raw/refs/heads/main/selena_virus.zip"
    )

    print(json.dumps({"status": "passed", "catalog_counts": totals, "total_entries": sum(totals.values())}, indent=2))


if __name__ == "__main__":
    main()
