from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ios/Sources/REINRyuzaOfficialCatalog.swift"
VIEW = ROOT / "ios/Sources/REINAetherFXView.swift"


def require(value: bool, message: str) -> None:
    if not value:
        raise SystemExit(f"FAIL: {message}")


def main() -> None:
    catalog = CATALOG.read_text(encoding="utf-8")
    view = VIEW.read_text(encoding="utf-8")

    require('https://t.me/s/RyuzaOfficialChannel' in catalog, "Ryuza Official public channel URL is missing")
    require('tgme_widget_message_wrap' in catalog, "Telegram message block parser is missing")
    require('RyuzaOfficialChannel/([0-9]+)' in catalog, "Exact Ryuza channel post ID extraction is missing")
    require('name: "before"' in catalog, "Telegram older-post pagination is missing")
    require('private static let pageLimit = 120' in catalog, "Full catalogue scan page cap is missing")

    for host in ('sfile.co', 'sfl.gl', 'sfile.mobi', 'sfile.com', 'rshrt.com'):
        require(f'"{host}"' in catalog, f"Sfile host {host} is not accepted")

    require('Replace\\s*:' in catalog, "Replace tier label parser is missing")
    require('Backup / Remove' in catalog, "Backup/remove variant handling is missing")
    require('http.suggestedFilename' in catalog, "Server-provided original ZIP filename is not preserved")
    require('Documents/REINDownloads' in catalog, "REIN download destination is incorrect")
    require('Archive(url: temporaryURL, accessMode: .read)' in catalog, "ZIP archive integrity validation is missing")
    require('verification/CAPTCHA' in catalog, "Sfile verification-page failure is not reported")
    require('REINRyuzaOfficialCatalogView' in view, "Ryuza view is not integrated in the REIN source menu")
    require('startPreflight()' in view, "Downloaded Ryuza ZIP is not handed to REIN preflight")
    require('Link(destination:' not in catalog, "Ryuza links must not open an external browser")

    print("PASS: Ryuza channel pagination, tier grouping, Sfile filtering, in-app ZIP validation, REINDownloads handoff, and menu integration")


if __name__ == "__main__":
    main()
