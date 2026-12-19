from __future__ import annotations

import io
import tempfile
import zipfile
from pathlib import Path

from converter_bridge import _expand_nested_skin_archives, _preflight_ios_input


def make_unityfs_stub(payload: bytes = b"\x00" * 64) -> bytes:
    import struct

    prefix = (
        b"UnityFS\x00"
        + struct.pack(">I", 7)
        + b"2019.4.33f1\x00"
        + b"2019.4.33f1\x00"
    )
    body = b"\x00" * 12 + payload
    total_size = len(prefix) + 8 + len(body)
    return prefix + struct.pack(">Q", total_size) + body


def make_zip_bytes(files: dict[str, bytes]) -> bytes:
    output = io.BytesIO()
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, content in files.items():
            archive.writestr(name, content)
    return output.getvalue()


def main() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        valid = root / "valid.zip"
        with zipfile.ZipFile(valid, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("Assets/Art/Hero.unity3d", make_unityfs_stub())
            archive.writestr("Assets/Art/stream_resource.unity3d", b"opaque MLBB stream resource")
            archive.writestr("readme.txt", b"valid package")
        report = _preflight_ios_input(valid, root / "out")
        assert report["unityBundles"] == 1
        assert report["opaqueUnityCompanions"] == 1
        assert report["files"] == 3

        # Bundle count is not capped at the former 384-bundle threshold.
        # This fixture stays far below the independent byte and ZIP-entry
        # safety limits, so the preflight must accept every valid Unity bundle.
        many_bundles = root / "many-bundles.zip"
        with zipfile.ZipFile(many_bundles, "w", compression=zipfile.ZIP_STORED) as archive:
            for index in range(385):
                archive.writestr(
                    f"Assets/Art/Hero_{index:03d}.unity3d",
                    make_unityfs_stub(b"\\x00" * 8),
                )
        many_report = _preflight_ios_input(many_bundles, root / "out")
        assert many_report["unityBundles"] == 385, many_report

        invalid_header = root / "invalid-header.zip"
        with zipfile.ZipFile(invalid_header, "w") as archive:
            archive.writestr("Assets/Art/Fake.unity3d", b"not a Unity bundle")
        try:
            _preflight_ios_input(invalid_header, root / "out")
        except ValueError as exc:
            assert "only opaque/non-Unity" in str(exc)
            assert "did not pass" in str(exc)
        else:
            raise AssertionError("ZIP with only a mislabeled .unity3d file was accepted")

        opaque_only = root / "opaque-only"
        opaque_only.mkdir()
        (opaque_only / "stream.unity3d").write_bytes(b"encrypted or proprietary stream")
        try:
            _preflight_ios_input(opaque_only, root / "out")
        except ValueError as exc:
            assert "only opaque/non-Unity" in str(exc)
        else:
            raise AssertionError("Folder with no supported Unity bundle was accepted")

        direct_bundle = root / "direct.unity3d"
        direct_bundle.write_bytes(make_unityfs_stub())
        direct_report = _preflight_ios_input(direct_bundle, root / "out")
        assert direct_report["unityBundles"] == 1
        assert direct_report["opaqueUnityCompanions"] == 0

        # UnityFS header size must match the bytes actually available.
        truncated = root / "truncated.unity3d"
        original_bundle = make_unityfs_stub(b"\x00" * 128)
        truncated.write_bytes(original_bundle[:-24])
        try:
            _preflight_ios_input(truncated, root / "out")
        except ValueError as exc:
            assert "header declares" in str(exc)
            assert "only" in str(exc)
        else:
            raise AssertionError("Truncated UnityFS file was accepted")

        invalid_direct = root / "invalid-direct.unity3d"
        invalid_direct.write_bytes(b"not UnityFS")
        try:
            _preflight_ios_input(invalid_direct, root / "out")
        except ValueError as exc:
            assert "Direct .unity3d file" in str(exc)
            assert "not a supported UnityFS" in str(exc)
        else:
            raise AssertionError("Direct .unity3d with an invalid header was accepted")

        missing_bundle = root / "missing-bundle.zip"
        with zipfile.ZipFile(missing_bundle, "w") as archive:
            archive.writestr("readme.txt", b"not a Unity package")
        try:
            _preflight_ios_input(missing_bundle, root / "out")
        except ValueError as exc:
            assert "no .unity3d Unity bundles" in str(exc)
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

        # A Custom Skin ZIP may contain real Unity files one or two ZIP levels down.
        inner = make_zip_bytes({
            "Assets/Art/Hero.unity3d": make_unityfs_stub(b"\x00" * 128),
            "Assets/Art/stream.unity3d": b"opaque companion bytes",
            "Assets/UI/portrait.unity3d": b"UnityWeb" + b"\x00" * 96,
        })
        outer = root / "outer-skin.zip"
        with zipfile.ZipFile(outer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("download/skin-content.zip", inner)
            archive.writestr("package-info.txt", b"Juancho custom skin archive")
        expanded = _expand_nested_skin_archives(outer, root / "staging", lambda message: None)
        assert expanded.is_dir()
        assert outer.is_file(), "The selected source ZIP must remain untouched."
        assert not (expanded / "download/skin-content.zip").exists()
        nested_report = _preflight_ios_input(expanded, root / "out")
        assert nested_report["unityBundles"] == 2
        assert nested_report["opaqueUnityCompanions"] == 1

        unsafe = root / "unsafe.zip"
        with zipfile.ZipFile(unsafe, "w") as archive:
            archive.writestr("../escape.txt", b"unsafe")
        try:
            _expand_nested_skin_archives(unsafe, root / "unsafe-staging", lambda message: None)
        except ValueError as exc:
            assert "Unsafe path" in str(exc)
        else:
            raise AssertionError("Nested ZIP path traversal was accepted")

    print("iOS import preflight and nested Custom Skin archive tests passed")


if __name__ == "__main__":
    main()
