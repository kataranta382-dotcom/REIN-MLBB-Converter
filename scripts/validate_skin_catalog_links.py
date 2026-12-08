#!/usr/bin/env python3
"""Validate archive links in every bundled REIN catalog JSON file.

ZIP packages must return a ZIP signature; Unity bundles must return a non-empty
2xx response; SFile pages are checked as reachable HTML. Only a small byte range
is read, so packages are not downloaded in full.
"""
from __future__ import annotations

import concurrent.futures
import json
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

CATALOG_DIR = Path("ios/Resources/Catalog")
TIMEOUT = 20
WORKERS = 32
UA = "REIN-Skin-Link-Validator/2.0"
ARCHIVE_EXTENSIONS = {".zip", ".unity3d"}

def is_enabled(record):
    return not (isinstance(record, dict) and record.get("enabled") is False)

def collect_links(value, output, inherited_enabled=True):
    if isinstance(value, dict):
        enabled = inherited_enabled and is_enabled(value)
        if not enabled:
            return
        for key, child in value.items():
            if isinstance(child, str) and key.lower() in {"url", "script", "download", "zip", "payload"}:
                candidate = child.strip()
                if not candidate.startswith(("https://", "http://")):
                    continue
                parsed = urllib.parse.urlparse(candidate)
                extension = Path(parsed.path).suffix.lower()
                if extension in ARCHIVE_EXTENSIONS or "sfile.co" in (parsed.netloc or "").lower():
                    output.add(candidate)
            else:
                collect_links(child, output, enabled)
    elif isinstance(value, list):
        for child in value:
            collect_links(child, output, inherited_enabled)

def check(url):
    parsed = urllib.parse.urlparse(url)
    page_link = "sfile.co" in (parsed.netloc or "").lower() and Path(parsed.path).suffix.lower() not in ARCHIVE_EXTENSIONS
    extension = Path(parsed.path).suffix.lower()
    headers = {"User-Agent": UA}
    if not page_link:
        headers["Range"] = "bytes=0-15"
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
            status = response.status
            final_url = response.geturl()
            content_type = response.headers.get("Content-Type", "").lower()
            sample = response.read(16)
            if status < 200 or status >= 300:
                return (False, url, status, "HTTP status")
            if page_link:
                ok = "text/html" in content_type or b"<html" in sample.lower() or b"<!doctype" in sample.lower()
                return (ok, url, status, "download page reachable" if ok else "unexpected page response")
            if extension == ".zip":
                ok = sample.startswith(b"PK")
                return (ok, url, status, "ZIP signature OK" if ok else f"not ZIP: {sample[:8]!r}")
            if extension == ".unity3d":
                ok = len(sample) > 0
                return (ok, url, status, "Unity bundle response OK" if ok else "empty Unity bundle response")
            return (False, url, status, "unsupported archive extension")
    except Exception as exc:
        return (False, url, "ERR", str(exc)[:180])

def main():
    if not CATALOG_DIR.is_dir():
        raise SystemExit(f"Catalog directory not found: {CATALOG_DIR}")
    links = set()
    files = sorted(CATALOG_DIR.rglob("*.json"))
    for path in files:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:
            raise SystemExit(f"Invalid JSON: {path}: {exc}")
        collect_links(data, links)

    if not links:
        raise SystemExit("No archive links found in bundled JSON catalogs.")
    ordered = sorted(links)
    print(f"Catalog JSON files: {len(files)}")
    print(f"Checking {len(ordered)} unique archive/download links with up to {WORKERS} workers...")
    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        results = list(pool.map(check, ordered))
    passed = [row for row in results if row[0]]
    failed = [row for row in results if not row[0]]
    for ok, url, status, detail in failed:
        print(f"FAIL | {status} | {detail} | {url}")
    print(f"RESULT: {len(passed)} passed, {len(failed)} failed, {len(ordered)} total")
    if failed:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
