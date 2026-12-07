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
                relativeRaw = components.joined(separator: "/")
            } else {
                relativeRaw = folder + "/" + filename
            }
            // Enforce lowercase assets for every 3105 creation path, including
            // callers that provide an explicit target folder without sourceRoot.
            let normalizedComponents = relativeRaw.split(separator: "/").map(String.init).map {
                $0.caseInsensitiveCompare("assets") == .orderedSame ? "assets" : $0
            }
            relativeRaw = normalizedComponents.joined(separator: "/")
            let relative = try canonicalPath(relativeRaw)
            guard seen.insert(relative).inserted else { throw WriterError.duplicateTarget }
            let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw WriterError.invalidInput
            }
            rules.append(Rule(
                id: UUID(),
                operation: "replace",
                containerKind: "application",
                bundleID: cleanBundle,
                relativePath: relative,
                replacementFilename: filename,
                replacementData: try Data(contentsOf: source, options: .mappedIfSafe)
            ))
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
        let rules = payload.project.rules
        let directoryPaths = payload.project.directories.map(\.relativePath)
        let directorySet = Set(directoryPaths)
        let rulePaths = rules.map(\.relativePath)
        let ruleSet = Set(rulePaths)
        guard payload.project.id == envelope.packageID,
              payload.project.isPrivate == false,
              payload.project.appGroupIdentifiers.isEmpty,
              payload.project.systemAppGroupIdentifiers.isEmpty,
              payload.project.settings.isEmpty,
              payload.project.bundleIdentifiers.count == 1,
              !payload.project.bundleIdentifiers[0].isEmpty,
              !rules.isEmpty,
              payload.project.directories.count > 0,
              directorySet.count == directoryPaths.count,
              ruleSet.count == rulePaths.count,
              payload.replacementDigests.count == rules.count,
              Set(payload.replacementDigests.keys) == Set(rules.map { $0.id.uuidString }) else {
            throw WriterError.encryptionFailed
        }

        // Reconstruct the directory tree from every replacement path and
        // require the serialized project directory table to match it exactly.
        var expectedDirectories = Set<String>()
        for rule in rules {
            let path = try canonicalPath(rule.relativePath)
            let components = path.split(separator: "/").map(String.init)
            guard components.count >= 2,
                  rule.operation == "replace",
                  rule.containerKind == "application",
                  payload.project.bundleIdentifiers.contains(rule.bundleID),
                  rule.replacementFilename == components.last else {
                throw WriterError.encryptionFailed
            }
            for index in 1..<components.count {
                expectedDirectories.insert(components.prefix(index).joined(separator: "/"))
            }
            let digest = Data(SHA256.hash(data: rule.replacementData))
            guard payload.replacementDigests[rule.id.uuidString] == digest else {
                throw WriterError.encryptionFailed
            }
        }
        guard directorySet == expectedDirectories else {
            throw WriterError.encryptionFailed
        }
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
        return parts.joined(separator: "/")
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
