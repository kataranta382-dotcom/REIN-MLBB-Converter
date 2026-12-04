#!/usr/bin/env python3
"""Read public DapurScript MLBB hero and post listings and index published ZIP links.

This reader follows public pages and links only. It does not bypass ads, CAPTCHA,
login, short-link gates, rate limits, or download protections.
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

BASE = "https://dapurscript.com/"
HERO_INDEX = urljoin(BASE, "hero")
USER_AGENT = "REIN-MLBB-Catalog/1.0 (public listing reader)"


class PageParser(HTMLParser):
    """Collect visible anchor text and links from a page."""

    def __init__(self):
        super().__init__()
        self.links = []
        self._href = None
        self._parts = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            href = dict(attrs).get("href")
            if href:
                self._href = href
                self._parts = []

    def handle_data(self, data):
        if self._href is not None:
            self._parts.append(data)

    def handle_endtag(self, tag):
        if tag == "a" and self._href is not None:
            label = " ".join(" ".join(self._parts).split())
            self.links.append((self._href, label))
            self._href = None
            self._parts = []


def get(url: str, delay: float) -> str:
    request = Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urlopen(request, timeout=25) as response:
            charset = response.headers.get_content_charset() or "utf-8"
            body = response.read().decode(charset, errors="replace")
    except (HTTPError, URLError, TimeoutError) as exc:
        raise RuntimeError(f"Could not read {url}: {exc}") from exc
    time.sleep(max(0.0, delay))
    return body


def parse_links(html: str, page_url: str):
    parser = PageParser()
    parser.feed(html)
    return [(urljoin(page_url, href), label) for href, label in parser.links]


def is_site_path(url: str, prefix: str) -> bool:
    parsed = urlparse(url)
    return parsed.netloc.lower() in {"dapurscript.com", "www.dapurscript.com"} and parsed.path.startswith(prefix)


def category_for(title: str, post_url: str = "") -> str:
    value = (title + " " + post_url).casefold()
    if "radiant kit" in value or "radiant-kit" in value:
        return "radiant_kit"
    if "recall" in value:
        return "recall"
    return "hero_skin"


def hero_pages(html: str, page_url: str = HERO_INDEX):
    found = {}
    for url, label in parse_links(html, page_url):
        if is_site_path(url, "/hero/") and urlparse(url).path.count("/") == 2:
            found[url] = label.strip() or urlparse(url).path.rsplit("/", 1)[-1]
    return found


def post_links(html: str, page_url: str):
    found = {}
    for url, label in parse_links(html, page_url):
        if is_site_path(url, "/post/"):
            found[url] = label.strip()
    return found


def download_options(html: str, page_url: str):
    options = []
    seen = set()
    for url, label in parse_links(html, page_url):
        host = urlparse(url).netloc.lower()
        text = label.strip()
        if host not in {"sfile.co", "www.sfile.co"}:
            continue
        if url in seen:
            continue
        seen.add(url)
        options.append({
            "label": text or "Download link",
            "url": url,
            "host": host,
        })
    return options


def scan(delay: float = 0.5, max_heroes: int | None = None, max_posts: int | None = None):
    errors = {}
    homepage = get(BASE, delay)
    index = get(HERO_INDEX, delay)
    heroes = hero_pages(index)
    if not heroes:
        raise RuntimeError("No hero profile links were found on the DapurScript hero index.")
    if max_heroes:
        heroes = dict(list(heroes.items())[:max_heroes])

    posts = post_links(homepage, BASE)
    try:
        trending_url = urljoin(BASE, "trending")
        posts.update(post_links(get(trending_url, delay), trending_url))
    except RuntimeError as exc:
        errors["trending"] = str(exc)

    hero_post_map = {}
    for hero_url, hero_name in heroes.items():
        try:
            links = post_links(get(hero_url, delay), hero_url)
            for post_url, title in links.items():
                posts.setdefault(post_url, title)
                hero_post_map.setdefault(post_url, hero_name)
        except RuntimeError as exc:
            errors[hero_url] = str(exc)

    if max_posts and max_posts > 0:
        posts = dict(list(posts.items())[:max_posts])
        hero_post_map = {url: name for url, name in hero_post_map.items() if url in posts}

    items = []
    fetched_pages = {}
    for post_url, listing_title in posts.items():
        try:
            if post_url not in fetched_pages:
                fetched_pages[post_url] = get(post_url, delay)
            html = fetched_pages[post_url]
            title = listing_title or post_url.rstrip("/").rsplit("/", 1)[-1]
            parsed = PageParser()
            parsed.feed(html)
            heading = []
            for href, label in parsed.links:
                if label and label.casefold().startswith(("script skin", "script efek", "download script")):
                    heading.append(label)
            if heading:
                title = heading[0]
            options = download_options(html, post_url)
            items.append({
                "source": "DapurScript",
                "title": title,
                "category": category_for(title, post_url),
                "hero": hero_post_map.get(post_url),
                "post_url": post_url,
                "download_options": options,
                "download_option_count": len(options),
                "has_published_zip_links": bool(options),
            })
        except RuntimeError as exc:
            errors[post_url] = str(exc)

    items.sort(key=lambda item: (item["category"], item["title"].casefold()))
    return {
        "source": "DapurScript public pages",
        "hero_profiles_discovered": len(heroes),
        "posts_discovered": len(posts),
        "posts_with_download_links": sum(item["has_published_zip_links"] for item in items),
        "download_options": sum(item["download_option_count"] for item in items),
        "errors": errors,
        "items": items,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--delay", type=float, default=0.5)
    parser.add_argument("--max-heroes", type=int, help="Limit hero profiles; 0 means all")
    parser.add_argument("--max-posts", type=int, help="Limit post pages; 0 means all")
    parser.add_argument("--output", default="dapurscript_mlbb_catalog.json")
    args = parser.parse_args()
    payload = scan(args.delay, args.max_heroes, args.max_posts)
    with open(args.output, "w", encoding="utf-8") as output:
        json.dump(payload, output, ensure_ascii=False, indent=2)
        output.write("\n")
    print(json.dumps({key: payload[key] for key in (
        "hero_profiles_discovered", "posts_discovered",
        "posts_with_download_links", "download_options"
    )}, ensure_ascii=False, indent=2))
    print(f"Saved {len(payload['items'])} DapurScript entries to {args.output}")


if __name__ == "__main__":
    main()
