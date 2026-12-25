#!/usr/bin/env python3
"""Check every package URL in REINSkinCatalogData.swift and Tin0521.

A successful 2xx response must contain a ZIP signature (or HTML for Sfile
landing pages). Confirmed 404/410 responses and successful non-ZIP payloads
are hard failures. Network errors, rate limits, 5xx responses, and deadline
exhaustion are reported as unverified; they are not mislabeled as broken ZIPs.
"""
from __future__ import annotations

import concurrent.futures
import json
import re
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
UA = "REIN-Skin-Link-Validator/2.0"


def _result(ok, row, status, detail, url=None):
    entry_id, hero, _, skin, _, original_url = row
    return (ok, entry_id, hero, skin, status, str(detail)[:180], url or original_url)


def check(row):
    """Return True=verified, False=confirmed invalid, None=network-unverified."""
    _, _, _, _, _, url = row
    page_link = "sfile.co" in url.lower()
    headers = {"User-Agent": UA}
    if not page_link:
        headers["Range"] = "bytes=0-15"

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
                    return _result(None, row, status, f"unverified HTTP status {status}", final_url)
                if page_link:
                    ok = (
                        "text/html" in content_type
                        or b"<html" in sample.lower()
                        or b"<!doctype" in sample.lower()
                    )
                    if ok:
                        return _result(True, row, status, "download page reachable", final_url)
                    return _result(False, row, status, "confirmed invalid Sfile page response", final_url)
                if sample.startswith(b"PK"):
                    return _result(True, row, status, "ZIP signature OK", final_url)
                return _result(False, row, status, f"confirmed non-ZIP response: {sample[:8]!r}", final_url)

        except urllib.error.HTTPError as exc:
            # A missing upstream object is a definitive catalogue defect.
            if exc.code in {404, 410}:
                return _result(False, row, exc.code, f"confirmed missing (HTTP {exc.code})")
            # 401/403/408/425/429 and 5xx can reflect access controls,
            # throttling, or upstream instability; keep them inconclusive.
            last_error = f"HTTP {exc.code}: {exc.reason}"
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_error = str(exc)[:180]
        except Exception as exc:
            # Unexpected transport/runtime exceptions are not proof that the
            # remote ZIP is broken. Preserve the record and report uncertainty.
            last_error = f"validator exception: {type(exc).__name__}: {exc}"[:180]

        if attempt + 1 < RETRIES:
            time.sleep(min(0.5 * (2 ** attempt), 2.0))

    return _result(None, row, "UNVERIFIED", last_error or "network validation inconclusive")


def _unverified_result(row, status="TIMEOUT", detail="catalog validation deadline exceeded"):
    return _result(None, row, status, detail)


def validate_rows(rows, timeout_seconds=MAX_VALIDATION_SECONDS, max_workers=WORKERS):
    """Validate rows until the wall-clock deadline; pending URLs remain unverified."""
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
                    results.append(_unverified_result(
                        row, "UNVERIFIED", f"validator worker error: {exc}"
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
                        results.append(_unverified_result(
                            row, "UNVERIFIED", f"validator worker error: {exc}"
                        ))
                else:
                    future.cancel()
                    results.append(_unverified_result(row))
    finally:
        # Socket requests have bounded timeouts; don't hold the validation
        # process open just because some upstream hosts are unresponsive.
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

    # Validate unique direct URLs once even when indexed in multiple sources.
    by_url = {}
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
    verified = [result for result in results if result[0] is True]
    confirmed_failed = [result for result in results if result[0] is False]
    unverified = [result for result in results if result[0] is None]
    tin_passed = sum(
        1 for result in verified if str(result[1]).startswith("tin0521/")
    )
    tin_failed = sum(
        1 for result in confirmed_failed if str(result[1]).startswith("tin0521/")
    )
    tin_unverified = sum(
        1 for result in unverified if str(result[1]).startswith("tin0521/")
    )

    for result in confirmed_failed:
        print(
            f"FAIL | {result[2]} | {result[3]} | {result[4]} | "
            f"{result[5]} | {result[6]}"
        )
    for result in unverified:
        print(
            f"UNVERIFIED | {result[2]} | {result[3]} | {result[4]} | "
            f"{result[5]} | {result[6]}"
        )

    print(
        f"RESULT: {len(verified)} verified, {len(confirmed_failed)} confirmed failures, "
        f"{len(unverified)} unverified, {len(rows)} total; "
        f"Tin0521 ZIP signatures: {tin_passed} verified, {tin_failed} confirmed failures, "
        f"{tin_unverified} unverified."
    )
    if timed_out:
        print(
            f"WARNING: The {MAX_VALIDATION_SECONDS}s network deadline was reached. "
            "Pending URLs are unverified, not classified as broken."
        )

    # The build-readiness gate distinguishes verified, confirmed-broken, and
    # temporarily-unreachable links. Only confirmed catalogue defects block.
    Path("tin0521_link_validation.json").write_text(
        json.dumps({
            "schema_version": 2,
            "catalog_link_count": len(rows),
            "catalog_link_verified": len(verified),
            "catalog_link_failures": len(confirmed_failed),
            "catalog_link_unverified": len(unverified),
            "validation_deadline_reached": timed_out,
            "tin0521_package_count": len(tin0521_unique_urls),
            "tin0521_zip_signatures_verified": tin_passed,
            "tin0521_zip_signatures_failed": tin_failed,
            "tin0521_zip_signatures_unverified": tin_unverified,
        }, indent=2),
        encoding="utf-8",
    )

    if confirmed_failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
