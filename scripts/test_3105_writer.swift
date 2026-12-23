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

        // Canonical MLBB asset paths: lowercase assets, all categories use
        // lowercase ios, Audio is Audio/ios, and the Document bundle filename
        // is always Document.unity3d.
        let sourceRoot = root.appendingPathComponent("path-source", isDirectory: true)
        let pathCases: [(String, String, Data)] = [
            ("com.mobile.legends/Documents/dragon2017/Assets/Art/android/hero.unity3d", "Documents/dragon2017/assets/Art/ios/hero.unity3d", Data("art".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/UI/android/interface.unity3d", "Documents/dragon2017/assets/UI/ios/interface.unity3d", Data("ui".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Audio/Android/voice.bnk", "Documents/dragon2017/assets/Audio/ios/voice.bnk", Data("audio".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Audio/iOS/SFX/voice_extra.bnk", "Documents/dragon2017/assets/Audio/ios/SFX/voice_extra.bnk", Data("audio ios case".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Audio-ios-BNK/Banks/legacy.bnk", "Documents/dragon2017/assets/Audio/ios/Banks/legacy.bnk", Data("legacy audio".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Document/Android/Document.unity3d", "Documents/dragon2017/assets/Document/ios/Document.unity3d", Data("document".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Document/Android/SourceDocument.unity3d", "Documents/dragon2017/assets/Document/ios/SourceDocument.unity3d", Data("source-document".utf8)),
            ("com.mobile.legends/Documents/dragon2017/Assets/Document/Android/BattleConfig.unity3d", "Documents/dragon2017/assets/Document/ios/BattleConfig.unity3d", Data("battle-config".utf8))
        ]
        var pathFiles: [URL] = []
        for (sourcePath, _, payloadBytes) in pathCases {
            let file = sourceRoot.appendingPathComponent(sourcePath)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try payloadBytes.write(to: file)
            pathFiles.append(file)
        }
        let pathOutput = root.appendingPathComponent("canonical-paths.3105")
        try REIN3105PatchWriter.create(
            name: "Canonical MLBB paths",
            bundleID: "com.mobile.legends",
            targetFolder: "",
            files: pathFiles,
            outputURL: pathOutput,
            sourceRoot: sourceRoot
        )
        let pathBytes = try Data(contentsOf: pathOutput)
        let pathEnvelope = try PropertyListDecoder().decode(
            TestEnvelope.self,
            from: Data(pathBytes.dropFirst(signature.count))
        )
        let pathPlaintext = try AES.GCM.open(
            try AES.GCM.SealedBox(combined: pathEnvelope.encryptedPayload),
            using: SymmetricKey(data: pathEnvelope.publicContentKey!),
            authenticating: Data("3105PATCH/v9/payload/\(pathEnvelope.packageID.uuidString)".utf8)
        )
        let pathPayload = try PropertyListDecoder().decode(TestPayload.self, from: pathPlaintext)
        let actualPaths = Set(pathPayload.project.rules.map(\.relativePath))
        let expectedPaths = Set(pathCases.map { $0.1 })
        guard actualPaths == expectedPaths else {
            throw SmokeTestError.invalidCanonicalPaths
        }
        let documentRule = pathPayload.project.rules.first {
            $0.relativePath == "Documents/dragon2017/assets/Document/ios/Document.unity3d"
        }
        guard documentRule?.replacementFilename == "Document.unity3d" else {
            throw SmokeTestError.invalidCanonicalPaths
        }

        // Canonical aliases with the exact Document.unity3d basename are one patch
        // rule; separate Document companions must keep their own filenames.
        let duplicateRoot = root.appendingPathComponent("duplicate-source", isDirectory: true)
        let duplicatePaths = [
            "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/Document.unity3d",
            "Documents/dragon2017/assets/document/iOS/Document.unity3d"
        ]
        var duplicateFiles: [URL] = []
        for relative in duplicatePaths {
            let file = duplicateRoot.appendingPathComponent(relative)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data("same-document-payload".utf8).write(to: file)
            duplicateFiles.append(file)
        }
        let duplicateOutput = root.appendingPathComponent("identical-duplicates.3105")
        try REIN3105PatchWriter.create(
            name: "Identical duplicate regression",
            bundleID: "com.mobile.legends",
            targetFolder: "",
            files: duplicateFiles,
            outputURL: duplicateOutput,
            sourceRoot: duplicateRoot
        )
        let duplicateBytes = try Data(contentsOf: duplicateOutput)
        let duplicateEnvelope = try PropertyListDecoder().decode(
            TestEnvelope.self,
            from: Data(duplicateBytes.dropFirst(signature.count))
        )
        let duplicatePlaintext = try AES.GCM.open(
            try AES.GCM.SealedBox(combined: duplicateEnvelope.encryptedPayload),
            using: SymmetricKey(data: duplicateEnvelope.publicContentKey!),
            authenticating: Data("3105PATCH/v9/payload/\(duplicateEnvelope.packageID.uuidString)".utf8)
        )
        let duplicatePayload = try PropertyListDecoder().decode(TestPayload.self, from: duplicatePlaintext)
        guard duplicatePayload.project.rules.count == 1,
              duplicatePayload.project.rules[0].relativePath
                == "Documents/dragon2017/assets/Document/ios/Document.unity3d" else {
            throw SmokeTestError.identicalDuplicateWasNotCollapsed
        }

        // Different bytes targeting the same canonical path must fail with both
        // source paths in the diagnostic instead of silently choosing a file.
        let conflictingFile = duplicateFiles[1]
        try Data("different-document-payload".utf8).write(to: conflictingFile)
        do {
            try REIN3105PatchWriter.create(
                name: "Conflicting duplicate regression",
                bundleID: "com.mobile.legends",
                targetFolder: "",
                files: duplicateFiles,
                outputURL: root.appendingPathComponent("conflicting-duplicates.3105"),
                sourceRoot: duplicateRoot
            )
            throw SmokeTestError.conflictingDuplicateWasAccepted
        } catch let error as REIN3105PatchWriter.WriterError {
            guard let message = error.errorDescription,
                  message.contains("Conflicting files target the same .3105 path"),
                  message.contains("duplicate-source/com.mobile.legends/"),
                  message.contains("duplicate-source/Documents/") else {
                throw error
            }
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
        print("Identical canonical duplicate collapse: PASSED")
        print("Conflicting canonical duplicate diagnostics: PASSED")
        print("Unsafe target path rejection: PASSED")
        print("Canonical lowercase assets and ios paths, including Audio/ios BNK payloads and Document.unity3d: PASSED")
        print("Package bytes: \(bytes.count)")
    }

    enum SmokeTestError: Error {
        case invalidPackageSignature
        case invalidUnprotectedEnvelope
        case invalidProjectPayload
        case invalidReplacementRule
        case unsafePathWasAccepted
        case invalidCanonicalPaths
        case identicalDuplicateWasNotCollapsed
        case conflictingDuplicateWasAccepted
    }
}
