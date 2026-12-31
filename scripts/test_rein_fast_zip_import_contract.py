#!/usr/bin/env python3
"""Source-contract checks for REIN's native, one-pass ZIP import path."""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def require(source: str, snippet: str, label: str) -> None:
    if snippet not in source:
        raise SystemExit(f"FAIL: {label}: missing {snippet!r}")


def main() -> None:
    swift = (ROOT / "ios/Sources/REINFastZIPImporter.swift").read_text(encoding="utf-8")
    converter = (ROOT / "ios/Sources/PythonConverter.swift").read_text(encoding="utf-8")
    bridge = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")

    for snippet, label in (
        ("import ZIPFoundation", "native ZIPFoundation importer"),
        ("extractionBufferSize = 1_048_576", "bounded 1 MiB streaming buffer"),
        ("skipCRC32: false", "CRC verification during extraction"),
        ("maximumEntries = 2_000", "entry-count limit"),
        ("maximumArchiveBytes: UInt64 = 1_073_741_824", "compressed archive size limit"),
        ("maximumExpandedBytes: UInt64 = 1_073_741_824", "expanded-size limit"),
        ("maximumSingleFileBytes: UInt64 = 268_435_456", "per-entry size limit"),
        ("maximumCompressionRatio = 200.0", "compression-ratio limit"),
        ("entry.type == .symlink", "symbolic-link rejection"),
        ("guard depth < 3", "nested ZIP depth limit"),
        ("func cleanup()", "temporary import cleanup"),
    ):
        require(swift, snippet, label)

    for snippet, label in (
        ("REINFastZIPImporter.prepare(", "native importer integration"),
        ("input: input,", "source ZIP URL passed to importer"),
        ("input: preparedInput.url,", "prepared staging path"),
        ("let converterInput = input", "converter uses prepared staging input"),
        ("converterInput.path", "conversion bridge uses staged input"),
        ("preparedInput.cleanup()", "temporary files are removed"),
    ):
        require(converter, snippet, label)

    for snippet, label in (
        ('".rein_fast_zip_import.json"', "native staging marker"),
        ("native_stage_metadata = _native_zip_import_metadata(converter_input)", "native staging recognition"),
        ("elif native_stage_metadata is not None:", "skip redundant Python extraction"),
        ("skipping duplicate Python extraction and empty-file copy.", "diagnostic for skipped extraction"),
        ("_expand_nested_skin_archives(", "legacy path remains for non-native inputs"),
        ("_preflight_ios_input(converter_input, parent, cancel_signal_path)", "structural preflight remains enabled"),
    ):
        require(bridge, snippet, label)

    print("REIN FAST ZIP IMPORT SOURCE CONTRACT PASSED")
    print("Native streaming extraction, CRC checks, ZIP safety limits, nested ZIP handling, cleanup, and Python preflight handoff are present.")


if __name__ == "__main__":
    main()
