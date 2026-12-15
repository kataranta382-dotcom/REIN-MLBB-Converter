# Third-party notices for REIN texture conversion

## texture2ddecoder-rs

The native HighTextureDecoder wrapper uses texture2ddecoder from
https://github.com/K0lb3/texture2ddecoder-rs at pinned revision
551fcbfbe86c05424ccc2ff942525c0ec7171d65.

The crate is dual-licensed MIT OR Apache-2.0. Codec credits and notices are
included in the dependency's source distribution. Its pixel output is
BGRA32, which the Python adapter converts to Pillow RGBA with an explicit
BGRA raw decoder.

## Arm ASTC Encoder

The native AstcEncoder framework is built from Arm's ASTC Encoder release
5.4.0, pinned at commit
3ee54d103ca66a5b1f751ad49a4b8064235e2cf9.

Project: https://github.com/ARM-software/astc-encoder
License: Apache-2.0. The upstream LICENSE.txt is retained in the build
checkout and its license terms apply to the codec.

native/astc_encoder/astc_encoder_ffi.cpp is a REIN C ABI wrapper around
the upstream astcenc library API; it does not contain the upstream codec.
