from __future__ import annotations

import io
import tempfile
import zipfile
from pathlib import Path
from unittest.mock import patch

from converter_bridge import (
    _expand_nested_skin_archives,
    _normalize_unityfs_raw_block_metadata,
    _preflight_ios_input,
)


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



def make_repairable_raw_unityfs(
    payload_size: int = 2072,
    declared_block_size: int = 2304,
    node_size: int | None = None,
    serialized_size: int | None = None,
) -> bytes:
    """Build a single-CAB, single-raw-block fixture with independently checkable lengths."""
    import struct

    node_size = payload_size if node_size is None else node_size
    serialized_size = node_size if serialized_size is None else serialized_size
    payload = bytearray(payload_size)
    if payload_size >= 20:
        payload[:20] = struct.pack(
            ">IIIII", 128, serialized_size, 17, 192, 0
        )

    cab_name = b"CAB-" + (b"a" * 32) + b"\x00"
    info = (
        (b"\x00" * 16)
        + struct.pack(">I", 1)
        + struct.pack(">IIH", declared_block_size, declared_block_size, 0)
        + struct.pack(">I", 1)
        + struct.pack(">QQI", 0, node_size, 0)
        + cab_name
    )
    prefix = (
        b"UnityFS\x00"
        + struct.pack(">I", 7)
        + b"2019.4.33f1\x00"
        + b"2019.4.33f1\x00"
    )
    total_size = len(prefix) + 8 + 12 + len(info) + len(payload)
    return (
        prefix
        + struct.pack(">Q", total_size)
        + struct.pack(">III", len(info), len(info), 0)
        + info
        + bytes(payload)
    )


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
                    make_unityfs_stub(b"\x00" * 8),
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
            assert "only opaque/non-Unity" in str(exc)
            assert "zero-byte" in str(exc)
        else:
            raise AssertionError("An archive with only an empty Unity placeholder was accepted")

        # Empty .unity3d placeholders beside real bundles no longer trigger a
        # full second copy of the extracted input tree. They are counted and
        # skipped by the matching private-runtime asset-copy patch.
        mixed_empty = root / "mixed-empty-placeholder.zip"
        with zipfile.ZipFile(mixed_empty, "w") as archive:
            archive.writestr("Assets/Art/Hero.unity3d", make_unityfs_stub())
            archive.writestr("Assets/Art/empty_placeholder.unity3d", b"")
        mixed_report = _preflight_ios_input(mixed_empty, root / "out")
        assert mixed_report["unityBundles"] == 1
        assert mixed_report["emptyUnityPlaceholders"] == 1

        empty_folder = root / "empty-placeholder-folder"
        empty_folder.mkdir()
        (empty_folder / "Hero.unity3d").write_bytes(make_unityfs_stub())
        (empty_folder / "empty_placeholder.unity3d").write_bytes(b"")
        folder_report = _preflight_ios_input(empty_folder, root / "out")
        assert folder_report["unityBundles"] == 1
        assert folder_report["emptyUnityPlaceholders"] == 1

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

        # Extensionless nested ZIPs remain supported while ordinary assets are
        # screened by a four-byte signature instead of repeated ZIP tail scans.
        extensionless_outer = root / "extensionless-nested.zip"
        extensionless_inner = make_zip_bytes({
            "Assets/Art/Extensionless.unity3d": make_unityfs_stub(b"\x00" * 64),
        })
        with zipfile.ZipFile(extensionless_outer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("payload/skin_payload", extensionless_inner)
            archive.writestr("payload/large-texture.bin", b"ordinary asset " * 4096)
        extensionless_expanded = _expand_nested_skin_archives(
            extensionless_outer, root / "extensionless-staging", lambda message: None
        )
        assert (extensionless_expanded / "payload/Assets/Art/Extensionless.unity3d").is_file()
        assert not (extensionless_expanded / "payload/skin_payload").exists()
        extensionless_report = _preflight_ios_input(extensionless_expanded, root / "out")
        assert extensionless_report["unityBundles"] == 1

        # Reproduce a verified single-raw-block metadata overstatement:
        # UnityFS says 2304 bytes, but the CAB and SerializedFile independently
        # prove that the complete payload is 2072 bytes (a 232-byte metadata gap).
        repair_stage = root / "rein_skin_archive_fixture" / "expanded_skin_tree" / "Art" / "android" / "h"
        repair_stage.mkdir(parents=True)
        repairable = repair_stage / "hero_moshushi_skin.unity3d"
        repairable_bytes = make_repairable_raw_unityfs()
        repairable.write_bytes(repairable_bytes)
        before_payload = repairable_bytes[-2072:]
        assert _normalize_unityfs_raw_block_metadata(repairable) is True
        repaired_bytes = repairable.read_bytes()
        assert repaired_bytes[-2072:] == before_payload, "A metadata repair must not alter or remove CAB payload bytes."
        import struct
        repair_prefix = (
            b"UnityFS\x00"
            + struct.pack(">I", 7)
            + b"2019.4.33f1\x00"
            + b"2019.4.33f1\x00"
        )
        repair_info_offset = len(repair_prefix) + 8 + 12
        repaired_block_sizes = struct.unpack_from(">II", repaired_bytes, repair_info_offset + 20)
        assert repaired_block_sizes == (2072, 2072), repaired_block_sizes

        # A genuinely short CAB must not be repaired by changing metadata:
        # node size and SerializedFile claim 2304 bytes, but only 2072 exist.
        truncated_stage = root / "rein_skin_archive_truncated" / "expanded_skin_tree"
        truncated_stage.mkdir(parents=True)
        truncated_bundle = truncated_stage / "truncated_skin.unity3d"
        truncated_bytes = make_repairable_raw_unityfs(
            payload_size=2072,
            declared_block_size=2304,
            node_size=2304,
            serialized_size=2304,
        )
        truncated_bundle.write_bytes(truncated_bytes)
        assert _normalize_unityfs_raw_block_metadata(truncated_bundle) is False
        assert truncated_bundle.read_bytes() == truncated_bytes, "Truncated payload must remain untouched."

        # Exercise the bounded parallel extraction branch with many independent files.
        parallel_archive = root / "parallel-skin.zip"
        parallel_payloads = {
            f"Assets/Art/parallel_{index:03d}.unity3d": (
                make_unityfs_stub(bytes([index % 251]) * (16 * 1024))
            )
            for index in range(48)
        }
        with zipfile.ZipFile(parallel_archive, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            for name, payload in parallel_payloads.items():
                archive.writestr(name, payload)
        parallel_expanded = _expand_nested_skin_archives(
            parallel_archive, root / "parallel-staging", lambda message: None
        )
        for name, payload in parallel_payloads.items():
            assert (parallel_expanded / name).read_bytes() == payload
        parallel_report = _preflight_ios_input(parallel_expanded, root / "out")
        assert parallel_report["unityBundles"] == len(parallel_payloads)

        # Extraction must not run a separate testzip() pass. Streaming reads to
        # EOF validate CRC while writing each entry, avoiding a second full
        # decompression pass over large outer and nested skin archives.
        one_pass = root / "one-pass-skin.zip"
        with zipfile.ZipFile(one_pass, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("Assets/Art/Hero.unity3d", make_unityfs_stub())
            archive.writestr("notes/readme.txt", b"streamed extraction integrity check")
        with patch.object(
            zipfile.ZipFile,
            "testzip",
            side_effect=AssertionError("redundant full ZIP CRC scan was called"),
        ):
            one_pass_expanded = _expand_nested_skin_archives(
                one_pass, root / "one-pass-staging", lambda message: None
            )
        assert (one_pass_expanded / "Assets/Art/Hero.unity3d").is_file()

        # CRC validation remains mandatory: corrupt a stored member and ensure
        # the streaming extraction fails instead of accepting damaged input.
        corrupt_crc = root / "bad-crc.zip"
        with zipfile.ZipFile(corrupt_crc, "w", compression=zipfile.ZIP_STORED) as archive:
            archive.writestr("payload.bin", b"CRC-protected payload " * 64)
        with zipfile.ZipFile(corrupt_crc, "r") as archive:
            member = archive.getinfo("payload.bin")
        raw = bytearray(corrupt_crc.read_bytes())
        header_offset = member.header_offset
        filename_length = int.from_bytes(raw[header_offset + 26:header_offset + 28], "little")
        extra_length = int.from_bytes(raw[header_offset + 28:header_offset + 30], "little")
        data_offset = header_offset + 30 + filename_length + extra_length
        raw[data_offset + 7] ^= 0x01
        corrupt_crc.write_bytes(raw)
        try:
            _expand_nested_skin_archives(
                corrupt_crc, root / "bad-crc-staging", lambda message: None
            )
        except ValueError as exc:
            assert "CRC" in str(exc) or "Bad CRC" in str(exc), str(exc)
        else:
            raise AssertionError("Corrupted ZIP member passed streaming CRC validation")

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
