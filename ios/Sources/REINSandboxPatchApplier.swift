import CryptoKit
import Foundation
import ZIPFoundation

/// Applies a user-selected MLBB patch ZIP only to a folder explicitly granted
/// to REIN by the iOS document picker. It never searches for or bypasses another
/// app's private container.
enum REINSandboxPatchApplier {
    struct Report {
        let appliedFiles: Int
        let backupURL: URL
    }

    private struct StagedFile {
        let relativePath: String
        let stagedURL: URL
        let destinationURL: URL
    }

    private struct Change {
        let destinationURL: URL
        let rollbackURL: URL?
    }

    private struct BackupManifest: Codable {
        let version: Int
        let targetPaths: [String]
        let existingPaths: [String]
    }

    private static let backupManifestPath = "__REIN_BACKUP__/manifest.json"

    private enum ApplyError: LocalizedError {
        case invalidDestination
        case noSupportedFiles
        case notReinBackup
        case unsafeArchivePath(String)
        case unsupportedEntry(String)
        case duplicateTarget(String)
        case archiveTooLarge
        case unsafeDestination(String)
        case writeVerificationFailed(String)

        var errorDescription: String? {
            switch self {
            case .invalidDestination:
                return "Piliin ang mismong writable assets folder ng MLBB."
            case .noSupportedFiles:
                return "Walang supported Art, UI, Document, o Audio files sa ZIP."
            case .notReinBackup:
                return "Hindi ito kinikilalang REIN pre-apply backup. Hindi ito ia-apply sa Restore."
            case .unsafeArchivePath(let path):
                return "Unsafe ZIP path: \(path)"
            case .unsupportedEntry(let path):
                return "Unsupported ZIP entry type: \(path)"
            case .duplicateTarget(let path):
                return "May duplicate destination sa patch: \(path)"
            case .archiveTooLarge:
                return "Lumampas ang patch sa safety limits ng Sandbox."
            case .unsafeDestination(let path):
                return "Hindi ligtas na destination path: \(path)"
            case .writeVerificationFailed(let path):
                return "Hindi pumasa ang post-write SHA-256 verification: \(path)"
            }
        }
    }

