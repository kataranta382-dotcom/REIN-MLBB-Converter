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
    assert len(bridge._DEFAULT_SKIN_RECORDS) == 134
    assert len({record["hero_id"] for record in bridge._DEFAULT_SKIN_RECORDS.values()}) == 134
    assert bridge._DEFAULT_SKIN_RECORDS["1091"]["default_skin"] == "Duke of Shards"
    assert bridge._DEFAULT_SKIN_RECORDS["091"]["default_skin_id"] == "091"
    assert bridge._DEFAULT_SKIN_RECORDS["1341"]["default_skin"] == "Shepherd of Smiles"

    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)

        # A labelled Hero ID maps to its verified default skin ID, preserving zero padding.
        akai = root / "akai.zip"
        make_zip(akai, {"hero_id": "091"})
        result = detect(akai)
        assert result["skinID"] == 91
        assert result["heroID"] == "091"
        assert result["detectionSource"] == "hero_id_default_skin"

        # Newest released hero resolves through the verified default-skin registry.
        dori = root / "dori.zip"
        make_zip(dori, {"hero_id": "1341"})
        result = detect(dori)
        assert result["skinID"] == 1341
        assert result["heroID"] == "1341"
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

        # ZIP metadata detection stays independent of UnityPy/native Unity parsing.
        explicit_id = root / "explicit-skin-id.zip"
        make_zip(explicit_id, {"skin_id": "109710"}, bundle=True)
        result = detect(explicit_id)
        assert result["skinID"] == 109710
        assert result["detectionSource"] == "explicit_skin_id"

        # A bundle without safe metadata is rejected; the detector never opens UnityPy.
        unknown_bundle = root / "unknown-bundle.zip"
        make_zip(unknown_bundle, bundle=True)
        try:
            detect(unknown_bundle, "Aamon - Soul Reaver")
        except ValueError as exc:
            assert "Hindi ligtas i-load ang Unity3D bundle" in str(exc)
        else:
            raise AssertionError("Unknown Unity bundle must not trigger a native parser fallback.")

        # Damaged ZIP input returns a normal error rather than entering conversion.
        damaged = root / "damaged.zip"
        damaged.write_bytes(b"not-a-valid-zip")
        try:
            detect(damaged)
        except ValueError:
            pass
        else:
            raise AssertionError("Damaged ZIP should fail closed.")

    print("DEFAULT SKIN ID DETECTION TESTS PASSED (133 heroes)")


if __name__ == "__main__":
    main()
