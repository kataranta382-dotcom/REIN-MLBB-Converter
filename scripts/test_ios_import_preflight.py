from __future__ import annotations

import tempfile
import zipfile
from pathlib import Path

from converter_bridge import _preflight_ios_input


def main() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        valid = root / "valid.zip"
        with zipfile.ZipFile(valid, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("Assets/Art/Hero.unity3d", b"UnityFS" + b"\x00" * 64)
            archive.writestr("readme.txt", b"valid package")
        report = _preflight_ios_input(valid, root / "out")
        assert report["unityBundles"] == 1
        assert report["files"] == 2

        missing_bundle = root / "missing-bundle.zip"
        with zipfile.ZipFile(missing_bundle, "w") as archive:
            archive.writestr("readme.txt", b"not a Unity package")
        try:
            _preflight_ios_input(missing_bundle, root / "out")
        except ValueError as exc:
            assert "no .unity3d bundles" in str(exc)
        else:
            raise AssertionError("ZIP without Unity bundles was accepted")

        empty = root / "empty.zip"
        with zipfile.ZipFile(empty, "w") as archive:
            archive.writestr("Assets/Art/Hero.unity3d", b"")
        try:
            _preflight_ios_input(empty, root / "out")
        except ValueError as exc:
            assert "is empty" in str(exc)
        else:
            raise AssertionError("Empty Unity bundle was accepted")

    print("iOS import preflight tests passed")


if __name__ == "__main__":
    main()
