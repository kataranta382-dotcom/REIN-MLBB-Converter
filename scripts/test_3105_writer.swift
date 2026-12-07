import CryptoKit
import Foundation

@main
struct REIN3105WriterSmokeTest {
    private struct TestEnvelope: Decodable {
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

    private struct TestPayload: Decodable {
        let project: TestProject
        let replacementDigests: [String: Data]
    }

    private struct TestProject: Decodable {
        let id: UUID
        let name: String
        let author: String
        let isPrivate: Bool
        let bundleIdentifiers: [String]
        let appGroupIdentifiers: [String]
        let systemAppGroupIdentifiers: [String]
        let settings: [String]
        let directories: [TestDirectory]
        let rules: [TestRule]
    }

    private struct TestDirectory: Decodable {
        let id: UUID
        let containerKind: String
        let bundleID: String
        let relativePath: String
    }

    private struct TestRule: Decodable {
        let id: UUID
        let operation: String
        let containerKind: String
        let bundleID: String
        let relativePath: String
        let replacementFilename: String
        let replacementData: Data
    }

    static func main() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("REIN3105Smoke-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let sourceBytes = Data("REIN-3105-smoke-test".utf8)
        let audioBytes = Data([0x52, 0x45, 0x49, 0x4E, 0x2D, 0x42, 0x4E, 0x4B, 0x00, 0xFF])
        let sourceRoot = root.appendingPathComponent("source", isDirectory: true)
        let artFolder = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/Assets/Art/ios",
            isDirectory: true
        )
        let audioFolder = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/Assets/Audio/ios",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: artFolder, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: audioFolder, withIntermediateDirectories: true)
        let replacement = artFolder.appendingPathComponent("hero_skin.unity3d")
        let audio = audioFolder.appendingPathComponent("hero_voice.bnk")
        try sourceBytes.write(to: replacement)
        try audioBytes.write(to: audio)
        let output = root.appendingPathComponent("smoke-test.3105")

        try REIN3105PatchWriter.create(
            name: "REIN smoke test",
            bundleID: "com.example.mlbb",
            targetFolder: "",
            files: [replacement, audio],
            outputURL: output,
            sourceRoot: sourceRoot
        )

        let bytes = try Data(contentsOf: output)
        let signature = Data("3105PATCH\0".utf8)
        guard bytes.count > signature.count,
              bytes.prefix(signature.count) == signature else {
            throw SmokeTestError.invalidPackageSignature
        }

        let envelope = try PropertyListDecoder().decode(
            TestEnvelope.self,
            from: Data(bytes.dropFirst(signature.count))
        )
        guard envelope.schemaVersion == 9,
              envelope.isPasswordProtected == false,
              envelope.keyAADVersion == nil,
              envelope.kdfSalt == nil,
              envelope.kdfIterations == nil,
              envelope.wrappedContentKey == nil,
              let contentKey = envelope.publicContentKey,
              contentKey.count == 32,
              Data(SHA256.hash(data: contentKey)) == envelope.keyFingerprint else {
            throw SmokeTestError.invalidUnprotectedEnvelope
        }

        let aad = Data("3105PATCH/v9/payload/\(envelope.packageID.uuidString)".utf8)
        let sealed = try AES.GCM.SealedBox(combined: envelope.encryptedPayload)
        let plaintext = try AES.GCM.open(
            sealed,
            using: SymmetricKey(data: contentKey),
            authenticating: aad
        )
        let payload = try PropertyListDecoder().decode(TestPayload.self, from: plaintext)
        guard payload.project.id == envelope.packageID,
              payload.project.name == "REIN smoke test",
              payload.project.author == "REIN",
              payload.project.isPrivate == false,
              payload.project.bundleIdentifiers == ["com.example.mlbb"],
              payload.project.appGroupIdentifiers.isEmpty,
              payload.project.systemAppGroupIdentifiers.isEmpty,
              payload.project.settings.isEmpty,
              payload.project.directories.count == 7,
              payload.project.rules.count == 2 else {
            throw SmokeTestError.invalidProjectPayload
        }

        let rules = Dictionary(uniqueKeysWithValues: payload.project.rules.map { ($0.relativePath, $0) })
        guard let rule = rules["Documents/dragon2017/assets/Art/ios/hero_skin.unity3d"],
              let audioRule = rules["Documents/dragon2017/assets/Audio/ios/hero_voice.bnk"],
              rule.operation == "replace",
              rule.containerKind == "application",
              rule.bundleID == "com.example.mlbb",
              rule.replacementFilename == "hero_skin.unity3d",
              rule.replacementData == sourceBytes,
              audioRule.operation == "replace",
              audioRule.containerKind == "application",
              audioRule.bundleID == "com.example.mlbb",
              audioRule.replacementFilename == "hero_voice.bnk",
              audioRule.replacementData == audioBytes,
              payload.replacementDigests[rule.id.uuidString] == Data(SHA256.hash(data: sourceBytes)),
              payload.replacementDigests[audioRule.id.uuidString] == Data(SHA256.hash(data: audioBytes)) else {
            throw SmokeTestError.invalidReplacementRule
        }

        do {
            try REIN3105PatchWriter.create(
                name: "Invalid path test",
                bundleID: "com.example.mlbb",
                targetFolder: "../outside",
                files: [replacement],
                outputURL: root.appendingPathComponent("invalid.3105")
            )
            throw SmokeTestError.unsafePathWasAccepted
        } catch is REIN3105PatchWriter.WriterError {
            // Expected: traversal paths must be rejected.
        }

        print("3105 WRITER CROSS-STRUCTURE SMOKE TEST PASSED")
        print("Signature and schema-v9 envelope: PASSED")
        print("No-password key metadata: PASSED")
        print("AES-GCM payload decryption: PASSED")
        print("Project, lowercase assets Art/Audio/ios paths, byte-for-byte BNK payload, filenames and digests: PASSED")
        print("Unsafe target path rejection: PASSED")
        print("Package bytes: \(bytes.count)")
    }

    enum SmokeTestError: Error {
        case invalidPackageSignature
        case invalidUnprotectedEnvelope
        case invalidProjectPayload
        case invalidReplacementRule
        case unsafePathWasAccepted
    }
}
