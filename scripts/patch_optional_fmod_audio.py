#!/usr/bin/env python3
"""Make UnityPy's optional FMOD decoder non-fatal in the REIN iOS runtime."""
from __future__ import annotations

import argparse
from pathlib import Path

IMPORT_OLD = "import fmod_toolkit"
IMPORT_NEW = """try:
    import fmod_toolkit
except ModuleNotFoundError:
    # The native FMOD runtime is optional in the iOS converter.
    fmod_toolkit = None
"""
CALL_OLD = """    return fmod_toolkit.raw_to_wav(
        audio_data,
        audio.m_Name,
        audio.m_Channels or 2,
        audio.m_Frequency or 44100,
        convert_pcm_float=convert_pcm_float,
    )
"""
CALL_NEW = """    if fmod_toolkit is None:
        raise RuntimeError(
            "FMOD audio decoding is unavailable in this iOS build. "
            "Raw FMOD-compressed audio cannot be exported; already-encoded "
            "audio and skin texture/material conversion remain available."
        )

    return fmod_toolkit.raw_to_wav(
        audio_data,
        audio.m_Name,
        audio.m_Channels or 2,
        audio.m_Frequency or 44100,
        convert_pcm_float=convert_pcm_float,
    )
"""
MARKER = "FMOD audio decoding is unavailable in this iOS build."


def patch(path: Path) -> str:
    source = path.read_text(encoding="utf-8")
    if MARKER in source and "except ModuleNotFoundError:" in source:
        compile(source, str(path), "exec")
        return "already-patched"
    # Some UnityPy distributions have no optional FMOD integration at all.
    if IMPORT_OLD not in source and "fmod_toolkit.raw_to_wav" not in source:
        compile(source, str(path), "exec")
        return "not-present"
    if source.count(IMPORT_OLD) != 1 or source.count(CALL_OLD) != 1:
        raise RuntimeError(
            f"UnityPy FMOD integration in {path} differs from the verified patch; "
            "refusing a partial replacement."
        )
    source = source.replace(IMPORT_OLD, IMPORT_NEW, 1)
    source = source.replace(CALL_OLD, CALL_NEW, 1)
    compile(source, str(path), "exec")
    path.write_text(source, encoding="utf-8")
    return "patched"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    args = parser.parse_args()
    status = patch(args.source)
    print(f"OPTIONAL FMOD PATCH: {status}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
