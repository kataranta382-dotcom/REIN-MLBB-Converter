import struct
import tempfile
import unittest
from pathlib import Path

from python.converter_bridge import _normalize_unityfs_raw_block_metadata


def build_raw_bundle(gap: int = 1, node_size_delta: int = 0, block_flags: int = 0x40) -> bytes:
    payload = struct.pack(">IIIII", 20, 30, 17, 20, 0) + b"asset-data"
    node_size = len(payload) + node_size_delta
    cab_name = b"CAB-" + (b"a" * 32) + b"\x00"
    info = (
        (b"\x00" * 16)
        + struct.pack(">I", 1)
        + struct.pack(">IIH", len(payload) + gap, len(payload) + gap, block_flags)
        + struct.pack(">I", 1)
        + struct.pack(">QQI", 0, node_size, 4)
        + cab_name
    )
    player = b"5.x.x\x00"
    engine = b"2017.4.21f1\x00"
    prefix = b"UnityFS\x00" + struct.pack(">I", 6) + player + engine
    total_size = len(prefix) + 8 + 12 + len(info) + len(payload)
    header = (
        prefix
        + struct.pack(">QIII", total_size, len(info), len(info), 0x40)
        + info
    )
    return header + payload


class UnityFSBlockMetadataRepairTests(unittest.TestCase):
    def make_staged_bundle(self, gap=1, node_size_delta=0, block_flags=0x40):
        temp = tempfile.TemporaryDirectory(prefix="rein_skin_archive_")
        self.addCleanup(temp.cleanup)
        root = Path(temp.name) / "expanded_skin_tree" / "Art" / "android"
        root.mkdir(parents=True)
        bundle = root / "raw_bundle.unity3d"
        original = build_raw_bundle(gap=gap, node_size_delta=node_size_delta, block_flags=block_flags)
        bundle.write_bytes(original)
        return bundle, original

    def read_block_sizes(self, bundle: Path):
        data = bundle.read_bytes()
        pos = 8 + 4
        for _ in range(2):
            pos = data.index(b"\x00", pos) + 1
        info_size = struct.unpack_from(">I", data, pos + 8)[0]
        info_offset = pos + 20
        info = data[info_offset:info_offset + info_size]
        return struct.unpack_from(">II", info, 20)

    def test_repairs_only_verified_one_byte_raw_block_overstatement(self):
        bundle, original = self.make_staged_bundle(gap=1)
        payload = original[-30:]
        self.assertTrue(_normalize_unityfs_raw_block_metadata(bundle))
        repaired = bundle.read_bytes()
        self.assertEqual(repaired[-30:], payload)
        self.assertEqual(self.read_block_sizes(bundle), (30, 30))

    def test_repairs_verified_mismatch_over_eight_bytes(self):
        bundle, original = self.make_staged_bundle(gap=9)
        payload = original[-30:]
        self.assertTrue(_normalize_unityfs_raw_block_metadata(bundle))
        repaired = bundle.read_bytes()
        self.assertEqual(repaired[-30:], payload)
        self.assertEqual(self.read_block_sizes(bundle), (30, 30))

    def test_does_not_repair_when_cab_size_disagrees_with_payload(self):
        bundle, original = self.make_staged_bundle(gap=1, node_size_delta=-1)
        self.assertFalse(_normalize_unityfs_raw_block_metadata(bundle))
        self.assertEqual(bundle.read_bytes(), original)

    def test_does_not_repair_compressed_block_metadata(self):
        bundle, original = self.make_staged_bundle(gap=1, block_flags=2)
        self.assertFalse(_normalize_unityfs_raw_block_metadata(bundle))
        self.assertEqual(bundle.read_bytes(), original)

    def test_does_not_modify_non_staging_folder(self):
        with tempfile.TemporaryDirectory(prefix="user_selected_folder_") as temp:
            bundle = Path(temp) / "raw_bundle.unity3d"
            original = build_raw_bundle(gap=1)
            bundle.write_bytes(original)
            self.assertFalse(_normalize_unityfs_raw_block_metadata(bundle))
            self.assertEqual(bundle.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
