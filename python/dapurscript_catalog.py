#!/usr/bin/env python3
"""Index all publicly linked DapurScript MLBB heroes, posts, and published downloads.

Only public pages and ordinary links are followed. This does not bypass ads,
CAPTCHAs, logins, short-link gates, rate limits, or download protections.
"""
from __future__ import annotations

import argparse
import json
import re
import time
from collections import deque
from html.parser import HTMLParser
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urljoin, urlparse, urldefrag, quote
from urllib.request import Request, urlopen

BASE = "https://dapurscript.com/"
HERO_INDEX = urljoin(BASE, "hero")
ALLOWED_HOSTS = {"dapurscript.com", "www.dapurscript.com"}
DOWNLOAD_HOSTS = {"sfile.co", "www.sfile.co", "mediafire.com", "www.mediafire.com", "modsfire.com", "www.modsfire.com", "github.com", "www.github.com", "raw.githubusercontent.com", "codeload.github.com"}
USER_AGENT = "REIN-MLBB-Catalog/1.1 (public listing reader)"

# Explicit URLs supplied as verified starting points; these are merged with
# everything discovered from the public homepage, trending page, and hero pages.
POST_SEED_URLS = [
    "https://dapurscript.com/post/script-skin-bane-mr-krabs",
    "https://dapurscript.com/post/script-skin-kagura-legend-feast-of-eternity",
    "https://dapurscript.com/post/script-skin-obsidia-aspirants-imperatrix-arashi",
    "https://dapurscript.com/post/script-skin-sun-collector-titans-calestial-rebel",
    "https://dapurscript.com/post/download-script-skin-argus-raiden-maru-collector-titan-full-efek-no-password",
    "https://dapurscript.com/post/script-skin-helcurt-collector-titan-kaiju-of-the-deep",
    "https://dapurscript.com/post/script-skin-yin-collector-asura-battlelord",
    "https://dapurscript.com/post/script-skin-balmond-collector-titan-vulcan-lionheart",
    "https://dapurscript.com/post/script-skin-guinevere-street-fighter-1-chun-li",
    "https://dapurscript.com/post/script-skin-dyrroth-street-fighter-1-guile",
    "https://dapurscript.com/post/radiant-kit-alucard-legend",
    "https://dapurscript.com/post/script-skin-lylia-collector-dragon-charmer",
    "https://dapurscript.com/post/script-radiant-kit-kagura-legend",
    "https://dapurscript.com/post/script-skin-aldous-mistbender",
    "https://dapurscript.com/post/script-efek-recall-julian-itachi",
    "https://dapurscript.com/post/script-skin-hanzo-collector-soulfire-netherlord",
    "https://dapurscript.com/post/script-skin-suyou-sasuke-uchiha",
    "https://dapurscript.com/post/script-efek-recall-zeus-abyssal-thunder",
    "https://dapurscript.com/post/script-efek-recall-tas-tas-seal-of-anvil-crawlers",
    "https://dapurscript.com/post/script-skin-julian-itachi-uchiha",
    "https://dapurscript.com/post/script-skin-gusion-minato-namikaze",
]
AUXILIARY_SOURCE_PAGES = [
    "https://dapurscript.com/tutorial",
    "https://dapurscript.com/request",
]
SOCIAL_SOURCE_URLS = [
    "https://www.youtube.com/@DapurScript",
    "https://www.tiktok.com/@dapur_script",
]
GITHUB_REPOSITORIES = [
    {"repo": "injctr/TR4IL", "branch": "main", "category": "trail"},
    {"repo": "injctr/REC4L", "branch": "main", "category": "recall"},
    {"repo": "missnapokita/vulcan-skins", "branch": "main", "category": "hero_skin"},
    {"repo": "missnapokita/bagong-custom-skins", "branch": "main", "category": "hero_skin"},
    {"repo": "missnapokita/maps", "branch": "main", "category": "map"},
    {"repo": "mlbb-toolkit/tikloot-bblm", "branch": "main", "category": "unclassified_asset_pack"},
]

