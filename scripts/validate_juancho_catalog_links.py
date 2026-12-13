from __future__ import annotations

import concurrent.futures
import json
import time
import urllib.error
import urllib.request
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Resources/Catalog"
TIMEOUT = 40
WORKERS = 12
RETRIES = 5
USER_AGENT = "REIN-Juancho-Catalog-Validator/1.0"


def read_json(name: str):
    return json.loads((CATALOG / name).read_text(encoding="utf-8"))


def valid_https(value: object) -> bool:
    if not isinstance(value, str) or not value.strip():
        return False
    parsed = urlparse(value.strip())
    return parsed.scheme == "https" and bool(parsed.netloc)


def is_zip_url(value: object) -> bool:
    if not valid_https(value):
        return False
    return Path(urlparse(str(value).strip()).path).suffix.lower() == ".zip"


def collect_package_links() -> list[tuple[str, str, str, str]]:
    rows: list[tuple[str, str, str, str]] = []

    def add(identifier: object, hero: object, skin: object, url: object) -> None:
        if is_zip_url(url):
            rows.append((str(identifier or url), str(hero or ""), str(skin or ""), str(url)))

    # All 900 regular hero-skin rows.
    for hero in read_json("skins.json").get("heroes", []):
        hero_name = hero.get("name") or hero.get("id")
        for skin in hero.get("skins", []):
            add(skin.get("id"), hero_name, skin.get("skin_name") or skin.get("name"), skin.get("script"))

    # All upgrade targets; unavailable/non-ZIP entries stay visible in the app but are not downloads.
    for group in read_json("skin_upgrades.json").get("skin_upgrades", []):
        for target in group.get("targets", []):
            add(target.get("id"), group.get("hero"), target.get("name") or target.get("id"), target.get("script"))

    # Custom/backup and meme records include both the group package and each target variant.
    for filename in ("juancho_masterkit_custom.json", "juancho_masterkit_meme.json"):
        for group in read_json(filename):
            hero_name = group.get("hero_name") or group.get("name")
            add(group.get("id"), hero_name, group.get("skin_name") or "Backup", group.get("script"))
            for target in group.get("targets", []):
                add(
                    target.get("id"),
                    target.get("hero_name") or hero_name,
                    target.get("skin_name") or target.get("name") or target.get("id"),
                    target.get("script"),
                )

    for item in read_json("juancho_masterkit_suggested.json"):
        add(
            item.get("id"),
            item.get("hero_name") or item.get("hero_id"),
            item.get("skin_name"),
            item.get("script"),
        )

    radiant = read_json("missnapokita_masterkit.json")["sources"]["masterkiter/radiantkits.json"]["data"]
    for item in radiant:
        add(item.get("id"), item.get("upgradable_skin") or "Radiant Kits", item.get("name"), item.get("script"))

    # Deduplicate network checks while preserving every logical row in the structural audit.
    by_url: dict[str, tuple[str, str, str, str]] = {}
    for row in rows:
        by_url.setdefault(row[3].lower(), row)
    return list(by_url.values())


def collect_hero_images() -> list[tuple[str, str]]:
    heroes = read_json("skins.json").get("heroes", [])
    images: list[tuple[str, str]] = []
    for hero in heroes:
        hero_name = str(hero.get("name") or hero.get("id") or "").strip()
        rows = hero.get("skins", [])
        image = next((row.get("image") for row in rows if valid_https(row.get("image"))), None)
        if image:
            images.append((hero_name, str(image)))
    return images


def request_bytes(url: str) -> tuple[int, str, bytes, str]:
    headers = {
        "User-Agent": USER_AGENT,
        "Range": "bytes=0-15",
    }
    request = urllib.request.Request(url, headers=headers, method="GET")
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        return response.status, response.headers.get("Content-Type", "").lower(), response.read(16), response.geturl()


