import hashlib
import struct
import sys
import unittest
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
import nutcracker_catalog as nc

SEED = bytes.fromhex(
    "9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60"
)
KEY_ID = "test-key"


def _encode_point(point):
    x, y, z, _ = point
    inverse_z = pow(z, nc._Q - 2, nc._Q)
    x = x * inverse_z % nc._Q
    y = y * inverse_z % nc._Q
    return (y | ((x & 1) << 255)).to_bytes(32, "little")


def _private_parts(seed):
    digest = hashlib.sha512(seed).digest()
    scalar_bytes = bytearray(digest[:32])
    scalar_bytes[0] &= 248
    scalar_bytes[31] &= 63
    scalar_bytes[31] |= 64
    return int.from_bytes(scalar_bytes, "little"), digest[32:]


def _sign(seed, message):
    scalar, prefix = _private_parts(seed)
    public = _encode_point(nc._scalar_mult(nc._BASE, scalar))
    r = int.from_bytes(hashlib.sha512(prefix + message).digest(), "little") % nc._L
    r_encoded = _encode_point(nc._scalar_mult(nc._BASE, r))
    challenge = int.from_bytes(
        hashlib.sha512(r_encoded + public + message).digest(), "little"
    ) % nc._L
    signature = r_encoded + ((r + challenge * scalar) % nc._L).to_bytes(32, "little")
    return public, signature


def _signature_prefix():
    key = KEY_ID.encode()
    return nc.SIGNATURE_MAGIC + struct.pack("<HHHH", 1, 1, len(key), 64) + key


def _signed_block(payload, domain):
    prefix = _signature_prefix()
    _, signature = _sign(SEED, domain + payload + prefix)
    return prefix + signature


def _make_document():
    entries = {
        "hero-costumes.json": b'{"costumes":{}}',
        "heroes.json": b'{"heroes":[]}',
        "preparations.json": b'{"types":[]}',
        "skin-tags.json": b'{"tags":[]}',
    }
    stored_parts, records = [], []
    offset = raw_total = 0
    for name, raw in sorted(entries.items(), key=lambda item: item[0].encode()):
        compressed = zlib.compress(raw)
        name_bytes = name.encode()
        record = struct.pack(
            "<HBBIQQQ32s", len(name_bytes), 1, 0, 0, offset,
            len(compressed), len(raw), hashlib.sha256(raw).digest()
        ) + name_bytes
        records.append(record)
        stored_parts.append(compressed)
        offset += len(compressed)
        raw_total += len(raw)
    directory, payload = b"".join(records), b"".join(stored_parts)
    payload_offset = nc.HEADER_SIZE + len(directory)
    signature_offset = payload_offset + len(payload)
    header = struct.pack(
        "<8sHH9I4Q", nc.BUNDLE_MAGIC, 1, 0, 1, nc.HEADER_SIZE,
        7, 48, 0, 1006, 7, len(entries), len(directory),
        payload_offset, len(payload), raw_total, signature_offset
    )
    unsigned = header + directory + payload
    return unsigned + _signed_block(unsigned, nc.BUNDLE_DOMAIN)


class CatalogReaderTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        public, _ = _sign(SEED, b"")
        import base64
        spki = bytes.fromhex("302a300506032b6570032100") + public
        cls.original_keys = dict(nc.PUBLIC_KEYS)
        nc.PUBLIC_KEYS.clear()
        nc.PUBLIC_KEYS[KEY_ID] = base64.b64encode(spki).decode()

    @classmethod
    def tearDownClass(cls):
        nc.PUBLIC_KEYS.clear()
        nc.PUBLIC_KEYS.update(cls.original_keys)

    def test_rfc8032_vector(self):
        public = bytes.fromhex(
            "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a"
        )
        signature = bytes.fromhex(
            "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155"
            "5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"
        )
        self.assertTrue(nc._verify_ed25519(public, b"", signature))

    def test_document_round_trip(self):
        parsed = nc.parse_document(_make_document(), "1006.7")
        self.assertEqual(parsed["schemaVersion"], 7)
        self.assertEqual(set(parsed["entries"]), set(nc.REQUIRED_V7))

    def test_document_rejects_tampering(self):
        data = bytearray(_make_document())
        data[100] ^= 1
        with self.assertRaises(nc.CatalogError):
            nc.parse_document(bytes(data), "1006.7")

    def test_manifest_signature_and_path(self):
        manifest = (
            b'{"schemaVersion":1,"publicationSequence":1,"channel":"production",'
            b'"publishedAt":"2026-01-01T00:00:00Z","content":{"version":"1006.7",'
            b'"path":"versions/1006.7/Document.mlbytes","sha256":"' + b"a" * 64
            + b'","sizeBytes":100},"client":{}}'
        )
        result = nc.validate_manifest(
            manifest, _signed_block(manifest, nc.MANIFEST_DOMAIN)
        )
        self.assertEqual(result["version"], "1006.7")
        bad = manifest.replace(
            b"versions/1006.7/Document.mlbytes", b"../Document.mlbytes"
        )
        with self.assertRaises(nc.CatalogError):
            nc.validate_manifest(bad, _signed_block(bad, nc.MANIFEST_DOMAIN))


if __name__ == "__main__":
    unittest.main(verbosity=2)
