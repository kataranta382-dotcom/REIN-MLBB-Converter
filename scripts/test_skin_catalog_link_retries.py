#!/usr/bin/env python3
"""Regression tests for transient and confirmed Tin0521/live-link outcomes."""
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

    def __init__(self, url: str, body: bytes = b"PK\x03\x04test-payload"):
        self.url = url
        self.body = body

    def __enter__(self):
        return self

    def __exit__(self, *_args):
        return False

    def geturl(self) -> str:
        return self.url

    def read(self, _size: int = -1) -> bytes:
        return self.body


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
    original_check = validator.check

    try:
        validator.time.sleep = lambda _seconds: None

        # Transient network failure followed by a valid ZIP must pass.
        calls = 0

        def flaky_timeout(request, timeout):
            nonlocal calls
            calls += 1
            if calls < 3:
                raise urllib.error.URLError(TimeoutError("temporary read timeout"))
            return FakeZipResponse(request.full_url)

        validator.urllib.request.urlopen = flaky_timeout
        result = validator.check(row)
        assert result[0] is True, result
        assert calls == 3, calls

        # A timeout after all retries is unverified, not a confirmed broken ZIP.
        calls = 0

        def permanent_timeout(_request, timeout):
            nonlocal calls
            calls += 1
            raise urllib.error.URLError(TimeoutError("temporary read timeout"))

        validator.urllib.request.urlopen = permanent_timeout
        result = validator.check(row)
        assert result[0] is None and result[4] == "UNVERIFIED", result
        assert calls == validator.RETRIES, (calls, validator.RETRIES)

        # Access denial/rate limiting is inconclusive and gets retried.
        calls = 0

        def forbidden(request, timeout):
            nonlocal calls
            calls += 1
            raise urllib.error.HTTPError(
                request.full_url, 403, "Forbidden", None, None
            )

        validator.urllib.request.urlopen = forbidden
        result = validator.check(row)
        assert result[0] is None and result[4] == "UNVERIFIED", result
        assert calls == validator.RETRIES, calls

        # 404/410 are definitive missing-source errors and fail immediately.
        for status in (404, 410):
            calls = 0

            def permanent_missing(request, timeout, code=status):
                nonlocal calls
                calls += 1
                raise urllib.error.HTTPError(
                    request.full_url, code, "Not Found", None, None
                )

            validator.urllib.request.urlopen = permanent_missing
            result = validator.check(row)
            assert result[0] is False and result[4] == status, result
            assert calls == 1, calls

        # A successful HTTP response that is not a ZIP is a confirmed defect.
        validator.urllib.request.urlopen = lambda request, timeout: FakeZipResponse(
            request.full_url, body=b"<html>rate limited</html>"
        )
        result = validator.check(row)
        assert result[0] is False and "non-ZIP" in result[5], result

        # Reaching the global deadline leaves pending URLs unverified.
        try:
            def slow_check(_row):
                original_sleep(0.15)
                return (True, row[0], row[1], row[3], 206, "ZIP signature OK", row[5])

            validator.check = slow_check
            timed_results, timed_out = validator.validate_rows(
                [row, row, row],
                timeout_seconds=0.01,
                max_workers=1,
            )
            assert timed_out
            assert len(timed_results) == 3
            assert all(result[0] is None and result[4] == "TIMEOUT"
                       for result in timed_results)
        finally:
            validator.check = original_check

    finally:
        validator.urllib.request.urlopen = original_urlopen
        validator.time.sleep = original_sleep
        validator.check = original_check

    print("TIN0521 LINK RETRY / TRANSIENT CLASSIFICATION / DEADLINE TESTS PASSED")


if __name__ == "__main__":
    main()