def check_zip(row: tuple[str, str, str, str]):
    identifier, hero, skin, url = row
    last_error = None
    for attempt in range(RETRIES):
        try:
            status, _, sample, final_url = request_bytes(url)
            ok = 200 <= status < 300 and sample.startswith(b"PK")
            return {
                "kind": "zip",
                "id": identifier,
                "hero": hero,
                "skin": skin,
                "ok": ok,
                "detail": "ZIP signature OK" if ok else f"HTTP {status}, signature={sample[:8]!r}",
                "url": url,
                "final_url": final_url,
            }
        except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError) as exc:
            last_error = str(exc)[:200]
            if attempt + 1 < RETRIES:
                time.sleep(min(0.75 * (2 ** attempt), 8.0))
    return {
        "kind": "zip",
        "id": identifier,
        "hero": hero,
        "skin": skin,
        "ok": False,
        "detail": last_error or "request failed",
        "url": url,
        "final_url": url,
    }


def image_signature(sample: bytes) -> bool:
    return (
        sample.startswith(b"\xff\xd8\xff")       # JPEG
        or sample.startswith(b"\x89PNG\r\n\x1a\n") # PNG
        or sample.startswith((b"GIF87a", b"GIF89a"))
        or (sample.startswith(b"RIFF") and sample[8:12] == b"WEBP")
        or sample.startswith(b"BM")                 # BMP
        or sample.startswith(b"\x00\x00\x01\x00") # ICO
    )


def check_image(row: tuple[str, str]):
    hero, url = row
    last_error = None
    for attempt in range(RETRIES):
        try:
            status, content_type, sample, final_url = request_bytes(url)
            ok = 200 <= status < 300 and (
                content_type.startswith("image/") or image_signature(sample)
            )
            return {
                "kind": "hero-image",
                "id": hero,
                "hero": hero,
                "skin": "",
                "ok": ok,
                "detail": "image response OK" if ok else f"HTTP {status}, content-type={content_type}, signature={sample[:8]!r}",
                "url": url,
                "final_url": final_url,
            }
        except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError) as exc:
            last_error = str(exc)[:200]
            if attempt + 1 < RETRIES:
                time.sleep(min(0.75 * (2 ** attempt), 8.0))
    return {
        "kind": "hero-image",
        "id": hero,
        "hero": hero,
        "skin": "",
        "ok": False,
        "detail": last_error or "request failed",
        "url": url,
        "final_url": url,
    }


def main() -> None:
    package_rows = collect_package_links()
    image_rows = collect_hero_images()
    assert package_rows, "No direct Juancho ZIP links were found."
    assert len(image_rows) == 131, f"Expected 131 hero image endpoints, got {len(image_rows)}"

    tasks = [("zip", row) for row in package_rows] + [("image", row) for row in image_rows]
    print(
        f"Checking {len(package_rows)} unique Juancho ZIP URLs and "
        f"{len(image_rows)} hero images with up to {WORKERS} workers..."
    )

    def run(task):
        kind, row = task
        return check_zip(row) if kind == "zip" else check_image(row)

    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        results = list(pool.map(run, tasks))

    failures = [result for result in results if not result["ok"]]
    zip_passed = sum(1 for result in results if result["kind"] == "zip" and result["ok"])
    image_passed = sum(1 for result in results if result["kind"] == "hero-image" and result["ok"])

    for result in failures:
        print(
            f"FAIL | {result['kind']} | {result['hero']} | {result['skin']} | "
            f"{result['detail']} | {result['url']}"
        )

    report = {
        "schema_version": 1,
        "zip_urls_checked": len(package_rows),
        "zip_signatures_passed": zip_passed,
        "hero_images_checked": len(image_rows),
        "hero_images_passed": image_passed,
        "failures": failures,
    }
    (ROOT / "juancho_catalog_validation.json").write_text(
        json.dumps(report, indent=2), encoding="utf-8"
    )
    print(
        f"JUANCHO LIVE VALIDATION: {zip_passed}/{len(package_rows)} ZIP signatures; "
        f"{image_passed}/{len(image_rows)} hero images; {len(failures)} failures."
    )
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
