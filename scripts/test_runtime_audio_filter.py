#!/usr/bin/env python3
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from patch_runtime_converter import patch_converter_file, DISCOVER_OLD, COPY_OLD


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_runtime_audio_patch_") as temporary:
        root = Path(temporary)
        runtime_file = root / "mlbb_ios_converter.py"
        runtime_file.write_text(
            "from pathlib import Path\n"
            "import shutil\n"
            + DISCOVER_OLD
            + "\n"
            + "class Stats:\n"
            + "    copied_files = 0\n"
            + "class Converter:\n"
            + "    stats = Stats()\n"
            + COPY_OLD,
            encoding="utf-8",
        )
        assert patch_converter_file(runtime_file) is True
        patched = runtime_file.read_text(encoding="utf-8")
        compile(patched, str(runtime_file), "exec")
        assert "_is_audio_source_path" in patched
        assert "_is_convertible_unity_bundle" in patched
        assert "opaque .unity3d resource/stream companions" in patched
        assert patch_converter_file(runtime_file) is False  # idempotent

        start = patched.index("def _is_audio_source_path")
        end = patched.index("class Converter")
        namespace = {"Path": Path}
        exec(patched[start:end], namespace)
        discover = namespace["discover_unity_files"]
        audio_filter = namespace["_is_audio_source_path"]
        is_bundle = namespace["_is_convertible_unity_bundle"]
        source = root / "input"
        payloads = {
            "Assets/Art/hero.unity3d": b"UnityFS" + b"hero-bundle",
            "Assets/UI/ui.unity3d": b"UnityWeb" + b"ui-bundle",
            "Assets/Art/opaque_stream.unity3d": b"opaque MLBB stream bytes",
            "Assets/Art/empty_placeholder.unity3d": b"",
            "Assets/Audio/Android/bgm.unity3d": b"raw audio bundle",
            "Assets/Audio-iOS-BNK/voice.unity3d": b"raw BNK-like payload",
        }
        for relative, payload in payloads.items():
            item = source / relative
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(payload)
        found = {p.relative_to(source).as_posix() for p in discover(source)}
        assert found == {"Assets/Art/hero.unity3d", "Assets/UI/ui.unity3d"}, found
        assert is_bundle(source / "Assets/Art/hero.unity3d")
        assert not is_bundle(source / "Assets/Art/opaque_stream.unity3d")

        # Execute the actual patched copy method: Audio .unity3d and BNK files
        # must be copied unchanged, while Art .unity3d remains a conversion job.
        class_start = patched.index("class Converter:")
        method_start = patched.index("    def _copy_non_unity", class_start)
        method_end = patched.find("\n    def ", method_start + 5)
        method_source = patched[method_start:method_end]
        def path_with_ios_segments(path: Path) -> Path:
            return Path(*("ios" if part.lower() == "android" else part for part in path.parts))
        namespace = {"Path": Path, "shutil": shutil, "path_with_ios_segments": path_with_ios_segments, "_is_audio_source_path": audio_filter, "_is_convertible_unity_bundle": is_bundle}
        exec("class DummyConverter:\n" + method_source, namespace)
        dummy = namespace["DummyConverter"]()
        dummy.stats = SimpleNamespace(copied_files=0)
        copied = root / "copied"
        (source / "Assets/Audio/Android/bgm.unity3d").write_bytes(b"raw audio bundle")
        (source / "Assets/Audio/Android/voice.bnk").write_bytes(b"raw BNK")
        dummy._copy_non_unity(source, copied)
        assert (copied / "Assets/Audio/ios/bgm.unity3d").read_bytes() == b"raw audio bundle"
        assert (copied / "Assets/Audio/ios/voice.bnk").read_bytes() == b"raw BNK"
        assert (copied / "Assets/Art/opaque_stream.unity3d").read_bytes() == b"opaque MLBB stream bytes"
        assert not (copied / "Assets/Art/hero.unity3d").exists()
        assert not (copied / "Assets/Art/empty_placeholder.unity3d").exists()
        assert dummy.stats.copied_files == 4

        print("PRIVATE RUNTIME AUDIO FILTER TESTS PASSED")


if __name__ == "__main__":
    main()
