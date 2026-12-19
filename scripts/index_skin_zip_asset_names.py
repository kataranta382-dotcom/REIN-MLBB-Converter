#!/usr/bin/env python3
"""Index *_add member names from bundled skin ZIP URLs using HTTP byte ranges.

Only ZIP end-record/central-directory bytes are requested. The scanner never
extracts, modifies, or republishes the game assets.
"""
from __future__ import annotations

import concurrent.futures
import json
import re
import struct
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

CATALOG = Path("ios/Resources/Catalog/skins.json")
OUTPUT = Path("ios/Resources/Catalog/skin_zip_asset_index.json")
UA = "REIN-Skin-ZIP-Index/1.0"
TIMEOUT = 8
WORKERS = 24
RETRIES = 1
MAX_SCAN_SECONDS = 120
MAX_DIRECTORY_BYTES = 16 * 1024 * 1024
MAX_RANGE_BYTES = 16 * 1024 * 1024


class ZIPIndexError(Exception):
    pass


def _u16(data: bytes, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def _u32(data: bytes, offset: int) -> int:
    return struct.unpack_from("<I", data, offset)[0]


def _u64(data: bytes, offset: int) -> int:
    return struct.unpack_from("<Q", data, offset)[0]


def is_android_h_base_skin_asset(name: str) -> bool:
    """Accept only hero skin files directly beneath Art/android/h; reject high/low variants."""
    normalized = name.replace("\\", "/")
    parts = [part.casefold() for part in normalized.split("/") if part]
    try:
        art_index = parts.index("art")
    except ValueError:
        return False
    if parts[art_index + 1:art_index + 3] != ["android", "h"]:
        return False
    basename = normalized.rsplit("/", 1)[-1]
    lower = basename.casefold()
    suffix = "." + lower.rsplit(".", 1)[-1] if "." in lower else ""
    if suffix not in {"", ".add"}:
        return False
    stem = lower[:-len(suffix)] if suffix else lower
    if not stem.startswith("hero_") or "_skin" not in stem:
        return False
    if re.search(r"(?:^|_)(?:high|low)(?:_|$)", stem):
        return False
    return True


def parse_central_directory(directory: bytes, entry_count: int) -> list[str]:
    """Return exact base hero-skin paths from Art/android/h only."""
    names: set[str] = set()
    cursor = 0
    for _ in range(entry_count):
        if cursor + 46 > len(directory) or _u32(directory, cursor) != 0x02014B50:
            raise ZIPIndexError("invalid central-directory entry")
        name_len = _u16(directory, cursor + 28)
        extra_len = _u16(directory, cursor + 30)
        comment_len = _u16(directory, cursor + 32)
        start = cursor + 46
        end = start + name_len
        next_cursor = end + extra_len + comment_len
        if end > len(directory) or next_cursor > len(directory):
            raise ZIPIndexError("truncated central-directory filename")
        raw_name = directory[start:end]
        try:
            name = raw_name.decode("utf-8")
        except UnicodeDecodeError:
            name = raw_name.decode("cp437")
        if is_android_h_base_skin_asset(name):
            names.add(name.replace("\\", "/"))
        cursor = next_cursor
    return sorted(names, key=str.casefold)


def _request_range(url: str, header: str) -> tuple[bytes, int, int, int]:
    last_error: Exception | None = None
    for attempt in range(RETRIES):
        request = urllib.request.Request(
            url,
            headers={"User-Agent": UA, "Range": header, "Accept-Encoding": "identity"},
            method="GET",
        )
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
                if response.status != 206:
                    raise ZIPIndexError(f"range unsupported (HTTP {response.status})")
                content_range = response.headers.get("Content-Range", "")
                match = re.fullmatch(r"bytes (\d+)-(\d+)/(\d+)", content_range.strip())
                if not match:
                    raise ZIPIndexError("missing or invalid Content-Range")
                start, end, total = map(int, match.groups())
                length = end - start + 1
                if length < 0 or length > MAX_RANGE_BYTES:
                    raise ZIPIndexError("range response exceeds safety limit")
                data = response.read(length + 1)
                if len(data) != length:
                    raise ZIPIndexError("truncated range response")
                return data, start, end, total
        except (urllib.error.URLError, TimeoutError, OSError, ZIPIndexError) as exc:
            last_error = exc
            if isinstance(exc, ZIPIndexError) and "range unsupported" in str(exc):
                break
            if attempt + 1 < RETRIES:
                time.sleep(0.4 * (attempt + 1))
    raise ZIPIndexError(str(last_error or "range request failed")[:180])


def scan_zip_url(url: str) -> dict:
    """Fetch the ZIP tail and central directory, then extract add-member names."""
    try:
        tail, tail_start, tail_end, total_size = _request_range(url, "bytes=-65557")
        if total_size < 22 or tail_end + 1 != total_size:
            raise ZIPIndexError("invalid ZIP tail response")

        eocd = None
        for offset in range(len(tail) - 22, -1, -1):
            if tail[offset:offset + 4] != b"PK\x05\x06":
                continue
            comment_len = _u16(tail, offset + 20)
            if offset + 22 + comment_len == len(tail):
                eocd = offset
                break
        if eocd is None:
            raise ZIPIndexError("ZIP end-of-central-directory not found")

        disk_number = _u16(tail, eocd + 4)
        directory_disk = _u16(tail, eocd + 6)
        entries_on_disk = _u16(tail, eocd + 8)
        entry_count = _u16(tail, eocd + 10)
        directory_size = _u32(tail, eocd + 12)
        directory_offset = _u32(tail, eocd + 16)
        if disk_number != 0 or directory_disk != 0 or entries_on_disk != entry_count:
            raise ZIPIndexError("multi-disk ZIP is not supported")

        if entry_count == 0xFFFF or directory_size == 0xFFFFFFFF or directory_offset == 0xFFFFFFFF:
            locator = eocd - 20
            if locator < 0 or tail[locator:locator + 4] != b"PK\x06\x07":
                raise ZIPIndexError("ZIP64 locator missing")
            zip64_offset = _u64(tail, locator + 8)
            zip64_data, zip64_start, _, _ = _request_range(
                url, f"bytes={zip64_offset}-{zip64_offset + 55}"
            )
            if zip64_start != zip64_offset or len(zip64_data) < 56 or zip64_data[:4] != b"PK\x06\x06":
                raise ZIPIndexError("ZIP64 end record unavailable")
            entry_count = _u64(zip64_data, 32)
            directory_size = _u64(zip64_data, 40)
            directory_offset = _u64(zip64_data, 48)

        if entry_count > 100_000 or directory_size > MAX_DIRECTORY_BYTES:
            raise ZIPIndexError("central directory exceeds safety limits")
        if directory_size == 0 and entry_count == 0:
            names: list[str] = []
        elif directory_offset >= tail_start and directory_offset + directory_size <= tail_start + len(tail):
            local_start = int(directory_offset - tail_start)
            names = parse_central_directory(
                tail[local_start:local_start + int(directory_size)], int(entry_count)
            )
        else:
            directory, received_start, _, _ = _request_range(
                url, f"bytes={directory_offset}-{directory_offset + directory_size - 1}"
            )
            if received_start != directory_offset or len(directory) != directory_size:
                raise ZIPIndexError("central-directory range did not match ZIP offsets")
            names = parse_central_directory(directory, int(entry_count))

        return {
            "scanStatus": "indexed" if names else "no_add_entries",
            "assetFiles": names[:80],
            "assetFileCount": len(names),
            "message": None,
        }
    except Exception as exc:
        message = str(exc).replace("\\n", " ")[:180]
        status = "range_unsupported" if "range unsupported" in message else "unavailable"
        return {
            "scanStatus": status,
            "assetFiles": [],
            "assetFileCount": 0,
            "message": message,
        }


def main() -> None:
    root = json.loads(CATALOG.read_text(encoding="utf-8"))
    tasks: list[dict] = []
    seen_urls: set[str] = set()
    for hero in root.get("heroes", []):
        hero_id = str(hero.get("id") or "").strip()
        hero_name = str(hero.get("name") or "").strip()
        for skin in hero.get("skins", []):
            skin_key = str(skin.get("id") or skin.get("skin_id") or "").strip()
            skin_name = str(skin.get("skin_name") or skin.get("name") or skin_key).strip()
            url = str(skin.get("script") or "").strip()
            parsed = urllib.parse.urlsplit(url)
            if not hero_id or not skin_key or parsed.scheme != "https" or not parsed.netloc or not parsed.path.lower().endswith(".zip"):
                continue
            if url.casefold() in seen_urls:
                continue
            seen_urls.add(url.casefold())
            tasks.append({
                "heroId": hero_id,
                "heroName": hero_name,
                "skinKey": skin_key,
                "skinName": skin_name,
                "archiveURL": url,
                "archiveFileName": parsed.path.rsplit("/", 1)[-1],
            })

    print(f"Indexing ZIP central directories for {len(tasks)} unique hero-skin packages (HTTP Range only)…")
    results: dict[str, dict] = {}
    pool = concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS)
    futures = {pool.submit(scan_zip_url, item["archiveURL"]): item for item in tasks}
    completed: set[concurrent.futures.Future] = set()
    timed_out = False
    try:
        for future in concurrent.futures.as_completed(futures, timeout=MAX_SCAN_SECONDS):
            completed.add(future)
            item = futures[future]
            try:
                results[item["archiveURL"].casefold()] = future.result()
            except Exception as exc:
                results[item["archiveURL"].casefold()] = {
                    "scanStatus": "unavailable", "assetFiles": [], "assetFileCount": 0,
                    "message": str(exc)[:180],
                }
    except concurrent.futures.TimeoutError:
        timed_out = True
        for future, item in futures.items():
            if future in completed:
                continue
            future.cancel()
            results[item["archiveURL"].casefold()] = {
                "scanStatus": "timed_out", "assetFiles": [], "assetFileCount": 0,
                "message": "ZIP indexing deadline exceeded",
            }
    finally:
        pool.shutdown(wait=False, cancel_futures=True)

    entries = []
    for item in tasks:
        result = results.get(item["archiveURL"].casefold(), {
            "scanStatus": "unavailable", "assetFiles": [], "assetFileCount": 0,
            "message": "ZIP indexing did not return a result",
        })
        entries.append({**item, **result})

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(
        json.dumps({
            "schema_version": 1,
            "scan_method": "HTTP Range ZIP central-directory inspection",
            "package_count": len(entries),
            "indexed": sum(e["scanStatus"] == "indexed" for e in entries),
            "no_add_entries": sum(e["scanStatus"] == "no_add_entries" for e in entries),
            "unavailable": sum(e["scanStatus"] not in {"indexed", "no_add_entries"} for e in entries),
            "timed_out": timed_out,
            "entries": entries,
        }, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(
        f"ZIP ASSET INDEX: {len(entries)} packages • "
        f"{sum(e['scanStatus'] == 'indexed' for e in entries)} with base H-folder skin assets • "
        f"{sum(e['scanStatus'] == 'no_add_entries' for e in entries)} without base H-folder skin assets • "
        f"{sum(e['scanStatus'] not in {'indexed', 'no_add_entries'} for e in entries)} unavailable."
    )
    print(f"Wrote {OUTPUT}.")


if __name__ == "__main__":
    main()
