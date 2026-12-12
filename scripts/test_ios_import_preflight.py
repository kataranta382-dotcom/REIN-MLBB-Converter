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

        invalid_header = root / "invalid-header.zip"
        with zipfile.ZipFile(invalid_header, "w") as archive:
            archive.writestr("Assets/Art/Fake.unity3d", b"not a Unity bundle")
        try:
            _preflight_ios_input(invalid_header, root / "out")
        except ValueError as exc:
            assert "unsupported or corrupt header" in str(exc)
        else:
            raise AssertionError("ZIP with a mislabeled .unity3d file was accepted")

        direct_bundle = root / "direct.unity3d"
        direct_bundle.write_bytes(b"UnityFS" + b"\x00" * 64)
        direct_report = _preflight_ios_input(direct_bundle, root / "out")
        assert direct_report["unityBundles"] == 1

        invalid_direct = root / "invalid-direct.unity3d"
        invalid_direct.write_bytes(b"not UnityFS")
        try:
            _preflight_ios_input(invalid_direct, root / "out")
        except ValueError as exc:
            assert "unsupported or corrupt header" in str(exc)
        else:
            raise AssertionError("Direct .unity3d with an invalid header was accepted")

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
