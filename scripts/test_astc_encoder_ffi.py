#!/usr/bin/env python3
from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    compiler = os.environ.get("CXX") or shutil.which("clang++") or shutil.which("c++")
    if not compiler:
        raise SystemExit("No C++ compiler is available for the ASTC FFI regression test.")

    source = ROOT / "native" / "astc_encoder" / "astc_encoder_ffi.cpp"
    mock_include = ROOT / "tests" / "astc_encoder_mock"
    harness = mock_include / "test_astc_encoder_ffi.cpp"
    if not source.is_file() or not harness.is_file():
        raise SystemExit("ASTC FFI regression-test source files are missing.")

    with tempfile.TemporaryDirectory(prefix="rein_astc_ffi_test_") as temporary:
        executable = Path(temporary) / "test_astc_encoder_ffi"
        command = [
            compiler,
            "-std=c++14",
            "-O2",
            "-Wall",
            "-Wextra",
            "-I",
            str(mock_include),
            str(source),
            str(harness),
            "-o",
            str(executable),
        ]
        subprocess.run(command, check=True, cwd=ROOT)
        subprocess.run([str(executable)], check=True, cwd=ROOT)


if __name__ == "__main__":
    main()
