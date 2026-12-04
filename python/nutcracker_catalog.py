from __future__ import annotations

import argparse
import base64
import hashlib
import json
import re
import struct
import urllib.request
import zlib
from dataclasses import dataclass
from typing import Any
from urllib.parse import urlsplit

BASE_URL = "https://nutcx.github.io/content/"
PUBLIC_KEYS = {
    "nutcx-content-2026-01": "MCowBQYDK2VwAyEA/nqv5THRQyePGH/ARBmY+hzQygbVq34lhQXzf/YmYpk="
}
MANIFEST_DOMAIN = b"MLBYTES-MANIFEST-V1\0"
BUNDLE_DOMAIN = b"MLBYTES-SIGNATURE-V1\0"
SIGNATURE_MAGIC = b"MLBSIG\0\0"
BUNDLE_MAGIC = b"MLBYTES\0"
MAX_MANIFEST = 64 * 1024
MAX_DOCUMENT = 40 * 1024 * 1024
MAX_DIRECTORY = 64 * 1024
MAX_ENTRY = 8 * 1024 * 1024
MAX_TOTAL_RAW = 32 * 1024 * 1024
HEADER_SIZE = 80
RECORD_SIZE = 64
MIN_READER = {3: 11, 4: 41, 6: 44, 7: 48}
REQUIRED = ("heroes.json", "preparations.json", "skin-tags.json")
REQUIRED_V7 = ("hero-costumes.json", *REQUIRED)


class CatalogError(ValueError):
    """Invalid, unsupported, or untrusted NutCracker catalog data."""


def _json_no_duplicates(data: bytes, label: str) -> Any:
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise CatalogError(f"{label}: duplicate JSON key {key!r}")
            result[key] = value
        return result

    try:
        return json.loads(
            data.decode("utf-8", errors="strict"),
            object_pairs_hook=pairs,
            parse_constant=lambda value: (_ for _ in ()).throw(
                CatalogError(f"{label}: invalid number {value}")
            ),
        )
    except (UnicodeError, json.JSONDecodeError) as exc:
        raise CatalogError(f"{label}: invalid UTF-8 JSON: {exc}") from exc


def _decode_spki_ed25519(value: str) -> bytes:
    der = base64.b64decode(value, validate=True)
    prefix = bytes.fromhex("302a300506032b6570032100")
    if len(der) != len(prefix) + 32 or not der.startswith(prefix):
        raise CatalogError("Trusted Ed25519 public key has an invalid SPKI encoding")
    return der[-32:]


