import CryptoKit
import Foundation
import Security

/// Writes unprotected schema-v9 .3105 packages matching the current 3105 patch format.
enum REIN3105PatchWriter {
    private static let magic = Data("3105PATCH\0".utf8)
    private static let schemaVersion = 9

    private struct Envelope: Codable {
        let schemaVersion: Int
        let keyAADVersion: Int?
        let packageID: UUID
        let isPasswordProtected: Bool
        let kdfSalt: Data?
        let kdfIterations: Int?
        let wrappedContentKey: Data?
        let publicContentKey: Data?
        let keyFingerprint: Data
        let encryptedPayload: Data
    }

    private struct Payload: Codable {
        let project: Project
        let replacementDigests: [String: Data]
    }

    private struct Project: Codable {
        let id: UUID
        let name: String
        let author: String
        let isPrivate: Bool
        let createdAt: Date
        let updatedAt: Date
        let bundleIdentifiers: [String]
        let appGroupIdentifiers: [String]
        let systemAppGroupIdentifiers: [String]
        let settings: [String]
        let directories: [Directory]
        let rules: [Rule]
    }

    private struct Directory: Codable {
        let id: UUID
        let containerKind: String
        let bundleID: String
        let relativePath: String
    }

    private struct Rule: Codable {
        let id: UUID
        let operation: String
        let containerKind: String
        let bundleID: String
        let relativePath: String
        let replacementFilename: String
        let replacementData: Data
    }

    /// Each input is mapped to targetFolder/input.lastPathComponent.
    static func create(
        name: String,
        bundleID: String,
        targetFolder: String,
        files: [URL],
        outputURL: URL,
        sourceRoot: URL? = nil
    ) throws {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBundle = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanFolder = targetFolder.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanName.isEmpty, cleanName.utf8.count <= 120,
              isValidBundleID(cleanBundle),
              (!files.isEmpty),
              (!cleanFolder.isEmpty || sourceRoot != nil) else {
            throw WriterError.invalidInput
        }

        let folder = cleanFolder.isEmpty ? "" : try canonicalPath(cleanFolder)
        var seen = Set<String>()
        var selectedDocumentSources: [String: (priority: Int, ruleIndex: Int)] = [:]
        var rules: [Rule] = []
        var directoryPaths = Set<String>()

        for source in files {
            let filename = source.lastPathComponent
            guard !filename.isEmpty, filename.utf8.count <= 255,
                  !filename.contains("/"), !filename.contains("\\"),
                  !filename.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
                throw WriterError.invalidInput
            }
            var relativeRaw: String
            if let sourceRoot {
                let rootPath = sourceRoot.standardizedFileURL.path
                let filePath = source.standardizedFileURL.path
                let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
                guard filePath.hasPrefix(prefix) else { throw WriterError.invalidInput }
                relativeRaw = String(filePath.dropFirst(prefix.count))
                var components = relativeRaw.split(separator: "/").map(String.init)
                if components.first == "com.mobile.legends" { components.removeFirst() }
                // MLBB iOS paths use lowercase assets; every category and platform
                // folder is canonicalized again by canonicalPath below.
                components = components.map { $0.caseInsensitiveCompare("assets") == .orderedSame ? "assets" : $0 }
                relativeRaw = components.joined(separator: "/")
            } else {
                relativeRaw = folder + "/" + filename
            }
            var relative = try canonicalPath(relativeRaw)
            var replacementFilename = filename
            let relativeParts = relative.split(separator: "/").map(String.init)
            let lowerFilename = filename.lowercased()
            let documentFilenameAliases: Set<String> = [
                "document.unity3d",
                "source_document.unity3d",
                "sourcedocument.unity3d",
                "edited_document.unity3d",
                "document_edit.unity3d"
            ]
            if relativeParts.contains("Document"),
               relativeParts.contains("ios"),
               documentFilenameAliases.contains(lowerFilename) {
                var renamedParts = relativeParts
                renamedParts[renamedParts.count - 1] = "Document.unity3d"
                relative = renamedParts.joined(separator: "/")
                replacementFilename = "Document.unity3d"
            }

            let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw WriterError.invalidInput
            }

            let targetKey = relative.lowercased()
            let targetParts = relative.split(separator: "/").map(String.init)
            let isDocumentTarget = targetParts.contains("Document")
                && targetParts.contains("ios")
                && targetParts.last == "Document.unity3d"
            let sourcePriority = Self.documentSourcePriority(source: source, filename: filename)
            let replacementData = try Data(contentsOf: source, options: .mappedIfSafe)
            let newRule = Rule(
                id: UUID(),
                operation: "replace",
                containerKind: "application",
                bundleID: cleanBundle,
                relativePath: relative,
                replacementFilename: replacementFilename,
                replacementData: replacementData
            )

