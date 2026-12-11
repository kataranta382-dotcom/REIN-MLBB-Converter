#!/usr/bin/env python3
"""Validate the active June–December 2026 ZIP package catalogue.

Historical rows remain in repository data for provenance but are hidden in the
app and skipped here. Every active ZIP is fetched by a small byte range and
checked for a ZIP signature.
"""
from __future__ import annotations

import concurrent.futures
import json
import re
import urllib.request
from pathlib import Path

STATIC_CATALOG = Path("ios/Sources/REINSkinCatalogData.swift")
PACKAGE_CATALOG = Path("ios/Resources/Catalog/missnapokita_repository_packages.json")
ENTRY = re.compile(
    r'\.init\(id: "([^"]+)", hero: "([^"]+)", fromSkin: (nil|"[^"]*"), '
    r'skin: "([^"]+)", source: "([^"]+)", url: "([^"]+)"'
)
CUTOFF = "2026-06-01"
END_DATE = "2026-12-11"
TIMEOUT = 25
WORKERS = 12
UA = "REIN-Skin-Link-Validator/2.0"
RECENT_REPOS = {
    "missnapokita/bisaya", "zetsuya05/nov29", "meow00001/files",
    "mr-nutcracker/ntx", "azizboy2007/td2389rop111",
    "missnapokita/bagong-custom-skins", "missnapokita/anime_aug26",
    "missnapokita/vulcan-skins", "missnapokita/sep26",
    "injector-origin/random-files", "missnapokita/maps",
    "missnapokita/custom-skin-ngayong-2026", "missnapokita/exclu",
}

def repo_key(url: str) -> str | None:
    match = re.search(r"https://(?:raw\.)?githubusercontent\.com/([^/]+/[^/]+)/", url, re.I)
    if not match:
        match = re.search(r"https://github\.com/([^/]+/[^/]+)/", url, re.I)
    return match.group(1).lower() if match else None

def check(row):
    entry_id, hero, skin, url = row
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Range": "bytes=0-3"}, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
            sample = response.read(16)
            if response.status < 200 or response.status >= 300:
                return (False, entry_id, hero, skin, response.status, "HTTP status", url)
            if not sample.startswith(b"PK"):
                return (False, entry_id, hero, skin, response.status, f"not ZIP signature: {sample[:8]!r}", url)
            return (True, entry_id, hero, skin, response.status, "ZIP signature OK", url)
    except Exception as exc:
        return (False, entry_id, hero, skin, "ERR", str(exc)[:180], url)

def main():
    rows = {}
    for entry_id, hero, _from_skin, skin, _source, url in ENTRY.findall(STATIC_CATALOG.read_text(encoding="utf-8")):
        if repo_key(url) in RECENT_REPOS:
            rows[url] = (entry_id, hero, skin, url)

    data = json.loads(PACKAGE_CATALOG.read_text(encoding="utf-8"))
    for item in data.get("entries", []):
        date = str(item.get("sourceUpdatedAt") or "")[:10]
        url = str(item.get("url") or "")
        if CUTOFF <= date <= END_DATE and url.lower().endswith(".zip"):
            rows[url] = (str(item.get("id") or url), str(item.get("hero") or "Unknown"),
                         str(item.get("skin") or "Unknown"), url)

    work = list(rows.values())
    if not work:
        raise SystemExit("No active ZIP package links found.")
    print(f"Checking {len(work)} active 2026 ZIP links with {WORKERS} workers...")
    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        results = list(pool.map(check, work))
    passed = [r for r in results if r[0]]
    failed = [r for r in results if not r[0]]
    for r in failed:
        print(f"FAIL | {r[2]} | {r[3]} | {r[4]} | {r[5]} | {r[6]}")
    print(f"RESULT: {len(passed)} passed, {len(failed)} failed, {len(work)} total")
    if failed:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
