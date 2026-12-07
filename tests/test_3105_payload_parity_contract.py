from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
WRITER = (ROOT / "ios/Sources/REIN3105PatchWriter.swift").read_text(encoding="utf-8")


class REIN3105PayloadParityContractTests(unittest.TestCase):
    def test_collector_includes_every_regular_file_without_extension_filter(self):
        start = APP.index("private func replacementPatchFiles(in root: URL)")
        end = APP.index("\n    private func convert()", start)
        collector = APP[start:end]
        self.assertIn("options: []", collector)
        self.assertIn("if values.isDirectory == true { continue }", collector)
        self.assertIn("guard values.isRegularFile == true else", collector)
        self.assertIn("files.append(item)", collector)
        self.assertNotIn("pathExtension", collector)
        self.assertNotIn("skipsHiddenFiles", collector)

    def test_3105_writer_creates_one_rule_for_every_passed_file(self):
        start = WRITER.index("for source in files")
        end = WRITER.index("let directories =", start)
        build_loop = WRITER[start:end]
        self.assertIn("rules.append(Rule(", build_loop)
        self.assertIn("replacementData: try Data(contentsOf: source", build_loop)
        self.assertIn("guard seen.insert(relative).inserted", build_loop)
        self.assertNotIn("try? Data(contentsOf:", build_loop)

    def test_all_normalized_output_categories_are_supported(self):
        path_mapper = WRITER[WRITER.index("private static func canonicalMLBBAssetPath"):WRITER.index("private static func isValidBundleID")]
        for category in ('"art": category = "Art"', '"ui": category = "UI"', '"audio": category = "Audio"', '"document": category = "Document"'):
            with self.subTest(category=category):
                self.assertIn(category, path_mapper)

    def test_single_and_batch_conversion_use_the_same_complete_collector(self):
        self.assertGreaterEqual(APP.count("replacementPatchFiles(in: sourceRoot)"), 2)
        self.assertIn("3105 BUILD ERROR:", APP)
        self.assertIn(".3105 build failed for", APP)


if __name__ == "__main__":
    unittest.main(verbosity=2)
