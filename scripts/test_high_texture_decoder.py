#!/usr/bin/env python3
from __future__ import annotations

import sys
import types
from enum import IntEnum
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from high_texture_decoder import install_high_texture_decoder, _format_info


class FakeImage:
    def __init__(self, mode, size, data):
        self.mode, self.size, self.data = mode, size, data

    def getchannel(self, _channel):
        return FakeImage("L", self.size, self.data)

    def convert(self, mode):
        return FakeImage(mode, self.size, self.data)


class TextureFormat(IntEnum):
    DXT1 = 10
    ETC_RGB4 = 34
    ASTC_RGBA_4x4 = 54
    ASTC_HDR_4x4 = 68
    RGBA32 = 4
    ETC_RGB4Crunched = 64
    ETC2_RGBA8Crunched = 65


unitypy = types.ModuleType("UnityPy")
unitypy.__path__ = []
enums = types.ModuleType("UnityPy.enums")
enums.TextureFormat = TextureFormat
sys.modules["UnityPy"] = unitypy
sys.modules["UnityPy.enums"] = enums


class FakeNative:
    version = 0x00010002

    def decode(self, format_id, data, width, height, block_width=0, block_height=0):
        if format_id == 11 and len(data) == 8:
            return FakeImage("RGBA", (width, height), bytes((2, 2, 2, 255)) * width * height)
        if format_id == 1:
            raise ValueError("deliberately invalid DXT1 block")
        raise ValueError(f"unexpected test format {format_id}")


def legacy_decoder(_data, width, height):
    return FakeImage("RGBA", (width, height), b"legacy")


def legacy_etc(_data, width, height, _fmt):
    return FakeImage("RGBA", (width, height), b"legacy-etc")


def legacy_astc_hdr(_data, width, height, _block, hdr):
    assert hdr is True
    return FakeImage("RGBA", (width, height), b"legacy-hdr")


texture_converter = types.SimpleNamespace(
    CONV_TABLE={
        TextureFormat.DXT1: (legacy_decoder, ()),
        TextureFormat.ETC_RGB4: (legacy_etc, ("ETC1",)),
        TextureFormat.ASTC_RGBA_4x4: (legacy_etc, ((4, 4),)),
        TextureFormat.ASTC_HDR_4x4: (legacy_astc_hdr, ((4, 4), True)),
        TextureFormat.RGBA32: (legacy_decoder, ()),
    },
    TEXTURE_FORMAT_BLOCK_SIZE_TABLE={
        TextureFormat.DXT1: (4, 4),
        TextureFormat.ETC_RGB4: (4, 4),
        TextureFormat.ASTC_RGBA_4x4: (4, 4),
        TextureFormat.ASTC_HDR_4x4: (4, 4),
        TextureFormat.RGBA32: None,
        TextureFormat.ETC_RGB4Crunched: (4, 4),
        TextureFormat.ETC2_RGBA8Crunched: (4, 4),
    },
    etc=legacy_etc,
)

assert _format_info(TextureFormat.ETC_RGB4, texture_converter.TEXTURE_FORMAT_BLOCK_SIZE_TABLE) == (11, 4, 4)
assert _format_info(TextureFormat.ASTC_RGBA_4x4, texture_converter.TEXTURE_FORMAT_BLOCK_SIZE_TABLE) == (19, 4, 4)
assert _format_info(TextureFormat.ASTC_HDR_4x4, texture_converter.TEXTURE_FORMAT_BLOCK_SIZE_TABLE) is None

dispatcher = install_high_texture_decoder(
    texture_converter,
    logger=lambda _message: None,
    native=FakeNative(),
)
assert TextureFormat.RGBA32 in texture_converter.CONV_TABLE
assert TextureFormat.ETC_RGB4Crunched in texture_converter.CONV_TABLE
assert TextureFormat.ETC2_RGBA8Crunched in texture_converter.CONV_TABLE

decode_etc = texture_converter.CONV_TABLE[TextureFormat.ETC_RGB4][0]
image = decode_etc(bytes(8), 4, 4, "ETC1")
assert image.mode == "RGBA" and image.size == (4, 4)
assert image.data[:4] == bytes((2, 2, 2, 255))

decode_dxt1 = texture_converter.CONV_TABLE[TextureFormat.DXT1][0]
fallback_image = decode_dxt1(bytes(7), 4, 4)
assert fallback_image.data == b"legacy"

# HDR ASTC must not be intercepted by the LDR native decoder.
hdr_decoder, hdr_args = texture_converter.CONV_TABLE[TextureFormat.ASTC_HDR_4x4]
assert hdr_decoder is legacy_astc_hdr
hdr_image = hdr_decoder(bytes(16), 4, 4, *hdr_args)
assert hdr_image.data == b"legacy-hdr"

snapshot = dispatcher.stats.snapshot()
assert snapshot["native_decodes"] == 1
assert snapshot["legacy_fallbacks"] == 1
assert "DXT1" in snapshot["fallback_formats"]
assert snapshot["legacy_only_formats"] == ["ASTC_HDR_4x4"]

decode_astc = texture_converter.CONV_TABLE[TextureFormat.ASTC_RGBA_4x4][0]
astc_result = decode_astc(bytes(16), 4, 4, (4, 4))
assert astc_result.size == (4, 4)
print("PASS: native decoder dispatch and UnityPy fallback.")
print("PASS: ASTC LDR uses native decoder; ASTC HDR retains HDR-aware UnityPy decoding.")
