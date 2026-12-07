from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
WRITER = (ROOT / "ios/Sources/REIN3105PatchWriter.swift").read_text(encoding="utf-8")


def patch_collector():
    start = APP.index("private func replacementPatchFiles(in root: URL)")
    end = APP.index("\n    private func convert()", start)
    return APP[start:end]


class Patch3105WriterContractTests(unittest.TestCase):
    def test_patch_collects_all_canonical_ios_asset_files(self):
        collector = patch_collector()
        self.assertIn('if gameRelative.first == "com.mobile.legends"', collector)
        self.assertIn('gameRelative[0] == "Documents"', collector)
        self.assertIn('gameRelative[1] == "dragon2017"', collector)
        self.assertIn('gameRelative[2].caseInsensitiveCompare("assets") == .orderedSame', collector)
        self.assertIn('["Art", "UI", "Audio", "Document"].contains(gameRelative[3])', collector)
        self.assertIn('gameRelative[4] == "ios"', collector)

    def test_3105_writer_normalizes_assets_directory_case(self):
        collector = patch_collector()
        self.assertIn('caseInsensitiveCompare("assets") == .orderedSame', WRITER)
        self.assertIn('? "assets" : $0', WRITER)
        self.assertIn("files.append(item)", collector)
        self.assertIn("Include zero-byte files too", collector)
        self.assertNotIn('guard ext == "unity3d" || isIOSAudioBNK', collector)

    def test_3105_writer_uses_reference_v9_unprotected_envelope(self):
        self.assertIn('Data("3105PATCH\\0".utf8)', WRITER)
        self.assertIn("private static let schemaVersion = 9", WRITER)
        self.assertIn("isPasswordProtected: false", WRITER)
        self.assertIn("publicContentKey: keyData", WRITER)
        self.assertIn("3105PATCH/v9/payload/\\(packageID.uuidString)", WRITER)
        self.assertIn("AES.GCM.seal(", WRITER)

    def test_writer_verifies_payload_rules_directories_and_digests(self):
        self.assertIn("Set(payload.replacementDigests.keys)", WRITER)
        self.assertIn("directorySet == expectedDirectories", WRITER)
        self.assertIn('rule.operation == "replace"', WRITER)
        self.assertIn('rule.containerKind == "application"', WRITER)
        self.assertIn("SHA256.hash(data: rule.replacementData)", WRITER)


if __name__ == "__main__":
    unittest.main(verbosity=2)
