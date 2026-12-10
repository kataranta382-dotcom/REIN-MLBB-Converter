#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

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
        assert "Audio is pass-through data" in patched
        assert patch_converter_file(runtime_file) is False  # idempotent

        start = patched.index("def _is_audio_source_path")
        end = patched.index("class Converter")
        namespace = {"Path": Path}
        exec(patched[start:end], namespace)
        discover = namespace["discover_unity_files"]
        source = root / "input"
        for relative in (
            "Assets/Art/hero.unity3d",
            "Assets/UI/ui.unity3d",
            "Assets/Audio/Android/bgm.unity3d",
            "Assets/Audio-iOS-BNK/voice.unity3d",
        ):
            item = source / relative
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(relative.encode("utf-8"))
        found = {p.relative_to(source).as_posix() for p in discover(source)}
        assert found == {"Assets/Art/hero.unity3d", "Assets/UI/ui.unity3d"}, found

        # The copy method must include .unity3d files under Audio without
        # passing them to UnityPy's conversion discovery.
        assert "or _is_audio_source_path(source_relative)" in patched
        print("PRIVATE RUNTIME AUDIO FILTER TESTS PASSED")


if __name__ == "__main__":
    main()
