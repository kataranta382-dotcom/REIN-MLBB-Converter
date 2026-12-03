import CryptoKit
import Foundation
import Security

/// Writes unprotected schema-v3 .3105 packages compatible with the public
/// YangJiiii/3105 PatchPackageCodec envelope. No password or private-patch mode.
enum REIN3105PatchWriter {
    private static let magic = Data("3105PATCH\0".utf8)
    private static let schemaVersion = 3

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

    /// Each input is mapped to targetFolder/input.lastPathComponent.
    static func create(
        name: String,
        bundleID: String,
        targetFolder: String,
        files: [URL],
        outputURL: URL
    ) throws {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBundle = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanFolder = targetFolder.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanName.isEmpty, cleanName.utf8.count <= 120,
              isValidBundleID(cleanBundle),
              !files.isEmpty else {
            throw WriterError.invalidInput
        }

        let folder = try canonicalPath(cleanFolder)
        var seen = Set<String>()
        var rules: [Rule] = []

        for source in files {
            let filename = source.lastPathComponent
            guard !filename.isEmpty, filename.utf8.count <= 255,
                  !filename.contains("/"), !filename.contains("\\"),
                  !filename.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
                throw WriterError.invalidInput
            }
            let relative = try canonicalPath(folder + "/" + filename)
            guard seen.insert(relative).inserted else { throw WriterError.duplicateTarget }
            let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw WriterError.invalidInput
            }
            rules.append(Rule(
                id: UUID(),
                bundleID: cleanBundle,
                relativePath: relative,
                replacementFilename: filename,
                replacementData: try Data(contentsOf: source, options: .mappedIfSafe)
            ))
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
            directories: [],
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

        let aad = Data("3105PATCH/v3/payload/\(packageID.uuidString)".utf8)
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
        try package.write(to: outputURL, options: .atomic)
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
