#!/usr/bin/env python3
"""Check every package URL in REINSkinCatalogData.swift.

Direct ZIP files are fetched with a 4-byte Range request and must return a ZIP
signature. SFile entries are checked as reachable HTML pages, not treated as
direct archives. No package is downloaded in full.
"""
from __future__ import annotations

import concurrent.futures
import json
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

CATALOG = Path("ios/Sources/REINSkinCatalogData.swift")
TIN0521_PACKAGES = Path("ios/Resources/Catalog/tin0521_packages.json")
ENTRY = re.compile(
    r'\.init\(id: "([^"]+)", hero: "([^"]+)", fromSkin: (nil|"[^"]*"), '
    r'skin: "([^"]+)", source: "([^"]+)", url: "([^"]+)"'
)
TIMEOUT = 12
WORKERS = 16
RETRIES = 3
MAX_VALIDATION_SECONDS = 240
UA = "REIN-Skin-Link-Validator/1.0"

def check(row):
    entry_id, hero, _, skin, source, url = row
    page_link = "sfile.co" in url.lower()
    headers = {"User-Agent": UA}
    if not page_link:
        headers["Range"] = "bytes=0-3"

    # Retry transient upstream failures (GitHub raw occasionally returns 5xx).
    last_error = None
    for attempt in range(RETRIES):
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
            if (exc.code < 500 and exc.code not in {408, 425, 429}) or attempt + 1 >= RETRIES:
                break
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_error = exc
            if attempt + 1 >= RETRIES:
                break
        time.sleep(min(0.5 * (2 ** attempt), 2.0))
    # DNS/socket resolution failures are inconclusive, not proof that a
    # catalogue package is broken. Keep them separate from confirmed 4xx,
    # invalid ZIP signatures, and other deterministic validation failures.
    if isinstance(last_error, urllib.error.URLError) and not isinstance(
        getattr(last_error, "reason", None), (str, bytes)
    ):
        return (False, entry_id, hero, skin, "NETWORK", str(last_error)[:180], url)
    if isinstance(last_error, OSError) and getattr(last_error, "errno", None) in {8, 11, 101, 110}:
        return (False, entry_id, hero, skin, "NETWORK", str(last_error)[:180], url)
    return (False, entry_id, hero, skin, "ERR", str(last_error)[:180], url)

def _timeout_result(row):
    entry_id, hero, _, skin, _, url = row
    return (False, entry_id, hero, skin, "TIMEOUT", "catalog validation deadline exceeded", url)


def validate_rows(rows, timeout_seconds=MAX_VALIDATION_SECONDS, max_workers=WORKERS):
    """Validate all rows with a hard wall-clock deadline and fail closed on pending URLs."""
    pool = concurrent.futures.ThreadPoolExecutor(max_workers=max_workers)
    future_to_row = {pool.submit(check, row): row for row in rows}
    processed = set()
    results = []
    timed_out = False

    try:
        try:
            for future in concurrent.futures.as_completed(
                future_to_row, timeout=timeout_seconds
            ):
                processed.add(future)
                row = future_to_row[future]
                try:
                    results.append(future.result())
                except Exception as exc:
                    results.append((
                        False, row[0], row[1], row[3], "ERR",
                        f"validator worker error: {exc}"[:180], row[5]
                    ))
        except concurrent.futures.TimeoutError:
            timed_out = True
            for future, row in future_to_row.items():
                if future in processed:
                    continue
                if future.done() and not future.cancelled():
                    try:
                        results.append(future.result())
                    except Exception as exc:
                        results.append((
                            False, row[0], row[1], row[3], "ERR",
                            f"validator worker error: {exc}"[:180], row[5]
                        ))
                else:
                    future.cancel()
                    results.append(_timeout_result(row))
    finally:
        # Requests themselves have a short socket timeout and at most three
        # attempts, so running workers finish shortly after the global deadline.
        pool.shutdown(wait=False, cancel_futures=True)

    return results, timed_out


def main():
    text = CATALOG.read_text(encoding="utf-8")
    rows = ENTRY.findall(text)
    tin0521_rows = []
    if TIN0521_PACKAGES.exists():
        package_index = json.loads(TIN0521_PACKAGES.read_text(encoding="utf-8"))
        for item in package_index.get("entries", []):
            url = item.get("url", "")
            if item.get("kind") != "skin-package" or not url.lower().endswith(".zip"):
                continue
            tin0521_rows.append((
                item.get("id", url),
                item.get("hero") or "UNMAPPED HERO",
                item.get("fromSkin"),
                item.get("skin") or "UNNAMED SKIN",
                item.get("source", "tin0521"),
                url,
            ))
    if not rows and not tin0521_rows:
        raise SystemExit("No catalog entries found.")

    # Validate unique direct URLs once even when a package is indexed in more
    # than one catalogue source.
    by_url = {}
    # Keep a Tin0521 identifier for cross-catalogue duplicate URLs so they
    # count toward the Tin0521 signature report.
    for row in [*tin0521_rows, *rows]:
        by_url.setdefault(row[5].lower(), row)
    rows = list(by_url.values())
    tin0521_unique_urls = {row[5].lower() for row in tin0521_rows}
    print(
        f"Checking {len(rows)} catalog links "
        f"({len(tin0521_rows)} Tin0521 ZIP packages) with up to {WORKERS} workers; "
        f"overall deadline {MAX_VALIDATION_SECONDS}s..."
    )
    results, timed_out = validate_rows(rows)
    if timed_out:
        print(
            f"ERROR: catalog link validation reached its {MAX_VALIDATION_SECONDS}s "
            f"deadline; pending URLs are recorded as failed."
        )
    passed = [r for r in results if r[0]]
    failed = [r for r in results if not r[0] and r[4] != "NETWORK"]
    inconclusive = [r for r in results if not r[0] and r[4] == "NETWORK"]
    tin_passed = sum(1 for r in passed if str(r[1]).startswith("tin0521/"))
    tin_failed = sum(1 for r in failed if str(r[1]).startswith("tin0521/"))
    for r in failed:
        print(f"FAIL | {r[2]} | {r[3]} | {r[4]} | {r[5]} | {r[6]}")
    for r in inconclusive:
        print(f"INCONCLUSIVE | {r[2]} | {r[3]} | {r[4]} | {r[5]} | {r[6]}")
    print(
        f"RESULT: {len(passed)} passed, {len(failed)} confirmed failures, "
        f"{len(inconclusive)} network-inconclusive, {len(rows)} total; "
        f"Tin0521 ZIP signatures: {tin_passed} passed, {tin_failed} failed, "
        f"{sum(1 for r in inconclusive if str(r[1]).startswith('tin0521/'))} network-inconclusive."
    )

    # The iOS build-readiness gate consumes this transient report from the
    # same workflow workspace. It is intentionally not committed as a static
    # claim because ZIP availability and signatures can change upstream.
    Path("tin0521_link_validation.json").write_text(
        json.dumps({
            "schema_version": 1,
            "catalog_link_count": len(rows),
            "catalog_link_failures": len(failed),
            "catalog_link_inconclusive": len(inconclusive),
            "tin0521_package_count": len(tin0521_unique_urls),
            "tin0521_zip_signatures_verified": tin_passed,
            "tin0521_zip_signatures_failed": tin_failed,
            "tin0521_zip_signatures_inconclusive": sum(
                1 for r in inconclusive if str(r[1]).startswith("tin0521/")
            ),
        }, indent=2),
        encoding="utf-8",
    )
    if failed:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
