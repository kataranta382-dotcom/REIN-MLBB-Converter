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
TIMEOUT = 15
# Keep pressure on raw.githubusercontent.com below the previous 16-way fan-out.
WORKERS = 10
RETRIES = 5
# Required Tin0521 ZIP-signature audit gets its own deadline before optional links.
MAX_VALIDATION_SECONDS = 420
OPTIONAL_CATALOG_VALIDATION_SECONDS = 90
MAX_REQUIRED_RETRY_SECONDS = 120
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
        time.sleep(min(0.5 * (2 ** attempt), 4.0))
    return (False, entry_id, hero, skin, "ERR", str(last_error)[:180], url)

def _timeout_result(row):
    entry_id, hero, _, skin, _, url = row
    return (False, entry_id, hero, skin, "TIMEOUT", "catalog validation deadline exceeded", url)


def _is_transient_failure(result):
    """Classify only network/server errors for one bounded retry pass."""
    status, message = result[4], str(result[5]).lower()
    if status == "TIMEOUT":
        return True
    if isinstance(status, int):
        return status in {408, 425, 429, 500, 502, 503, 504}
    if status != "ERR":
        return False
    return any(token in message for token in (
        "timed out", "timeout", "temporarily", "temporary",
        "connection reset", "connection aborted", "remote end closed",
        "network is unreachable", "name or service not known",
        "http error 429", "http error 500", "http error 502",
        "http error 503", "http error 504",
    ))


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
    catalog_rows = ENTRY.findall(text)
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
    if not catalog_rows and not tin0521_rows:
        raise SystemExit("No catalog entries found.")

    # Audit every unique required Tin0521 ZIP first. These signatures are the
    # hard build-readiness gate; a slow unrelated community link must not use
    # their time budget or turn a complete required audit into a false failure.
    tin_by_url = {}
    for row in tin0521_rows:
        tin_by_url.setdefault(row[5].casefold(), row)
    required_rows = list(tin_by_url.values())
    required_urls = set(tin_by_url)

    # Remaining general-catalog links are still sampled and reported, but
    # transient failures/timeouts are quality warnings, not build blockers.
    all_by_url = {}
    for row in [*required_rows, *catalog_rows]:
        all_by_url.setdefault(row[5].casefold(), row)
    optional_rows = [
        row for key, row in all_by_url.items()
        if key not in required_urls
    ]

    print(
        f"Checking {len(required_rows)} required Tin0521 ZIP packages first "
        f"with up to {WORKERS} workers; deadline {MAX_VALIDATION_SECONDS}s."
    )
    required_results, required_timed_out = validate_rows(
        required_rows,
        timeout_seconds=MAX_VALIDATION_SECONDS,
        max_workers=WORKERS,
    )

    # Retry only unresolved transient URLs once in a separate bounded pass.
    # Invalid ZIP signatures and permanent HTTP errors remain hard failures.
    transient_failures = [result for result in required_results if _is_transient_failure(result)]
    if transient_failures:
        transient_urls = {str(result[6]).casefold() for result in transient_failures}
        retry_rows = [row for row in required_rows if row[5].casefold() in transient_urls]
        print(
            f"Retrying {len(retry_rows)} transient required Tin0521 URL(s) "
            f"with a separate {MAX_REQUIRED_RETRY_SECONDS}s deadline."
        )
        retry_results, retry_timed_out = validate_rows(
            retry_rows,
            timeout_seconds=MAX_REQUIRED_RETRY_SECONDS,
            max_workers=min(WORKERS, 4),
        )
        retries_by_url = {str(result[6]).casefold(): result for result in retry_results}
        required_results = [
            retries_by_url.get(str(result[6]).casefold(), result)
            if _is_transient_failure(result) else result
            for result in required_results
        ]
        retry_passed = sum(1 for result in retry_results if result[0])
        print(
            f"Targeted transient retry result: {retry_passed}/{len(retry_rows)} "
            f"required URL(s) passed."
        )
        required_timed_out = retry_timed_out and any(
            result[4] == "TIMEOUT" for result in required_results
        )
    else:
        required_timed_out = any(result[4] == "TIMEOUT" for result in required_results)

    optional_results = []
    optional_timed_out = False
    if optional_rows:
        print(
            f"Checking {len(optional_rows)} additional catalog links separately; "
            f"deadline {OPTIONAL_CATALOG_VALIDATION_SECONDS}s."
        )
        optional_results, optional_timed_out = validate_rows(
            optional_rows,
            timeout_seconds=OPTIONAL_CATALOG_VALIDATION_SECONDS,
            max_workers=WORKERS,
        )

    results = [*required_results, *optional_results]
    passed = [result for result in results if result[0]]
    failed = [result for result in results if not result[0]]
    required_passed = sum(1 for result in required_results if result[0])
    required_failed = len(required_results) - required_passed
    optional_failed = len(optional_results) - sum(
        1 for result in optional_results if result[0]
    )

    for result in required_results:
        if not result[0]:
            print(
                f"REQUIRED TIN0521 FAIL | {result[2]} | {result[3]} | "
                f"{result[4]} | {result[5]} | {result[6]}"
            )
    for result in optional_results:
        if not result[0]:
            print(
                f"OPTIONAL CATALOG WARNING | {result[2]} | {result[3]} | "
                f"{result[4]} | {result[5]} | {result[6]}"
            )

    print(
        f"RESULT: {len(passed)} passed, {len(failed)} failed across "
        f"{len(all_by_url)} unique catalog links; "
        f"Tin0521 ZIP signatures: {required_passed}/{len(required_rows)} passed, "
        f"{required_failed} failed."
    )
    if optional_timed_out:
        print(
            "WARNING: optional catalog-link scan reached its deadline; "
            "unfinished non-Tin0521 links are reported but do not block IPA packaging."
        )

    # Keep the existing report contract consumed by check_catalog_build_readiness.py.
    Path("tin0521_link_validation.json").write_text(
        json.dumps({
            "schema_version": 1,
            "catalog_link_count": len(all_by_url),
            "catalog_link_failures": len(failed),
            "tin0521_package_count": len(required_rows),
            "tin0521_zip_signatures_verified": required_passed,
            "tin0521_zip_signatures_failed": required_failed,
            "optional_catalog_link_failures": optional_failed,
            "optional_catalog_scan_timed_out": optional_timed_out,
        }, indent=2),
        encoding="utf-8",
    )

    # Only missing/invalid required Tin0521 package signatures block the IPA.
    if required_timed_out or required_failed or required_passed != len(required_rows):
        raise SystemExit(
            "IOS BUILD BLOCKED: required Tin0521 ZIP signatures were not all verified."
        )
    print(
        f"TIN0521 REQUIRED ZIP AUDIT PASSED ({required_passed}/{len(required_rows)}); "
        "optional catalog failures remain visible as warnings."
    )

if __name__ == "__main__":
    main()
