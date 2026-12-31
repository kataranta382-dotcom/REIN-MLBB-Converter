import CryptoKit
import Foundation
import ZIPFoundation

/// Native ZIP staging for iOS imports.
///
/// This keeps the expensive archive read/decompression path out of CPython.
/// ZIPFoundation streams each entry with a 1 MiB buffer and verifies its CRC
/// during that same pass. Nested ZIPs are flattened to match the existing
/// converter's import contract.
enum REINFastZIPImporter {
    struct PreparedInput {
        let url: URL
        private let cleanupRoot: URL?

        init(url: URL, cleanupRoot: URL?) {
            self.url = url
            self.cleanupRoot = cleanupRoot
        }

        func cleanup() {
            guard let cleanupRoot else { return }
            try? FileManager.default.removeItem(at: cleanupRoot)
        }
    }

    private struct Budget {
        var files = 0
        var expandedBytes: UInt64 = 0
        var skippedEmptyUnityCompanions = 0
    }

    private enum ImportError: LocalizedError {
        case unreadableArchive(String)
        case archiveTooLarge(String)
        case tooManyEntries(Int)
        case tooManyBytes
        case fileTooLarge(String)
        case suspiciousCompression(String)
        case unsafePath(String)
        case symbolicLink(String)
        case pathCollision(String)
        case nestedDepthExceeded(String)
        case checksumMismatch(String)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .unreadableArchive(let name):
                return "Hindi mabasa ang ZIP archive: \(name)."
            case .archiveTooLarge(let name):
                return "Walang laman o lumampas sa 1 GiB ang compressed ZIP archive: \(name)."
            case .tooManyEntries(let count):
                return "Masyadong maraming files sa ZIP (\(count)); maximum ay 2,000."
            case .tooManyBytes:
                return "Lumampas sa 1 GiB ang expanded ZIP data."
            case .fileTooLarge(let name):
                return "Lumampas sa 256 MiB ang ZIP entry: \(name)."
            case .suspiciousCompression(let name):
                return "Tinanggihan ang kahina-hinalang ZIP compression ratio: \(name)."
            case .unsafePath(let name):
                return "Unsafe ZIP path ang tinanggihan: \(name)."
            case .symbolicLink(let name):
                return "Hindi pinapayagan ang symbolic link sa ZIP: \(name)."
            case .pathCollision(let name):
                return "May magkaibang files na gumagamit ng parehong ZIP path: \(name)."
            case .nestedDepthExceeded(let name):
                return "Sobra sa tatlong antas ang nested ZIP archives: \(name)."
            case .checksumMismatch(let name):
                return "Hindi tugma ang CRC checksum ng ZIP entry: \(name)."
            case .cancelled:
                return "Conversion cancelled by user while importing the ZIP."
            }
        }
    }

    private static let maximumEntries = 2_000
    private static let maximumArchiveBytes: UInt64 = 1_073_741_824
    private static let maximumExpandedBytes: UInt64 = 1_073_741_824
    private static let maximumSingleFileBytes: UInt64 = 268_435_456
    private static let maximumCompressionRatio = 200.0
    private static let extractionBufferSize = 1_048_576

    static func prepare(
        input: URL,
        shouldCancel: () -> Bool = { false },
        progress: (Double, String) -> Void = { _, _ in }
    ) throws -> PreparedInput {
        guard input.pathExtension.caseInsensitiveCompare("zip") == .orderedSame else {
            return PreparedInput(url: input, cleanupRoot: nil)
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: input.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            return PreparedInput(url: input, cleanupRoot: nil)
        }

        let archiveAttributes = try FileManager.default.attributesOfItem(atPath: input.path)
        let archiveBytes = (archiveAttributes[.size] as? NSNumber)?.uint64Value ?? 0
        guard archiveBytes > 0, archiveBytes <= maximumArchiveBytes else {
            throw ImportError.archiveTooLarge(input.lastPathComponent)
        }

        let temporaryRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("REINFastZIP-\(UUID().uuidString)", isDirectory: true)
        let extractedRoot = temporaryRoot.appendingPathComponent("expanded", isDirectory: true)

        do {
            try FileManager.default.createDirectory(
                at: extractedRoot,
                withIntermediateDirectories: true
            )
            var budget = Budget()
            try extractArchive(
                at: input,
                into: extractedRoot,
                depth: 0,
                budget: &budget,
                shouldCancel: shouldCancel,
                progress: progress
            )
            guard budget.files > 0 else {
                throw ImportError.unreadableArchive(input.lastPathComponent)
            }

            let marker: [String: Any] = [
                "schema_version": 1,
                "source_name": input.lastPathComponent,
                "file_count": budget.files,
                "expanded_bytes": budget.expandedBytes,
                "skipped_empty_unity_companions": budget.skippedEmptyUnityCompanions
            ]
            let markerData = try JSONSerialization.data(withJSONObject: marker, options: [.sortedKeys])
            try markerData.write(
                to: temporaryRoot.appendingPathComponent(".rein_fast_zip_import.json"),
                options: .atomic
            )

            progress(
                2.95,
                "Native ZIP import complete: \(budget.files) files, \(budget.expandedBytes) expanded bytes; skipped \(budget.skippedEmptyUnityCompanions) empty Unity placeholders."
            )
            return PreparedInput(url: extractedRoot, cleanupRoot: temporaryRoot)
        } catch {
            try? FileManager.default.removeItem(at: temporaryRoot)
            throw error
        }
    }

    private static func extractArchive(
        at archiveURL: URL,
        into destinationRoot: URL,
        depth: Int,
        budget: inout Budget,
        shouldCancel: () -> Bool,
        progress: (Double, String) -> Void
    ) throws {
        let archive: Archive
        do {
            archive = try Archive(url: archiveURL, accessMode: .read)
        } catch {
            throw ImportError.unreadableArchive(archiveURL.lastPathComponent)
        }

        let entries = Array(archive)
        guard entries.count <= maximumEntries * 2 else {
            throw ImportError.tooManyEntries(entries.count)
        }

        let root = destinationRoot.standardizedFileURL
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var nestedArchives: [URL] = []

        for entry in entries {
            if shouldCancel() {
                throw ImportError.cancelled
            }
            if entry.type == .symlink {
                throw ImportError.symbolicLink(entry.path)
            }

            let isDirectory = entry.type == .directory
            let relativePath = try safeRelativePath(entry.path, isDirectory: isDirectory)
            let destination = root
                .appendingPathComponent(relativePath, isDirectory: isDirectory)
                .standardizedFileURL

            guard destination.path.hasPrefix(root.path + "/") else {
                throw ImportError.unsafePath(entry.path)
            }

            if isDirectory {
                try FileManager.default.createDirectory(
                    at: destination,
                    withIntermediateDirectories: true
                )
                continue
            }

            let size = entry.uncompressedSize
            let compressedSize = entry.compressedSize
            guard size <= maximumSingleFileBytes else {
                throw ImportError.fileTooLarge(entry.path)
            }
            let (nextTotal, overflow) = budget.expandedBytes.addingReportingOverflow(size)
            guard !overflow, nextTotal <= maximumExpandedBytes else {
                throw ImportError.tooManyBytes
            }
            budget.files += 1
            guard budget.files <= maximumEntries else {
                throw ImportError.tooManyEntries(budget.files)
            }
            budget.expandedBytes = nextTotal

            // Preserve the existing REIN behavior: zero-byte .unity3d
            // placeholders are not usable bundles and are omitted from the
            // temporary import copy, never from the user's original ZIP.
            if size == 0 && URL(fileURLWithPath: relativePath).pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame {
                budget.skippedEmptyUnityCompanions += 1
                continue
            }

            if size > 1_048_576 {
                if compressedSize == 0 {
                    throw ImportError.suspiciousCompression(entry.path)
                }
                let ratio = Double(size) / Double(compressedSize)
                if ratio > maximumCompressionRatio {
                    throw ImportError.suspiciousCompression(entry.path)
                }
            }

            try extractEntry(
                entry,
                from: archive,
                to: destination,
                archiveRoot: root
            )

            if isZIPCandidate(destination) {
                nestedArchives.append(destination)
            }

            if budget.files.isMultiple(of: 16) {
                let fraction = min(0.90, Double(budget.files) / Double(maximumEntries) * 0.90)
                progress(
                    2.0 + fraction,
                    "Native ZIP import: \(budget.files) files, \(budget.expandedBytes) bytes."
                )
            }
        }

        guard !nestedArchives.isEmpty else { return }
        guard depth < 3 else {
            throw ImportError.nestedDepthExceeded(
                nestedArchives.first?.lastPathComponent ?? archiveURL.lastPathComponent
            )
        }

        for nested in nestedArchives.sorted(by: { $0.path.localizedStandardCompare($1.path) == .orderedAscending }) {
            try extractArchive(
                at: nested,
                into: nested.deletingLastPathComponent(),
                depth: depth + 1,
                budget: &budget,
                shouldCancel: shouldCancel,
                progress: progress
            )
            try FileManager.default.removeItem(at: nested)
        }
    }

    private static func extractEntry(
        _ entry: Entry,
        from archive: Archive,
        to destination: URL,
        archiveRoot: URL
    ) throws {
        let manager = FileManager.default
        var isDirectory: ObjCBool = false
        if manager.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
            guard !isDirectory.boolValue else {
                throw ImportError.pathCollision(entry.path)
            }

            let duplicate = archiveRoot.appendingPathComponent(".rein-duplicate-\(UUID().uuidString)")
            defer { try? manager.removeItem(at: duplicate) }
            let duplicateCRC = try archive.extract(
                entry,
                to: duplicate,
                bufferSize: extractionBufferSize,
                skipCRC32: false
            )
            guard duplicateCRC == entry.checksum else {
                throw ImportError.checksumMismatch(entry.path)
            }
            guard try sha256(of: duplicate) == sha256(of: destination) else {
                throw ImportError.pathCollision(entry.path)
            }
            return
        }

        let checksum = try archive.extract(
            entry,
            to: destination,
            bufferSize: extractionBufferSize,
            skipCRC32: false
        )
        guard checksum == entry.checksum else {
            try? manager.removeItem(at: destination)
            throw ImportError.checksumMismatch(entry.path)
        }

        // Match Python's normal writable extraction permissions so UnityPy can
        // safely replace converted bundles in the staged workspace.
        try? manager.setAttributes(
            [.posixPermissions: 0o644],
            ofItemAtPath: destination.path
        )
    }

    private static func safeRelativePath(_ rawPath: String, isDirectory: Bool) throws -> String {
        let normalized = rawPath.replacingOccurrences(of: "\\", with: "/")
        guard !normalized.isEmpty, !normalized.hasPrefix("/"), !normalized.contains("\0") else {
            throw ImportError.unsafePath(rawPath)
        }

        let trimmed = isDirectory
            ? normalized.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            : normalized
        let components = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        guard !components.isEmpty,
              components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
              !String(components[0]).contains(":") else {
            throw ImportError.unsafePath(rawPath)
        }
        return components.map(String.init).joined(separator: "/")
    }

    private static func isZIPCandidate(_ url: URL) -> Bool {
        if url.pathExtension.caseInsensitiveCompare("zip") == .orderedSame {
            return true
        }
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let signature = try? handle.read(upToCount: 4),
              signature.count == 4 else {
            return false
        }
        return signature == Data([0x50, 0x4B, 0x03, 0x04])
            || signature == Data([0x50, 0x4B, 0x05, 0x06])
            || signature == Data([0x50, 0x4B, 0x07, 0x08])
    }

    private static func sha256(of url: URL) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: extractionBufferSize) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return Data(hasher.finalize())
    }
}
