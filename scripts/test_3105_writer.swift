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
        let replacement = root.appendingPathComponent("hero_skin.unity3d")
        try sourceBytes.write(to: replacement)
        let output = root.appendingPathComponent("smoke-test.3105")

        try REIN3105PatchWriter.create(
            name: "REIN smoke test",
            bundleID: "com.example.mlbb",
            targetFolder: "Documents/3105-test",
            files: [replacement],
            outputURL: output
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
              payload.project.directories.count == 2,
              payload.project.rules.count == 1 else {
            throw SmokeTestError.invalidProjectPayload
        }

        let rule = payload.project.rules[0]
        guard rule.operation == "replace",
              rule.containerKind == "application",
              rule.bundleID == "com.example.mlbb",
              rule.relativePath == "Documents/3105-test/hero_skin.unity3d",
              rule.replacementFilename == "hero_skin.unity3d",
              rule.replacementData == sourceBytes,
              payload.replacementDigests[rule.id.uuidString] == Data(SHA256.hash(data: sourceBytes)) else {
            throw SmokeTestError.invalidReplacementRule
        }

        // A converted MLBB tree must keep the agreed lowercase path
        // when the 3105 writer creates replacement rules.
        let sourceRoot = root.appendingPathComponent("converted", isDirectory: true)
        let audioBytes = Data([0x42, 0x4E, 0x4B, 0x00, 0x01, 0xFE])
        let documentBytes = Data("Document-unity3d-smoke".utf8)
        let audioFile = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/voice.bnk"
        )
        let documentFile = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
        )
        try FileManager.default.createDirectory(
            at: audioFile.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: documentFile.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try audioBytes.write(to: audioFile)
        try documentBytes.write(to: documentFile)
        let gameOutput = root.appendingPathComponent("lowercase-game-paths.3105")
        try REIN3105PatchWriter.create(
            name: "Lowercase game path test",
            bundleID: "com.mobile.legends",
            targetFolder: "",
            files: [audioFile, documentFile],
            outputURL: gameOutput,
            sourceRoot: sourceRoot
        )
        let gamePackage = try Data(contentsOf: gameOutput)
        guard gamePackage.prefix(signature.count) == signature else {
            throw SmokeTestError.invalidPackageSignature
        }
        let gameEnvelope = try PropertyListDecoder().decode(
            TestEnvelope.self,
            from: Data(gamePackage.dropFirst(signature.count))
        )
        guard let gameKey = gameEnvelope.publicContentKey else {
            throw SmokeTestError.invalidUnprotectedEnvelope
        }
        let gameAAD = Data("3105PATCH/v9/payload/\\(gameEnvelope.packageID.uuidString)".utf8)
        let gameSealed = try AES.GCM.SealedBox(combined: gameEnvelope.encryptedPayload)
        let gamePlaintext = try AES.GCM.open(
            gameSealed,
            using: SymmetricKey(data: gameKey),
            authenticating: gameAAD
        )
        let gamePayload = try PropertyListDecoder().decode(TestPayload.self, from: gamePlaintext)
        let gameRules = Dictionary(uniqueKeysWithValues: gamePayload.project.rules.map {
            ($0.relativePath, $0.replacementData)
        })
        let expectedAudio = "Documents/dragon2017/assets/Audio/ios/voice.bnk"
        let expectedDocument = "Documents/dragon2017/assets/Document/ios/Document.unity3d"
        guard Set(gameRules.keys) == Set([expectedAudio, expectedDocument]),
              gameRules[expectedAudio] == audioBytes,
              gameRules[expectedDocument] == documentBytes else {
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
        print("Project, directory entries, replacement rule, path, filename and digest: PASSED")
        print("Unsafe target path rejection: PASSED")
        print("Lowercase assets/ios paths and unchanged BNK payload in .3105: PASSED")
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
