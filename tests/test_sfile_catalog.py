import unittest
from unittest.mock import patch

from python import sfile_catalog


class SFileCatalogTests(unittest.TestCase):
    def test_category_priority(self):
        self.assertEqual(sfile_catalog.classify("Recall Neobeast Phase 2 Classic"), "recall")
        self.assertEqual(sfile_catalog.classify("Radiant Kit - Yin"), "radiant_kit")
        self.assertEqual(sfile_catalog.classify("heroes.json"), "hero_catalog")
        self.assertEqual(sfile_catalog.classify("hero-costumes.json"), "hero_catalog")
        self.assertEqual(sfile_catalog.classify("Lesley Legend - Collector"), "hero_skin")

    def test_excludes_other_games(self):
        self.assertIsNone(sfile_catalog.classify("CODM Legendary Skin"))
        self.assertIsNone(sfile_catalog.classify("PUBG Default Outfit"))

    def test_page_count_and_url(self):
        self.assertEqual(sfile_catalog.page_count("<p>Page 130 of 218</p>"), 218)
        listing = "".join(
            f'<a href="/FileId{i:08d}">Skin {i}</a>' for i in range(25)
        )
        self.assertEqual(
            sfile_catalog.page_count(f"<p>Total: 5,448 files</p>{listing}"),
            218,
        )
        with self.assertRaisesRegex(RuntimeError, "Could not determine"):
            sfile_catalog.page_count(
                '<a href="/NextPage123456?page=2">Next</a>'
            )
        with self.assertRaisesRegex(RuntimeError, "refusing an incomplete scan"):
            sfile_catalog.page_count(
                '<p>Total: 5,448 files</p><a href="/OnlyOne123456">one</a>'
            )
        self.assertEqual(
            sfile_catalog.page_url("https://sfile.co/user/714766/files", 130),
            "https://sfile.co/user/714766/files?page=130",
        )
        self.assertEqual(
            sfile_catalog.page_url("https://sfile.co/user/714766/files?page=130", 2),
            "https://sfile.co/user/714766/files?page=2",
        )

    def test_listing_parser_nested_anchor_text(self):
        html = '<a href="/AbCdEf123456"><span>Elite - Lesley Legend</span></a>'
        parser = sfile_catalog.ListingParser()
        parser.feed(html)
        self.assertEqual(parser.links, [("/AbCdEf123456", "Elite - Lesley Legend")])

    def test_scan_profile_collects_only_matching_files(self):
        html = """
        <a href="/AbCdEf123456">Elite - Lesley Legend</a>
        <a href="/Recall12345678">Recall Neobeast Phase 2 Classic</a>
        <a href="/Radiant1234567">Yin Radiant Kit</a>
        <a href="/PubgFile12345">PUBG Default Outfit</a>
        <p>Page 1 of 1</p>
        """
        with patch.object(sfile_catalog, "get", return_value=html):
            items, pages = sfile_catalog.scan_profile(
                "test", "https://sfile.co/user/test/files", None, 0
            )
        self.assertEqual(pages, 1)
        self.assertEqual(
            {item["category"] for item in items},
            {"hero_skin", "recall", "radiant_kit"},
        )
        self.assertEqual(len(items), 3)


if __name__ == "__main__":
    unittest.main()
