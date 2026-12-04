#!/usr/bin/env python3
"""Index MLBB skin/cosmetic archives from public SFile profile pages.

This tool only reads public listing/detail pages. It does not bypass CAPTCHA,
advertising, login, rate limits, or other SFile download protections.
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
    "hero_skin": ("skin", "default", "basic", "elite", "starlight", "collector",
                  "legend", "epic", "special", "aspirant", "lightborn", "luckybox",
                  "lucky box", "annual starlight", "zodiac", "sanrio", "exorcist",
                  "neobeast", "jjk", "jujutsu", "naruto", "transformers", "saber",
                  "venom", "blazing", "msc", "m-series", "prime", "summer",
                  "christmas", "valentine", "dragon tamer", "dawning stars",
                  "mistbender", "soul vessel", "soul vessels", "skylark"),
    "radiant_kit": ("radiant", "radiant kit"),
    "recall": ("recall", "recall effect", "recall kit"),
    "hero_catalog": ("heroes.json", "hero catalog", "hero list", "hero database",
                     "hero-costumes.json", "hero-costumes", "heroes catalog"),
    "skin_catalog": ("skin catalog", "skin database", "skin list", "skin-tags.json",
                     "skin-tags", "preparations.json"),
    "hero_resource": ("portrait", "hero icon", "hero icons", "hero config",
                      "hero resource", "hero mapping"),
}
ARCHIVE_EXTENSIONS = (".zip", ".7z", ".rar", ".unity3d", ".bundle", ".bytes", ".json")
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


def get(url: str, delay: float = 0.35) -> str:
    req = Request(url, headers={"User-Agent": "REIN-MLBB-Catalog/1.0 (+public listing reader)"})
    try:
        with urlopen(req, timeout=25) as response:
            body = response.read()
            charset = response.headers.get_content_charset() or "utf-8"
            page = body.decode(charset, errors="replace")
    except (HTTPError, URLError, TimeoutError) as exc:
        raise RuntimeError(f"Could not read {url}: {exc}") from exc
    time.sleep(delay)
    return page


def classify(title: str):
    low = title.casefold()
    if any(term in low for term in SKIP_TERMS):
        return None
    for category, terms in CATEGORIES.items():
        if any(term in low for term in terms):
            return category
    # A skin-style filename often has a hero name followed by a skin tier/name.
    if re.search(r"\b(default|basic|elite|epic|special|starlight|collector|legend)\b", low):
        return "hero_skin"
    return None


def page_count(html: str) -> int:
    match = re.search(r"Page\s+\d+\s+of\s+(\d+)", html, re.I)
    return int(match.group(1)) if match else 1


def scan_profile(profile_name: str, base_url: str, max_pages: int | None):
    first = get(base_url)
    total_pages = page_count(first)
    if max_pages:
        total_pages = min(total_pages, max_pages)
    found = {}
    for page_no in range(1, total_pages + 1):
        page_url = re.sub(r"([?&])page=\d+", r"\1page=" + str(page_no), base_url)
        if "page=" not in page_url:
            page_url += ("&" if "?" in page_url else "?") + f"page={page_no}"
        html = first if page_no == 1 else get(page_url)
        parser = ListingParser()
        parser.feed(html)
        for href, label in parser.links:
            title = label.strip()
            path = urlparse(href).path
            # File detail links use short SFile slugs; ignore nav, image and category links.
            if not re.fullmatch(r"/[A-Za-z0-9_-]{8,}", path):
                continue
            if not title or title.casefold() in {"image", "download file", "previous", "next"}:
                continue
            category = classify(title)
            if not category:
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
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--profile", choices=["all", *PROFILES], default="all")
    ap.add_argument("--max-pages", type=int, help="Limit pages while testing")
    ap.add_argument("--delay", type=float, default=0.35, help="Seconds between page requests")
    ap.add_argument("--output", default="sfile_mlbb_catalog.json")
    args = ap.parse_args()

    selected = PROFILES if args.profile == "all" else {args.profile: PROFILES[args.profile]}
    results, summary = [], {}
    for name, url in selected.items():
        print(f"Scanning {name}: {url}", file=sys.stderr)
        # Keep requests polite; never attempt to solve or evade access challenges.
        items, pages = scan_profile(name, url, args.max_pages)
        results.extend(items)
        summary[name] = {"pages_scanned": pages, "matched_files": len(items)}

    payload = {
        "source": "public SFile profile listings",
        "scope": ["MLBB hero skins", "Radiant Kits", "Recall effects/kits",
                  "hero/skin catalogs", "hero portraits/config/resources"],
        "summary": summary,
        "items": sorted(results, key=lambda x: (x["profile"], x["category"], x["title"].casefold())),
    }
    with open(args.output, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    print(f"Saved {len(results)} matching entries to {args.output}")


if __name__ == "__main__":
    main()