GITHUB_USERS = ["injctr", "azizboy2007", "Johnkurt200", "Meow00001"]


class PageParser(HTMLParser):
    """Collect anchors, headings, page title, metadata, and pagination links."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.links: list[tuple[str, str]] = []
        self.headings: list[str] = []
        self.document_title: list[str] = []
        self.og_title = ""
        self._anchors: list[dict] = []
        self._heading_depth = 0
        self._title_depth = 0

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "a" and attrs.get("href"):
            self._anchors.append({"href": attrs["href"], "parts": []})
        if tag in {"h1", "h2"}:
            self._heading_depth += 1
        if tag == "title":
            self._title_depth += 1
        if tag == "meta" and attrs.get("property", "").lower() == "og:title":
            self.og_title = attrs.get("content", "").strip()

    def handle_data(self, data):
        if self._anchors:
            for anchor in self._anchors:
                anchor["parts"].append(data)
        if self._heading_depth:
            self.headings.append(data)
        if self._title_depth:
            self.document_title.append(data)

    def handle_endtag(self, tag):
        if tag == "a" and self._anchors:
            anchor = self._anchors.pop()
            label = " ".join(" ".join(anchor["parts"]).split())
            self.links.append((anchor["href"], label))
        elif tag in {"h1", "h2"} and self._heading_depth:
            self._heading_depth -= 1
        elif tag == "title" and self._title_depth:
            self._title_depth -= 1

    def page_title(self) -> str:
        heading = " ".join(" ".join(self.headings).split())
        title = self.og_title or heading or " ".join(" ".join(self.document_title).split())
        title = title.split(" | Dapur Script")[0].split(" - Dapur Script")[0].strip()
        return title.strip()


def get(url: str, delay: float) -> str:
    request = Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urlopen(request, timeout=30) as response:
            charset = response.headers.get_content_charset() or "utf-8"
            body = response.read().decode(charset, errors="replace")
    except (HTTPError, URLError, TimeoutError) as exc:
        raise RuntimeError(f"Could not read {url}: {exc}") from exc
    if delay > 0:
        time.sleep(delay)
    return body


def normalized_url(url: str, page_url: str) -> str:
    absolute = urldefrag(urljoin(page_url, url))[0]
    parsed = urlparse(absolute)
    if parsed.scheme not in {"http", "https"}:
        return ""
    if parsed.netloc.lower() in ALLOWED_HOSTS:
        return absolute.rstrip("/") if parsed.path != "/" else absolute
    return absolute


def parse_page(html: str, page_url: str):
    parser = PageParser()
    parser.feed(html)
    links = []
    for href, label in parser.links:
        url = normalized_url(href, page_url)
        if url:
            links.append((url, label))
    return parser, links


def is_site_path(url: str, prefix: str) -> bool:
    parsed = urlparse(url)
    return parsed.netloc.lower() in ALLOWED_HOSTS and parsed.path.startswith(prefix)


def category_for(title: str, post_url: str = "") -> str:
    value = (title + " " + post_url).casefold().replace("_", "-")
    if "radiant kit" in value or "radiant-kit" in value:
        return "radiant_kit"
    if "recall" in value:
        return "recall"
    return "hero_skin"


def hero_pages(html: str, page_url: str = HERO_INDEX):
    _, links = parse_page(html, page_url)
    found = {}
    for url, label in links:
        path = urlparse(url).path
        if is_site_path(url, "/hero/") and path.count("/") == 2:
            slug = path.rsplit("/", 1)[-1]
            found[url] = label.strip() or slug.replace("-", " ").title()
    return found


def post_links(html: str, page_url: str):
    _, links = parse_page(html, page_url)
    found = {}
    for url, label in links:
        if is_site_path(url, "/post/"):
            found[url] = label.strip()
    return found


def pagination_links(html: str, page_url: str):
    """Return same-site archive pages only; avoid following arbitrary site links."""
    _, links = parse_page(html, page_url)
    found = []
    for url, label in links:
        parsed = urlparse(url)
        query = parse_qs(parsed.query)
        path = parsed.path.casefold()
        is_page_query = any(key.casefold() in {"page", "paged", "p"} for key in query)
        parts = path.strip("/").split("/")
        is_page_path = len(parts) >= 2 and parts[-2] == "page" and parts[-1].isdigit()
        is_next_label = label.casefold() in {"next", "older", "load more", "muat lainnya", "selanjutnya"}
        if parsed.netloc.lower() in ALLOWED_HOSTS and (is_page_query or is_page_path or is_next_label):
            found.append(url)
    return found


def download_variant_name(label: str) -> str:
    """Strip the repeated UI description, keeping the actual variant name."""
    value = " ".join(label.split()).strip()
    value = re.sub(r"\s+Format unduhan berupa file ZIP\s+Unduh\s*$", "", value, flags=re.I)
    value = re.sub(r"\s+(?:Format unduhan berupa file ZIP|Unduh)\s*$", "", value, flags=re.I)
    return value.strip() or "Unlabeled download"


def download_options(html: str, page_url: str):
    _, links = parse_page(html, page_url)
    options = []
    seen = set()
    for url, label in links:
        host = urlparse(url).netloc.lower()
        if host not in DOWNLOAD_HOSTS or url in seen:
            continue
        seen.add(url)
        options.append({
            "variant": download_variant_name(label),
            "label": label.strip() or "Download link",
            "url": url,
            "host": host,
        })
    return options


def collect_listing_pages(start_urls: list[str], delay: float, errors: dict,
                          max_pages: int | None = None):
    """Walk archive pagination and collect post URLs without duplicate requests."""
    queue = deque(start_urls)
    visited = set()
    posts = {}
    while queue:
        url = queue.popleft()
        if url in visited:
            continue
        if max_pages and len(visited) >= max_pages:
            break
        visited.add(url)
        try:
            html = get(url, delay)
            posts.update(post_links(html, url))
            for next_url in pagination_links(html, url):
                if next_url not in visited:
                    queue.append(next_url)
        except RuntimeError as exc:
            errors[url] = str(exc)
    return posts, visited



def discover_github_repositories(delay: float, errors: dict,
                                  users: list[str] | None = None):
    """Discover public repositories owned by the configured GitHub accounts."""
    discovered = []
    for username in (GITHUB_USERS if users is None else users):
        page = 1
        while page <= 10:
            url = (f"https://api.github.com/users/{username}/repos"
                   f"?type=public&sort=updated&per_page=100&page={page}")
            try:
                repos = json.loads(get(url, delay))
                if not isinstance(repos, list):
                    raise RuntimeError(str(repos.get("message", "Unexpected GitHub response")))
            except (RuntimeError, ValueError, AttributeError) as exc:
                errors[f"github-user:{username}"] = str(exc)
                break
            if not repos:
                break
            for item in repos:
                full_name = item.get("full_name")
                branch = item.get("default_branch") or "main"
                if not full_name:
                    continue
                text_blob = " ".join([
                    item.get("name") or "",
                    item.get("description") or "",
                    " ".join(item.get("topics") or []),
                ]).lower()
                category = (
                    "recall" if "recall" in text_blob else
                    "trail" if "trail" in text_blob else
                    "map" if "map" in text_blob else
                    "hero_skin" if any(k in text_blob for k in ("skin", "mlbb", "mobile legends", "mobile-legends")) else
                    "unclassified_asset_pack"
                )
                discovered.append({
                    "repo": full_name,
                    "branch": branch,
                    "category": category,
                    "owner_account": username,
                    "pushed_at": item.get("pushed_at"),
                    "updated_at": item.get("updated_at"),
                    "description": item.get("description"),
                    "html_url": item.get("html_url") or f"https://github.com/{full_name}",
                    "discovered_from_account": True,
                })
            if len(repos) < 100:
                break
            page += 1
    return discovered


def scan_github_sources(delay: float, errors: dict,
                        repositories: list[dict] | None = None):
    """Index public ZIP assets in the supplied GitHub repositories."""
    configs = GITHUB_REPOSITORIES if repositories is None else repositories
    if repositories is None:
        configs = configs + discover_github_repositories(delay, errors)
    unique_configs = {}
    for config in configs:
        unique_configs.setdefault(config["repo"].lower(), config)
    configs = list(unique_configs.values())
    repo_summaries = []
    assets = []
    previews = []
    for config in configs:
        repo = config["repo"]
        branch = config.get("branch", "main")
        category = config.get("category", "unclassified_asset_pack")
        tree_url = f"https://api.github.com/repos/{repo}/git/trees/{branch}?recursive=1"
        try:
            payload = json.loads(get(tree_url, delay))
            if payload.get("truncated"):
                raise RuntimeError("GitHub returned a truncated repository tree")
            entries = [entry for entry in payload.get("tree", [])
                       if entry.get("type") == "blob"]
            archives = [entry for entry in entries
                        if entry.get("path", "").lower().endswith(".zip")]
            image_entries = [entry for entry in entries
                             if entry.get("path", "").lower().endswith(
                                 (".png", ".jpg", ".jpeg", ".webp")
                             )]
            archive_bytes = 0
            for entry in archives:
                path = entry["path"]
                encoded_path = quote(path, safe="/")
                size = int(entry.get("size") or 0)
                archive_bytes += size
                assets.append({
                    "source": "GitHub",
                    "repository": repo,
                    "branch": branch,
                    "category": category,
                    "asset_type": "zip",
                    "file_name": path.rsplit("/", 1)[-1],
                    "path": path,
                    "size_bytes": size,
                    "sha": entry.get("sha"),
                    "download_url": f"https://raw.githubusercontent.com/{repo}/{branch}/{encoded_path}",
                    "source_page": f"https://github.com/{repo}/blob/{branch}/{encoded_path}",
                })
            for entry in image_entries:
                path = entry["path"]
                encoded_path = quote(path, safe="/")
                previews.append({
                    "repository": repo,
                    "path": path,
                    "size_bytes": int(entry.get("size") or 0),
                    "url": f"https://raw.githubusercontent.com/{repo}/{branch}/{encoded_path}",
                })
            repo_summaries.append({
                "repository": repo,
                "branch": branch,
                "category": category,
                "file_count": len(entries),
                "zip_count": len(archives),
                "zip_size_bytes": archive_bytes,
                "preview_image_count": len(image_entries),
                "tree_truncated": False,
                "source_page": config.get("html_url") or f"https://github.com/{repo}",
                "owner_account": config.get("owner_account"),
                "pushed_at": config.get("pushed_at"),
                "updated_at": config.get("updated_at"),
                "description": config.get("description"),
                "discovered_from_account": config.get("discovered_from_account", False),
            })
        except (RuntimeError, ValueError, KeyError) as exc:
            errors[f"github:{repo}"] = str(exc)
            repo_summaries.append({
                "repository": repo,
                "branch": branch,
                "category": category,
                "file_count": 0,
                "zip_count": 0,
                "zip_size_bytes": 0,
                "preview_image_count": 0,
                "error": str(exc),
                "source_page": config.get("html_url") or f"https://github.com/{repo}",
                "owner_account": config.get("owner_account"),
                "pushed_at": config.get("pushed_at"),
                "updated_at": config.get("updated_at"),
                "description": config.get("description"),
                "discovered_from_account": config.get("discovered_from_account", False),
            })
    return {
        "repositories": repo_summaries,
        "assets": assets,
        "preview_images": previews,
        "repository_count": len(repo_summaries),
        "downloadable_zip_count": len(assets),
        "downloadable_zip_bytes": sum(item["size_bytes"] for item in assets),
    }


def scan(delay: float = 0.5, max_heroes: int | None = None,
         max_posts: int | None = None, max_listing_pages: int | None = None,
         seed_post_urls: list[str] | None = None,
         include_github_sources: bool = True):
    errors = {}
    index_html = get(HERO_INDEX, delay)
    heroes = hero_pages(index_html)
    if not heroes:
        raise RuntimeError("No hero profile links were found on the DapurScript hero index.")
    if max_heroes and max_heroes > 0:
        heroes = dict(list(heroes.items())[:max_heroes])

    # Crawl the homepage, trending, and every discoverable pagination page.
    listing_posts, listing_pages = collect_listing_pages(
        [BASE, urljoin(BASE, "trending")], delay, errors, max_listing_pages
    )
    posts = dict(listing_posts)
    # Explicit user-provided posts are scanned even when absent from archive
    # pagination or hero-profile lists.
    seeds = POST_SEED_URLS if seed_post_urls is None else seed_post_urls
    for post_url in seeds:
        parsed_seed = urlparse(post_url)
        if parsed_seed.netloc.lower() in ALLOWED_HOSTS and parsed_seed.path.startswith("/post/"):
            slug = parsed_seed.path.rstrip("/").rsplit("/", 1)[-1]
            posts.setdefault(post_url, slug.replace("-", " ").title())
    hero_post_map = {}

    # Every discovered hero profile is visited unless an explicit debug limit is set.
    for hero_url, hero_name in heroes.items():
        try:
            html = get(hero_url, delay)
            for post_url, label in post_links(html, hero_url).items():
                posts.setdefault(post_url, label)
                hero_post_map.setdefault(post_url, hero_name)
        except RuntimeError as exc:
            errors[hero_url] = str(exc)

    if max_posts and max_posts > 0:
        posts = dict(list(posts.items())[:max_posts])
    hero_post_map = {url: name for url, name in hero_post_map.items() if url in posts}

    github_sources = (scan_github_sources(delay, errors) if include_github_sources else {
        "repositories": [], "assets": [], "preview_images": [],
        "repository_count": 0, "downloadable_zip_count": 0,
        "downloadable_zip_bytes": 0,
    })

    items = []
    for post_url, listing_title in posts.items():
        try:
            html = get(post_url, delay)
            parsed, links = parse_page(html, post_url)
            title = parsed.page_title()
            if not title or title.casefold() in {"dapur script", "dapurscript"}:
                title = listing_title
            if not title:
                title = urlparse(post_url).path.rsplit("/", 1)[-1].replace("-", " ").title()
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

    items.sort(key=lambda item: (item["category"], item["title"].casefold(), item["post_url"]))
    return {
        "source": "DapurScript public pages",
        "hero_profiles_discovered": len(heroes),
        "listing_pages_discovered": len(listing_pages),
        "posts_discovered": len(posts),
        "posts_with_download_links": sum(item["has_published_zip_links"] for item in items),
        "download_options": sum(item["download_option_count"] for item in items),
        "explicit_post_seeds": len(seeds),
        "auxiliary_source_pages": AUXILIARY_SOURCE_PAGES,
        "social_sources": SOCIAL_SOURCE_URLS,
        "github_sources": github_sources,
        "errors": errors,
        "items": items,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--delay", type=float, default=0.5)
    parser.add_argument("--max-heroes", type=int, default=0,
                        help="Limit hero profiles; 0 means all")
    parser.add_argument("--max-posts", type=int, default=0,
                        help="Limit post pages; 0 means all")
    parser.add_argument("--max-listing-pages", type=int, default=0,
                        help="Limit paginated archive pages; 0 means all discovered")
    parser.add_argument("--output", default="dapurscript_mlbb_catalog.json")
    args = parser.parse_args()
    payload = scan(
        delay=args.delay,
        max_heroes=args.max_heroes,
        max_posts=args.max_posts,
        max_listing_pages=args.max_listing_pages,
    )
    with open(args.output, "w", encoding="utf-8") as output:
        json.dump(payload, output, ensure_ascii=False, indent=2)
        output.write(chr(10))
    print(json.dumps({key: payload[key] for key in (
        "hero_profiles_discovered", "listing_pages_discovered", "posts_discovered",
        "posts_with_download_links", "download_options", "errors"
    )}, ensure_ascii=False, indent=2))
    print(f"Saved {len(payload['items'])} DapurScript entries to {args.output}")


if __name__ == "__main__":
    main()