    /// Applies a ZIP containing paths such as Art/ios/file.unity3d or
    /// com.mobile.legends/Documents/dragon2017/assets/Art/ios/file.unity3d.
    /// The destination folder must be the user-selected assets directory.
    static func apply(
        archiveURL: URL,
        destinationFolder: URL,
        workspace: URL
    ) throws -> Report {
        let fileManager = FileManager.default
        let destinationValues = try destinationFolder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard destinationFolder.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame,
              destinationValues.isDirectory == true,
              destinationValues.isSymbolicLink != true else {
            throw ApplyError.invalidDestination
        }

        let stagingRoot = workspace
            .appendingPathComponent("ApplyStaging", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let rollbackRoot = workspace
            .appendingPathComponent("ApplyRollback", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let backupRoot = workspace.appendingPathComponent("Backups", isDirectory: true)
        try fileManager.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: rollbackRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: stagingRoot)
            try? fileManager.removeItem(at: rollbackRoot)
        }

        let inputArchive = try Archive(url: archiveURL, accessMode: .read)
        var stagedFiles: [StagedFile] = []
        var seenPaths = Set<String>()
        var totalUncompressedBytes: Int64 = 0

        for entry in inputArchive {
            if entry.type == .directory { continue }
            guard entry.type == .file else {
                throw ApplyError.unsupportedEntry(entry.path)
            }
            let relativePath = try mappedAssetPath(entry.path)
            guard seenPaths.insert(relativePath.lowercased()).inserted else {
                throw ApplyError.duplicateTarget(relativePath)
            }

            let uncompressedSize = Int64(entry.uncompressedSize)
            let compressedSize = Int64(entry.compressedSize)
            guard uncompressedSize >= 0,
                  uncompressedSize <= 512 * 1024 * 1024,
                  compressedSize >= 0 else {
                throw ApplyError.archiveTooLarge
            }
            totalUncompressedBytes += uncompressedSize
            guard totalUncompressedBytes <= 2 * 1024 * 1024 * 1024,
                  stagedFiles.count < 5000 else {
                throw ApplyError.archiveTooLarge
            }

            let stagedURL = stagingRoot.appendingPathComponent(relativePath)
            try fileManager.createDirectory(
                at: stagedURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try inputArchive.extract(entry, to: stagedURL)
            let stagedValues = try stagedURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard stagedValues.isRegularFile == true, stagedValues.isSymbolicLink != true else {
                throw ApplyError.unsupportedEntry(entry.path)
            }
            stagedFiles.append(StagedFile(
                relativePath: relativePath,
                stagedURL: stagedURL,
                destinationURL: destinationFolder.appendingPathComponent(relativePath)
            ))
        }

        guard !stagedFiles.isEmpty else { throw ApplyError.noSupportedFiles }

        // Validate every existing target and prepare rollback copies before
        // writing anything into the user-selected folder.
        var existingTargets: [(relativePath: String, url: URL)] = []
        for item in stagedFiles {
            try ensureSafeParentDirectories(
                for: item.destinationURL,
                under: destinationFolder,
                create: false
            )
            if fileManager.fileExists(atPath: item.destinationURL.path) {
                let values = try item.destinationURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true else {
                    throw ApplyError.unsafeDestination(item.relativePath)
                }
                existingTargets.append((item.relativePath, item.destinationURL))
            }
        }

        let backupURL = try createBackupArchive(
            targetPaths: stagedFiles.map(\.relativePath),
            existingFiles: existingTargets,
            backupRoot: backupRoot,
            prefix: "REIN-PreApply"
        )

        var changes: [Change] = []
        do {
            for item in stagedFiles {
                try ensureSafeParentDirectories(
                    for: item.destinationURL,
                    under: destinationFolder,
                    create: true
                )

                var rollbackURL: URL?
                if fileManager.fileExists(atPath: item.destinationURL.path) {
                    let relativeRollbackURL = rollbackRoot.appendingPathComponent(item.relativePath)
                    try fileManager.createDirectory(
                        at: relativeRollbackURL.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )
                    try fileManager.copyItem(at: item.destinationURL, to: relativeRollbackURL)
                    rollbackURL = relativeRollbackURL
                }

                // Register the change before replacement so a failed copy also
                // restores the previous file (or removes a newly-created file).
                changes.append(Change(destinationURL: item.destinationURL, rollbackURL: rollbackURL))
                if fileManager.fileExists(atPath: item.destinationURL.path) {
                    try fileManager.removeItem(at: item.destinationURL)
                }
                try fileManager.copyItem(at: item.stagedURL, to: item.destinationURL)
                let sourceValues = try item.stagedURL.resourceValues(forKeys: [.fileSizeKey])
                let writtenValues = try item.destinationURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
                guard writtenValues.isRegularFile == true,
                      writtenValues.fileSize == sourceValues.fileSize,
                      try sha256(of: item.stagedURL) == sha256(of: item.destinationURL) else {
                    throw ApplyError.writeVerificationFailed(item.relativePath)
                }
            }
        } catch {
            for change in changes.reversed() {
                try? fileManager.removeItem(at: change.destinationURL)
                if let rollbackURL = change.rollbackURL {
                    try? ensureSafeParentDirectories(
                        for: change.destinationURL,
                        under: destinationFolder,
                        create: true
                    )
                    try? fileManager.copyItem(at: rollbackURL, to: change.destinationURL)
                }
            }
            throw error
        }

        return Report(appliedFiles: stagedFiles.count, backupURL: backupURL)
    }

    /// Restores exactly the paths touched by a REIN backup. Files that existed
    /// before Apply are restored from the archive; files created by that patch
    /// are removed. Unrelated assets are left untouched.
    static func restore(
        archiveURL: URL,
        destinationFolder: URL,
        workspace: URL
    ) throws -> Report {
        let fileManager = FileManager.default
        try validateDestinationFolder(destinationFolder)

        let inputArchive = try Archive(url: archiveURL, accessMode: .read)
        guard let manifestEntry = inputArchive.first(where: {
            $0.path == backupManifestPath && $0.type == .file
        }) else {
            // Backward compatibility for named REIN backups created before the
            // manifest format. Arbitrary ZIPs must never be treated as backups.
            guard archiveURL.lastPathComponent.hasPrefix("REIN-PreApply-") else {
                throw ApplyError.notReinBackup
            }
            return try apply(
                archiveURL: archiveURL,
                destinationFolder: destinationFolder,
                workspace: workspace
            )
        }

        let stagingRoot = workspace
            .appendingPathComponent("RestoreStaging", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let rollbackRoot = workspace
            .appendingPathComponent("RestoreRollback", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let backupRoot = workspace.appendingPathComponent("Backups", isDirectory: true)
        try fileManager.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: rollbackRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        defer {
            try? fileManager.removeItem(at: stagingRoot)
            try? fileManager.removeItem(at: rollbackRoot)
        }

        let manifestURL = stagingRoot.appendingPathComponent("manifest.json")
        try inputArchive.extract(manifestEntry, to: manifestURL)
        let manifest = try JSONDecoder().decode(BackupManifest.self, from: Data(contentsOf: manifestURL))
        let targetPathKeys = Set(manifest.targetPaths.map { $0.lowercased() })
        let existingPathKeys = Set(manifest.existingPaths.map { $0.lowercased() })
        guard manifest.version == 1,
              !manifest.targetPaths.isEmpty,
              manifest.targetPaths.count <= 5000,
              targetPathKeys.count == manifest.targetPaths.count,
              Set(manifest.existingPaths).count == manifest.existingPaths.count,
              existingPathKeys.isSubset(of: targetPathKeys) else {
            throw ApplyError.unsafeArchivePath("Invalid REIN backup manifest")
        }

        var normalizedTargets: [String] = []
        for path in manifest.targetPaths {
            let normalized = try mappedAssetPath(path)
            guard normalized == path else { throw ApplyError.unsafeArchivePath(path) }
            normalizedTargets.append(normalized)
        }
        let existingPaths = Set(manifest.existingPaths)
        let entriesByPath = Dictionary(grouping: inputArchive.filter {
            $0.type == .file && $0.path != backupManifestPath
        }, by: \.path)
        guard entriesByPath.count == manifest.targetPaths.count(where: { existingPaths.contains($0) }) else {
            throw ApplyError.unsafeArchivePath("Backup file inventory does not match its manifest")
        }

        // Extract all original files and validate the complete target set before
        // creating the rollback snapshot or modifying the selected folder.
        for path in existingPaths {
            guard let matches = entriesByPath[path], matches.count == 1 else {
                throw ApplyError.unsafeArchivePath("Missing or duplicate original backup entry: \(path)")
            }
            let entry = matches[0]
            guard entry.uncompressedSize <= 512 * 1024 * 1024 else {
                throw ApplyError.archiveTooLarge
            }
            let stagedURL = stagingRoot.appendingPathComponent(path)
            try fileManager.createDirectory(
                at: stagedURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try inputArchive.extract(entry, to: stagedURL)
            let stagedValues = try stagedURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard stagedValues.isRegularFile == true, stagedValues.isSymbolicLink != true else {
                throw ApplyError.unsupportedEntry(path)
            }
        }

        var currentFiles: [(relativePath: String, url: URL)] = []
        for path in normalizedTargets {
            let destination = destinationFolder.appendingPathComponent(path)
            try ensureSafeParentDirectories(for: destination, under: destinationFolder, create: false)
            if fileManager.fileExists(atPath: destination.path) {
                let values = try destination.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true else {
                    throw ApplyError.unsafeDestination(path)
                }
                currentFiles.append((path, destination))
            }
        }

        let rollbackBackupURL = try createBackupArchive(
            targetPaths: normalizedTargets,
            existingFiles: currentFiles,
            backupRoot: backupRoot,
            prefix: "REIN-PreRestore"
        )

        var changes: [Change] = []
        do {
            for path in normalizedTargets {
                let destination = destinationFolder.appendingPathComponent(path)
                try ensureSafeParentDirectories(for: destination, under: destinationFolder, create: true)

                var rollbackURL: URL?
                if fileManager.fileExists(atPath: destination.path) {
                    let savedURL = rollbackRoot.appendingPathComponent(path)
                    try fileManager.createDirectory(
                        at: savedURL.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )
                    try fileManager.copyItem(at: destination, to: savedURL)
                    rollbackURL = savedURL
                }
                changes.append(Change(destinationURL: destination, rollbackURL: rollbackURL))

                if existingPaths.contains(path) {
                    let originalURL = stagingRoot.appendingPathComponent(path)
                    if fileManager.fileExists(atPath: destination.path) {
                        try fileManager.removeItem(at: destination)
                    }
                    try fileManager.copyItem(at: originalURL, to: destination)
                    guard try sha256(of: originalURL) == sha256(of: destination) else {
                        throw ApplyError.writeVerificationFailed(path)
                    }
                } else if fileManager.fileExists(atPath: destination.path) {
                    try fileManager.removeItem(at: destination)
                }
            }
        } catch {
            for change in changes.reversed() {
                try? fileManager.removeItem(at: change.destinationURL)
                if let rollbackURL = change.rollbackURL {
                    try? ensureSafeParentDirectories(
                        for: change.destinationURL,
                        under: destinationFolder,
                        create: true
                    )
                    try? fileManager.copyItem(at: rollbackURL, to: change.destinationURL)
                }
            }
            throw error
        }

        return Report(appliedFiles: normalizedTargets.count, backupURL: rollbackBackupURL)
    }

    private static func validateDestinationFolder(_ destinationFolder: URL) throws {
        let values = try destinationFolder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard destinationFolder.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame,
              values.isDirectory == true,
              values.isSymbolicLink != true else {
            throw ApplyError.invalidDestination
        }
    }

    private static func createBackupArchive(
        targetPaths: [String],
        existingFiles: [(relativePath: String, url: URL)],
        backupRoot: URL,
        prefix: String
    ) throws -> URL {
        let fileManager = FileManager.default
        let backupURL = backupRoot.appendingPathComponent(
            "\(prefix)-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(8)).zip"
        )
        let archive = try Archive(url: backupURL, accessMode: .create)
        for file in existingFiles {
            try archive.addEntry(
                with: file.relativePath,
                fileURL: file.url,
                compressionMethod: .deflate
            )
        }

        let manifest = BackupManifest(
            version: 1,
            targetPaths: targetPaths,
            existingPaths: existingFiles.map(\.relativePath)
        )
        let manifestURL = backupRoot.appendingPathComponent("BackupManifest-\(UUID().uuidString).json")
        defer { try? fileManager.removeItem(at: manifestURL) }
        try JSONEncoder().encode(manifest).write(to: manifestURL, options: .atomic)
        try archive.addEntry(
            with: backupManifestPath,
            fileURL: manifestURL,
            compressionMethod: .deflate
        )
        return backupURL
    }

    private static func mappedAssetPath(_ rawPath: String) throws -> String {
        guard !rawPath.isEmpty,
              !rawPath.hasPrefix("/"),
              !rawPath.contains("\\"),
              !rawPath.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
            throw ApplyError.unsafeArchivePath(rawPath)
        }

        let components = rawPath.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard !components.isEmpty,
              components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && $0.utf8.count <= 255 }) else {
            throw ApplyError.unsafeArchivePath(rawPath)
        }

        var relativeComponents: [String]
        if let assetsIndex = components.lastIndex(where: {
            $0.caseInsensitiveCompare("assets") == .orderedSame
        }) {
            relativeComponents = Array(components.dropFirst(assetsIndex + 1))
        } else {
            relativeComponents = components
            while let first = relativeComponents.first,
                  ["com.mobile.legends", "documents", "dragon2017"].contains(first.lowercased()) {
                relativeComponents.removeFirst()
            }
        }

        guard relativeComponents.count >= 3,
              relativeComponents[1].caseInsensitiveCompare("ios") == .orderedSame else {
            throw ApplyError.unsafeArchivePath(rawPath)
        }

        switch relativeComponents[0].lowercased() {
        case "art": relativeComponents[0] = "Art"
        case "ui": relativeComponents[0] = "UI"
        case "document":
            relativeComponents[0] = "Document"
            guard relativeComponents.count == 3,
                  relativeComponents[2].caseInsensitiveCompare("Document.unity3d") == .orderedSame else {
                throw ApplyError.unsafeArchivePath(rawPath)
            }
            relativeComponents[2] = "Document.unity3d"
        case "audio":
            relativeComponents[0] = "Audio"
            // BNK banks may be nested under Banks/, SFX/, or other category
            // folders. Preserve the relative subfolder and validate the leaf.
            guard relativeComponents.count >= 3,
                  relativeComponents.last?.lowercased().hasSuffix(".bnk") == true else {
                throw ApplyError.unsafeArchivePath(rawPath)
            }
        default: throw ApplyError.unsafeArchivePath(rawPath)
        }
        relativeComponents[1] = "ios"

        let result = relativeComponents.joined(separator: "/")
        guard !result.isEmpty, result.utf8.count <= 4096 else {
            throw ApplyError.unsafeArchivePath(rawPath)
        }
        return result
    }

    private static func sha256(of url: URL) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return Data(hasher.finalize())
    }

    private static func ensureSafeParentDirectories(
        for destination: URL,
        under root: URL,
        create: Bool
    ) throws {
        let rootPath = root.standardizedFileURL.path
        let destinationPath = destination.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard destinationPath.hasPrefix(prefix) else {
            throw ApplyError.unsafeDestination(destination.path)
        }

        let relative = String(destinationPath.dropFirst(prefix.count))
        let components = relative.split(separator: "/").map(String.init)
        guard components.count >= 2 else {
            throw ApplyError.unsafeDestination(destination.path)
        }

        var current = root
        for component in components.dropLast() {
            current.appendPathComponent(component, isDirectory: true)
            if FileManager.default.fileExists(atPath: current.path) {
                let values = try current.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard values.isDirectory == true, values.isSymbolicLink != true else {
                    throw ApplyError.unsafeDestination(current.path)
                }
            } else if create {
                try FileManager.default.createDirectory(at: current, withIntermediateDirectories: false)
            }
        }
    }
}
