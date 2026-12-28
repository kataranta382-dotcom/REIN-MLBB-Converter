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

# Normalize known NutCracker links that were malformed or slow through GitHub's
# redirect endpoint. The target paths were verified to exist in their source repos.
ARCHIVE_URL_REWRITES = {
    "https://github.com/Mexi23/SuppD/raw/main/angela_def_sanrio.zip":
        "https://raw.githubusercontent.com/Mexi23/SuppD/main/angela_def_sanrio.zip",
    "https://github.com/azizboy2007/KAIZERUSDSKTOP2026/elite/main/FREYA%20ELITE%20TO%20STARLIGHT.zip":
        "https://raw.githubusercontent.com/azizboy2007/KAIZERUSDSKTOP2026/main/FREYA%20ELITE%20TO%20STARLIGHT.zip",
    "https://github.com/azizboy2007/KAIZERUSDSKTOP2026/raw/main/ALUCARD%20BASIC%20TO%20LEGEND.zip":
        "https://raw.githubusercontent.com/azizboy2007/KAIZERUSDSKTOP2026/main/ALUCARD%20BASIC%20TO%20LEGEND.zip",
    "https://github.com/azizboy2007/ZXHub-F1/virus/main/Selena%20Starlight%20to%20Virus.zip":
        "https://raw.githubusercontent.com/azizboy2007/ZXHub-F1/main/Selena%20Starlight%20to%20Virus.zip",
    "https://github.com/tin0521/mm/raw/main/irithel_checkered.zip":
        "https://raw.githubusercontent.com/tin0521/mm/main/irithel_checkered.zip",
}


def normalize_archive_url(raw: object) -> str:
    value = str(raw or "").strip()
    return ARCHIVE_URL_REWRITES.get(value, value)


def repair_catalog_archive_urls(catalog: dict) -> dict:
    for hero in catalog.get("heroes", []):
        for skin in hero.get("skins", []):
            if skin.get("backupArchive"):
                skin["backupArchive"] = normalize_archive_url(skin["backupArchive"])
            for upgrade in skin.get("upgrades", []):
                if upgrade.get("archive"):
                    upgrade["archive"] = normalize_archive_url(upgrade["archive"])
    return catalog
ZIP_SIGNATURES = (b"PK\x03\x04", b"PK\x05\x06", b"PK\x07\x08")


def load_catalog() -> dict:
    parts = [CATALOG_DIR / f"rein_skins_3_catalog_part_{i:02d}.bin" for i in range(1, 11)]
    missing = [str(p) for p in parts if not p.is_file()]
    if missing:
        raise SystemExit(f"Missing compressed NutCracker catalog resources: {missing}")
    catalog = json.loads(zlib.decompress(b"".join(p.read_bytes() for p in parts)).decode("utf-8"))
    return repair_catalog_archive_urls(catalog)


def catalog_urls() -> set[str]:
    root = load_catalog()
    result: set[str] = set()

    def add_archive(raw: object) -> None:
        value = normalize_archive_url(raw)
        if not value:
            return
        parsed = urlparse(value)
        if parsed.scheme == "https" and parsed.hostname in ALLOWED and parsed.path.lower().endswith(".zip"):
            result.add(value)

    for hero in root.get("heroes", []):
        for skin in hero.get("skins", []):
            add_archive(skin.get("backupArchive", ""))
            for upgrade in skin.get("upgrades", []):
                add_archive(upgrade.get("archive", ""))

    # REIN overlays these explicit original -> replacement mappings on top of the
    # archived NutCracker catalog. Audit every ZIP URL that the app can expose.
    upgrade_path = CATALOG_DIR / "skin_upgrades.json"
    if upgrade_path.is_file():
        upgrade_catalog = json.loads(upgrade_path.read_text(encoding="utf-8"))
        for group in upgrade_catalog.get("skin_upgrades", []):
            if group.get("enabled") is False:
                continue
            for target in group.get("targets", []):
                if target.get("enabled") is False or target.get("type") != "upgrade":
                    continue
                add_archive(target.get("script"))

    skin_library_path = CATALOG_DIR / "skins.json"
    if skin_library_path.is_file():
        skin_library = json.loads(skin_library_path.read_text(encoding="utf-8"))
        for hero in skin_library.get("heroes", []):
            for skin in hero.get("skins", []):
                if skin.get("enabled") is not False:
                    add_archive(skin.get("script"))

    suggested_path = CATALOG_DIR / "missnapokita_hero_suggested.json"
    if suggested_path.is_file():
        for item in json.loads(suggested_path.read_text(encoding="utf-8")):
            if item.get("enabled") is not False:
                add_archive(item.get("script"))

    unreleased_path = CATALOG_DIR / "unreleased.json"
    if unreleased_path.is_file():
        unreleased = json.loads(unreleased_path.read_text(encoding="utf-8"))
        for item in unreleased.get("items", []):
            script = str(item.get("script") or "")
            if item.get("enabled") is not False and "unfinished" not in script.lower():
                add_archive(script)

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



def use_cached_manifest(manifest_path: str, report_path: str) -> None:
    """Reuse the same-commit source-check audit instead of repeating the live ZIP scan."""
    manifest_file = Path(manifest_path)
    report_file = Path(report_path)
    if not manifest_file.is_file() or not report_file.is_file():
        raise SystemExit("Cached NutCracker verification manifest or report is missing.")

    manifest_payload = json.loads(manifest_file.read_text(encoding="utf-8"))
    report_payload = json.loads(report_file.read_text(encoding="utf-8"))
    source_urls = catalog_urls()
    verified_urls = manifest_payload.get("verified_urls")
    if not isinstance(verified_urls, list):
        raise SystemExit("Cached NutCracker verification manifest has no verified_urls array.")

    verified = sorted(set(str(url) for url in verified_urls))
    unknown = set(verified) - source_urls
    if unknown:
        raise SystemExit(f"Cached NutCracker manifest contains {len(unknown)} URLs not present in this commit's catalog.")
    if int(manifest_payload.get("catalog_url_count", -1)) != len(source_urls):
        raise SystemExit("Cached NutCracker manifest was generated from a different catalog revision.")
    if int(manifest_payload.get("verified_count", -1)) != len(verified):
        raise SystemExit("Cached NutCracker manifest verified_count does not match its URL list.")

    failures = report_payload.get("failures")
    if not isinstance(failures, list):
        raise SystemExit("Cached NutCracker verification report has no failures array.")
    if int(report_payload.get("catalog_url_count", -1)) != len(source_urls):
        raise SystemExit("Cached NutCracker report was generated from a different catalog revision.")
    if int(report_payload.get("failed_count", -1)) != len(failures):
        raise SystemExit("Cached NutCracker report failed_count does not match its failure list.")

    write_results({**manifest_payload, "verified_urls": verified}, report_payload)
    print(
        f"REUSED SAME-COMMIT NUTCRACKER AUDIT: {len(verified)}/{len(source_urls)} "
        "ZIP sources verified; no duplicate live scan required.",
        flush=True,
    )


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
    cached_manifest = os.environ.get("REIN_SKINS_3_VERIFIED_MANIFEST")
    if cached_manifest:
        cached_report = os.environ.get(
            "REIN_SKINS_3_VALIDATION_REPORT",
            str(Path(cached_manifest).with_name("rein_skins_3_validation_report.json")),
        )
        use_cached_manifest(cached_manifest, cached_report)
        return 0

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
