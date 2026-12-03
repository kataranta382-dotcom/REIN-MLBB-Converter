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


def main():
    package_id = str(uuid.uuid4()).upper()
    rule_id = str(uuid.uuid4()).upper()
    now = datetime.datetime.now(datetime.timezone.utc)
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

    print("3105 BATCH BRIDGE FILE-TRANSFER TEST PASSED")


if __name__ == "__main__":
    main()
