import Foundation

/// Moves a completed converted tree into the conventional 3105 workspace folder.
/// The source hierarchy is preserved byte-for-byte; no game asset is renamed.
enum REIN3105WorkspaceExporter {
    enum ExportError: LocalizedError {
        case invalidSource
        case emptyWorkspace
        case unsafeEntry(String)

        var errorDescription: String? {
            switch self {
            case .invalidSource:
                return "The converted workspace folder is missing or invalid."
            case .emptyWorkspace:
                return "The converted workspace contains no files to export."
            case .unsafeEntry(let path):
                return "The workspace contains an unsupported symbolic link: \(path)"
            }
        }
    }

    static func export(
        from sourceRoot: URL,
        named displayName: String,
        documentsDirectory: URL,
        fileManager: FileManager = .default
    ) throws -> URL {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: sourceRoot.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw ExportError.invalidSource
        }

        var fileCount = 0
        guard let enumerator = fileManager.enumerator(
            at: sourceRoot,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: []
        ) else {
            throw ExportError.invalidSource
        }

        while let entry = enumerator.nextObject() as? URL {
            let values = try entry.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            if values.isSymbolicLink == true {
                throw ExportError.unsafeEntry(
                    entry.path.replacingOccurrences(of: sourceRoot.path + "/", with: "")
                )
            }
            if values.isRegularFile == true {
                fileCount += 1
            }
        }

        guard fileCount > 0 else {
            throw ExportError.emptyWorkspace
        }

        let invalidCharacters = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let sanitized = String(
            displayName.unicodeScalars.map {
                invalidCharacters.contains($0) ? "_" : String($0)
            }.joined()
        ).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))

        let baseName = sanitized.isEmpty ? "REIN 3105 Workspace" : sanitized
        let workspaceRoot = documentsDirectory
            .appendingPathComponent("3105", isDirectory: true)
            .appendingPathComponent("Workspace", isDirectory: true)
        try fileManager.createDirectory(
            at: workspaceRoot,
            withIntermediateDirectories: true
        )

        var destination = workspaceRoot.appendingPathComponent(baseName, isDirectory: true)
        var suffix = 2
        while fileManager.fileExists(atPath: destination.path) {
            destination = workspaceRoot.appendingPathComponent(
                "\(baseName) (\(suffix))",
                isDirectory: true
            )
            suffix += 1
        }

        try fileManager.moveItem(at: sourceRoot, to: destination)
        var exportedIsDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: destination.path, isDirectory: &exportedIsDirectory),
              exportedIsDirectory.boolValue else {
            throw ExportError.invalidSource
        }
        return destination
    }
}
