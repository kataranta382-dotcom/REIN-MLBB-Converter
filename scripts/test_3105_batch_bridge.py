#!/usr/bin/env python3
import datetime
import importlib.util
import json
import tempfile
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODULE_PATH = ROOT / "python" / "3105_batch_bridge.py"
SPEC = importlib.util.spec_from_file_location("3105_batch_bridge", MODULE_PATH)
bridge = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(bridge)

CONVERTER_BRIDGE_PATH = ROOT / "python" / "converter_bridge.py"
CONVERTER_SPEC = importlib.util.spec_from_file_location(
    "converter_bridge", CONVERTER_BRIDGE_PATH
)
converter_bridge = importlib.util.module_from_spec(CONVERTER_SPEC)
CONVERTER_SPEC.loader.exec_module(converter_bridge)


def main():
    package_id = str(uuid.uuid4()).upper()
    rule_id = str(uuid.uuid4()).upper()
    now = datetime.datetime.now()
    source = {
        "project": {
            "id": package_id,
            "name": "Batch bridge transfer test",
            "author": "REIN",
            "isPrivate": False,
            "createdAt": now,
            "updatedAt": now,
            "bundleIdentifiers": ["com.example.mlbb"],
            "directories": [],
            "rules": [{
                "id": rule_id,
                "operation": "replace",
                "containerKind": "application",
                "bundleID": "com.example.mlbb",
                "relativePath": "Documents/test/hero.unity3d",
                "replacementFilename": "hero.unity3d",
                "replacementData": b"REIN-3105-batch-test"
            }]
        }
    }

    with tempfile.TemporaryDirectory(prefix="rein-3105-bridge-test-") as tmp:
        root = Path(tmp)
        source_path = root / "v9-payload.plist"
        output_path = root / "v3-payload.plist"
        import plistlib
        source_path.write_bytes(plistlib.dumps(source, fmt=plistlib.FMT_BINARY))

        response = json.loads(bridge.build_v3_payload(str(source_path), str(output_path)))
        assert response["ok"] is True
        assert response["packageID"] == package_id
        assert response["payloadBytes"] == output_path.stat().st_size
        assert "payload" not in response
        assert output_path.read_bytes().startswith(b"bplist00")

        verification = json.loads(bridge.verify_v3_payload(str(output_path), package_id))
        assert verification["ok"] is True
        assert verification["rules"] == 1
        assert verification["selfVerification"] == "passed"

    # Regression test: the ZIP and extracted converted tree must keep the
    # same basename, otherwise Swift's automatic .3105 writer scans an empty path.
    with tempfile.TemporaryDirectory(prefix="rein-output-pair-test-") as tmp:
        root = Path(tmp)
        source_tree = root / "converter-output-tree"
        source_tree.mkdir()
        (source_tree / "hero_ixia_skin.unity3d").write_bytes(b"converted-bundle")
        source_zip = root / "converter-output-tree.zip"
        source_zip.write_bytes(b"zip-placeholder")

        paired_root, paired_zip = converter_bridge._align_output_pair(
            root, "freya_prime_iOS", source_tree, source_zip
        )
        assert paired_root == root / "freya_prime_iOS"
        assert paired_zip == root / "freya_prime_iOS.zip"
        assert (paired_root / "hero_ixia_skin.unity3d").read_bytes() == b"converted-bundle"
        assert paired_zip.read_bytes() == b"zip-placeholder"

        # Re-converting the same input replaces the old pair without adding
        # numeric suffixes, keeping the filename identical to the source name.
        second_tree = root / "second-source"
        second_tree.mkdir()
        (second_tree / "hero_freya_skin.unity3d").write_bytes(b"second-bundle")
        second_zip = root / "second-source.zip"
        second_zip.write_bytes(b"second-zip")
        (root / "freya_prime_iOS_2").mkdir()
        (root / "freya_prime_iOS_2.zip").write_bytes(b"unrelated")
        paired_root2, paired_zip2 = converter_bridge._align_output_pair(
            root, "freya_prime_iOS", second_tree, second_zip
        )
        assert paired_root2 == root / "freya_prime_iOS"
        assert paired_zip2 == root / "freya_prime_iOS.zip"
        assert (paired_root2 / "hero_freya_skin.unity3d").read_bytes() == b"second-bundle"
        assert paired_zip2.read_bytes() == b"second-zip"
        assert (root / "freya_prime_iOS_2" / "does-not-exist").exists() is False

    print("3105 BATCH BRIDGE FILE-TRANSFER TEST PASSED")
    print("CONVERTED ZIP / SOURCE TREE PAIRING TEST PASSED")


if __name__ == "__main__":
    main()
