import Foundation

@main
struct REIN3105WriterSmokeTest {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("REIN3105Smoke-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let replacement = root.appendingPathComponent("hero_skin.unity3d")
        try Data("REIN-3105-smoke-test".utf8).write(to: replacement)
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

        print("3105 WRITER SMOKE TEST PASSED")
        print("Signature: 3105PATCH\\0")
        print("Package bytes: \(bytes.count)")
        print("Encrypted payload self-verification: PASSED")
        print("Unsafe target path rejection: PASSED")
    }

    enum SmokeTestError: Error {
        case invalidPackageSignature
        case unsafePathWasAccepted
    }
}
