import tempfile
import zipfile
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from python.skin_replacement_bridge import merge_skin_packages, SkinReplacementError


def make_zip(path: Path, files: dict[str, bytes]) -> None:
    with zipfile.ZipFile(path, "w") as archive:
        for name, data in files.items():
            archive.writestr(name, data)


def main() -> None:
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        base = root / "base.zip"
        replacement = root / "replacement.zip"
        output = root / "output.zip"
        make_zip(base, {
            "Documents/dragon2017/assets/Art/ios/hero_model.unity3d": b"base-model",
            "Documents/dragon2017/assets/UI/ios/hero_ui.unity3d": b"base-ui",
            "Documents/dragon2017/assets/Audio/ios/hero_audio.unity3d": b"keep-audio",
            "Documents/dragon2017/assets/Art/ios/keep.txt": b"keep-other",
        })
        make_zip(replacement, {
            "Documents/dragon2017/assets/Art/ios/hero_model.unity3d": b"new-model",
            "Documents/dragon2017/assets/UI/ios/hero_ui.unity3d": b"new-ui",
            "Documents/dragon2017/assets/Audio/ios/hero_audio.unity3d": b"must-not-copy",
        })
        report = merge_skin_packages(str(base), str(replacement), str(output), True, True)
        assert report["replacementMode"] == "path-map-only"
        assert report["bundlePayloadInspected"] is False
        assert report["internalRetargetedBundleCount"] == 0
        assert report["internalInspectedBundleCount"] == 0
        assert report["uninspectedUnityBundleCount"] == 2
        assert report["counts"] == {"art": 1, "ui": 1}
        with zipfile.ZipFile(output) as archive:
            assert archive.read("Documents/dragon2017/assets/Art/ios/hero_model.unity3d") == b"new-model"
            assert archive.read("Documents/dragon2017/assets/UI/ios/hero_ui.unity3d") == b"new-ui"
            assert archive.read("Documents/dragon2017/assets/Audio/ios/hero_audio.unity3d") == b"keep-audio"
            assert archive.read("Documents/dragon2017/assets/Art/ios/keep.txt") == b"keep-other"

        # Matching is path/identifier based, never based on compressed or raw file size.
        large_payload = b"replacement-payload" * 180000
        make_zip(base, {
            "Documents/dragon2017/assets/Art/ios/hero_model.unity3d": b"tiny-base",
        })
        make_zip(replacement, {
            "assets/Art/ios/hero_model.unity3d": large_payload,
        })
        report = merge_skin_packages(str(base), str(replacement), str(output), True, False)
        assert report["replacedBundles"] == 1
        with zipfile.ZipFile(output) as archive:
            assert archive.read("Documents/dragon2017/assets/Art/ios/hero_model.unity3d") == large_payload

        # Android-to-Android replacement must retain new skin dependency bundles
        # instead of trying to force zzp1/zzp2 variants into generic base slots.
        android_base = root / "android-base.zip"
        android_donor = root / "android-donor.zip"
        android_output = root / "android-output.zip"
        make_zip(android_base, {
            "Art/android/h/hero_Gusin_skin.unity3d": b"base-hero",
            "Art/android/n/next_Gusion_attack1.unity3d": b"base-skill",
            "UI/android/Hero561_add.unity3d": b"base-ui",
            "Audio/android/show_vo_1561.bnk": b"base-voice",
            "Art/android/keep/base-only.unity3d": b"keep-base",
        })
        make_zip(android_donor, {
            "Art/android/h/hero_Gusin_skin.unity3d": b"donor-hero",
            "Art/android/n/next_Gusion_attack1.unity3d": b"donor-skill",
            "UI/android/Hero561_add.unity3d": b"donor-ui",
            "Audio/android/show_vo_1561.bnk": b"donor-voice",
            "Audio/android/show_1561.2021.bnk": b"new-android-audio",
            "Art/android/h/heroshow_ip08_add.unity3d": b"new-hero-show",
            "Art/android/zzp1_n/zzp1_nextnext_Gusion_attack1_skin06_add.unity3d": b"zzp1-dependency",
            "Art/android/zzp2_n/zzp2_nextnext_Gusion_attack1_skin06_add.unity3d": b"zzp2-dependency",
            "Art/android/zzp2_g/zzp2_Gusin_cityaction_idle02_skin06_add.unity3d": b"city-dependency",
            "Art/android/zzp1_n/zzp1_nextnext_Layla_skill1_skin03_add.unity3d": b"layla-dependency",
            "AstcInPack/UI/android/Atlas_SkillIcon.unity3d": b"astc-ui-dependency",
        })
        android_report = merge_skin_packages(
            str(android_base), str(android_donor), str(android_output), True, True, True
        )
        assert android_report["replacedBundles"] == 3
        assert android_report["addedBundleCount"] == 6
        assert android_report["counts"] == {"art": 7, "ui": 2, "audio": 2}
        with zipfile.ZipFile(android_output) as archive:
            assert archive.testzip() is None
            assert archive.read("Art/android/h/hero_Gusin_skin.unity3d") == b"donor-hero"
            assert archive.read("Art/android/n/next_Gusion_attack1.unity3d") == b"donor-skill"
            assert archive.read("UI/android/Hero561_add.unity3d") == b"donor-ui"
            assert archive.read("Audio/android/show_vo_1561.bnk") == b"donor-voice"
            assert archive.read("Audio/android/show_1561.2021.bnk") == b"new-android-audio"
            assert archive.read("Art/android/h/heroshow_ip08_add.unity3d") == b"new-hero-show"
            assert archive.read("Art/android/zzp1_n/zzp1_nextnext_Gusion_attack1_skin06_add.unity3d") == b"zzp1-dependency"
            assert archive.read("Art/android/zzp2_n/zzp2_nextnext_Gusion_attack1_skin06_add.unity3d") == b"zzp2-dependency"
            assert archive.read("Art/android/zzp2_g/zzp2_Gusin_cityaction_idle02_skin06_add.unity3d") == b"city-dependency"
            assert archive.read("Art/android/zzp1_n/zzp1_nextnext_Layla_skill1_skin03_add.unity3d") == b"layla-dependency"
            assert archive.read("AstcInPack/UI/android/Atlas_SkillIcon.unity3d") == b"astc-ui-dependency"
            assert "Audio/ios/show_1561.2021.bnk" not in archive.namelist()
            names = [name.casefold() for name in archive.namelist() if not name.endswith("/")]
            assert len(names) == len(set(names))
        with zipfile.ZipFile(android_base) as archive:
            assert archive.read("Art/android/h/hero_Gusin_skin.unity3d") == b"base-hero"
            assert archive.read("Audio/android/show_vo_1561.bnk") == b"base-voice"

        # A package-root prefix difference is matched only when the complete
        # Android category/platform-relative path is unique.
        prefixed_base = root / "prefixed-base.zip"
        unprefixed_donor = root / "unprefixed-donor.zip"
        prefixed_output = root / "prefixed-output.zip"
        make_zip(prefixed_base, {
            "Documents/dragon2017/assets/Art/android/n/next_Kagura_attack1.unity3d": b"kagura-base",
        })
        make_zip(unprefixed_donor, {
            "Art/android/n/next_Kagura_attack1.unity3d": b"kagura-donor",
        })
        merge_skin_packages(str(prefixed_base), str(unprefixed_donor), str(prefixed_output), True, False)
        with zipfile.ZipFile(prefixed_output) as archive:
            assert archive.read("Documents/dragon2017/assets/Art/android/n/next_Kagura_attack1.unity3d") == b"kagura-donor"

        # Missing base match must fail rather than silently emit a partial replacement.
        make_zip(replacement, {"Assets/Art/iOS/not_in_base.unity3d": b"x"})
        try:
            merge_skin_packages(str(base), str(replacement), str(output), True, False)
        except SkinReplacementError:
            pass
        else:
            raise AssertionError("unmatched replacement bundle was not rejected")

    print("SKIN LAB ART/UI REPLACEMENT TESTS PASSED")


if __name__ == "__main__":
    main()
