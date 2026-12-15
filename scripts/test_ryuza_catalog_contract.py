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

    require("https://t.me/s/RyuzaOfficialChannel" in catalog, "Ryuza Official public channel URL is missing")
    require("tgme_widget_message_wrap" in catalog, "Telegram message block parser is missing")
    require("RyuzaOfficialChannel/([0-9]+)" in catalog, "Exact Ryuza channel post ID extraction is missing")
    require('name: "before"' in catalog, "Telegram older-post pagination is missing")
    require("private static let pageLimit = 120" in catalog, "Full catalogue scan page cap is missing")
    require("no empty catalogue was marked complete" in catalog, "Blocked/empty Telegram pages must fail closed")

    for host in ("sfile.co", "sfl.gl", "sfile.mobi", "sfile.com", "rshrt.com"):
        require(f'"{host}"' in catalog, f"Sfile host {host} is not accepted")

    require(r"Replace\s*:" in catalog, "Replace tier label parser is missing")
    require("isVariantLabel" in catalog, "Ryuza tier label parser is missing")
    require("hasReplacePrefix" in catalog, "Mixed-case Replace: Basic/Default labels are not supported")
    for label in ("default logo", "basic logo", "elite top up", "special pulsar", "special referee", "annual starlight"):
        require(f'"{label}"' in catalog.lower(), f"Ryuza tier {label} is missing from preferred ordering")
    require("Backup / Remove" in catalog, "Backup/remove variant handling is missing")
    require("seenVariantKeys" in catalog and "usedVariantKeys" in catalog,
            "Shared ZIP URLs must keep their separate hero/skin/tier choices")
    require("reportedChannelLinkCount" in catalog and "telegramLinksObserved" in catalog,
            "Channel link-count and scanned-link coverage reporting is missing")
    require("heroImageURL" in catalog and "AsyncImage(url: imageURL)" in catalog,
            "Ryuza hero artwork thumbnails are missing")
    require("suggestedFilename" in catalog, "Server-provided original ZIP filename is not preserved")
    require("REINDownloads" in catalog, "REIN download destination is incorrect")
    require("WKDownloadDelegate" in catalog, "In-app Sfile download delegate is missing")
    require("Continue to link" in catalog, "In-app ReShort verification prompt is missing")
    require("WKWebView" in catalog, "Sfile verification does not stay inside REIN")
    require("Archive(url: destinationURL, accessMode: .read)" in catalog, "ZIP archive integrity validation is missing")
    require("REINRyuzaOfficialCatalogView" in view, "Ryuza view is not integrated in the REIN source menu")
    require("startPreflight()" in view, "Downloaded Ryuza ZIP is not handed to REIN preflight")
    require("Link(destination:" not in catalog, "Ryuza links must not open an external browser")

    print("PASS: Ryuza channel pagination, tier grouping, in-app verification, ZIP validation, REINDownloads handoff, and menu integration")


if __name__ == "__main__":
    main()
