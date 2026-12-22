import Foundation
import CryptoKit
import Combine

struct REINMirrorManifest: Decodable {
    let schemaVersion: Int
    let generatedAt: String?
    let entries: [REINMirrorEntry]
}

struct REINMirrorEntry: Decodable, Identifiable {
    let id: String
    let source: String?
    let category: String?
    let hero: String?
    let skin: String?
    let filename: String?
    let version: String?
    let sha256: String?
    let sizeBytes: Int64?
    let downloadURL: String?
    let previewURL: String?
    let sourceURL: String?
    let rights: String?
    let updatedAt: String?

    var safeDownloadURL: URL? {
        guard let raw = downloadURL,
              let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              url.host != nil,
              url.pathExtension.lowercased() == "zip" else { return nil }
        return url
    }

    var safePreviewURL: URL? {
        guard let raw = previewURL,
              let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        let ext = url.pathExtension.lowercased()
        guard ["png", "jpg", "jpeg", "webp"].contains(ext) else { return nil }
        return url
    }

    var hasVerifiedPackage: Bool {
        guard safeDownloadURL != nil,
              let hash = sha256?.lowercased(),
              hash.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil,
              let filename, !filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return true
    }

    var isMirrorable: Bool {
        hasVerifiedPackage || safePreviewURL != nil
    }

    var displayName: String {
        let value = skin?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? (filename ?? id) : value
    }

    var displayHero: String {
        let value = hero?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "Community asset" : value
    }
}

@MainActor
final class REINMirrorStore: ObservableObject {
    @Published private(set) var entries: [REINMirrorEntry] = []
    @Published private(set) var cachedPackageIDs: Set<String> = []
    @Published private(set) var status = "Set the HTTPS manifest URL, then sync the catalog."
    @Published private(set) var isBusy = false
    @Published private(set) var progressText = ""
    @Published private(set) var lastSyncedAt: String?

    private let fileManager = FileManager.default
    private let maximumPackageBytes: Int64 = 1_500_000_000
    private let maximumArtworkBytes: Int64 = 20_000_000

    private var documentsURL: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var mirrorRoot: URL {
        documentsURL.appendingPathComponent("REINMirror", isDirectory: true)
    }

    private var packageRoot: URL {
        mirrorRoot.appendingPathComponent("packages", isDirectory: true)
    }

    private var artworkRoot: URL {
        mirrorRoot.appendingPathComponent("artwork", isDirectory: true)
    }

    private var catalogRoot: URL {
        mirrorRoot.appendingPathComponent("catalog", isDirectory: true)
    }

    var cachedCount: Int { cachedPackageIDs.count }
    var mirrorableCount: Int { entries.filter(\.isMirrorable).count }
    var metadataOnlyCount: Int { entries.count - mirrorableCount }

    func isCached(_ entry: REINMirrorEntry) -> Bool {
        cachedPackageIDs.contains(entry.id)
    }

    func isArtworkCached(_ entry: REINMirrorEntry) -> Bool {
        localArtworkURL(for: entry) != nil
    }

    func isFullyMirrored(_ entry: REINMirrorEntry) -> Bool {
        let packageSatisfied = !entry.hasVerifiedPackage || isCached(entry)
        let artworkSatisfied = entry.safePreviewURL == nil || isArtworkCached(entry)
        return packageSatisfied && artworkSatisfied
    }

