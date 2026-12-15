import Foundation
import SwiftUI
import ZIPFoundation
import WebKit
import UIKit

/// Live Ryuza Official Telegram catalogue. This source is intentionally kept
/// separate from the Juancho and AetherFX catalogues.
enum REINRyuzaPublicCatalog {
    struct Variant: Identifiable, Hashable {
        let id: String
        let heroName: String
        let skinName: String
        let tier: String
        let url: URL
        let postID: String
    }

    struct Snapshot {
        let variants: [Variant]
        let postsScanned: Int
        let pagesScanned: Int
        let reachedPageLimit: Bool
        let reportedChannelLinkCount: Int?
        let telegramLinksObserved: Int
        let warning: String?
    }

    private struct Anchor {
        let range: NSRange
        let url: URL
    }

    private struct Label {
        let range: NSRange
        let name: String
    }

    private static let channelURL = URL(string: "https://t.me/s/RyuzaOfficialChannel")!
    private static let pageLimit = 120
    private static let maximumPageBytes = 10 * 1024 * 1024

    static func fetchAllPublicLinks(
        knownHeroNames: [String],
        onProgress: ((Int, Int, Int) -> Void)? = nil
    ) async throws -> Snapshot {
        var before: String?
        var variants: [Variant] = []
        var seenVariantKeys = Set<String>()
        var seenPostIDs = Set<String>()
        var pagesScanned = 0
        var postsScanned = 0
        var warning: String?
        var reportedChannelLinkCount: Int?
        var telegramLinksObserved = 0

        let heroNames = Array(Set(knownHeroNames + ["YSS"])).sorted {
            $0.count > $1.count
        }

        for page in 1...pageLimit {
            if page > 1 {
                try? await Task.sleep(nanoseconds: 120_000_000)
            }

            var components = URLComponents(url: channelURL, resolvingAgainstBaseURL: false)
            if let before {
                components?.queryItems = [URLQueryItem(name: "before", value: before)]
            }
            guard let pageURL = components?.url else {
                throw catalogError("Invalid Ryuza Telegram page URL.")
            }

            do {
                var request = URLRequest(url: pageURL)
                request.timeoutInterval = 25
                request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
                request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 15_0 like Mac OS X) AppleWebKit/605.1.15 Version/15.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")

                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    throw catalogError("Ryuza Telegram returned an unsuccessful HTTP response.")
                }
                guard !data.isEmpty, data.count <= maximumPageBytes,
                      let html = String(data: data, encoding: .utf8) else {
                    throw catalogError("Ryuza Telegram returned an empty, oversized, or unreadable page.")
                }

                let parsed = parsePage(html, heroNames: heroNames)
                if reportedChannelLinkCount == nil {
                    reportedChannelLinkCount = matches(#"(?i)([0-9,]+)\s+links"#, in: html)
                        .first.flatMap { match -> Int? in
                            guard match.numberOfRanges > 1 else { return nil }
                            let raw = (html as NSString).substring(with: match.range(at: 1))
                                .replacingOccurrences(of: ",", with: "")
                            return Int(raw)
                        }
                }
                telegramLinksObserved += parsed.linkCount
                pagesScanned += 1
                postsScanned += parsed.postIDs.count
                for postID in parsed.postIDs {
                    seenPostIDs.insert(postID)
                }
                for variant in parsed.variants {
                    let key = [
                        variant.heroName.lowercased(),
                        variant.skinName.lowercased(),
                        variant.tier.lowercased(),
                        variant.url.absoluteString.lowercased()
                    ].joined(separator: "|")
                    if seenVariantKeys.insert(key).inserted {
                        variants.append(variant)
                    }
                }
                onProgress?(page, pageLimit, variants.count)

                guard let oldestID = parsed.postIDs.compactMap(Int.init).min() else {
                    break
                }
                let nextBefore = String(oldestID)
                guard nextBefore != before else {
                    break
                }
                before = nextBefore

                if parsed.postIDs.isEmpty {
                    break
                }
            } catch {
                if pagesScanned == 0 {
                    throw error
                }
                warning = "Partial Telegram scan stopped on page \(page): \(error.localizedDescription)"
                break
            }
        }

