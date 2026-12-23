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
    valid = [
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin.add",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin01",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin02.add",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin03.add",
    ]
    excluded = [
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin_high_add.unity3d",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin_low_add.unity3d",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/l/hero_xiongmeng_skin.add",
        "com.mobile.legends/Documents/dragon2017/assets/Art/ios/h/hero_xiongmeng_skin.add",
        "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/texture_skin.add",
    ]
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_STORED) as zipped:
        for name in valid + excluded:
            zipped.writestr(name, b"fixture")

    data = archive.getvalue()
    with zipfile.ZipFile(io.BytesIO(data), "r") as zipped:
        infos = zipped.infolist()
        eocd = data.rfind(b"PK\x05\x06")
        assert eocd >= 0
        directory_size = int.from_bytes(data[eocd + 12:eocd + 16], "little")
        directory_offset = int.from_bytes(data[eocd + 16:eocd + 20], "little")
        entry_count = int.from_bytes(data[eocd + 10:eocd + 12], "little")
        directory = data[directory_offset:directory_offset + directory_size]
        detected = parse_central_directory(directory, entry_count)
        assert len(infos) == len(valid) + len(excluded)

    assert detected == sorted(valid, key=str.casefold), detected

    try:
        parse_central_directory(b"broken", 1)
    except (ZIPIndexError, struct.error, IndexError):
        pass
    else:
        raise AssertionError("Malformed central-directory bytes must fail closed.")

    print("SKIN ZIP H-FOLDER INDEX TEST PASSED: base Art/android/h names kept; high/low and other paths excluded.")


if __name__ == "__main__":
    main()
