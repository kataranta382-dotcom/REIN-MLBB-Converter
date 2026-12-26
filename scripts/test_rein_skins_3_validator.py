#!/usr/bin/env python3
"""Offline tests for the REIN Skins 3 live archive verifier."""
from __future__ import annotations
import importlib.util, sys, urllib.error
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("rein_skins_3_validator", ROOT / "scripts/validate_rein_skins_3_catalog.py")
module = importlib.util.module_from_spec(spec)
assert spec and spec.loader
sys.modules[spec.name] = module
spec.loader.exec_module(module)


class FakeResponse:
    status = 206
    def __init__(self, url: str, body: bytes = b"PK\x03\x04payload"):
        self.url, self.body = url, body
    def __enter__(self): return self
    def __exit__(self, *_args): return False
    def geturl(self): return self.url
    def read(self, _size=-1): return self.body[:4]


def main() -> None:
    original = module.urllib.request.urlopen
    try:
        calls = 0
        def retry_then_ok(request, timeout):
            nonlocal calls
            calls += 1
            if calls == 1:
                raise urllib.error.HTTPError(request.full_url, 503, "temporary", None, None)
            return FakeResponse("https://raw.githubusercontent.com/nutcx/archive.zip")
        module.urllib.request.urlopen = retry_then_ok
        result = module.check_url("https://github.com/nutcx/archive/raw/main/archive.zip")
        assert result[1] and calls == 2, (result, calls)

        module.urllib.request.urlopen = lambda request, timeout: FakeResponse(request.full_url, b"<htm")
        result = module.check_url("https://github.com/nutcx/archive/raw/main/bad.zip")
        assert not result[1] and "not a ZIP" in result[3], result

        def missing(request, timeout):
            raise urllib.error.HTTPError(request.full_url, 404, "missing", None, None)
        module.urllib.request.urlopen = missing
        result = module.check_url("https://github.com/nutcx/archive/raw/main/missing.zip")
        assert not result[1] and result[2] == "404", result
    finally:
        module.urllib.request.urlopen = original
    print("REIN SKINS 3 VERIFIER TESTS PASSED")


if __name__ == "__main__":
    main()
