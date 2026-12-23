import Foundation

/// Test double for the legacy Unity-aware implementation.
/// The production app supplies the real PythonConverter in ios/Sources.
final class PythonConverter {
    static let shared = PythonConverter()

    func detectSkinPackagePlatform(
        in archive: URL,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        completion(.success("ios"))
    }

    func replaceSkinPackage(
        baseZIP: URL,
        replacementZIP: URL,
        outputZIP: URL,
        includeArt: Bool,
        includeUI: Bool,
        includeAudio: Bool,
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        completion(.success([
            "ok": true,
            "output": outputZIP.path,
            "art": includeArt,
            "ui": includeUI,
            "audio": includeAudio
        ]))
    }
}

@main
struct REINSkinReplacementEngineTests {
    static func main() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("rein-skin-engine-tests-\(UUID().uuidString)")
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: root) }

        let base = root.appendingPathComponent("base.zip")
        let donor = root.appendingPathComponent("donor.zip")
        try Data([0x50, 0x4B, 0x03, 0x04]).write(to: base)
        try Data([0x50, 0x4B, 0x05, 0x06]).write(to: donor)

        let engine = REINSkinReplacementEngine.shared

        var platformWasDetected = false
        engine.detectPlatform(of: base) { result in
            if case .success("ios") = result {
                platformWasDetected = true
            }
        }
        precondition(platformWasDetected, "Valid ZIP platform detection did not delegate.")

        let output = root.appendingPathComponent("Output/result.zip")
        var replacementWasDelegated = false
        engine.replace(base: base, donor: donor, output: output) { result in
            if case .success(let report) = result,
               report["ok"] as? Bool == true,
               report["art"] as? Bool == true,
               report["ui"] as? Bool == true,
               report["audio"] as? Bool == true {
                replacementWasDelegated = true
            }
        }
        precondition(replacementWasDelegated, "Valid replacement did not delegate to the Unity-aware core.")
        precondition(
            fileManager.fileExists(atPath: output.deletingLastPathComponent().path),
            "The output directory was not created."
        )

        let invalid = root.appendingPathComponent("invalid.zip")
        try Data("not a ZIP".utf8).write(to: invalid)
        var invalidSignatureRejected = false
        engine.detectPlatform(of: invalid) { result in
            if case .failure = result {
                invalidSignatureRejected = true
            }
        }
        precondition(invalidSignatureRejected, "Invalid ZIP signature was accepted.")

        var sameArchiveRejected = false
        engine.replace(base: base, donor: base, output: root.appendingPathComponent("same.zip")) { result in
            if case .failure = result {
                sameArchiveRejected = true
            }
        }
        precondition(sameArchiveRejected, "Identical base and donor archives were accepted.")

        var emptySelectionRejected = false
        engine.replace(
            base: base,
            donor: donor,
            output: root.appendingPathComponent("empty-selection.zip"),
            includeArt: false,
            includeUI: false,
            includeAudio: false
        ) { result in
            if case .failure = result {
                emptySelectionRejected = true
            }
        }
        precondition(emptySelectionRejected, "Replacement with no asset group was accepted.")

        print("PASS: ZIP validation, platform delegation, replacement delegation, output workspace, invalid signature, duplicate input, and empty asset selection.")
    }
}