# Dependency-free RFC 8032 Ed25519 verifier. Verification only; no signing.
_Q = 2**255 - 19
_L = 2**252 + 27742317777372353535851937790883648493
_D = (-121665 * pow(121666, _Q - 2, _Q)) % _Q
_I = pow(2, (_Q - 1) // 4, _Q)
_ID = (0, 1, 1, 0)


def _recover_x(y: int, sign: int) -> int:
    yy = y * y % _Q
    xx = (yy - 1) * pow((_D * yy + 1) % _Q, _Q - 2, _Q) % _Q
    x = pow(xx, (_Q + 3) // 8, _Q)
    if (x * x - xx) % _Q:
        x = x * _I % _Q
    if (x * x - xx) % _Q:
        raise CatalogError("Invalid Ed25519 point")
    if (x & 1) != sign:
        x = _Q - x
    return x


def _decode_point(encoded: bytes):
    if len(encoded) != 32:
        raise CatalogError("Invalid Ed25519 point length")
    value = int.from_bytes(encoded, "little")
    sign, y = value >> 255, value & ((1 << 255) - 1)
    if y >= _Q:
        raise CatalogError("Non-canonical Ed25519 point")
    x = _recover_x(y, sign)
    return (x, y, 1, x * y % _Q)


def _point_add(p, q):
    x1, y1, z1, t1 = p
    x2, y2, z2, t2 = q
    a = (y1 - x1) * (y2 - x2) % _Q
    b = (y1 + x1) * (y2 + x2) % _Q
    c = 2 * _D * t1 * t2 % _Q
    d = 2 * z1 * z2 % _Q
    e, f, g, h = (b - a) % _Q, (d - c) % _Q, (d + c) % _Q, (b + a) % _Q
    return (e * f % _Q, g * h % _Q, f * g % _Q, e * h % _Q)


def _scalar_mult(point, scalar: int):
    result, addend = _ID, point
    while scalar:
        if scalar & 1:
            result = _point_add(result, addend)
        addend = _point_add(addend, addend)
        scalar >>= 1
    return result


def _point_equal(p, q) -> bool:
    return (
        (p[0] * q[2] - q[0] * p[2]) % _Q == 0
        and (p[1] * q[2] - q[1] * p[2]) % _Q == 0
    )


def _base_point():
    y = 4 * pow(5, _Q - 2, _Q) % _Q
    x = _recover_x(y, 0)
    return (x, y, 1, x * y % _Q)


_BASE = _base_point()


def _verify_ed25519(public_key: bytes, message: bytes, signature: bytes) -> bool:
    if len(public_key) != 32 or len(signature) != 64:
        return False
    try:
        r_encoded, s_encoded = signature[:32], signature[32:]
        scalar = int.from_bytes(s_encoded, "little")
        if scalar >= _L:
            return False
        a_point, r_point = _decode_point(public_key), _decode_point(r_encoded)
        if not _point_equal(_scalar_mult(a_point, _L), _ID):
            return False
        if not _point_equal(_scalar_mult(r_point, _L), _ID):
            return False
        challenge = int.from_bytes(
            hashlib.sha512(r_encoded + public_key + message).digest(), "little"
        ) % _L
        return _point_equal(
            _scalar_mult(_BASE, scalar),
            _point_add(r_point, _scalar_mult(a_point, challenge)),
        )
    except CatalogError:
        return False


@dataclass(frozen=True)
class SignatureBlock:
    key_id: str
    prefix: bytes
    signature: bytes


def _parse_signature_block(data: bytes, label: str) -> SignatureBlock:
    if not 81 <= len(data) <= 208 or data[:8] != SIGNATURE_MAGIC:
        raise CatalogError(f"{label}: invalid MLBSIG block")
    version, algorithm, key_len, sig_len = struct.unpack_from("<HHHH", data, 8)
    if version != 1 or algorithm != 1 or not 1 <= key_len <= 128 or sig_len != 64:
        raise CatalogError(f"{label}: unsupported signature metadata")
    prefix_len = 16 + key_len
    if len(data) != prefix_len + sig_len:
        raise CatalogError(f"{label}: inconsistent signature block length")
    try:
        key_id = data[16:prefix_len].decode("utf-8", errors="strict")
    except UnicodeError as exc:
        raise CatalogError(f"{label}: invalid key ID encoding") from exc
    if not key_id or any(ord(ch) < 32 or 127 <= ord(ch) <= 159 for ch in key_id):
        raise CatalogError(f"{label}: invalid key ID")
    return SignatureBlock(key_id, data[:prefix_len], data[prefix_len:])


def _verify_signed(label: str, domain: bytes, signed_bytes: bytes, block_bytes: bytes) -> str:
    block = _parse_signature_block(block_bytes, label)
    encoded_key = PUBLIC_KEYS.get(block.key_id)
    if encoded_key is None:
        raise CatalogError(f"{label}: untrusted signing key {block.key_id!r}")
    key = _decode_spki_ed25519(encoded_key)
    if not _verify_ed25519(key, domain + signed_bytes + block.prefix, block.signature):
        raise CatalogError(f"{label}: Ed25519 signature verification failed")
    return block.key_id


def _decompress_entry(stored: bytes, raw_size: int, path: str) -> bytes:
    decoder = zlib.decompressobj()
    try:
        raw = decoder.decompress(stored, raw_size + 1)
        if len(raw) > raw_size or decoder.unconsumed_tail:
            raise CatalogError(f"{path}: decompressed data exceeds declared size")
        raw += decoder.flush()
    except zlib.error as exc:
        raise CatalogError(f"{path}: invalid zlib stream: {exc}") from exc
    if not decoder.eof or decoder.unused_data or decoder.unconsumed_tail:
        raise CatalogError(f"{path}: incomplete zlib stream or trailing bytes")
    if len(raw) != raw_size:
        raise CatalogError(f"{path}: decompressed size mismatch")
    return raw


def parse_document(data: bytes, expected_version: str) -> dict[str, Any]:
    if not HEADER_SIZE <= len(data) <= MAX_DOCUMENT or data[:8] != BUNDLE_MAGIC:
        raise CatalogError("Document.mlbytes: invalid size or magic")
    fmt_major, fmt_minor = struct.unpack_from("<HH", data, 8)
    (flags, header_size, schema, minimum_reader, reserved, release, revision,
     count, directory_size) = struct.unpack_from("<9I", data, 12)
    if (fmt_major, fmt_minor, flags, header_size) != (1, 0, 1, HEADER_SIZE):
        raise CatalogError("Document.mlbytes: unsupported header")
    if schema not in MIN_READER or minimum_reader < MIN_READER[schema] or reserved != 0:
        raise CatalogError("Document.mlbytes: unsupported schema or reader requirement")
    version = f"{release}.{revision}"
    if release == 0 or version != expected_version:
        raise CatalogError("Document.mlbytes: content version does not match manifest")
    required = REQUIRED_V7 if schema == 7 else REQUIRED
    if count != len(required) or not count * RECORD_SIZE <= directory_size <= MAX_DIRECTORY:
        raise CatalogError("Document.mlbytes: invalid entry count or directory size")
    payload_offset, stored_total, raw_total, signature_offset = struct.unpack_from("<4Q", data, 48)
    if payload_offset != HEADER_SIZE + directory_size or raw_total > MAX_TOTAL_RAW:
        raise CatalogError("Document.mlbytes: invalid payload bounds")
    if signature_offset != payload_offset + stored_total or signature_offset > len(data):
        raise CatalogError("Document.mlbytes: invalid signature offset")
    key_id = _verify_signed(
        "Document.mlbytes", BUNDLE_DOMAIN, data[:signature_offset], data[signature_offset:]
    )

    cursor = HEADER_SIZE
    directory_end = HEADER_SIZE + directory_size
    next_offset = raw_sum = 0
    previous_path = None
    records, seen = [], set()
    for _ in range(count):
        if cursor + RECORD_SIZE > directory_end:
            raise CatalogError("Document.mlbytes: truncated directory record")
        path_len = struct.unpack_from("<H", data, cursor)[0]
        codec, entry_flags = data[cursor + 2], data[cursor + 3]
        reserved_record = struct.unpack_from("<I", data, cursor + 4)[0]
        relative_offset, stored_size, raw_size = struct.unpack_from("<3Q", data, cursor + 8)
        digest = data[cursor + 32:cursor + 64]
        cursor += RECORD_SIZE
        if not 1 <= path_len <= 1024 or cursor + path_len > directory_end:
            raise CatalogError("Document.mlbytes: invalid path length")
        path_bytes = data[cursor:cursor + path_len]
        cursor += path_len
        try:
            path = path_bytes.decode("utf-8", errors="strict")
        except UnicodeError as exc:
            raise CatalogError("Document.mlbytes: invalid entry path") from exc
        if path not in required or path in seen or (
            previous_path is not None and previous_path >= path_bytes
        ):
            raise CatalogError("Document.mlbytes: unknown, duplicate, or unsorted entry")
        if codec not in (0, 1) or entry_flags or reserved_record or relative_offset != next_offset:
            raise CatalogError(f"Document.mlbytes: invalid record metadata for {path}")
        if stored_size > MAX_ENTRY or not 1 <= raw_size <= MAX_ENTRY or (
            codec == 0 and stored_size != raw_size
        ):
            raise CatalogError(f"Document.mlbytes: invalid entry size for {path}")
        next_offset += stored_size
        raw_sum += raw_size
        if next_offset > stored_total or raw_sum > MAX_TOTAL_RAW:
            raise CatalogError("Document.mlbytes: entry totals exceed limits")
        records.append((path, codec, relative_offset, stored_size, raw_size, digest))
        seen.add(path)
        previous_path = path_bytes
    if cursor != directory_end or next_offset != stored_total or raw_sum != raw_total:
        raise CatalogError("Document.mlbytes: directory totals are inconsistent")
    if seen != set(required):
        raise CatalogError("Document.mlbytes: required entry set is incomplete")

    entries = {}
    for path, codec, offset, stored_size, raw_size, expected_hash in records:
        start = payload_offset + offset
        stored = data[start:start + stored_size]
        if len(stored) != stored_size:
            raise CatalogError(f"{path}: payload is truncated")
        raw = stored if codec == 0 else _decompress_entry(stored, raw_size, path)
        if len(raw) != raw_size or hashlib.sha256(raw).digest() != expected_hash:
            raise CatalogError(f"{path}: entry size or SHA-256 mismatch")
        entries[path] = _json_no_duplicates(raw, path)
    return {
        "version": version, "schemaVersion": schema, "minimumReader": minimum_reader,
        "signatureKeyId": key_id, "entries": entries,
    }


def validate_manifest(manifest_bytes: bytes, signature_bytes: bytes) -> dict[str, Any]:
    if not 1 <= len(manifest_bytes) <= MAX_MANIFEST:
        raise CatalogError("manifest.json: invalid size")
    key_id = _verify_signed("manifest.sig", MANIFEST_DOMAIN, manifest_bytes, signature_bytes)
    manifest = _json_no_duplicates(manifest_bytes, "manifest.json")
    if not isinstance(manifest, dict) or manifest.get("schemaVersion") != 1:
        raise CatalogError("manifest.json: unsupported schema")
    content = manifest.get("content")
    if not isinstance(content, dict):
        raise CatalogError("manifest.json: missing content object")
    version = content.get("version")
    if not isinstance(version, str) or not re.fullmatch(
        r"[1-9][0-9]*\.(0|[1-9][0-9]*)", version
    ):
        raise CatalogError("manifest.json: invalid content version")
    expected_path = f"versions/{version}/Document.mlbytes"
    if content.get("path") != expected_path:
        raise CatalogError("manifest.json: unsafe or unexpected document path")
    digest, size = content.get("sha256"), content.get("sizeBytes")
    if not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest):
        raise CatalogError("manifest.json: invalid SHA-256")
    if type(size) is not int or not 1 <= size <= MAX_DOCUMENT:
        raise CatalogError("manifest.json: invalid document size")
    return {
        "manifest": manifest, "version": version, "path": expected_path,
        "sha256": digest, "sizeBytes": size, "signatureKeyId": key_id,
    }


def fetch_bytes(url: str, limit: int) -> bytes:
    if not url.startswith("https://"):
        raise CatalogError("Only HTTPS content URLs are allowed")
    request = urllib.request.Request(url, headers={"User-Agent": "REIN-MLBB-Converter/compat"})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            data = response.read(limit + 1)
    except Exception as exc:
        raise CatalogError(f"Download failed for {url}: {exc}") from exc
    if len(data) > limit:
        raise CatalogError(f"Downloaded content exceeds {limit} bytes")
    return data


def fetch_catalog(base_url: str = BASE_URL) -> dict[str, Any]:
    parsed = urlsplit(base_url)
    if (
        parsed.scheme != "https" or parsed.hostname != "nutcx.github.io"
        or parsed.username or parsed.password or parsed.query or parsed.fragment
        or not parsed.path.endswith("/")
    ):
        raise CatalogError("Catalog URL must be an HTTPS directory on nutcx.github.io")
    manifest_bytes = fetch_bytes(base_url + "manifest.json", MAX_MANIFEST)
    signature = fetch_bytes(base_url + "manifest.sig", 256)
    checked = validate_manifest(manifest_bytes, signature)
    document = fetch_bytes(base_url + checked["path"], MAX_DOCUMENT)
    if len(document) != checked["sizeBytes"] or hashlib.sha256(document).hexdigest() != checked["sha256"]:
        raise CatalogError("Document.mlbytes: manifest size or SHA-256 mismatch")
    return {**checked, **parse_document(document, checked["version"])}


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Verify and inspect the public NutCracker MLBytes catalog"
    )
    parser.add_argument("--base-url", default=BASE_URL)
    args = parser.parse_args()
    try:
        catalog = fetch_catalog(args.base_url)
    except CatalogError as exc:
        parser.exit(2, f"REIN catalog error: {exc}\n")
    entries = catalog["entries"]
    heroes = entries["heroes.json"]
    hero_count = len(heroes.get("heroes", [])) if isinstance(heroes, dict) else len(heroes)
    preparations = entries["preparations.json"]
    preparation_count = (
        len(preparations.get("types", preparations.get("preparations", [])))
        if isinstance(preparations, dict) else len(preparations)
    )
    print(f"Catalog version: {catalog['version']}")
    print(f"Document schema: {catalog['schemaVersion']}")
    print(f"Heroes: {hero_count}")
    print(f"Preparations entries: {preparation_count}")
    print("Skin tags: parsed")
    print(f"Signature key: {catalog['signatureKeyId']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
