import Foundation
import ZIPFoundation

/// Validates a downloaded skin package without extracting files to disk.
/// ZIPFoundation verifies each file's CRC while the entry is streamed.
enum REINSkinZIPPreflight {
    static func inspect(
        at archiveURL: URL,
        maximumArchiveBytes: Int64 = 1_073_741_824,
        maximumExpandedBytes: UInt64 = 4_294_967_296,
        maximumEntryCount: Int = 100_000
    ) throws -> (fileCount: Int, expandedBytes: UInt64) {
        let attributes = try FileManager.default.attributesOfItem(atPath: archiveURL.path)
        let archiveBytes = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard archiveBytes > 0, archiveBytes <= maximumArchiveBytes else {
            throw failure(1, "The ZIP is empty or exceeds the 1 GB compressed-size limit.")
        }
        guard let archive = Archive(url: archiveURL, accessMode: .read) else {
            throw failure(2, "The downloaded file is not a readable ZIP archive.")
        }

        let entries = Array(archive)
        guard !entries.isEmpty, entries.count <= maximumEntryCount else {
            throw failure(3, "The ZIP has no entries or exceeds the entry-count safety limit.")
        }

        var fileCount = 0
        var expandedBytes: UInt64 = 0
        var seenPaths = Set<String>()

        for entry in entries {
            let safePath = entry.path.replacingOccurrences(of: "\\", with: "/")
            let components = safePath.split(separator: "/", omittingEmptySubsequences: false)
            let hasDrivePrefix = safePath.range(
                of: #"^[A-Za-z]:"#,
                options: .regularExpression
            ) != nil
            guard !safePath.hasPrefix("/"),
                  !hasDrivePrefix,
                  !safePath.contains("\0"),
                  !components.contains(".."),
                  seenPaths.insert(safePath).inserted else {
                throw failure(4, "The ZIP contains an unsafe or duplicate entry path.")
            }

            if entry.type == .directory {
                continue
            }
            guard entry.type == .file else {
                throw failure(5, "The ZIP contains a non-regular file entry.")
            }

            let (nextTotal, overflow) = expandedBytes.addingReportingOverflow(entry.uncompressedSize)
            guard !overflow, nextTotal <= maximumExpandedBytes else {
                throw failure(6, "The ZIP exceeds the 4 GB expanded-size safety limit.")
            }
            expandedBytes = nextTotal
            fileCount += 1

            // Stream and discard each entry so ZIPFoundation checks its CRC
            // without retaining the full expanded package in memory.
            try archive.extract(entry) { _ in }
        }

        guard fileCount > 0 else {
            throw failure(7, "The ZIP contains no regular files.")
        }
        return (fileCount, expandedBytes)
    }

    private static func failure(_ code: Int, _ message: String) -> NSError {
        NSError(
            domain: "REINSkinZIPPreflight",
            code: code,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
