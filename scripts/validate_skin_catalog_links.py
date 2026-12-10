#!/usr/bin/env python3
"""Check every package URL in REINSkinCatalogData.swift.

Direct ZIP files are fetched with a 4-byte Range request and must return a ZIP
signature. SFile entries are checked as reachable HTML pages, not treated as
direct archives. No package is downloaded in full.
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
    headers = {"User-Agent": UA}
    if not page_link:
        headers["Range"] = "bytes=0-3"

    # Retry transient upstream failures (GitHub raw occasionally returns 5xx).
    last_error = None
    for attempt in range(4):
        req = urllib.request.Request(url, headers=headers, method="GET")
        try:
            with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
                status = response.status
                final_url = response.geturl()
                content_type = response.headers.get("Content-Type", "").lower()
                sample = response.read(16)
                if status < 200 or status >= 300:
                    return (False, entry_id, hero, skin, status, "HTTP status", url)
                if page_link:
                    ok = "text/html" in content_type or b"<html" in sample.lower() or b"<!doctype" in sample.lower()
                    return (ok, entry_id, hero, skin, status, "download page reachable" if ok else "unexpected page response", final_url)
                if not sample.startswith(b"PK"):
                    return (False, entry_id, hero, skin, status, f"not ZIP signature: {sample[:8]!r}", final_url)
                return (True, entry_id, hero, skin, status, "ZIP signature OK", final_url)
        except urllib.error.HTTPError as exc:
            last_error = exc
            if exc.code < 500 or attempt == 3:
                break
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_error = exc
            if attempt == 3:
                break
        import time
        time.sleep(1.5 * (attempt + 1))
    return (False, entry_id, hero, skin, "ERR", str(last_error)[:180], url)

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