        guard !seenPostIDs.isEmpty else {
            throw catalogError("Telegram did not return any readable RyuzaOfficialChannel post blocks. The page may be blocked, unavailable, or its HTML structure may have changed; no empty catalogue was marked complete.")
        }

        return Snapshot(
            variants: variants,
            postsScanned: seenPostIDs.count,
            pagesScanned: pagesScanned,
            reachedPageLimit: pagesScanned == pageLimit,
            reportedChannelLinkCount: reportedChannelLinkCount,
            telegramLinksObserved: telegramLinksObserved,
            warning: warning
        )
    }

    private static func parsePage(
        _ html: String,
        heroNames: [String]
    ) -> (variants: [Variant], postIDs: [String], linkCount: Int) {
        let source = html as NSString
        let wrapperMatches = matches(
            #"(?is)<div\b[^>]*class=["'][^"']*tgme_widget_message_wrap[^"']*["'][^>]*>"#,
            in: html
        )
        guard !wrapperMatches.isEmpty else { return ([], [], 0) }

        var variants: [Variant] = []
        var postIDs: [String] = []
        var linkCount = 0

        for index in wrapperMatches.indices {
            let start = wrapperMatches[index].range.location
            let end = index + 1 < wrapperMatches.count
                ? wrapperMatches[index + 1].range.location
                : source.length
            guard end > start else { continue }
            let block = source.substring(with: NSRange(location: start, length: end - start))

            guard let postMatch = matches(
                #"(?i)data-post=["']RyuzaOfficialChannel/([0-9]+)["']"#,
                in: block
            ).first, postMatch.numberOfRanges > 1 else { continue }
            let postID = (block as NSString).substring(with: postMatch.range(at: 1))
            postIDs.append(postID)

            let title = extractPostTitle(from: block)
            let pair = splitHeroAndSkin(title, heroNames: heroNames)
            linkCount += matches(
                #"(?is)<a\b[^>]*href\s*=\s*["']https?://[^"']+["'][^>]*>"#,
                in: block
            ).count
            let postVariants = extractVariants(
                from: block,
                postID: postID,
                heroName: pair.hero,
                skinName: pair.skin
            )
            variants.append(contentsOf: postVariants)
        }

        return (variants, postIDs, linkCount)
    }

    private static func extractPostTitle(from block: String) -> String {
        let bodyMatch = matches(
            #"(?is)<div\b[^>]*class=["'][^"']*tgme_widget_message_text[^"']*["'][^>]*>(.*?)</div>"#,
            in: block
        ).first

        let body: String
        if let bodyMatch, bodyMatch.numberOfRanges > 1 {
            body = (block as NSString).substring(with: bodyMatch.range(at: 1))
        } else {
            body = block
        }

        let lines = plainText(body)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return lines.first(where: {
            let value = $0.lowercased()
            return value.contains("update")
                || value.contains("script skin")
                || value.hasPrefix("script ")
                || value.hasPrefix("[fix")
        }) ?? lines.first ?? "Unknown Ryuza skin"
    }

    private static func splitHeroAndSkin(
        _ rawTitle: String,
        heroNames: [String]
    ) -> (hero: String, skin: String) {
        var title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        title = replacing(#"(?i)^\[[^\]]+\]\s*"#, in: title, with: "")
        title = replacing(#"(?i)^(UPDATE\s+|SCRIPT\s+SKIN\s+|SCRIPT\s+)"#, in: title, with: "")
        title = replacing(#"(?i)\s+DOWNLOAD\s*$"#, in: title, with: "")
        title = title.trimmingCharacters(in: .whitespacesAndNewlines)

        if title.localizedCaseInsensitiveContains("recall") {
            return ("Recalls", title.isEmpty ? "Recall Script" : title)
        }
        if title.localizedCaseInsensitiveContains("elimination") {
            return ("Battle Effects", title.isEmpty ? "Elimination Effect" : title)
        }

        for hero in heroNames {
            guard let range = title.range(
                of: hero,
                options: [.caseInsensitive, .anchored]
            ) else { continue }

            let remainder = String(title[range.upperBound...])
            if remainder.isEmpty || remainder.first?.isWhitespace == true
                || remainder.first == "-" || remainder.first == ":" {
                let skin = remainder.trimmingCharacters(
                    in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–:"))
                )
                let cleanSkin = replacing(#"(?i)\s+DOWNLOAD\s*$"#, in: skin, with: "")
                return (hero == "YSS" ? "Yi Sun-shin" : hero, cleanSkin.isEmpty ? "Skin Script" : cleanSkin)
            }
        }

        let parts = title.split(maxSplits: 1, whereSeparator: { $0.isWhitespace })
        guard let first = parts.first else { return ("Unknown hero", "Skin Script") }
        let hero = String(first)
        let skin = parts.count > 1 ? String(parts[1]) : "Skin Script"
        return (hero, replacing(#"(?i)\s+DOWNLOAD\s*$"#, in: skin, with: "").trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static func extractVariants(
        from block: String,
        postID: String,
        heroName: String,
        skinName: String
    ) -> [Variant] {
        // Keep all HTTPS anchors in the source post so the tier label immediately
        // before a short link can be associated with the correct Sfile package.
        let anchors = matches(
            #"(?is)<a\b[^>]*href\s*=\s*["'](https?://[^"']+)["'][^>]*>"#,
            in: block
        ).compactMap { match -> Anchor? in
            guard match.numberOfRanges > 1 else { return nil }
            let raw = (block as NSString).substring(with: match.range(at: 1))
            guard let components = URLComponents(string: decodeHTML(raw)),
                  components.scheme?.lowercased() == "https",
                  components.host?.isEmpty == false,
                  let url = components.url else { return nil }
            return Anchor(range: match.range, url: url)
        }

        var result: [Variant] = []
        var usedVariantKeys = Set<String>()

        for anchorIndex in anchors.indices {
            let anchor = anchors[anchorIndex]
            guard isSfileOrRedirectHost(anchor.url) else { continue }

            let previousEnd = anchorIndex > 0
                ? NSMaxRange(anchors[anchorIndex - 1].range)
                : 0
            guard anchor.range.location >= previousEnd else { continue }
            let gap = (block as NSString).substring(
                with: NSRange(
                    location: previousEnd,
                    length: anchor.range.location - previousEnd
                )
            )
            let precedingLines = plainText(gap)
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            let labelLine = precedingLines.reversed().first(where: isVariantLabel)
            let tier = labelLine.map(cleanVariantName) ?? inferredTier(in: skinName)
            let urlKey = anchor.url.absoluteString.lowercased()
            let key = "\(tier.lowercased())|\(urlKey)"
            guard usedVariantKeys.insert(key).inserted else { continue }

            result.append(Variant(
                id: "\(postID)|\(tier)|\(key)",
                heroName: heroName,
                skinName: skinName,
                tier: tier,
                url: anchor.url,
                postID: postID
            ))
        }

        return result
    }

    private static func isVariantLabel(_ raw: String) -> Bool {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasReplacePrefix = value.range(
            of: #"^Replace\s*:"#,
            options: .caseInsensitive
        ) != nil
        let normalized = replacing(#"(?i)^Replace\s*:\s*"#, in: value, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, normalized.count <= 56,
              hasReplacePrefix || normalized == normalized.uppercased() else {
            return false
        }
        let rejected = [
            "DOWNLOAD", "JOIN TO", "GET MORE", "SUBSCRIBE", "SUPPORT",
            "RYUZA", "TELEGRAM", "YOUTUBE", "HTTP", "SFILE", "RSHRT"
        ]
        guard !rejected.contains(where: { normalized.localizedCaseInsensitiveContains($0) }) else {
            return false
        }
        return normalized.range(
            of: #"^[A-Z0-9][A-Z0-9 &/+.'()_-]*$"#,
            options: .regularExpression
        ) != nil
    }

    private static func isSfileOrRedirectHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        let allowedHosts = ["sfile.co", "sfl.gl", "sfile.mobi", "sfile.com", "rshrt.com"]
        return allowedHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") })
    }

    private static func inferredTier(in skinName: String) -> String {
        let tiers = [
            "Default", "Basic", "Elite", "Special", "Starlight",
            "Epic", "Legend", "Collector", "Zodiac", "MPL", "M-World"
        ]
        return tiers.first {
            skinName.range(of: "\\b\($0)\\b", options: .caseInsensitive) != nil
        } ?? "Download"
    }

    private static func cleanVariantName(_ raw: String) -> String {
        let stripped = replacing(#"(?i)^Replace\s*:\s*"#, in: raw, with: "")
        let value = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "•·—–-: "))
        if value.localizedCaseInsensitiveContains("backup")
            || value.localizedCaseInsensitiveContains("remove") {
            return "Backup / Remove"
        }
        return value.isEmpty ? "Download" : value
    }

    private static func validSfileURL(_ raw: String) -> URL? {
        guard let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased() else { return nil }
        let allowedHosts = ["sfile.co", "sfl.gl", "sfile.mobi", "sfile.com", "rshrt.com"]
        guard allowedHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }) else {
            return nil
        }
        return components.url
    }

    private static func plainText(_ html: String) -> String {
        var value = replacing(#"(?i)<br\s*/?>"#, in: html, with: "\n")
        value = replacing(#"(?i)</(p|div|li|blockquote)\s*>"#, in: value, with: "\n")
        value = replacing(#"(?is)<[^>]+>"#, in: value, with: "")
        return decodeHTML(value)
    }

    private static func decodeHTML(_ raw: String) -> String {
        raw.replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    private static func replacing(
        _ pattern: String,
        in value: String,
        with replacement: String
    ) -> String {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return value }
        return expression.stringByReplacingMatches(
            in: value,
            range: NSRange(location: 0, length: (value as NSString).length),
            withTemplate: replacement
        )
    }

    private static func matches(
        _ pattern: String,
        in value: String
    ) -> [NSTextCheckingResult] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(
            in: value,
            range: NSRange(location: 0, length: (value as NSString).length)
        )
    }

    private static func catalogError(_ message: String) -> NSError {
        NSError(
            domain: "REINRyuzaCatalog",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

/// Sfile / ReShort verification is completed by the user inside REIN.
/// WKDownload captures the provider's resulting ZIP response without opening Safari.
private struct REINRyuzaInAppDownloadPage: UIViewRepresentable {
    let initialURL: URL
    let onStatus: (String) -> Void
    let onDownloaded: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onStatus: onStatus, onDownloaded: onDownloaded)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView(frame: .zero)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        context.coordinator.webView = webView
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.075, green: 0.085, blue: 0.105, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.load(URLRequest(url: initialURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url == nil else { return }
        webView.load(URLRequest(url: initialURL))
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        weak var webView: WKWebView?
        private let onStatus: (String) -> Void
        private let onDownloaded: (URL) -> Void
        private var destinationURL: URL?

        init(onStatus: @escaping (String) -> Void, onDownloaded: @escaping (URL) -> Void) {
            self.onStatus = onStatus
            self.onDownloaded = onDownloaded
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onStatus("Opening Sfile / ReShort. Complete its Continue or verification step inside REIN.")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onStatus("Sfile page loaded inside REIN. Tap Continue to link or the provider's Download control.")
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            onStatus("Could not open Sfile page: \(error.localizedDescription)")
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            let response = navigationResponse.response
            let mime = (response.mimeType ?? "").lowercased()
            let name = (response.suggestedFilename ?? response.url?.lastPathComponent ?? "").lowercased()
            let binaryResponse = mime.contains("zip")
                || mime == "application/octet-stream"
                || name.hasSuffix(".zip")
                || !navigationResponse.canShowMIMEType
            decisionHandler(binaryResponse ? .download : .allow)
        }

        func webView(
            _ webView: WKWebView,
            navigationResponse: WKNavigationResponse,
            didBecome download: WKDownload
        ) {
            download.delegate = self
            onStatus("Sfile returned a file response. Receiving ZIP inside REIN…")
        }

        func webView(
            _ webView: WKWebView,
            navigationAction: WKNavigationAction,
            didBecome download: WKDownload
        ) {
            download.delegate = self
            onStatus("Sfile started a file download. Receiving ZIP inside REIN…")
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil else { return nil }
            webView.load(navigationAction.request)
            return nil
        }

        func download(
            _ download: WKDownload,
            decideDestinationUsing response: URLResponse,
            suggestedFilename: String,
            completionHandler: @escaping (URL?) -> Void
        ) {
            do {
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder,
                    withIntermediateDirectories: true,
                    attributes: nil
                )
                let safeName = suggestedFilename.replacingOccurrences(
                    of: #"[/\\:*?"<>|]"#,
                    with: "_",
                    options: .regularExpression
                )
                let baseName = URL(fileURLWithPath: safeName).lastPathComponent
                let zipName = (baseName as NSString).pathExtension.lowercased() == "zip"
                    ? baseName
                    : ((baseName as NSString).deletingPathExtension.isEmpty
                       ? "Ryuza-Skin.zip"
                       : (baseName as NSString).deletingPathExtension + ".zip")
                let destination = uniqueDestination(in: folder, fileName: zipName)
                destinationURL = destination
                completionHandler(destination)
            } catch {
                completionHandler(nil)
                onStatus("Could not prepare REINDownloads folder: \(error.localizedDescription)")
            }
        }

        func downloadDidFinish(_ download: WKDownload) {
            guard let destinationURL else {
                onStatus("Sfile download finished without a destination file.")
                return
            }
            do {
                let size = (try FileManager.default.attributesOfItem(atPath: destinationURL.path)[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0, size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINRyuzaDownload", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "Downloaded file is empty or exceeds the 1 GiB safety limit."
                    ])
                }
                let handle = try FileHandle(forReadingFrom: destinationURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B,
                      Archive(url: destinationURL, accessMode: .read) != nil else {
                    try? FileManager.default.removeItem(at: destinationURL)
                    throw NSError(domain: "REINRyuzaDownload", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The provider response was not a valid ZIP archive. Nothing was kept."
                    ])
                }
                onStatus("ZIP signature and archive structure validated. Saved to Documents/REINDownloads.")
                onDownloaded(destinationURL)
            } catch {
                onStatus("Sfile download rejected: \(error.localizedDescription)")
            }
        }

        func download(
            _ download: WKDownload,
            didFailWithError error: Error,
            resumeData: Data?
        ) {
            onStatus("Sfile download failed: \(error.localizedDescription). Retry from the selected tier.")
        }

        private func uniqueDestination(in folder: URL, fileName: String) -> URL {
            let original = folder.appendingPathComponent(fileName)
            guard FileManager.default.fileExists(atPath: original.path) else { return original }
            let stem = (fileName as NSString).deletingPathExtension
            let ext = (fileName as NSString).pathExtension
            var index = 2
            while true {
                let candidateName = ext.isEmpty ? "\(stem) (\(index))" : "\(stem) (\(index)).\(ext)"
                let candidate = folder.appendingPathComponent(candidateName)
                if !FileManager.default.fileExists(atPath: candidate.path) {
                    return candidate
                }
                index += 1
            }
        }
    }
}

private struct REINRyuzaSkinGroup: Identifiable {
    let id: String
    let heroName: String
    let skinName: String
    let heroImageURL: URL?
    let variants: [REINRyuzaPublicCatalog.Variant]
}

/// Ryuza's Sfile source browser. Links are downloaded in-app; no browser is opened.
struct REINRyuzaOfficialCatalogView: View {
    let onDownloaded: (URL, String) -> Void

    @State private var variants: [REINRyuzaPublicCatalog.Variant] = []
    @State private var knownHeroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var searchText = ""
    @State private var status = "Preparing live Ryuza Official Sfile catalogue…"
    @State private var isLoading = false
    @State private var hasLoaded = false
    @State private var activeDownloadID: String?
    @State private var showInAppDownloadPage = false
    @State private var selectedDownloadURL: URL?
    @State private var selectedDownloadTitle = ""

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var groups: [REINRyuzaSkinGroup] {
        let grouped = Dictionary(grouping: variants) {
            "\($0.heroName.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current))|\($0.skinName.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current))"
        }
        let preferredOrder = [
            "default", "default logo", "default & basic",
            "basic", "basic logo", "elite", "elite top up",
            "special", "special pulsar", "special referee",
            "starlight", "annual starlight", "epic", "legend",
            "collector", "zodiac", "luckybox", "mpl", "m1", "m2",
            "m3", "m4", "m5", "m6", "m7", "m-world",
            "backup / remove", "download"
        ]
        return grouped.compactMap { pair in
            let key = pair.key
            let items = pair.value
            guard let first = items.first else { return nil }
            let sorted = items.sorted { left, right in
                let leftIndex = preferredOrder.firstIndex(of: left.tier.lowercased()) ?? preferredOrder.count
                let rightIndex = preferredOrder.firstIndex(of: right.tier.lowercased()) ?? preferredOrder.count
                return leftIndex == rightIndex
                    ? left.tier.localizedCaseInsensitiveCompare(right.tier) == .orderedAscending
                    : leftIndex < rightIndex
            }
            return REINRyuzaSkinGroup(
                id: key,
                heroName: first.heroName,
                skinName: first.skinName,
                heroImageURL: knownHeroes.first {
                    $0.name.localizedCaseInsensitiveCompare(first.heroName) == .orderedSame
                }?.portraitURL,
                variants: sorted
            )
        }
        .sorted {
            let heroOrder = $0.heroName.localizedCaseInsensitiveCompare($1.heroName)
            return heroOrder == .orderedSame
                ? $0.skinName.localizedCaseInsensitiveCompare($1.skinName) == .orderedAscending
                : heroOrder == .orderedAscending
        }
    }

    private var filteredGroups: [REINRyuzaSkinGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return groups }
        return groups.filter {
            $0.heroName.localizedCaseInsensitiveContains(query)
                || $0.skinName.localizedCaseInsensitiveContains(query)
                || $0.variants.contains { $0.tier.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("RYUZA OFFICIAL • SFILE")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text("\(groups.count) hero/skin groups • \(variants.count) Sfile links")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                Button(action: syncCatalog) {
                    HStack(spacing: 5) {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isLoading ? "SYNCING" : "SYNC ALL")
                            .font(.system(size: 8, weight: .black))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(accent.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search Ryuza hero, skin, or tier", text: $searchText)
                    .font(.system(size: 10))
                    .foregroundColor(.white)
            }
            .padding(10)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Text(status)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(status.localizedCaseInsensitiveContains("failed")
                                 || status.localizedCaseInsensitiveContains("blocked")
                                 ? .orange : .gray)
                .fixedSize(horizontal: false, vertical: true)

            if filteredGroups.isEmpty {
                Text(isLoading ? "Scanning channel posts and Sfile links…" : "No Ryuza Sfile entries found for this search.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .padding(.vertical, 12)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(filteredGroups) { group in
                            groupCard(group)
                        }
                    }
                }
                .frame(maxHeight: 460)
            }
        }
        .padding(12)
        .background(panel.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .sheet(isPresented: $showInAppDownloadPage, onDismiss: {
            if activeDownloadID != nil {
                activeDownloadID = nil
                status = "In-app Sfile page closed before a ZIP download completed."
            }
        }) {
            NavigationView {
                Group {
                    if let url = selectedDownloadURL {
                        REINRyuzaInAppDownloadPage(
                            initialURL: url,
                            onStatus: { message in status = message },
                            onDownloaded: { archiveURL in
                                let title = selectedDownloadTitle
                                activeDownloadID = nil
                                showInAppDownloadPage = false
                                status = "Validated ZIP saved to Documents/REINDownloads: \(archiveURL.lastPathComponent). Opening REIN preflight…"
                                onDownloaded(archiveURL, title)
                            }
                        )
                    } else {
                        Text("No Sfile URL selected.")
                            .foregroundColor(.white)
                    }
                }
                .navigationTitle("SFILE DOWNLOAD")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("DONE") { showInAppDownloadPage = false }
                            .foregroundColor(accent)
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .onAppear {
            if !hasLoaded {
                syncCatalog()
            }
        }
    }

    private func groupCard(_ group: REINRyuzaSkinGroup) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 9) {
                if let imageURL = group.heroImageURL {
                    AsyncImage(url: imageURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.black.opacity(0.25)
                        }
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.heroName.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                    Text(group.skinName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Text("\(group.variants.count) OPTIONS")
                    .font(.system(size: 7, weight: .black, design: .monospaced))
                    .foregroundColor(.gray)
            }

            ForEach(group.variants) { variant in
                HStack(spacing: 7) {
                    Text(variant.tier.uppercased())
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .frame(minWidth: 76, alignment: .leading)
                    Spacer(minLength: 2)
                    Text("SFILE")
                        .font(.system(size: 7, weight: .black))
                        .foregroundColor(.gray)
                    Button {
                        download(variant)
                    } label: {
                        HStack(spacing: 4) {
                            if activeDownloadID == variant.id {
                                ProgressView().tint(.white)
                                    .scaleEffect(0.75)
                            } else {
                                Image(systemName: "arrow.down.circle.fill")
                            }
                            Text(activeDownloadID == variant.id ? "SAVING" : "DOWNLOAD")
                                .font(.system(size: 7, weight: .black))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(accent.opacity(0.28))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .disabled(activeDownloadID != nil)
                }
                .padding(.vertical, 3)
            }
        }
        .padding(10)
        .background(Color.black.opacity(0.23))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func syncCatalog() {
        guard !isLoading else { return }
        isLoading = true
        hasLoaded = true
        status = "Scanning up to 120 Telegram pages for every visible Sfile replacement link…"

        Task {
            do {
                let heroes = try await REINJuanchoHeroCatalog.fetchHeroes()
                knownHeroes = heroes
                let snapshot = try await REINRyuzaPublicCatalog.fetchAllPublicLinks(
                    knownHeroNames: heroes.map(\.name)
                ) { page, limit, found in
                    DispatchQueue.main.async {
                        status = "Scanning Ryuza page \(page)/\(limit) • \(found) Sfile links found…"
                    }
                }
                variants = snapshot.variants
                if snapshot.variants.isEmpty {
                    status = "Scanned \\(snapshot.postsScanned) Telegram posts across \\(snapshot.pagesScanned) pages, but found no Sfile/ReShort ZIP links. No complete catalogue was reported."
                } else if let warning = snapshot.warning {
                    status = "Partial scan: \(snapshot.postsScanned) posts • \(snapshot.pagesScanned) pages • \(snapshot.telegramLinksObserved) message links • \(snapshot.variants.count) Sfile links. \(warning)"
                } else if snapshot.reachedPageLimit {
                    status = "Page safety limit reached: \(snapshot.postsScanned) posts • \(snapshot.pagesScanned) pages • \(snapshot.telegramLinksObserved) message links • \(snapshot.variants.count) Sfile links. Sync again to refresh the catalogue."
                } else {
                    let reported = snapshot.reportedChannelLinkCount.map { "Telegram profile lists \($0) links • " } ?? ""
                    status = "Scan complete: \(snapshot.postsScanned) posts • \(snapshot.pagesScanned) pages • \(snapshot.telegramLinksObserved) message links • \(snapshot.variants.count) Sfile links grouped by hero and replacement tier. \(reported)"
                }
            } catch {
                status = "Ryuza sync failed: \(error.localizedDescription)"
            }
            isLoading = false
        }
    }

    private func download(_ variant: REINRyuzaPublicCatalog.Variant) {
        guard activeDownloadID == nil else { return }
        activeDownloadID = variant.id
        selectedDownloadURL = variant.url
        selectedDownloadTitle = "\(variant.heroName) / \(variant.skinName) / \(variant.tier)"
        status = "Opening Ryuza Sfile verification inside REIN. Tap Continue to link on the page; the ZIP will be saved after its contents are validated."
        showInAppDownloadPage = true
    }

    private func availableDestination(in folder: URL, fileName: String) -> URL {
        let original = folder.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: original.path) else { return original }
        let stem = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var index = 2
        while true {
            let candidateName = ext.isEmpty
                ? "\(stem) (\(index))"
                : "\(stem) (\(index)).\(ext)"
            let candidate = folder.appendingPathComponent(candidateName)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            index += 1
        }
    }

    private func downloadError(_ message: String) -> NSError {
        NSError(
            domain: "REINRyuzaDownload",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
