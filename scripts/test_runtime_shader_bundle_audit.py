#!/usr/bin/env python3
"""Self-test for the private iOS shader bundle audit."""
from __future__ import annotations

import tempfile
from pathlib import Path

from audit_private_runtime_shader_bundles import REQUIRED_BUNDLES, audit_shader_bundles


def main() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        for index, name in enumerate(REQUIRED_BUNDLES):
            (root / name).write_bytes(b"UnityFS\x00" + bytes([index]) * 128)
        rows = audit_shader_bundles(root)
        assert len(rows) == 3
        assert {row[0] for row in rows} == set(REQUIRED_BUNDLES)
        assert all(size > 64 and len(digest) == 64 for _, size, digest in rows)

        # Missing bundles must fail closed.
        (root / REQUIRED_BUNDLES[0]).unlink()
        try:
            audit_shader_bundles(root)
        except RuntimeError as error:
            assert "MISSING:" in str(error)
        else:
            raise AssertionError("Missing shader bundle was not rejected")

        # A non-UnityFS payload must also fail closed.
        (root / REQUIRED_BUNDLES[0]).write_bytes(b"notUnity" + bytes(128))
        try:
            audit_shader_bundles(root)
        except RuntimeError as error:
            assert "BAD_SIGNATURE:" in str(error)
        else:
            raise AssertionError("Invalid shader signature was not rejected")

    print("PRIVATE IOS SHADER BUNDLE AUDIT TESTS PASSED")


if __name__ == "__main__":
    main()