            if let previous = selectedDocumentSources[targetKey] {
                let existingRule = rules[previous.ruleIndex]
                if existingRule.replacementData == replacementData {
                    continue
                }
                if isDocumentTarget && sourcePriority != previous.priority {
                    if sourcePriority > previous.priority {
                        rules[previous.ruleIndex] = newRule
                        selectedDocumentSources[targetKey] = (
                            priority: sourcePriority,
                            ruleIndex: previous.ruleIndex
                        )
                    }
                    // Keep the highest-priority Document source. Android script
                    // Document wins over stale iOS copies; exact Document.unity3d
                    // wins over explicitly recognized SourceDocument aliases.
                    continue
                }
                throw WriterError.duplicateTarget
            }

            guard seen.insert(targetKey).inserted else { throw WriterError.duplicateTarget }
            selectedDocumentSources[targetKey] = (
                priority: sourcePriority,
                ruleIndex: rules.count
            )
            rules.append(newRule)
            let pathParts = relative.split(separator: "/").map(String.init)
            guard pathParts.count >= 2 else { throw WriterError.invalidTargetPath }
            for index in 1..<pathParts.count {
                directoryPaths.insert(pathParts.prefix(index).joined(separator: "/"))
            }
        }

        let directories = directoryPaths.sorted().map { path in
            Directory(id: UUID(), containerKind: "application", bundleID: cleanBundle, relativePath: path)
        }

        let now = Date()
        let packageID = UUID()
        let project = Project(
            id: packageID,
            name: cleanName,
            author: "REIN",
            isPrivate: false,
            createdAt: now,
            updatedAt: now,
            bundleIdentifiers: [cleanBundle],
            appGroupIdentifiers: [],
            systemAppGroupIdentifiers: [],
            settings: [],
            directories: directories,
            rules: rules
        )

        let digests = Dictionary(uniqueKeysWithValues: rules.map {
            ($0.id.uuidString, Data(SHA256.hash(data: $0.replacementData)))
        })
        let payload = Payload(project: project, replacementDigests: digests)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let payloadData = try encoder.encode(payload)

        var keyData = Data(count: 32)
        let randomStatus = keyData.withUnsafeMutableBytes { buffer in
            SecRandomCopyBytes(kSecRandomDefault, 32, buffer.baseAddress!)
        }
        guard randomStatus == errSecSuccess else { throw WriterError.keyGenerationFailed }

        let aad = Data("3105PATCH/v9/payload/\(packageID.uuidString)".utf8)
        let sealed = try AES.GCM.seal(
            payloadData,
            using: SymmetricKey(data: keyData),
            authenticating: aad
        )
        guard let combined = sealed.combined else { throw WriterError.encryptionFailed }

        let envelope = Envelope(
            schemaVersion: schemaVersion,
            keyAADVersion: nil,
            packageID: packageID,
            isPasswordProtected: false,
            kdfSalt: nil,
            kdfIterations: nil,
            wrappedContentKey: nil,
            publicContentKey: keyData,
            keyFingerprint: Data(SHA256.hash(data: keyData)),
            encryptedPayload: combined
        )
        let body = try encoder.encode(envelope)
        var package = magic
        package.append(body)
        try verifyGeneratedPackage(package)
        try package.write(to: outputURL, options: .atomic)
    }

    /// Re-open the finished envelope and decrypt it before writing to disk.
    /// This catches serialization, AAD, key-fingerprint, and digest mistakes.
    private static func verifyGeneratedPackage(_ data: Data) throws {
        guard data.count > magic.count, data.prefix(magic.count) == magic else {
            throw WriterError.encryptionFailed
        }
        let envelope = try PropertyListDecoder().decode(
            Envelope.self,
            from: Data(data.dropFirst(magic.count))
        )
        guard envelope.schemaVersion == schemaVersion,
              envelope.isPasswordProtected == false,
              envelope.keyAADVersion == nil,
              envelope.kdfSalt == nil,
              envelope.kdfIterations == nil,
              envelope.wrappedContentKey == nil,
              let key = envelope.publicContentKey,
              key.count == 32,
              Data(SHA256.hash(data: key)) == envelope.keyFingerprint else {
            throw WriterError.encryptionFailed
        }

        let aad = Data("3105PATCH/v9/payload/\(envelope.packageID.uuidString)".utf8)
        let sealedBox = try AES.GCM.SealedBox(combined: envelope.encryptedPayload)
        let plaintext = try AES.GCM.open(
            sealedBox,
            using: SymmetricKey(data: key),
            authenticating: aad
        )
        let payload = try PropertyListDecoder().decode(Payload.self, from: plaintext)
        guard payload.project.id == envelope.packageID,
              payload.project.isPrivate == false,
              payload.project.appGroupIdentifiers.isEmpty,
              payload.project.systemAppGroupIdentifiers.isEmpty,
              payload.project.settings.isEmpty,
              payload.project.directories.count > 0,
              payload.replacementDigests.count == payload.project.rules.count else {
            throw WriterError.encryptionFailed
        }
        for rule in payload.project.rules {
            let digest = Data(SHA256.hash(data: rule.replacementData))
            guard payload.replacementDigests[rule.id.uuidString] == digest else {
                throw WriterError.encryptionFailed
            }
        }
    }

    /// Priority for duplicate canonical Document bundles in a converted package.
    /// Exact Document.unity3d is preferred over known edited-name aliases; the
    /// Android script source is preferred over a stale iOS copy.
    private static func documentSourcePriority(source: URL, filename: String) -> Int {
        let exactName = filename.caseInsensitiveCompare("Document.unity3d") == .orderedSame
        let components = source.pathComponents.map { $0.lowercased() }
        let platformPriority = components.contains("android") ? 20
            : (components.contains("ios") ? 10 : 0)
        return (exactName ? 100 : 70) + platformPriority
    }

    private static func isValidBundleID(_ value: String) -> Bool {
        guard value.utf8.count <= 255, !value.isEmpty else { return false }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2 else { return false }
        return parts.allSatisfy { part in
            !part.isEmpty && part.first != "-" && part.last != "-"
                && part.unicodeScalars.allSatisfy {
                    let v = $0.value
                    return (48...57).contains(v) || (65...90).contains(v)
                        || (97...122).contains(v) || v == 45
                }
        }
    }

    private static func canonicalPath(_ raw: String) throws -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        guard !value.isEmpty, value.utf8.count <= 4096,
              !value.hasPrefix("/"), !value.contains("\\"),
              !value.contains("//"),
              !value.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
            throw WriterError.invalidTargetPath
        }
        var canonical = parts.map(String.init)

        // Older exports used a combined Audio-ios-BNK folder. Treat it as
        // an input alias and expand it to the canonical Audio/ios hierarchy.
        var expanded: [String] = []
        for component in canonical {
            switch component.lowercased() {
            case "audio-ios-bnk", "audio-ios":
                if expanded.last?.caseInsensitiveCompare("Audio") == .orderedSame {
                    expanded.append("ios")
                } else {
                    expanded.append("Audio")
                    expanded.append("ios")
                }
            default:
                expanded.append(component)
            }
        }
        canonical = expanded

        for index in canonical.indices {
            switch canonical[index].lowercased() {
            case "documents": canonical[index] = "Documents"
            case "dragon2017": canonical[index] = "dragon2017"
            case "assets": canonical[index] = "assets"
            case "art": canonical[index] = "Art"
            case "ui": canonical[index] = "UI"
            case "document": canonical[index] = "Document"
            case "audio": canonical[index] = "Audio"
            case "android":
                if index > 0 && ["Art", "UI", "Document", "Audio"].contains(canonical[index - 1]) {
                    canonical[index] = "ios"
                } else {
                    canonical[index] = "Android"
                }
            case "ios": canonical[index] = "ios"
            default: break
            }
        }

        // Add lowercase ios when a category has no explicit platform folder.
        for index in canonical.indices.reversed() {
            if ["Art", "UI", "Document", "Audio"].contains(canonical[index]) {
                let next = index + 1
                if next >= canonical.count || canonical[next] != "ios" {
                    canonical.insert("ios", at: next)
                }
            }
        }
        return canonical.joined(separator: "/")
    }

    enum WriterError: LocalizedError {
        case invalidInput
        case invalidTargetPath
        case duplicateTarget
        case keyGenerationFailed
        case encryptionFailed

        var errorDescription: String? {
            switch self {
            case .invalidInput: return "Check the patch name, bundle ID, and selected replacement files."
            case .invalidTargetPath: return "Target folder must be a safe relative path (no leading slash, '..', or backslashes)."
            case .duplicateTarget: return "Two selected files would write to the same target path."
            case .keyGenerationFailed: return "Could not generate the package encryption key."
            case .encryptionFailed: return "Could not encrypt the .3105 payload."
            }
        }
    }
}
