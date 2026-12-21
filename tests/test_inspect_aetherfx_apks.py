from __future__ import annotations

import io
from pathlib import Path
import tempfile
import zipfile

from tools.inspect_aetherfx_apks import inspect_apks


def make_package(path: Path) -> None:
    apk_buffer = io.BytesIO()
    with zipfile.ZipFile(apk_buffer, "w", compression=zipfile.ZIP_DEFLATED) as apk:
        apk.writestr(
            "assets/flutter_assets/assets/data/manifest.bin",
            b"\x00\x01defSid replaceSid skinTag downloadUrl",
        )
        apk.writestr(
            "assets/flutter_assets/assets/data/readme.txt",
            "AetherFX catalog inspection fixture",
        )
        apk.writestr("lib/arm64-v8a/libapp.so", b"binary-fixture")
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as bundle:
        bundle.writestr("splits/base-master.apk", apk_buffer.getvalue())
        bundle.writestr("toc.pb", b"table-of-contents")


def main() -> None:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "fixture.apks"
        inventory_path = root / "inventory.json"
        assets_path = root / "assets.zip"
        make_package(source)

        inventory = inspect_apks(source, assets_path)
        assert inventory["apk_split_count"] == 1
        split = inventory["splits"][0]
        assert split["member_count"] == 3
        members = {item["path"]: item for item in split["members"]}
        binary_manifest = members["assets/flutter_assets/assets/data/manifest.bin"]
        assert binary_manifest["key_hits"]["defSid"] == 1
        assert binary_manifest["key_hits"]["replaceSid"] == 1
        assert members["assets/flutter_assets/assets/data/readme.txt"]["text_preview"]

        with zipfile.ZipFile(assets_path, "r") as exported:
            assert "splits/base-master.apk/assets/flutter_assets/assets/data/manifest.bin" in exported.namelist()
            assert "splits/base-master.apk/lib/arm64-v8a/libapp.so" not in exported.namelist()

    print("AETHERFX APK INVENTORY TESTS PASSED")


if __name__ == "__main__":
    main()
