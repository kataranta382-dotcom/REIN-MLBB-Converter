#!/usr/bin/env python3
"""Contract checks for the one-pass native ZIP staging handoff."""
from pathlib import Path
import json
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
import converter_bridge


def test_accepts_only_native_importer_staging_with_valid_manifest():
    with tempfile.TemporaryDirectory(prefix="rein-native-zip-test-") as temp:
        package = Path(temp) / "REINFastZIP-contract" / "expanded"
        package.mkdir(parents=True)
        metadata = {
            "schema_version": 1,
            "source_name": "sample.zip",
            "file_count": 3,
            "expanded_bytes": 1024,
        }
        (package.parent / ".rein_fast_zip_import.json").write_text(
            json.dumps(metadata), encoding="utf-8"
        )
        assert converter_bridge._native_zip_import_metadata(package) == metadata


def test_rejects_regular_user_folder_even_with_neighbor_manifest():
    with tempfile.TemporaryDirectory(prefix="rein-user-folder-") as temp:
        folder = Path(temp) / "expanded"
        folder.mkdir()
        (Path(temp) / ".rein_fast_zip_import.json").write_text(
            json.dumps({
                "schema_version": 1,
                "source_name": "forged.zip",
                "file_count": 1,
                "expanded_bytes": 16,
            }),
            encoding="utf-8",
        )
        assert converter_bridge._native_zip_import_metadata(folder) is None


def test_rejects_invalid_or_empty_manifest():
    with tempfile.TemporaryDirectory(prefix="REINFastZIP-invalid-") as temp:
        folder = Path(temp) / "expanded"
        folder.mkdir()
        marker = Path(temp) / ".rein_fast_zip_import.json"
        marker.write_text("{not-json", encoding="utf-8")
        assert converter_bridge._native_zip_import_metadata(folder) is None
        marker.write_text(json.dumps({
            "schema_version": 1,
            "source_name": "empty.zip",
            "file_count": 0,
            "expanded_bytes": 0,
        }), encoding="utf-8")
        assert converter_bridge._native_zip_import_metadata(folder) is None



def test_conversion_cancel_signal_is_observed():
    with tempfile.TemporaryDirectory(prefix="rein-cancel-signal-") as temp:
        signal = Path(temp) / "cancel.signal"
        assert converter_bridge._raise_if_rein_cancelled(str(signal)) is None
        signal.write_text("cancel", encoding="utf-8")
        try:
            converter_bridge._raise_if_rein_cancelled(str(signal))
        except converter_bridge._REINConversionCancelled:
            pass
        else:
            raise AssertionError("Cancel marker must raise the cooperative cancellation exception")


def test_run_conversion_accepts_cancel_signal_path():
    import inspect
    parameters = inspect.signature(converter_bridge.run_conversion).parameters
    assert "cancel_signal_path" in parameters
    assert parameters["cancel_signal_path"].default == ""


if __name__ == "__main__":
    test_accepts_only_native_importer_staging_with_valid_manifest()
    test_rejects_regular_user_folder_even_with_neighbor_manifest()
    test_rejects_invalid_or_empty_manifest()
    test_conversion_cancel_signal_is_observed()
    test_run_conversion_accepts_cancel_signal_path()
    print("NATIVE ZIP STAGING AND CANCELLATION TESTS PASSED")
