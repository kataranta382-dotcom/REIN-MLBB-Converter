import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from python.skin_replacement_bridge import (
    SkinReplacementError,
    _retarget_unity_bundle,
    detect_skin_package_platform,
    merge_skin_packages,
)
from tools.prepare_nix_catalog import (
    enrich_nix_skin_artwork,
    extract_embedded_http_urls,
)


class SkinReplacementBridgeTests(unittest.TestCase):
    def test_nix_embedded_url_scanner_preserves_https_hosts(self):
        payload = (
            b"\x00asset=https://cdn.example.net/Heroes/Splash/Aamon.png "
            b"and https://api.example.net/v1/catalog\x00"
        )
        urls = extract_embedded_http_urls(payload)
        self.assertIn("https://cdn.example.net/Heroes/Splash/Aamon.png", urls)
        self.assertIn("https://api.example.net/v1/catalog", urls)

    def test_mlbbdex_actual_skin_id_maps_and_relative_artwork_urls(self):
        hero_list = {
            "data": [{"slug": "khufra", "name": "Khufra"}],
            "source": {"name": "Mobile Legends Wiki", "license": "CC BY-SA"},
        }
        profile = {
            "data": {
                "slug": "khufra",
                "name": "Khufra",
                "skins": [
                    {"id": "781", "name": "Desert Tyrant"},
                    {"id": "782", "name": "Desert Owl"},
                    {"id": "783", "name": "Apophis"},
                ],
                "images": {
                    "skins": {
                        "781": "/visuels/heros/khufra/skins/781-desert-tyrant.webp",
                        "783": "/visuels/heros/khufra/skins/783-apophis.webp",
                    }
                },
                "illustrations": {
                    "Desert Tyrant": "/visuels/heros/khufra/illustrations/desert-tyrant.webp",
                    "Desert Owl": "/visuels/heros/khufra/illustrations/desert-owl.webp",
                },
            },
            "source": {"name": "Mobile Legends Wiki", "license": "CC BY-SA"},
        }
        records = [
            {"hero": "Khufra", "name": "Desert Tyrant", "image": "/old/nix/path.webp"},
            {"hero": "Khufra", "name": "Desert Owl"},
            {"hero": "Khufra", "name": "Apophis"},
        ]

        def fake_fetch(url):
            if url.endswith("/heroes"):
                return hero_list
            if url.endswith("/heroes/khufra"):
                return profile
            self.fail(f"Unexpected MLBBDex endpoint: {url}")

        with patch("tools.prepare_nix_catalog._fetch_json", side_effect=fake_fetch):
            matched, audit = enrich_nix_skin_artwork(records)

        self.assertEqual(matched, 3)
        self.assertEqual(audit["missingBefore"], 3)
        self.assertEqual(audit["unmatchedCount"], 0)
        self.assertEqual(
            records[0]["image"],
            "https://mlbbdex.com/visuels/heros/khufra/illustrations/desert-tyrant.webp",
        )
        self.assertEqual(
            records[1]["image"],
            "https://mlbbdex.com/visuels/heros/khufra/illustrations/desert-owl.webp",
        )
        self.assertEqual(records[0]["source"], "MLBBDex artwork fallback")
        self.assertEqual(records[1]["source"], "MLBBDex artwork fallback")
        self.assertEqual(
            records[2]["image"],
            "https://mlbbdex.com/visuels/heros/khufra/skins/783-apophis.webp",
        )
        self.assertEqual(records[2]["source"], "MLBBDex artwork fallback")



    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.base = self.root / "base.zip"
        self.replacement = self.root / "replacement.zip"
        self.output = self.root / "result.zip"

    def tearDown(self):
        self.temp.cleanup()

    def make_archives(self, base_entries, replacement_entries):
        with zipfile.ZipFile(self.base, "w") as archive:
            for name, data in base_entries.items():
                archive.writestr(name, data)
        with zipfile.ZipFile(self.replacement, "w") as archive:
            for name, data in replacement_entries.items():
                archive.writestr(name, data)

    def test_replaces_every_matching_art_and_ui_bundle_and_preserves_other_files(self):
        self.make_archives(
            {
                "Documents/dragon2017/Assets/Art/iOS/hero.unity3d": b"old-model",
                "Documents/dragon2017/Assets/Art/iOS/effect.unity3d": b"old-effect",
                "Documents/dragon2017/Assets/UI/iOS/portrait.unity3d": b"old-portrait",
                "Documents/dragon2017/Assets/Audio-iOS-BNK/music.bnk": b"keep-audio",
                "Documents/dragon2017/config.json": b"keep-config",
            },
            {
                "Assets/Art/iOS/hero.unity3d": b"new-model",
                "Assets/Art/iOS/effect.unity3d": b"new-effect",
                "Assets/UI/iOS/portrait.unity3d": b"new-portrait",
            },
        )

        result = merge_skin_packages(str(self.base), str(self.replacement), str(self.output))

        self.assertTrue(result["ok"])
        self.assertEqual(result["replacedBundles"], 3)
        self.assertEqual(result["counts"], {"art": 2, "ui": 1})
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(archive.read("Documents/dragon2017/Assets/Art/iOS/hero.unity3d"), b"new-model")
            self.assertEqual(archive.read("Documents/dragon2017/Assets/Art/iOS/effect.unity3d"), b"new-effect")
            self.assertEqual(archive.read("Documents/dragon2017/Assets/UI/iOS/portrait.unity3d"), b"new-portrait")
            self.assertEqual(archive.read("Documents/dragon2017/Assets/Audio-iOS-BNK/music.bnk"), b"keep-audio")
            self.assertEqual(archive.read("Documents/dragon2017/config.json"), b"keep-config")
            self.assertIsNone(archive.testzip())

    def test_refuses_ambiguous_basename_instead_of_guessing(self):
        self.make_archives(
            {
                "Assets/Art/iOS/A/hero.unity3d": b"base-a",
                "Assets/Art/iOS/B/hero.unity3d": b"base-b",
            },
            {"Assets/Art/iOS/hero.unity3d": b"replacement"},
        )
        with self.assertRaisesRegex(SkinReplacementError, "ambiguous"):
            merge_skin_packages(str(self.base), str(self.replacement), str(self.output))
        self.assertFalse(self.output.exists())


    def test_bundle_matching_uses_archive_paths_not_file_size(self):
        large_donor = b"replacement-payload" * 180000
        self.make_archives(
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": b"tiny-base"},
            {"assets/Art/ios/hero.unity3d": large_donor},
        )
        result = merge_skin_packages(
            str(self.base), str(self.replacement), str(self.output),
            include_art=True, include_ui=False,
        )
        self.assertEqual(result["replacedBundles"], 1)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero.unity3d"),
                large_donor,
            )

    def test_detects_ios_ready_package_with_mobile_legends_documents_root(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr(
                "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d",
                b"ios",
            )
        result = detect_skin_package_platform(str(self.replacement))
        self.assertEqual(result["platform"], "ios")

    def test_detects_android_replacement_with_package_root(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr(
                "com.mobile.legends/Documents/dragon2017/assets/Art/android/hero.unity3d",
                b"android",
            )
        result = detect_skin_package_platform(str(self.replacement))
        self.assertEqual(result["platform"], "android")

    def test_refuses_unknown_replacement_platform_instead_of_guessing(self):
        with zipfile.ZipFile(self.replacement, "w") as archive:
            archive.writestr("assets/Art/hero.unity3d", b"unknown")
        with self.assertRaisesRegex(SkinReplacementError, "Hindi matukoy"):
            detect_skin_package_platform(str(self.replacement))

    def test_exact_path_large_bundle_is_streamed_without_unitypy_retarget_limit(self):
        from unittest.mock import patch
        payload = b"large-exact-path-payload" * 100
        self.make_archives(
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": b"base"},
            {"Documents/dragon2017/assets/Art/ios/hero.unity3d": payload},
        )
        with patch("python.skin_replacement_bridge.MAX_UNITY_BUNDLE_BYTES", 8):
            result = merge_skin_packages(
                str(self.base), str(self.replacement), str(self.output),
                include_art=True, include_ui=False,
            )
        self.assertEqual(result["replacedBundles"], 1)
        with zipfile.ZipFile(self.output) as archive:
            self.assertEqual(
                archive.read("Documents/dragon2017/assets/Art/ios/hero.unity3d"),
                payload,
            )

    def test_unitypy_retarget_keeps_a_memory_cap_for_renamed_bundles(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "hero_mike_skin09_add.unity3d"
            output = Path(directory) / "hero_mike_skin.unity3d"
            source.write_bytes(b"UnityFS" + b"x" * 32)
            with patch("python.skin_replacement_bridge.MAX_UNITY_BUNDLE_BYTES", 8):
                with self.assertRaisesRegex(SkinReplacementError, "memory-safety limit"):
                    _retarget_unity_bundle(
                        source, output,
                        "hero_mike_skin09_add", "hero_mike_skin",
                    )
            self.assertFalse(output.exists())

    def test_art_only_does_not_require_ui_mapping(self):
        self.make_archives(
            {"Assets/Art/iOS/model.unity3d": b"old"},
            {
                "Assets/Art/iOS/model.unity3d": b"new",
                "Assets/UI/iOS/icon.unity3d": b"unused",
            },
        )
        result = merge_skin_packages(
            str(self.base), str(self.replacement), str(self.output),
            include_art=True, include_ui=False,
        )
        self.assertEqual(result["replacedBundles"], 1)
        self.assertEqual(result["counts"], {"art": 1, "ui": 0})


if __name__ == "__main__":
    unittest.main()
