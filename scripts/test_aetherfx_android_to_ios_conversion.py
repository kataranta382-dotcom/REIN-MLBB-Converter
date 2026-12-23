#!/usr/bin/env python3
"""Regression tests for routing Android AetherFX source ZIPs through REIN's iOS converter."""
from __future__ import annotations

import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

import converter_bridge  # noqa: E402


def main() -> None:
    # A successful ZIP conversion must not crash while producing optional
    # decoder telemetry when no high_texture_dispatcher was constructed.
    assert converter_bridge._texture_decoder_summary() == {
        "backend": "UnityPy texture conversion table; no high-texture dispatcher configured"
    }
    normalize = converter_bridge._normalized_asset_relative_path

    assert normalize("Art/android/h/hero_Lukas.unity3d").as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/Art/ios/h/hero_Lukas.unity3d"
    )
    assert normalize(
        "com.mobile.legends/files/dragon2017/assets/Document/android/Document.unity3d"
    ).as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
    )
    assert normalize(
        "com.mobile.legends/files/dragon2017/assets/Document/android/BattleConfig.unity3d"
    ).as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d"
    )
    assert normalize("Audio/android/voice/hero.bnk").as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/voice/hero.bnk"
    )
    assert normalize("UI/android/atlas/hero.unity3d").as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/UI/ios/atlas/hero.unity3d"
    )

    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-android-ios-") as temp:
        root = Path(temp)

        # Large input ZIP extraction must produce visible progress updates while
        # preserving the exact payload bytes for the downstream Unity converter.
        progress_zip = root / "progress-check.zip"
        progress_payload = b"R" * (10 * 1024 * 1024)
        with zipfile.ZipFile(progress_zip, "w", compression=zipfile.ZIP_STORED) as archive:
            archive.writestr("Art/android/h/progress-check.unity3d", progress_payload)
        progress_logs = []
        progress_output = converter_bridge._expand_nested_skin_archives(
            progress_zip, root / "progress-work", progress_logs.append
        )
        assert (
            progress_output / "Art" / "android" / "h" / "progress-check.unity3d"
        ).read_bytes() == progress_payload
        assert any("PROGRESS 2.0%" in line for line in progress_logs)
        assert any("PROGRESS 2.8%" in line for line in progress_logs)

        archive_path = root / "android-aetherfx-288-bundles.zip"
        with zipfile.ZipFile(archive_path, "w", compression=zipfile.ZIP_STORED) as archive:
            for index in range(288):
                archive.writestr(
                    f"Art/android/h/hero_Lukas_bundle_{index:03d}.unity3d",
                    b"UnityFSX" + bytes([index % 256]),
                )
            archive.writestr("Document/android/Document.unity3d", b"MLBB-document")
            archive.writestr("Document/android/BattleConfig.unity3d", b"MLBB-battle-config")
            archive.writestr("Document/android/LoadResSplit_astc.unity3d", b"opaque-loadres")
            archive.writestr("Document/android/LoadResVar_astc.unity3d", b"opaque-loadres-var")
            archive.writestr("Document/android/ResCheckConf.unity3d", b"opaque-res-check")
        preflight = converter_bridge._preflight_ios_input(archive_path, root / "out")
        assert preflight["unityBundles"] == 288
        assert preflight["opaqueUnityCompanions"] == 5

        # The real Android source ZIP carries Document and BattleConfig as
        # separate MLBB containers. Preserve the selected Document bytes, and
        # never collapse BattleConfig into the singleton Document filename.
        source_tree = root / "source"
        document_source = (
            source_tree / "com.mobile.legends" / "files" / "dragon2017"
            / "assets" / "Document" / "android"
        )
        document_source.mkdir(parents=True)
        (document_source / "Document.unity3d").write_bytes(b"selected-document")
        (document_source / "BattleConfig.unity3d").write_bytes(b"selected-battle-config")
        (document_source / "LoadResSplit_astc.unity3d").write_bytes(b"opaque-loadres")
        (document_source / "LoadResVar_astc.unity3d").write_bytes(b"opaque-loadres-var")
        (document_source / "ResCheckConf.unity3d").write_bytes(b"opaque-res-check")
        output_tree = root / "document-output"
        stale_document = output_tree / "Document" / "ios" / "Document.unity3d"
        stale_document.parent.mkdir(parents=True)
        stale_document.write_bytes(b"stale-document")
        # The private-runtime patch excludes opaque .unity3d companions from
        # UnityPy and copies these source files byte-for-byte into the output.
        # Recreate that converter output here so the following assertions
        # specifically exercise path normalization and ZIP retention.
        for companion in (
            "BattleConfig.unity3d",
            "LoadResSplit_astc.unity3d",
            "LoadResVar_astc.unity3d",
            "ResCheckConf.unity3d",
        ):
            target = output_tree / "Document" / "android" / companion
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(document_source / companion, target)
        assert converter_bridge._preserve_selected_package_document(
            source_tree, output_tree
        ) is True
        assert (
            output_tree / "Document" / "android" / "Document.unity3d"
        ).read_bytes() == b"selected-document"
        document_zip = root / "document-output.zip"
        _, document_zip = converter_bridge._normalize_converted_output(
            output_tree, document_zip
        )
        with zipfile.ZipFile(document_zip, "r") as archive:
            assert archive.testzip() is None
            assert (
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
                in archive.namelist()
            )
            assert (
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d"
                in archive.namelist()
            )
            assert (
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResSplit_astc.unity3d"
                in archive.namelist()
            )
            assert (
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResVar_astc.unity3d"
                in archive.namelist()
            )
            assert (
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/ResCheckConf.unity3d"
                in archive.namelist()
            )
            assert archive.read(
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
            ) == b"selected-document"
            assert archive.read(
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d"
            ) == b"selected-battle-config"
            assert archive.read(
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResSplit_astc.unity3d"
            ) == b"opaque-loadres"
            assert archive.read(
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/LoadResVar_astc.unity3d"
            ) == b"opaque-loadres-var"
            assert archive.read(
                "com.mobile.legends/Documents/dragon2017/assets/Document/ios/ResCheckConf.unity3d"
            ) == b"opaque-res-check"

        output_root = root / "converted"
        (output_root / "Art" / "android" / "h").mkdir(parents=True)
        (output_root / "Art" / "ios" / "h").mkdir(parents=True)
        (output_root / "Audio" / "android" / "voice").mkdir(parents=True)
        (output_root / "Art" / "android" / "h" / "hero.unity3d").write_bytes(b"android-version")
        (output_root / "Art" / "ios" / "h" / "hero.unity3d").write_bytes(b"ios-version")
        (output_root / "Audio" / "android" / "voice" / "hero.bnk").write_bytes(b"original-bnk")
        output_zip = root / "converted.zip"

        normalized_root, normalized_zip = converter_bridge._normalize_converted_output(
            output_root, output_zip
        )
        expected_art = (
            "com.mobile.legends/Documents/dragon2017/assets/Art/ios/h/hero.unity3d"
        )
        expected_audio = (
            "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/voice/hero.bnk"
        )
        with zipfile.ZipFile(normalized_zip, "r") as archive:
            assert archive.testzip() is None
            assert expected_art in archive.namelist()
            assert expected_audio in archive.namelist()
            assert archive.read(expected_art) == b"ios-version"
            assert archive.read(expected_audio) == b"original-bnk"
        assert normalized_root.is_dir()

    print("AETHERFX ANDROID-TO-IOS CONVERTER TESTS PASSED")
    print("Android paths normalize to iOS; 288 Unity bundles pass source preflight; Document, BattleConfig, and LoadResSplit stay distinct; iOS duplicates win; BNK bytes remain unchanged.")


if __name__ == "__main__":
    main()
