from __future__ import annotations

import json
import tempfile
import zipfile
from pathlib import Path

from aetherfx_zip_scanner import scan_aetherfx_archive


def scan(payload: dict) -> dict:
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "sample.zip"
        with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as output:
            output.writestr("Metadata/skin.json", json.dumps(payload))
        return scan_aetherfx_archive(str(archive))


def main() -> None:
    found = scan({
        "heroId": 1011,
        "skinId": 1016,
        "defSid": 1011,
        "replaceSid": 1016,
        "name": "Sample",
    })
    assert found["heroID"] == "1011"
    assert found["skinID"] == "1016"
    assert found["defSid"] == "1011"
    assert found["replaceSid"] == "1016"
    assert found["detectionSource"] == "explicit_game_ids"

    # AetherFX mapping IDs remain distinct from the game's Hero/Skin IDs.
    mapping_only = scan({"defSid": 42001, "replaceSid": 42002, "id": "miya_001"})
    assert mapping_only["heroID"] is None
    assert mapping_only["skinID"] is None
    assert mapping_only["defSid"] == "42001"
    assert mapping_only["replaceSid"] == "42002"
    assert mapping_only["detectionSource"] == "aetherfx_sid_metadata"

    # Generic catalog keys and arbitrary numbers are never treated as IDs.
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "unlabelled.zip"
        with zipfile.ZipFile(archive, "w") as output:
            output.writestr("metadata.json", json.dumps({"id": 1016, "counter": 1011}))
        try:
            scan_aetherfx_archive(str(archive))
        except ValueError as error:
            assert "No explicit Hero ID" in str(error)
        else:
            raise AssertionError("Unlabelled numbers were incorrectly treated as game IDs.")

    # Conflicting values for one ID class must fail closed.
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "ambiguous.zip"
        with zipfile.ZipFile(archive, "w") as output:
            output.writestr("metadata.json", json.dumps({"skinId": 1016, "alternate": {"skinId": 1017}}))
        try:
            scan_aetherfx_archive(str(archive))
        except ValueError as error:
            assert "Ambiguous AetherFX metadata" in str(error)
        else:
            raise AssertionError("Ambiguous game Skin IDs were not rejected.")

    print("AETHERFX ZIP ID SCANNER CONTRACT PASSED")


if __name__ == "__main__":
    main()
