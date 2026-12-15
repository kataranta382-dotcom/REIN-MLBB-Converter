import Foundation

struct REINAetherFXPublicZIP: Identifiable {
    let fileName: String
    let downloadURL: URL

    var id: String { downloadURL.absoluteString }
}

struct REINAetherFXPublicFeedSnapshot {
    let entries: [REINAetherFXPublicZIP]
    let excludedZIPCount: Int
    let scannedPages: Int
    let scannedPosts: Int
    let reachedPageLimit: Bool
}

enum REINAetherFXPublicCatalog {
    static let channelURL = URL(string: "https://t.me/aetherfxphchat")!
    private static let previewURL = URL(string: "https://t.me/s/aetherfxphchat")!
    private static let maximumPages = 30

    // Explicitly excluded packages plus filename tokens that indicate gameplay cheats.
    private static let excludedFileNames: Set<String> = [
        "franco_auto_aim_hook.zip",
        "franco_long_range.zip"
    ]
    private static let excludedPhrases: [String] = [
        "auto_aim", "aimbot", "long_range", "damage_up", "wallhack",
        "speedhack", "no_recoil", "no_spread", "maphack", "godmode"
    ]
    private static let excludedTokens: Set<String> = [
        "aimbot", "esp", "hack", "cheat", "damage", "wallhack",
        "speedhack", "unlocker", "recoil", "spread", "maphack"
    ]

    private struct PageResult {
        let entries: [REINAetherFXPublicZIP]
        let excludedFileNames: [String]
        let messageIDs: [Int]
    }

    static func fetchAllPublicZIPs() async throws -> REINAetherFXPublicFeedSnapshot {
        var cursor: Int?
        var seenURLs = Set<String>()
        var seenPosts = Set<Int>()
        var seenExcludedNames = Set<String>()
        var entries: [REINAetherFXPublicZIP] = []
        var pagesScanned = 0
        var reachedPageLimit = true

        for pageIndex in 0..<maximumPages {
            let pageURL = makePageURL(before: cursor)
            var request = URLRequest(url: pageURL)
            request.httpMethod = "GET"
            request.timeoutInterval = 25
            request.setValue(
                "Mozilla/5.0 (iPhone; CPU iPhone OS 15_0 like Mac OS X) AppleWebKit/605.1.15 Mobile",
                forHTTPHeaderField: "User-Agent"
            )

            let data: Data
            let response: URLResponse
            do {
                (data, response) = try await URLSession.shared.data(for: request)
            } catch {
                if pageIndex == 0 { throw error }
                reachedPageLimit = false
                break
            }

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                if pageIndex == 0 {
                    throw NSError(
                        domain: "REINAetherFXPublicCatalog",
                        code: status,
                        userInfo: [NSLocalizedDescriptionKey: "AetherFX Telegram feed returned HTTP \(status)."]
                    )
                }
                reachedPageLimit = false
                break
            }

            guard let html = String(data: data, encoding: .utf8) else {
                throw NSError(
                    domain: "REINAetherFXPublicCatalog",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Hindi mabasa ang AetherFX public feed response."]
                )
            }

            let page = parsePage(html)
            pagesScanned += 1
            for entry in page.entries where seenURLs.insert(entry.downloadURL.absoluteString).inserted {
                entries.append(entry)
            }
            for name in page.excludedFileNames {
                seenExcludedNames.insert(name.lowercased())
            }
            for postID in page.messageIDs {
                seenPosts.insert(postID)
            }

            guard let oldestID = page.messageIDs.min() else {
                reachedPageLimit = false
                break
            }
            if let cursor, oldestID >= cursor {
                reachedPageLimit = false
                break
            }
            if oldestID <= 1 {
                reachedPageLimit = false
                break
            }
            cursor = oldestID

            if pageIndex == maximumPages - 1 {
                reachedPageLimit = true
            }
        }

