#!/usr/bin/env python3
"""Regression tests for transient failures in the Tin0521/live skin link scan."""
from __future__ import annotations

import urllib.error
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import validate_skin_catalog_links as validator


class FakeZipResponse:
    status = 206
    headers = {"Content-Type": "application/zip"}

    def __init__(self, url: str):
        self.url = url

    def __enter__(self):
        return self

    def __exit__(self, *_args):
        return False

    def geturl(self) -> str:
        return self.url

    def read(self, _size: int = -1) -> bytes:
        return b"PK\\x03\\x04test-payload"


def main() -> None:
    row = (
        "retry-test-id",
        "Retry Test Hero",
        None,
        "Retry Test Skin",
        "test",
        "https://example.test/retry-test.zip",
    )
    original_urlopen = validator.urllib.request.urlopen
    original_sleep = validator.time.sleep
    try:
        calls = 0

        def flaky_timeout(request, timeout):
            nonlocal calls
            calls += 1
            if calls < 4:
                raise urllib.error.URLError(TimeoutError("temporary read timeout"))
            return FakeZipResponse(request.full_url)

        validator.urllib.request.urlopen = flaky_timeout
        validator.time.sleep = lambda _seconds: None
        result = validator.check(row)
        assert result[0], result
        assert calls == 4, calls

        calls = 0

        def permanent_timeout(_request, timeout):
            nonlocal calls
            calls += 1
            raise urllib.error.URLError(TimeoutError("temporary read timeout"))

        validator.urllib.request.urlopen = permanent_timeout
        result = validator.check(row)
        assert not result[0], result
        assert calls == validator.RETRIES, (calls, validator.RETRIES)

        calls = 0

        def permanent_not_found(request, timeout):
            nonlocal calls
            calls += 1
            raise urllib.error.HTTPError(
                request.full_url, 404, "Not Found", None, None
            )

        validator.urllib.request.urlopen = permanent_not_found
        result = validator.check(row)
        assert not result[0], result
        assert calls == 1, calls
    finally:
        validator.urllib.request.urlopen = original_urlopen
        validator.time.sleep = original_sleep

    print("TIN0521 LINK RETRY TESTS PASSED")


if __name__ == "__main__":
    main()
