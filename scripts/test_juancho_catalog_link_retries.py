#!/usr/bin/env python3
from __future__ import annotations

import sys
from pathlib import Path
from urllib.error import URLError

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import validate_juancho_catalog_links as validator


def main() -> None:
    original_request = validator.request_bytes
    original_sleep = validator.time.sleep
    try:
        calls = {"zip": 0, "image": 0, "exhausted": 0}

        def flaky_zip(url: str):
            calls["zip"] += 1
            if calls["zip"] < 3:
                raise URLError(TimeoutError("temporary socket timeout"))
            return 206, "application/zip", b"PK\\x03\\x04payload", url

        validator.request_bytes = flaky_zip
        validator.time.sleep = lambda _seconds: None
        zip_result = validator.check_zip(("test-id", "Test Hero", "Test Skin", "https://example.test/skin.zip"))
        assert zip_result["ok"], zip_result
        assert calls["zip"] == 3, calls

        def flaky_image(url: str):
            calls["image"] += 1
            if calls["image"] < 2:
                raise URLError(TimeoutError("temporary socket timeout"))
            return 200, "image/png", b"\\x89PNG\\r\\n\\x1a\\n", url

        validator.request_bytes = flaky_image
        image_result = validator.check_image(("Test Hero", "https://example.test/hero.png"))
        assert image_result["ok"], image_result
        assert calls["image"] == 2, calls

        def unavailable(url: str):
            calls["exhausted"] += 1
            raise URLError(TimeoutError("temporary socket timeout"))

        validator.request_bytes = unavailable
        failed_result = validator.check_zip(("test-id", "Test Hero", "Missing Skin", "https://example.test/missing.zip"))
        assert not failed_result["ok"], failed_result
        assert calls["exhausted"] == validator.RETRIES, calls
    finally:
        validator.request_bytes = original_request
        validator.time.sleep = original_sleep

    print("JUANCHO LIVE LINK RETRY TESTS PASSED")


if __name__ == "__main__":
    main()
