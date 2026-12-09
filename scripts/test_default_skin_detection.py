#!/usr/bin/env python3
"""Regression tests for safe default-skin ID detection."""
import json
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

import converter_bridge as bridge


def make_zip(path: Path, metadata=None, bundle=False):
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        if metadata is not None:
            archive.writestr("metadata.json", json.dumps(metadata))
        if bundle:
            archive.writestr("assets/hero_bundle.unity3d", b"UnityFS-placeholder")


def detect(path: Path, title=""):
    return json.loads(bridge.detect_skin_id(str(path), title))


def main():
    assert len(bridge._DEFAULT_SKIN_RECORDS) == 133
    assert len({record["hero_id"] for record in bridge._DEFAULT_SKIN_RECORDS.values()}) == 133
    assert bridge._DEFAULT_SKIN_RECORDS["1091"]["default_skin"] == "Duke of Shards"
    assert bridge._DEFAULT_SKIN_RECORDS["091"]["default_skin_id"] == "091"

    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)

        # A labelled Hero ID maps to its verified default skin ID, preserving zero padding.
        akai = root / "akai.zip"
        make_zip(akai, {"hero_id": "091"})
        result = detect(akai)
        assert result["skinID"] == 91
        assert result["heroID"] == "091"
        assert result["detectionSource"] == "hero_id_default_skin"

        # Exact browser title resolves a default skin even when the bundle has no text metadata.
        aamon = root / "aamon-default.zip"
        make_zip(aamon, bundle=True)
        result = detect(aamon, "Aamon - Duke of Shards")
        assert result["skinID"] == 1091
        assert result["detectionSource"] == "verified_default_skin_title"

        # A non-default skin must not be silently mapped to the default skin.
        try:
            detect(aamon, "Aamon - Soul Reaver")
        except ValueError:
            pass
        else:
            raise AssertionError("Non-default skin title was incorrectly mapped.")

        # Explicit skin ID takes precedence over default hero mapping.
        explicit = root / "explicit.zip"
        make_zip(explicit, {"hero_id": "1091", "skin_id": "1094"})
        result = detect(explicit, "Aamon - Duke of Shards")
        assert result["skinID"] == 1094
        assert result["detectionSource"] == "explicit_skin_id"

        # Ambiguous hero IDs are rejected rather than guessed.
        ambiguous = root / "ambiguous.zip"
        make_zip(ambiguous, {"hero_id": "091", "iHeroID": "1091"})
        try:
            detect(ambiguous)
        except ValueError:
            pass
        else:
            raise AssertionError("Ambiguous Hero IDs were accepted.")

    print("DEFAULT SKIN ID DETECTION TESTS PASSED (133 heroes)")


if __name__ == "__main__":
    main()
