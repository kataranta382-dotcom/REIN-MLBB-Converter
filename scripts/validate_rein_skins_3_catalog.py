#!/usr/bin/env python3
"""Verify NutCracker ZIP sources and emit a manifest containing only passing archives."""
from __future__ import annotations
import concurrent.futures, json, os, time, urllib.error, urllib.request, zlib
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG_DIR = ROOT / "ios/Resources/Catalog"
MANIFEST = ROOT / "rein_skins_3_verified_archives.json"
BUNDLED_MANIFEST = CATALOG_DIR / "rein_skins_3_verified_archives.json"
BUNDLED_CATALOG = CATALOG_DIR / "rein_nutcracker_catalog.json"
REPORT = ROOT / "rein_skins_3_validation_report.json"
WORKERS, RETRIES, TIMEOUT = 16, 3, 15
MAX_SECONDS = int(os.environ.get("REIN_SKINS_3_VALIDATION_SECONDS", "420"))
ALLOWED = {"github.com", "raw.githubusercontent.com", "codeload.github.com"}
ZIP_SIGNATURES = (b"PK\x03\x04", b"PK\x05\x06", b"PK\x07\x08")


def load_catalog() -> dict:
    parts = [CATALOG_DIR / f"rein_skins_3_catalog_part_{i:02d}.bin" for i in range(1, 11)]
    missing = [str(p) for p in parts if not p.is_file()]
    if missing:
        raise SystemExit(f"Missing compressed NutCracker catalog resources: {missing}")
    return json.loads(zlib.decompress(b"".join(p.read_bytes() for p in parts)).decode("utf-8"))


def catalog_urls() -> set[str]:
    root = load_catalog()
    result: set[str] = set()
    for hero in root.get("heroes", []):
        for skin in hero.get("skins", []):
            for raw in [skin.get("backupArchive", ""), *[u.get("archive", "") for u in skin.get("upgrades", [])]]:
                value = str(raw or "").strip()
                if not value:
                    continue
                p = urlparse(value)
                if p.scheme == "https" and p.hostname in ALLOWED and p.path.lower().endswith(".zip"):
                    result.add(value)
    return result


def write_results(manifest_payload: dict, report_payload: dict) -> None:
    """Write the CI report and the exact manifest REIN loads from its app bundle."""
    manifest_text = json.dumps(manifest_payload, indent=2) + "\n"
    BUNDLED_MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(manifest_text, encoding="utf-8")
    BUNDLED_MANIFEST.write_text(manifest_text, encoding="utf-8")
    BUNDLED_CATALOG.write_text(
        json.dumps(load_catalog(), ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    REPORT.write_text(json.dumps(report_payload, indent=2) + "\n", encoding="utf-8")


def check_url(url: str) -> tuple[str, bool, str, str, str]:
    last_error: Exception | None = None
    for attempt in range(RETRIES):
        req = urllib.request.Request(url, headers={
            "User-Agent": "REIN-Skins-3-Link-Validator/1.0",
            "Range": "bytes=0-3",
            "Accept": "application/zip, application/octet-stream, */*",
        }, method="GET")
        try:
            with urllib.request.urlopen(req, timeout=TIMEOUT) as response:
                status, final_url = response.status, response.geturl()
                final = urlparse(final_url)
                host = final.hostname or ""
                trusted = host in ALLOWED or host.endswith(".githubusercontent.com")
                if not 200 <= status < 300:
                    return url, False, str(status), "HTTP response outside 2xx", final_url
                if final.scheme != "https" or not trusted:
                    return url, False, str(status), "redirected to an untrusted host", final_url
                signature = response.read(4)
                if not signature.startswith(ZIP_SIGNATURES):
                    return url, False, str(status), f"response body is not a ZIP signature: {signature!r}", final_url
                return url, True, str(status), "HTTPS response and ZIP signature verified", final_url
        except urllib.error.HTTPError as exc:
            last_error = exc
            if (exc.code < 500 and exc.code not in {408, 425, 429}) or attempt + 1 >= RETRIES:
                break
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_error = exc
            if attempt + 1 >= RETRIES:
                break
        time.sleep(min(0.5 * (2 ** attempt), 3.0))
    return url, False, str(getattr(last_error, "code", "ERR")), str(last_error or "network error")[:240], url


def main() -> int:
    urls = sorted(catalog_urls())
    if not urls:
        raise SystemExit("No valid NutCracker ZIP archive URLs found.")
    print(f"Checking {len(urls)} unique ZIP links with {WORKERS} workers; timeout budget {MAX_SECONDS}s.", flush=True)
    results: list[tuple[str, bool, str, str, str]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = {pool.submit(check_url, u): u for u in urls}
        try:
            for future in concurrent.futures.as_completed(futures, timeout=MAX_SECONDS):
                url = futures[future]
                try:
                    results.append(future.result())
                except Exception as exc:
                    results.append((url, False, "ERR", f"worker error: {exc}"[:240], url))
        except concurrent.futures.TimeoutError:
            completed = {f for f in futures if f.done()}
            for future in completed:
                url = futures[future]
                try:
                    results.append(future.result())
                except Exception as exc:
                    results.append((url, False, "ERR", f"worker error: {exc}"[:240], url))
            for future, url in futures.items():
                if future not in completed:
                    future.cancel()
                    results.append((url, False, "TIMEOUT", "verification deadline exceeded", url))
    rows = {row[0]: row for row in results}
    verified = sorted(url for url, row in rows.items() if row[1])
    failures = [{"url": u, "status": row[2], "reason": row[3], "final_url": row[4]}
                for u, row in sorted(rows.items()) if not row[1]]
    for u in sorted(set(urls) - set(rows)):
        failures.append({"url": u, "status": "TIMEOUT", "reason": "verification did not complete", "final_url": u})
    timestamp = datetime.now(timezone.utc).isoformat()
    common = {"schema_version": 1, "source": "NutCracker Tools 1.8.2 / assets/Document.mlbytes",
              "catalog_url_count": len(urls), "verified_count": len(verified),
              "failed_count": len(failures), "verified_at": timestamp}
    write_results({**common, "verified_urls": verified}, {**common, "failures": failures})
    print(f"RESULT: {len(verified)}/{len(urls)} ZIP sources verified; {len(failures)} failed or timed out.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
