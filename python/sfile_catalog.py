#!/usr/bin/env python3
"""Index MLBB skin/cosmetic archives from public SFile profile pages.

Reads public listing pages only. It does not bypass CAPTCHA, advertising,
login, rate limits, or any other SFile download protection.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import time
from html.parser import HTMLParser
from urllib.error import HTTPError, URLError
from urllib.parse import urljoin, urlparse
from urllib.request import Request, urlopen

PROFILES = {
    "script-skin-mlbb": "https://sfile.co/user/714766/files",
    "heaven-script-official": "https://sfile.co/user/7938361774678948/files",
}
CATEGORIES = {
    "radiant_kit": ("radiant",),
    "recall": ("recall",),
    "hero_catalog": (
        "heroes.json", "hero catalog", "hero list", "hero database",
        "hero-costumes.json", "hero-costumes", "heroes catalog",
    ),
    "skin_catalog": (
        "skin catalog", "skin database", "skin list", "skin-tags.json",
        "skin-tags", "preparations.json",
    ),
    "hero_resource": (
        "portrait", "hero icon", "hero icons", "hero config", "hero resource",
        "hero mapping",
    ),
    "hero_skin": (
        "skin", "default", "basic", "elite", "starlight", "collector", "legend",
        "epic", "special", "aspirant", "lightborn", "luckybox", "lucky box",
        "annual starlight", "zodiac", "sanrio", "exorcist", "neobeast", "jjk",
        "jujutsu", "naruto", "transformers", "saber", "venom", "blazing", "msc",
        "m-series", "prime", "summer", "christmas", "valentine", "dragon tamer",
        "dawning stars", "mistbender", "soul vessel", "soul vessels", "skylark",
    ),
}
SKIP_TERMS = ("codm", "call of duty", "pubg", "free fire", "genshin", "roblox")


class ListingParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self._href = None
        self._text = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            href = dict(attrs).get("href")
            if href:
                self._href, self._text = href, []

    def handle_data(self, data):
        if self._href is not None:
            self._text.append(data)

    def handle_endtag(self, tag):
        if tag == "a" and self._href is not None:
            label = " ".join(" ".join(self._text).split())
            self.links.append((self._href, label))
            self._href, self._text = None, []


def get(url: str, delay: float) -> str:
    request = Request(
        url,
        headers={"User-Agent": "REIN-MLBB-Catalog/1.0 (public listing reader)"},
    )
    try:
        with urlopen(request, timeout=25) as response:
            body = response.read()
            charset = response.headers.get_content_charset() or "utf-8"
            page = body.decode(charset, errors="replace")
    except (HTTPError, URLError, TimeoutError) as exc:
        raise RuntimeError(f"Could not read {url}: {exc}") from exc
    time.sleep(max(0.0, delay))
    return page


def classify(title: str):
    low = title.casefold()
    if any(term in low for term in SKIP_TERMS):
        return None
    for category, terms in CATEGORIES.items():
        if any(term in low for term in terms):
            return category
    if re.search(r"\b(default|basic|elite|epic|special|starlight|collector|legend)\b", low):
        return "hero_skin"
    return None


def page_count(html: str) -> int:
    # SFile may omit the visible "Page X of Y" label while still exposing
    # numbered pagination links. Prefer the explicit total, then infer the
    # last page number from those links instead of silently scanning page 1.
    match = re.search(r"Page\\s+\\d+\\s+of\\s+(\\d+)", html, re.I)
    if match:
        return int(match.group(1))
    page_numbers = [int(value) for value in re.findall(r"[?&]page=(\\d+)", html, re.I)]
    return max(page_numbers, default=1)


def page_url(base_url: str, page_no: int) -> str:
    if re.search(r"([?&])page=\d+", base_url):
        return re.sub(r"([?&])page=\d+", lambda m: m.group(1) + f"page={page_no}", base_url)
    return base_url + ("&" if "?" in base_url else "?") + f"page={page_no}"


def scan_profile(profile_name: str, base_url: str, max_pages: int | None, delay: float):
    first_url = page_url(base_url, 1)
    first = get(first_url, delay)
    total_pages = page_count(first)
    if max_pages:
        total_pages = min(total_pages, max_pages)
    found = {}
    for page_no in range(1, total_pages + 1):
        html = first if page_no == 1 else get(page_url(base_url, page_no), delay)
        parser = ListingParser()
        parser.feed(html)
        for href, label in parser.links:
            title = label.strip()
            path = urlparse(href).path
            if not re.fullmatch(r"/[A-Za-z0-9_-]{8,}", path):
                continue
            if not title or title.casefold() in {"image", "download file", "previous", "next"}:
                continue
            category = classify(title)
            if category is None:
                continue
            url = urljoin("https://sfile.co", href)
            found[url] = {
                "profile": profile_name,
                "title": title,
                "category": category,
                "detail_url": url,
            }
    return list(found.values()), total_pages


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", choices=["all", *PROFILES], default="all")
    parser.add_argument("--max-pages", type=int, help="Limit pages while testing")
    parser.add_argument("--delay", type=float, default=0.5, help="Seconds between requests")
    parser.add_argument("--output", default="sfile_mlbb_catalog.json")
    args = parser.parse_args()

    selected = PROFILES if args.profile == "all" else {args.profile: PROFILES[args.profile]}
    results, summary, errors = [], {}, {}
    for name, url in selected.items():
        print(f"Scanning {name}: {url}", file=sys.stderr)
        try:
            items, pages = scan_profile(name, url, args.max_pages, args.delay)
            results.extend(items)
            summary[name] = {"pages_scanned": pages, "matched_files": len(items)}
        except RuntimeError as exc:
            errors[name] = str(exc)
            summary[name] = {"pages_scanned": 0, "matched_files": 0, "status": "unavailable"}
            print(f"WARNING: {name}: {exc}", file=sys.stderr)

    payload = {
        "source": "public SFile profile listings",
        "scope": [
            "MLBB hero skins", "Radiant Kits", "Recall effects/kits",
            "hero/skin catalogs", "hero portraits/config/resources",
        ],
        "summary": summary,
        "errors": errors,
        "items": sorted(
            results,
            key=lambda item: (
                item["profile"], item["category"], item["title"].casefold()
            ),
        ),
    }
    with open(args.output, "w", encoding="utf-8") as output:
        json.dump(payload, output, ensure_ascii=False, indent=2)
        output.write("\n")
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    print(f"Saved {len(results)} matching entries to {args.output}")
    if errors and not results:
        raise SystemExit("No profile could be scanned; see errors in the JSON report.")


if __name__ == "__main__":
    main()
