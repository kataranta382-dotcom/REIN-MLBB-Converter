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
            "Documents/dragon2017/Assets/Art/iOS/hero_model.unity3d": b"base-model",
            "Documents/dragon2017/Assets/UI/iOS/hero_ui.unity3d": b"base-ui",
            "Documents/dragon2017/Assets/Audio/iOS/hero_audio.unity3d": b"keep-audio",
            "Documents/dragon2017/Assets/Art/iOS/keep.txt": b"keep-other",
        })
        make_zip(replacement, {
            "Documents/dragon2017/Assets/Art/iOS/hero_model.unity3d": b"new-model",
            "Documents/dragon2017/Assets/UI/iOS/hero_ui.unity3d": b"new-ui",
            "Documents/dragon2017/Assets/Audio/iOS/hero_audio.unity3d": b"must-not-copy",
        })
        report = merge_skin_packages(str(base), str(replacement), str(output), True, True)
        assert report["counts"] == {"art": 1, "ui": 1}
        with zipfile.ZipFile(output) as archive:
            assert archive.read("Documents/dragon2017/Assets/Art/iOS/hero_model.unity3d") == b"new-model"
            assert archive.read("Documents/dragon2017/Assets/UI/iOS/hero_ui.unity3d") == b"new-ui"
            assert archive.read("Documents/dragon2017/Assets/Audio/iOS/hero_audio.unity3d") == b"keep-audio"
            assert archive.read("Documents/dragon2017/Assets/Art/iOS/keep.txt") == b"keep-other"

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
