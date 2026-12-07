import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class SkinBrowserMappingContractTests(unittest.TestCase):
    def test_skin_browser_filters_by_source_and_target_skin(self):
        source = (ROOT / "ios/Sources/REINHeroBrowserView.swift").read_text(encoding="utf-8")
        self.assertIn("entry.fromSkin", source)
        self.assertIn("normalizedSkinLabel(sourceSkin) == selectedBase", source)
        self.assertIn('defaultBaseSkin(in: baseSkinOptions)', source)
        self.assertIn('for preferred in ["Basic", "Normal", "Default"]', source)
        self.assertIn('let title = "\\(hero.name) - \\(selectedBaseSkin) to \\(skin.name)"', source)

    def test_browser_never_uses_an_arbitrary_first_source_package(self):
        source = (ROOT / "ios/Sources/REINHeroBrowserView.swift").read_text(encoding="utf-8")
        package_function = source[source.index("private func packageLink"):source.index("\n\n    var body", source.index("private func packageLink"))]
        self.assertIn("guard let sourceSkin = entry.fromSkin", package_function)
        self.assertLess(package_function.index("guard let sourceSkin"), package_function.index("return matches.first"))

    def test_catalog_has_current_archives_but_only_explicit_pairs_are_auto_matched(self):
        catalog = (ROOT / "ios/Sources/REINSkinCatalogData.swift").read_text(encoding="utf-8")
        live = (ROOT / "ios/Sources/REINLiveSkinCatalog.swift").read_text(encoding="utf-8")
        self.assertIn('source: "missnapokita/vulcan-skins"', catalog)
        self.assertIn('source: "missnapokita/bagong-custom-skins"', catalog)
        # The expanded catalog intentionally includes the earlier community
        # ZIP inventory plus the structured Missnapokita catalog dataset.
        self.assertGreater(len(re.findall(r'\.init\(id:', catalog)), 2000)
        self.assertIn("fromSkin: nil", catalog)
        self.assertIn("$0.element.fromSkin != nil", live)

        community = (ROOT / "ios/Sources/REINCommunityCatalogData.swift").read_text(encoding="utf-8")
        for category in ["SKIN", "SLOT", "CUSTOM", "RECALL", "EMOTE", "MAP"]:
            self.assertIn('"category": "' + category + '"', community)
        self.assertIn("skin_upgrades.json", community)
        self.assertIn("custom.json", community)
        self.assertIn("meme.json", community)

    def test_custom_package_targets_are_added_to_live_hero_gallery(self):
        source = (ROOT / "ios/Sources/REINLiveSkinCatalog.swift").read_text(encoding="utf-8")
        self.assertIn("let heroPackages = REINSkinCatalogData.entries.enumerated().filter", source)
        self.assertIn("let packageSkins: [Skin]", source)
        self.assertIn("let skins = apiSkins + packageSkins", source)
        self.assertIn('type: "Community replacement"', source)


if __name__ == "__main__":
    unittest.main()
