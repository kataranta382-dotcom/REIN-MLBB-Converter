import json
import unittest
from unittest.mock import patch

from python import dapurscript_catalog


class DapurScriptCatalogTests(unittest.TestCase):
    def test_hero_pages(self):
        html = '''
        <a href="/hero/bane">Bane</a>
        <a href="/hero/fanny">Fanny</a>
        <a href="/post/script-skin-bane-mr-krabs">Bane skin</a>
        '''
        self.assertEqual(
            dapurscript_catalog.hero_pages(html),
            {
                "https://dapurscript.com/hero/bane": "Bane",
                "https://dapurscript.com/hero/fanny": "Fanny",
            },
        )

    def test_post_links_and_categories(self):
        html = '''
        <a href="/post/script-skin-bane-mr-krabs">Script Skin Bane Mr Krabs</a>
        <a href="/post/script-efek-recall-julian">Script Efek Recall Julian</a>
        <a href="/post/radiant-kit-alucard">Radiant Kit Alucard Legend</a>
        '''
        posts = dapurscript_catalog.post_links(html, "https://dapurscript.com/")
        self.assertEqual(len(posts), 3)
        self.assertEqual(
            dapurscript_catalog.category_for("Radiant Kit Alucard"),
            "radiant_kit",
        )
        self.assertEqual(
            dapurscript_catalog.category_for("Script Efek Recall Julian"),
            "recall",
        )
        self.assertEqual(
            dapurscript_catalog.category_for("Script Skin Bane Mr Krabs"),
            "hero_skin",
        )

    def test_download_options_capture_sfile_and_mediafire_links(self):
        html = '''
        <a href="https://sfile.co/AbCd12345678">Replace Default Format ZIP Unduh</a>
        <a href="https://sfile.co/Other12345678">Replace Basic Format ZIP Unduh</a>
        <a href="https://www.mediafire.com/file/abc123/skin.zip/file">Replace Epic Format ZIP Unduh</a>
        <a href="https://modsfire.com/example12">Replace Legend Format unduhan berupa file ZIP Unduh</a>
        <a href="https://github.com/mawangtx/sun-skins/releases/download/v1.0/Sun-Collector-Titans-Default.zip">Replace Default Format unduhan berupa file ZIP Unduh</a>
        <a href="https://example.com/file.zip">unrelated</a>
        '''
        options = dapurscript_catalog.download_options(
            html, "https://dapurscript.com/post/example"
        )
        self.assertEqual(len(options), 5)
        self.assertEqual(options[0]["label"], "Replace Default Format ZIP Unduh")
        self.assertEqual(options[0]["host"], "sfile.co")
        self.assertEqual(options[2]["host"], "www.mediafire.com")
        self.assertEqual(options[3]["host"], "modsfire.com")
        self.assertEqual(options[3]["variant"], "Replace Legend")
        self.assertEqual(options[4]["host"], "github.com")


    def test_bane_post_extracts_each_named_variant(self):
        labels = [
            "Replace Default Format unduhan berupa file ZIP Unduh",
            "Replace Basic Format unduhan berupa file ZIP Unduh",
            "Replace Elite Format unduhan berupa file ZIP Unduh",
            "Replace Season Format unduhan berupa file ZIP Unduh",
            "Replace Starlight Format unduhan berupa file ZIP Unduh",
            "Replace Epic Castle Master Format unduhan berupa file ZIP Unduh",
            "Replace Epic Soul Defiler Format unduhan berupa file ZIP Unduh",
        ]
        html = "".join(
            f'<a href="https://sfile.co/file{i:08d}">{label}</a>'
            for i, label in enumerate(labels)
        )
        options = dapurscript_catalog.download_options(
            html, "https://dapurscript.com/post/script-skin-bane-mr-krabs"
        )
        self.assertEqual(len(options), 7)
        self.assertEqual(
            [item["variant"] for item in options],
            [
                "Replace Default", "Replace Basic", "Replace Elite",
                "Replace Season", "Replace Starlight",
                "Replace Epic Castle Master", "Replace Epic Soul Defiler",
            ],
        )

    def test_gusion_post_extracts_all_twelve_modsfire_variants(self):
        labels = [
            "Replace Default", "Replace Basic", "Replace Elite",
            "Replace Starlight OLD", "Replace Starlight NEW", "Replace Epic",
            "Replace Valentine", "Replace Venom", "Replace Collector",
            "Replace KOF", "Replace 11.11", "Replace Legend",
        ]
        html = "".join(
            f'<a href="https://modsfire.com/file{i:08d}">{label} Format unduhan berupa file ZIP Unduh</a>'
            for i, label in enumerate(labels)
        )
        options = dapurscript_catalog.download_options(
            html, "https://dapurscript.com/post/script-skin-gusion-minato-namikaze"
        )
        self.assertEqual(len(options), 12)
        self.assertEqual([item["variant"] for item in options], labels)
        self.assertTrue(all(item["host"] == "modsfire.com" for item in options))

    def test_scan_includes_explicit_post_seeds_and_all_download_variants(self):
        index = '<a href="/hero/bane">Bane</a>'
        seed_url = "https://dapurscript.com/post/script-skin-gusion-minato-namikaze"
        seed_post = "".join(
            f'<a href="https://modsfire.com/file{i:08d}">Replace Variant {i} Format unduhan berupa file ZIP Unduh</a>'
            for i in range(12)
        )

        def fake_get(url, delay):
            if url == dapurscript_catalog.HERO_INDEX:
                return index
            if url == dapurscript_catalog.BASE or url.endswith("/trending"):
                return ""
            if url.endswith("/hero/bane"):
                return ""
            if url == seed_url:
                return seed_post
            raise AssertionError(url)

        with patch.object(dapurscript_catalog, "get", side_effect=fake_get):
            result = dapurscript_catalog.scan(
                delay=0, max_heroes=1, seed_post_urls=[seed_url], include_github_sources=False
            )
        self.assertEqual(result["posts_discovered"], 1)
        self.assertEqual(result["download_options"], 12)
        self.assertEqual(result["items"][0]["download_option_count"], 12)

    def test_discovers_public_repositories_for_all_requested_accounts(self):
        payloads = {
            "injctr": [
                {"full_name": "injctr/TR4IL", "name": "TR4IL", "description": "MLBB trail effects",
                 "default_branch": "main", "pushed_at": "2026-12-04T10:00:00Z",
                 "updated_at": "2026-12-04T10:00:00Z", "html_url": "https://github.com/injctr/TR4IL",
                 "topics": ["mlbb", "trail"]},
                {"full_name": "injctr/old-tool", "name": "old-tool", "description": "utility",
                 "default_branch": "master", "pushed_at": "2023-01-01T00:00:00Z",
                 "updated_at": "2023-01-01T00:00:00Z", "html_url": "https://github.com/injctr/old-tool",
                 "topics": []},
            ],
            "azizboy2007": [
                {"full_name": "azizboy2007/skins", "name": "skins", "description": "custom MLBB skins",
                 "default_branch": "main", "pushed_at": "2026-11-30T10:00:00Z",
                 "updated_at": "2026-11-30T10:00:00Z", "html_url": "https://github.com/azizboy2007/skins",
                 "topics": ["mlbb", "skin"]},
            ],
            "Johnkurt200": [],
            "Meow00001": [],
        }

        def fake_get(url, delay):
            for username, items in payloads.items():
                if f"/users/{username}/repos?" in url:
                    return json.dumps(items)
            raise AssertionError(url)

        errors = {}
        with patch.object(dapurscript_catalog, "get", side_effect=fake_get):
            result = dapurscript_catalog.discover_github_repositories(
                delay=0, errors=errors
            )
        self.assertEqual(
            [item["repo"] for item in result],
            ["injctr/TR4IL", "injctr/old-tool", "azizboy2007/skins"],
        )
        self.assertEqual(result[0]["category"], "trail")
        self.assertEqual(result[2]["category"], "hero_skin")
        self.assertEqual(result[0]["pushed_at"], "2026-12-04T10:00:00Z")
        self.assertEqual(errors, {})

    def test_github_source_indexer_emits_direct_zip_links_and_repo_totals(self):
        repositories = [
            {"repo": "injctr/TR4IL", "branch": "main", "category": "trail"},
            {"repo": "missnapokita/maps", "branch": "main", "category": "map"},
        ]
        trees = {
            "injctr/TR4IL": {
                "truncated": False,
                "tree": [
                    {"path": "1 Gord Legend.zip", "type": "blob", "size": 120, "sha": "a1"},
                    {"path": "nested/Trail Claude.zip", "type": "blob", "size": 80, "sha": "a2"},
                    {"path": "README.md", "type": "blob", "size": 10, "sha": "a3"},
                ],
            },
            "missnapokita/maps": {
                "truncated": False,
                "tree": [
                    {"path": "dark high.zip", "type": "blob", "size": 300, "sha": "b1"},
                    {"path": "image/preview.jpg", "type": "blob", "size": 40, "sha": "b2"},
                ],
            },
        }

        def fake_get(url, delay):
            for repo, payload in trees.items():
                if f"/repos/{repo}/git/trees/main?" in url:
                    return json.dumps(payload)
            raise AssertionError(url)

        errors = {}
        with patch.object(dapurscript_catalog, "get", side_effect=fake_get):
            result = dapurscript_catalog.scan_github_sources(
                delay=0, errors=errors, repositories=repositories
            )
        self.assertEqual(result["repository_count"], 2)
        self.assertEqual(result["downloadable_zip_count"], 3)
        self.assertEqual(result["downloadable_zip_bytes"], 500)
        self.assertEqual(result["repositories"][0]["zip_count"], 2)
        self.assertEqual(result["assets"][0]["category"], "trail")
        self.assertEqual(
            result["assets"][0]["download_url"],
            "https://raw.githubusercontent.com/injctr/TR4IL/main/1%20Gord%20Legend.zip",
        )
        self.assertEqual(result["assets"][1]["path"], "nested/Trail Claude.zip")
        self.assertEqual(result["preview_images"][0]["path"], "image/preview.jpg")
        self.assertEqual(errors, {})

    def test_scan_indexes_hero_and_post_downloads(self):
        home = '<a href="/post/script-skin-bane">Script Skin Bane</a>'
        index = '<a href="/hero/bane">Bane</a>'
        hero = '<a href="/post/script-skin-bane">Script Skin Bane</a>'
        post = '<a href="https://sfile.co/AbCd12345678">Replace Default ZIP</a>'
        def fake_get(url, delay):
            if url == dapurscript_catalog.BASE:
                return home
            if url == dapurscript_catalog.HERO_INDEX:
                return index
            if url.endswith("/trending"):
                return ""
            if url.endswith("/hero/bane"):
                return hero
            if url.endswith("/post/script-skin-bane"):
                return post
            raise AssertionError(url)
        with patch.object(dapurscript_catalog, "get", side_effect=fake_get):
            result = dapurscript_catalog.scan(delay=0, max_heroes=1, seed_post_urls=[], include_github_sources=False)
        self.assertEqual(result["hero_profiles_discovered"], 1)
        self.assertEqual(result["posts_discovered"], 1)
        self.assertEqual(result["posts_with_download_links"], 1)
        self.assertEqual(result["items"][0]["category"], "hero_skin")


    def test_page_title_prefers_real_heading_and_strips_site_name(self):
        html = """
        <html><head><meta property="og:title" content="Script Skin Bane Mr Krabs | Dapur Script"></head>
        <body><h1>Script Skin Bane Mr Krabs</h1>
        <a href="/post/another">Popular view counter 999</a></body></html>
        """
        parser, _ = dapurscript_catalog.parse_page(html, "https://dapurscript.com/post/bane")
        self.assertEqual(parser.page_title(), "Script Skin Bane Mr Krabs")

    def test_pagination_links_find_archive_pages(self):
        html = '''
        <a href="/trending?page=2">Next</a>
        <a href="/post/skin-bane">Skin</a>
        <a href="https://example.com/page/2">External</a>
        '''
        self.assertEqual(
            dapurscript_catalog.pagination_links(html, "https://dapurscript.com/trending"),
            ["https://dapurscript.com/trending?page=2"],
        )


if __name__ == "__main__":
    unittest.main()
