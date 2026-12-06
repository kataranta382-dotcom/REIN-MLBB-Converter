#!/usr/bin/env python3
"""Check every package URL in REINSkinCatalogData.swift.

Direct ZIP/Unity bundle URLs are fetched with a small Range request and checked
for an archive signature. Webpage-only hosts such as SFile are rejected.
"""
from __future__ import annotations

import concurrent.futures
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

CATALOG = Path("ios/Sources/REINSkinCatalogData.swift")
ENTRY = re.compile(
    r'\.init\(id: "([^"]+)", hero: "([^"]+)", fromSkin: (nil|"[^"]*"), '
    r'skin: "([^"]+)", source: "([^"]+)", url: "([^"]+)"'
)
TIMEOUT = 25
WORKERS = 10
UA = "REIN-Skin-Link-Validator/1.0"

def check(row):
    entry_id, hero, _, skin, source, url = row
    page_link = "sfile.co" in url.lower()
    if page_link:
        return (False, entry_id, hero, skin, "REJECTED", "webpage URL is not a direct archive", url)
    headers = {"User-Agent": UA, "Range": "bytes=0-3"}
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
            status = response.status
            final_url = response.geturl()
            content_type = response.headers.get("Content-Type", "").lower()
            sample = response.read(16)
            if status < 200 or status >= 300:
                return (False, entry_id, hero, skin, status, "HTTP status", url)
            if not sample.startswith(b"PK"):
                return (False, entry_id, hero, skin, status, f"not ZIP signature: {sample[:8]!r}", final_url)
            return (True, entry_id, hero, skin, status, "ZIP signature OK", final_url)
    except Exception as exc:
        return (False, entry_id, hero, skin, "ERR", str(exc)[:180], url)

def main():
    text = CATALOG.read_text(encoding="utf-8")
    rows = ENTRY.findall(text)
    if not rows:
        raise SystemExit("No catalog entries found.")
    print(f"Checking {len(rows)} catalog links with up to {WORKERS} workers...")
    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        results = list(pool.map(check, rows))
    passed = [r for r in results if r[0]]
    failed = [r for r in results if not r[0]]
    for r in failed:
        print(f"FAIL | {r[2]} | {r[3]} | {r[4]} | {r[5]} | {r[6]}")
    print(f"RESULT: {len(passed)} passed, {len(failed)} failed, {len(rows)} total")
    if failed:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