        return REINAetherFXPublicFeedSnapshot(
            entries: entries.sorted {
                $0.fileName.localizedCaseInsensitiveCompare($1.fileName) == .orderedAscending
            },
            excludedZIPCount: seenExcludedNames.count,
            scannedPages: pagesScanned,
            scannedPosts: seenPosts.count,
            reachedPageLimit: reachedPageLimit
        )
    }

    private static func makePageURL(before messageID: Int?) -> URL {
        guard let messageID,
              var components = URLComponents(url: previewURL, resolvingAgainstBaseURL: false) else {
            return previewURL
        }
        components.queryItems = [URLQueryItem(name: "before", value: String(messageID))]
        return components.url ?? previewURL
    }

    private static func parsePage(_ html: String) -> PageResult {
        var entries: [REINAetherFXPublicZIP] = []
        var excluded: [String] = []

        guard let anchorRegex = try? NSRegularExpression(
            pattern: #"(?is)<a\\b([^>]*)>(.*?)</a\\s*>"#
        ) else {
            return PageResult(entries: [], excludedFileNames: [], messageIDs: extractMessageIDs(html))
        }

        let fullRange = NSRange(html.startIndex..<html.endIndex, in: html)
        for match in anchorRegex.matches(in: html, range: fullRange) {
            guard let attributesRange = Range(match.range(at: 1), in: html),
                  let bodyRange = Range(match.range(at: 2), in: html) else { continue }
            let attributes = String(html[attributesRange])
            guard attributes.localizedCaseInsensitiveContains("tgme_widget_message_document_wrap") else {
                continue
            }

            guard let href = firstCapture(
                #"(?is)\\bhref\\s*=\\s*["']([^"']+)["']"#,
                in: attributes
            ) else { continue }
            let decodedHref = decodeHTMLEntities(href)
            guard let url = URL(string: decodedHref),
                  url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased(),
                  isTelegramFileHost(host) else { continue }

            let body = String(html[bodyRange])
            let titleHTML = firstCapture(
                #"(?is)tgme_widget_message_document_title[^>]*>(.*?)</[^>]+>"#,
                in: body
            )
            let visibleTitle = titleHTML.map(stripHTML) ?? ""
            let fallbackName = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
            let fileName = visibleTitle.isEmpty ? fallbackName : visibleTitle
            guard fileName.lowercased().hasSuffix(".zip")
                    || url.pathExtension.lowercased() == "zip" else {
                continue
            }

            if isExcludedGameplayZIP(fileName) {
                excluded.append(fileName)
                continue
            }

            entries.append(REINAetherFXPublicZIP(fileName: fileName, downloadURL: url))
        }

        return PageResult(
            entries: entries,
            excludedFileNames: excluded,
            messageIDs: extractMessageIDs(html)
        )
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: text,
                range: NSRange(text.startIndex..<text.endIndex, in: text)
              ),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    private static func extractMessageIDs(_ html: String) -> [Int] {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?i)data-post\\s*=\\s*["'][^/"']+/([0-9]+)["']"#
        ) else { return [] }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        return regex.matches(in: html, range: range).compactMap { match in
            guard let valueRange = Range(match.range(at: 1), in: html) else { return nil }
            return Int(html[valueRange])
        }
    }

    private static func stripHTML(_ html: String) -> String {
        let stripped = (try? NSRegularExpression(pattern: #"(?is)<[^>]+>"#))
            .map { regex in
                regex.stringByReplacingMatches(
                    in: html,
                    range: NSRange(html.startIndex..<html.endIndex, in: html),
                    withTemplate: " "
                )
            } ?? html
        return decodeHTMLEntities(stripped)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeHTMLEntities(_ value: String) -> String {
        var result = value
        let replacements = [
            ("&amp;", "&"), ("&quot;", "\""), ("&#39;", "'"),
            ("&#x27;", "'"), ("&lt;", "<"), ("&gt;", ">"),
            ("&#x2F;", "/"), ("&#47;", "/")
        ]
        for (entity, replacement) in replacements {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        return result
    }

    private static func isTelegramFileHost(_ host: String) -> Bool {
        host == "t.me"
            || host.hasSuffix(".t.me")
            || host == "telegram.org"
            || host.hasSuffix(".telegram.org")
            || host == "telesco.pe"
            || host.hasSuffix(".telesco.pe")
    }

    private static func isExcludedGameplayZIP(_ fileName: String) -> Bool {
        let normalized = fileName
            .lowercased()
            .replacingOccurrences(of: #"[^a-z0-9]+"#, with: "_", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        if excludedFileNames.contains(normalized + ".zip") || excludedFileNames.contains(fileName.lowercased()) {
            return true
        }
        if excludedPhrases.contains(where: { normalized.contains($0) }) {
            return true
        }
        let tokens = Set(normalized.split(separator: "_").map(String.init))
        return !tokens.isDisjoint(with: excludedTokens)
    }
}
