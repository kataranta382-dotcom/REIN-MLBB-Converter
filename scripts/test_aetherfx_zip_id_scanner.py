from __future__ import annotations

import json
import tempfile
import zipfile
from pathlib import Path

from converter_bridge import detect_skin_id


def scan(payload: dict) -> dict:
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "sample.zip"
        with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as output:
            output.writestr("Metadata/skin.json", json.dumps(payload))
        return json.loads(detect_skin_id(str(archive)))


def main() -> None:
    found = scan({"heroId": 1011, "skinId": 1016, "name": "Sample"})
    assert found["ok"] is True
    assert found["heroID"] == 1011
    assert found["skinID"] == 1016
    assert found["detectionSource"] == "explicit_skin_id"
    assert found["verifiedMetadata"] is True

    # Catalog IDs and arbitrary numbers are not accepted as game Skin IDs.
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "unlabelled.zip"
        with zipfile.ZipFile(archive, "w") as output:
            output.writestr("metadata.json", json.dumps({"id": 1016, "counter": 1011}))
        try:
            detect_skin_id(str(archive))
        except ValueError as error:
            assert "Walang explicit Skin ID/Hero ID metadata" in str(error)
        else:
            raise AssertionError("Unlabelled numbers were incorrectly treated as game IDs.")

    # Conflicting explicit IDs must fail closed instead of choosing one.
    with tempfile.TemporaryDirectory(prefix="rein-aetherfx-") as directory:
        archive = Path(directory) / "ambiguous.zip"
        with zipfile.ZipFile(archive, "w") as output:
            output.writestr("metadata.json", json.dumps({"skinId": 1016, "alternate": {"skinId": 1017}}))
        try:
            detect_skin_id(str(archive))
        except ValueError as error:
            assert "Maraming Skin ID" in str(error)
        else:
            raise AssertionError("Ambiguous game Skin IDs were not rejected.")

    print("AETHERFX ZIP ID SCANNER CONTRACT PASSED")


if __name__ == "__main__":
    main()
