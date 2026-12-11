from __future__ import annotations

import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from converter_bridge import _normalized_asset_relative_path, _preserve_audio_assets, _normalize_converted_output


def check_folder_source(root: Path) -> None:
    source = root / "source"
    output = root / "converted"
    audio = source / "dragon2017" / "Assets" / "Audio" / "Android" / "Banks"
    audio.mkdir(parents=True)
    expected = b"BNK test payload\x00\x01"
    (audio / "voice.bnk").write_bytes(expected)
    (audio / "voice.wem").write_bytes(b"WEM test payload")
    (audio / "voice.bytes").write_bytes(b"opaque audio payload")
    (source / "hero.unity3d").write_bytes(b"unity bundle")

    logs: list[str] = []
    count = _preserve_audio_assets(source, output, logs)
    assert count == 3, (count, logs)
    bnk = output / "Audio" / "ios" / "Banks" / "voice.bnk"
    wem = output / "Audio" / "ios" / "Banks" / "voice.wem"
    assert bnk.read_bytes() == expected
    assert wem.read_bytes() == b"WEM test payload"
    assert bnk.parent.parent == output / "Audio" / "ios"
    assert bnk.name == "voice.bnk"
    assert (output / "Audio" / "ios" / "Banks" / "voice.bytes").read_bytes() == b"opaque audio payload"
    normalized = _normalized_asset_relative_path(bnk.relative_to(output))
    assert normalized.as_posix() == (
        "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/Banks/voice.bnk"
    ), normalized
    assert any("byte-for-byte" in line and "no transcoding" in line for line in logs)


def check_zip_source(root: Path) -> None:
    archive_path = root / "skin.zip"
    output = root / "zip_converted"
    with zipfile.ZipFile(archive_path, "w") as archive:
        archive.writestr("dragon2017/Assets/Audio/Android/hero_voice.bnk", b"zip bnk")
        archive.writestr("dragon2017/Assets/Audio/Android/hero_voice.wem", b"zip wem")
        archive.writestr("dragon2017/Assets/Art/hero_skin.unity3d", b"bundle")
        archive.writestr("dragon2017/Assets/Audio/Android/extra.bytes", b"keep bytes")

    logs: list[str] = []
    count = _preserve_audio_assets(archive_path, output, logs)
    assert count == 3, (count, logs)
    assert (output / "Audio" / "ios" / "hero_voice.bnk").read_bytes() == b"zip bnk"
    assert (output / "Audio" / "ios" / "hero_voice.wem").read_bytes() == b"zip wem"
    assert (output / "Audio" / "ios" / "extra.bytes").read_bytes() == b"keep bytes"
    assert any("3 standalone audio file(s)" in line for line in logs)
    # The pass-through stage mirrors the source folder; the normalizer below
    # routes the unchanged files into the exact assets/Audio/ios target folder.
    _normalize_converted_output(output, root / "zip_converted.zip")
    final_audio = output / "com.mobile.legends" / "Documents" / "dragon2017" / "assets" / "Audio" / "ios"
    assert (final_audio / "hero_voice.bnk").read_bytes() == b"zip bnk"
    assert (final_audio / "hero_voice.wem").read_bytes() == b"zip wem"
    assert (final_audio / "extra.bytes").read_bytes() == b"keep bytes"
    assert not (final_audio / "Android").exists()


def check_normalization_renames_android_folder_to_ios(root: Path) -> None:
    output = root / "collision_output"
    archive = root / "collision_output.zip"
    android = output / "Audio" / "ios"
    android.mkdir(parents=True)
    payloads = {
        "sfx_2201.2021.bnk": b"bank bytes",
        "show_2201.2021.bnk": b"show bytes",
    }
    for name, payload in payloads.items():
        (android / name).write_bytes(payload)

    _normalize_converted_output(output, archive)

    ios = output / "com.mobile.legends" / "Documents" / "dragon2017" / "assets" / "Audio" / "ios"
    assert not (ios / "Android").exists()
    for name, payload in payloads.items():
        assert (ios / name).read_bytes() == payload
    with zipfile.ZipFile(archive, "r") as packaged:
        for name, payload in payloads.items():
            assert packaged.read((ios / name).relative_to(output).as_posix()) == payload
        assert packaged.testzip() is None


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="rein_audio_test_") as directory:
        root = Path(directory)
        check_folder_source(root)
        check_zip_source(root)
        check_normalization_renames_android_folder_to_ios(root)
    print("AUDIO ASSET PRESERVATION TESTS PASSED")
