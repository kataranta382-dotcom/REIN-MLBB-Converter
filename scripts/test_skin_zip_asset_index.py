from __future__ import annotations

import io
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from index_skin_zip_asset_names import parse_central_directory, ZIPIndexError


def main() -> None:
    archive = io.BytesIO()
    members = [
        "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero_aurora_skin01_add.add",
        "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero_aurora_skin02_add.unity3d",
        "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero_aurora_texture.png",
    ]
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_STORED) as zipped:
        for name in members:
            zipped.writestr(name, b"fixture")

    data = archive.getvalue()
    with zipfile.ZipFile(io.BytesIO(data), "r") as zipped:
        infos = zipped.infolist()
        eocd = data.rfind(b"PK\\x05\\x06")
        assert eocd >= 0
        directory_size = int.from_bytes(data[eocd + 12:eocd + 16], "little")
        directory_offset = int.from_bytes(data[eocd + 16:eocd + 20], "little")
        entry_count = int.from_bytes(data[eocd + 10:eocd + 12], "little")
        directory = data[directory_offset:directory_offset + directory_size]
        detected = parse_central_directory(directory, entry_count)
        assert len(infos) == 3

    assert detected == sorted(members[:2], key=str.casefold), detected

    try:
        parse_central_directory(b"broken", 1)
    except (ZIPIndexError, struct.error, IndexError):
        pass
    else:
        raise AssertionError("Malformed central-directory bytes must fail closed.")

    print("SKIN ZIP CENTRAL-DIRECTORY INDEX TEST PASSED: add members detected, unrelated files omitted.")


if __name__ == "__main__":
    main()
