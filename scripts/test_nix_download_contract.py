from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    source = (ROOT / "ios/Sources/REINNIXVaultView.swift").read_text(encoding="utf-8")
    required = (
        'request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")',
        'forHTTPHeaderField: "User-Agent"',
        "guard let http = response as? HTTPURLResponse",
        "GitHub HTTP \\(http.statusCode)",
        "let finalURL = http.url ?? url",
        'finalURL.scheme?.lowercased() == "https"',
        'finalHost.hasSuffix(".githubusercontent.com")',
        "0x50, 0x4B, 0x03, 0x04",
        "0x50, 0x4B, 0x05, 0x06",
        "Documents/REINDownloads/NIXVault/",
        "normalizedPackageURL",
        "raw.githubusercontent.com",
        'path[2] == "blob" || path[2] == "raw"',
        "REINSkinZIPPreflight.inspect(at: temporaryURL)",
        "ZIPFoundation",
    )
    for token in required:
        assert token in source, f"Missing NIX download reliability contract: {token}"

    assert "server returned an invalid response" not in source
    assert "Customization" not in source, "NIX skin page still exposes non-skin customization sections"
    print("NIX VAULT DOWNLOAD CONTRACT PASSED")
    print("HTTP diagnostics, GitHub URL normalization, HTTPS redirects, ZIP signatures/CRC and skin-only sections are present.")


if __name__ == "__main__":
    main()