    func localArtworkURL(for entry: REINMirrorEntry) -> URL? {
        guard let previewURL = entry.safePreviewURL else { return nil }
        let key = Self.sha256Text(previewURL.absoluteString)
        let ext = previewURL.pathExtension.lowercased()
        let url = artworkRoot.appendingPathComponent("\(key).\(ext)")
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func sync(manifestURL rawURL: String) async {
        guard !isBusy else { return }
        guard let url = Self.httpsURL(rawURL) else {
            status = "Invalid manifest URL. Use a complete HTTPS URL ending in manifest.json."
            return
        }

        isBusy = true
        progressText = "Fetching mirror manifest…"
        defer {
            isBusy = false
            progressText = ""
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 45
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  response.url?.scheme?.lowercased() == "https" else {
                throw Self.error("The mirror manifest request failed or redirected away from HTTPS.")
            }

            let manifest = try JSONDecoder().decode(REINMirrorManifest.self, from: data)
            guard manifest.schemaVersion == 1 else {
                throw Self.error("Unsupported mirror manifest schema. Expected schemaVersion 1.")
            }
            guard manifest.entries.count <= 100_000 else {
                throw Self.error("The mirror manifest contains too many entries.")
            }

            var seenIDs = Set<String>()
            let cleanEntries = manifest.entries.filter { entry in
                let id = entry.id.trimmingCharacters(in: .whitespacesAndNewlines)
                return !id.isEmpty && id.count <= 180 && seenIDs.insert(id).inserted
            }
            guard !cleanEntries.isEmpty else {
                throw Self.error("The manifest has no valid, unique entries.")
            }

            try prepareDirectories()
            try data.write(to: catalogRoot.appendingPathComponent("manifest.json"), options: .atomic)
            entries = cleanEntries.sorted {
                let left = "\($0.hero ?? "") \($0.displayName)"
                let right = "\($1.hero ?? "") \($1.displayName)"
                return left.localizedCaseInsensitiveCompare(right) == .orderedAscending
            }
            lastSyncedAt = manifest.generatedAt
            refreshCachedIndex()
            status = "Catalog synced: \(entries.count) entries • \(mirrorableCount) mirrorable • \(metadataOnlyCount) metadata-only."
        } catch {
            status = "Sync failed: \(error.localizedDescription)"
        }
    }

    func mirror(_ entry: REINMirrorEntry) async {
        guard !isBusy else { return }
        guard entry.isMirrorable else {
            status = "No verified package URL or supported artwork URL is available for this entry."
            return
        }
        isBusy = true
        progressText = "Mirroring \(entry.displayName)…"
        defer {
            isBusy = false
            progressText = ""
        }
        do {
            let result = try await mirrorEntry(entry)
            refreshCachedIndex()
            status = result
        } catch {
            status = "Mirror failed for \(entry.displayName): \(error.localizedDescription)"
        }
    }

    func mirrorAll() async {
        guard !isBusy else { return }
        let queue = entries.filter(\.isMirrorable)
        guard !queue.isEmpty else {
            status = "There are no entries with an explicit HTTPS package or artwork URL."
            return
        }

        isBusy = true
        defer {
            isBusy = false
            progressText = ""
            refreshCachedIndex()
        }

        var packageCount = 0
        var artworkCount = 0
        var failures: [String] = []

        for (index, entry) in queue.enumerated() {
            progressText = "Mirroring \(index + 1) of \(queue.count): \(entry.displayName)"
            do {
                let result = try await mirrorEntry(entry)
                if result.contains("ZIP mirrored") { packageCount += 1 }
                if result.contains("artwork mirrored") { artworkCount += 1 }
            } catch {
                failures.append("\(entry.displayName): \(error.localizedDescription)")
            }
        }

        if failures.isEmpty {
            status = "Mirror complete: \(packageCount) ZIP packages and \(artworkCount) artwork files processed."
        } else {
            status = "Mirror finished with \(failures.count) errors. \(packageCount) ZIP packages and \(artworkCount) artwork files processed. First error: \(failures[0])"
        }
    }

    private func mirrorEntry(_ entry: REINMirrorEntry) async throws -> String {
        try prepareDirectories()
        var messages: [String] = []

        if entry.hasVerifiedPackage, !isCached(entry) {
            guard let remoteURL = entry.safeDownloadURL,
                  let expectedHash = entry.sha256?.lowercased(),
                  let destination = packageFileURL(for: entry) else {
                throw Self.error("The package URL, SHA-256, or filename is invalid.")
            }

            let temporary = try await downloadTemporaryFile(
                from: remoteURL,
                maximumBytes: maximumPackageBytes
            )
            defer { try? fileManager.removeItem(at: temporary) }

            let actualHash = try sha256(of: temporary)
            guard actualHash == expectedHash else {
                throw Self.error("SHA-256 mismatch. The downloaded ZIP was discarded.")
            }

            try fileManager.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.copyItem(at: temporary, to: destination)
            cachedPackageIDs.insert(entry.id)
            messages.append("ZIP mirrored")
        } else if entry.hasVerifiedPackage {
            messages.append("ZIP already mirrored")
        }

        if let previewURL = entry.safePreviewURL {
            let wasCached = isArtworkCached(entry)
            let didCacheArtwork = try await cacheArtwork(from: previewURL)
            if didCacheArtwork {
                messages.append("artwork mirrored")
            } else if wasCached {
                messages.append("artwork already mirrored")
            }
        }

        guard !messages.isEmpty else {
            throw Self.error("Nothing could be mirrored for this entry.")
        }
        return "\(entry.displayName): \(messages.joined(separator: " • "))."
    }

    private func cacheArtwork(from url: URL) async throws -> Bool {
        let key = Self.sha256Text(url.absoluteString)
        let ext = url.pathExtension.lowercased()
        let destination = artworkRoot.appendingPathComponent("\(key).\(ext)")
        if fileManager.fileExists(atPath: destination.path) { return false }

        let temporary = try await downloadTemporaryFile(
            from: url,
            maximumBytes: maximumArtworkBytes
        )
        defer { try? fileManager.removeItem(at: temporary) }

        try fileManager.createDirectory(at: artworkRoot, withIntermediateDirectories: true)
        try fileManager.copyItem(at: temporary, to: destination)
        return true
    }

    private func downloadTemporaryFile(from url: URL, maximumBytes: Int64) async throws -> URL {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 180
        request.setValue("REINMirror/1.0", forHTTPHeaderField: "User-Agent")

        let (temporary, response) = try await URLSession.shared.download(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              response.url?.scheme?.lowercased() == "https" else {
            try? fileManager.removeItem(at: temporary)
            throw Self.error("The asset request failed or redirected away from HTTPS.")
        }

        let attributes = try fileManager.attributesOfItem(atPath: temporary.path)
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0, size <= maximumBytes else {
            try? fileManager.removeItem(at: temporary)
            throw Self.error("The downloaded file is empty or exceeds the permitted size.")
        }
        return temporary
    }

    private func packageFileURL(for entry: REINMirrorEntry) -> URL? {
        guard entry.hasVerifiedPackage,
              let hash = entry.sha256?.lowercased(),
              let rawName = entry.filename else { return nil }
        let cleaned = rawName.replacingOccurrences(of: "\\", with: "/")
        let name = URL(fileURLWithPath: cleaned).lastPathComponent
        guard !name.isEmpty, name.lowercased().hasSuffix(".zip") else { return nil }
        return packageRoot
            .appendingPathComponent(hash, isDirectory: true)
            .appendingPathComponent(name)
    }

    private func refreshCachedIndex() {
        var ids = Set<String>()
        for entry in entries {
            guard let fileURL = packageFileURL(for: entry),
                  fileManager.fileExists(atPath: fileURL.path) else { continue }
            ids.insert(entry.id)
        }
        cachedPackageIDs = ids
    }

    private func prepareDirectories() throws {
        try fileManager.createDirectory(at: packageRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: artworkRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: catalogRoot, withIntermediateDirectories: true)
    }

    private func sha256(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func sha256Text(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func httpsURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "REINMirror", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
