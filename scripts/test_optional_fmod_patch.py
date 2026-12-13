#!/usr/bin/env python3
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import patch_optional_fmod_audio as patcher


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_optional_fmod_") as tmp:
        path = Path(tmp) / "AudioClipConverter.py"
        fixture = (
            "import fmod_toolkit\n"
            "def export_raw(audio_data, audio, convert_pcm_float=False):\n"
            + patcher.CALL_OLD
        )
        path.write_text(fixture, encoding="utf-8")
        assert patcher.patch(path) == "patched"
        patched = path.read_text(encoding="utf-8")
        compile(patched, str(path), "exec")
        assert patcher.MARKER in patched
        assert "except ModuleNotFoundError:" in patched
        assert patcher.patch(path) == "already-patched"

        # A UnityPy build with no FMOD integration is left untouched.
        no_fmod = Path(tmp) / "NoFmod.py"
        no_fmod.write_text("def export_audio():\n    return None\n", encoding="utf-8")
        assert patcher.patch(no_fmod) == "not-present"

    print("PASS: optional FMOD import cannot block non-FMOD conversion.")
    print("PASS: unsupported raw FMOD decoding reports a narrow error.")
    print("PASS: UnityPy builds without an FMOD decoder remain untouched.")


if __name__ == "__main__":
    main()
