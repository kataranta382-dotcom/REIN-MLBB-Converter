import CryptoKit
import Foundation
import Security

/// Creates unprotected schema-v4 .5013 packages compatible with the supplied
/// 5013 iOS app. The v4 payload AAD binds all envelope metadata fields.
enum REIN5013PatchWriter {
    private static let magic = Data("5013PATCH\0".utf8)
    private static let schemaVersion = 4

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
        let directories: [Directory]
        let rules: [Rule]
    }

    private struct Directory: Codable {
        let id: UUID
        let bundleID: String
        let relativePath: String
    }

    private struct Rule: Codable {
        let id: UUID
        let bundleID: String
        let relativePath: String
        let replacementFilename: String
        let replacementData: Data
    }

    /// Each selected file maps to its relative path beneath sourceRoot.
    /// This mirrors the v4 package's lowercase "assets/.../ios" path layout.
    static func create(
        name: String,
        bundleID: String,
        files: [URL],
        outputURL: URL,
        sourceRoot: URL
    ) throws {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBundle = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, cleanName.utf8.count <= 120,
              isValidBundleID(cleanBundle), !files.isEmpty else {
            throw WriterError.invalidInput
        }

        let root = sourceRoot.standardizedFileURL.path
        let rootPrefix = root.hasSuffix("/") ? root : root + "/"
        var seenTargets: [String: (path: String, data: Data)] = [:]
        var directoryPaths = Set<String>()
        var rules: [Rule] = []

        for source in files {
            let fileURL = source.standardizedFileURL
            guard fileURL.path.hasPrefix(rootPrefix) else {
                throw WriterError.invalidInput
            }
            let values = try fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw WriterError.invalidInput
            }

            var components = String(fileURL.path.dropFirst(rootPrefix.count))
                .split(separator: "/")
                .map(String.init)
            if components.first == cleanBundle { components.removeFirst() }
            components = components.map { component in
                switch component {
                case "Assets": return "assets"
                case "iOS", "IOS": return "ios"
                default: return component
                }
            }
            let relative = try canonicalPath(components.joined(separator: "/"))
            let target = cleanBundle + "\u{0}" + relative

            let filename = fileURL.lastPathComponent
            guard !filename.isEmpty, filename.utf8.count <= 255,
                  !filename.contains("/"), !filename.contains("\\"),
                  !filename.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
                throw WriterError.invalidInput
            }

            let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            if let previous = seenTargets[target] {
                guard previous.data == data else {
                    throw WriterError.duplicateTarget(
                        path: relative,
                        firstSource: previous.path,
                        secondSource: fileURL.path
                    )
                }
                continue
            }
            seenTargets[target] = (fileURL.path, data)
            rules.append(Rule(
                id: UUID(),
                bundleID: cleanBundle,
                relativePath: relative,
                replacementFilename: filename,
                replacementData: data
            ))

            let parts = relative.split(separator: "/").map(String.init)
            guard parts.count >= 2 else { throw WriterError.invalidTargetPath }
            for index in 1..<parts.count {
                directoryPaths.insert(parts.prefix(index).joined(separator: "/"))
            }
        }

        let directories = directoryPaths.sorted().map {
            Directory(id: UUID(), bundleID: cleanBundle, relativePath: $0)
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
            directories: directories,
            rules: rules
        )
        let digests = Dictionary(uniqueKeysWithValues: rules.map {
            ($0.id.uuidString, Data(SHA256.hash(data: $0.replacementData)))
        })
        let payload = Payload(project: project, replacementDigests: digests)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let plaintext = try encoder.encode(payload)

        var keyData = Data(count: 32)
        let randomStatus = keyData.withUnsafeMutableBytes { buffer in
            SecRandomCopyBytes(kSecRandomDefault, 32, buffer.baseAddress!)
        }
        guard randomStatus == errSecSuccess else { throw WriterError.keyGenerationFailed }

        let fingerprint = Data(SHA256.hash(data: keyData))
        let aad = payloadAAD(
            packageID: packageID,
            isPasswordProtected: false,
            keyAADVersion: nil,
            kdfSalt: nil,
            kdfIterations: nil,
            wrappedContentKey: nil,
            publicContentKey: keyData,
            keyFingerprint: fingerprint
        )
        let sealed = try AES.GCM.seal(
            plaintext,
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
            keyFingerprint: fingerprint,
            encryptedPayload: combined
        )
        let body = try encoder.encode(envelope)
        var package = magic
        package.append(body)
        try verifyGeneratedPackage(package)
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try package.write(to: outputURL, options: .atomic)
    }

    /// Reads and verifies a .5013 file, including every replacement digest.
    static func inspect(_ packageURL: URL) throws -> (name: String, rules: Int, directories: Int) {
        let data = try Data(contentsOf: packageURL, options: .mappedIfSafe)
        guard data.count > magic.count, data.prefix(magic.count) == magic else {
            throw WriterError.invalidPackage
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
            throw WriterError.invalidPackage
        }
        let aad = payloadAAD(
            packageID: envelope.packageID,
            isPasswordProtected: envelope.isPasswordProtected,
            keyAADVersion: envelope.keyAADVersion,
            kdfSalt: envelope.kdfSalt,
            kdfIterations: envelope.kdfIterations,
            wrappedContentKey: envelope.wrappedContentKey,
            publicContentKey: envelope.publicContentKey,
            keyFingerprint: envelope.keyFingerprint
        )
        let sealedBox = try AES.GCM.SealedBox(combined: envelope.encryptedPayload)
        let plaintext = try AES.GCM.open(
            sealedBox,
            using: SymmetricKey(data: key),
            authenticating: aad
        )
        let payload = try PropertyListDecoder().decode(Payload.self, from: plaintext)
        guard payload.project.id == envelope.packageID,
              payload.project.isPrivate == false,
              payload.project.bundleIdentifiers.contains("com.mobile.legends"),
              payload.replacementDigests.count == payload.project.rules.count else {
            throw WriterError.invalidPackage
        }
        for rule in payload.project.rules {
            guard payload.replacementDigests[rule.id.uuidString]
                    == Data(SHA256.hash(data: rule.replacementData)) else {
                throw WriterError.digestMismatch(rule.relativePath)
            }
        }
        return (payload.project.name, payload.project.rules.count, payload.project.directories.count)
    }

    private static func verifyGeneratedPackage(_ data: Data) throws {
        let temporary = FileManager.default.temporaryDirectory
            .appendingPathComponent("REIN-5013-\(UUID().uuidString).5013")
        defer { try? FileManager.default.removeItem(at: temporary) }
        try data.write(to: temporary, options: .atomic)
        _ = try inspect(temporary)
    }

    /// The 5013 v4 codec joins these 11 fields with "|" before AES-GCM.
    /// Missing optional values are represented by "-" (not empty strings).
    private static func payloadAAD(
        packageID: UUID,
        isPasswordProtected: Bool,
        keyAADVersion: Int?,
        kdfSalt: Data?,
        kdfIterations: Int?,
        wrappedContentKey: Data?,
        publicContentKey: Data?,
        keyFingerprint: Data
    ) -> Data {
        let schemaField: String = String(schemaVersion)
        let passwordField: String = isPasswordProtected ? "1" : "0"
        let keyVersionField: String = keyAADVersion.map { String($0) } ?? "-"
        let saltField: String = kdfSalt.map { $0.base64EncodedString() } ?? "-"
        let iterationsField: String = kdfIterations.map { String($0) } ?? "-"
        let wrappedKeyField: String = wrappedContentKey.map { $0.base64EncodedString() } ?? "-"
        let publicKeyField: String = publicContentKey.map { $0.base64EncodedString() } ?? "-"
        let fingerprintField: String = keyFingerprint.base64EncodedString()

        let fields: [String] = [
            "5013PATCH",
            schemaField,
            "payload",
            packageID.uuidString,
            passwordField,
            keyVersionField,
            saltField,
            iterationsField,
            wrappedKeyField,
            publicKeyField,
            fingerprintField
        ]
        let aadString = fields.joined(separator: "|")
        return Data(aadString.utf8)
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
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard !raw.isEmpty, raw.utf8.count <= 4096,
              !raw.hasPrefix("/"), !raw.contains("\\"),
              !raw.contains("//"),
              !raw.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
            throw WriterError.invalidTargetPath
        }
        var canonical = parts.map(String.init)

        // Keep the same MLBB path contract as the 3105 writer:
        // lowercase assets and ios, with BNK files under Audio/ios.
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
        case duplicateTarget(path: String, firstSource: String, secondSource: String)
        case keyGenerationFailed
        case encryptionFailed
        case invalidPackage
        case digestMismatch(String)

        var errorDescription: String? {
            switch self {
            case .invalidInput:
                return "Check the patch name, bundle ID, source folder, and replacement files."
            case .invalidTargetPath:
                return "The .5013 target path is unsafe or invalid."
            case .duplicateTarget(let path, let first, let second):
                return "Conflicting files target the same .5013 path: \(path)\nFirst: \(first)\nSecond: \(second)"
            case .keyGenerationFailed:
                return "Could not generate the .5013 package encryption key."
            case .encryptionFailed:
                return "Could not encrypt or self-verify the .5013 payload."
            case .invalidPackage:
                return "The .5013 package envelope or decrypted payload is invalid."
            case .digestMismatch(let path):
                return "The .5013 replacement SHA-256 check failed: \(path)"
            }
        }
    }
}
