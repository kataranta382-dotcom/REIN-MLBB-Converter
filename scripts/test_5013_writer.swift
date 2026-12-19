import Foundation

@main
struct REIN5013WriterSmokeTest {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("REIN5013Smoke-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let sourceRoot = root.appendingPathComponent("source", isDirectory: true)
        let first = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/Assets/Art/Android/hero.unity3d"
        )
        let second = sourceRoot.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d"
        )
        for file in [first, second] {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data("same-5013-bundle".utf8).write(to: file)
        }

        let output = root.appendingPathComponent("identical-duplicates.5013")
        try REIN5013PatchWriter.create(
            name: "5013 identical duplicate regression",
            bundleID: "com.mobile.legends",
            files: [first, second],
            outputURL: output,
            sourceRoot: sourceRoot
        )
        let result = try REIN5013PatchWriter.inspect(output)
        guard result.rules == 1 else {
            throw SmokeTestError.identicalDuplicateWasNotCollapsed
        }

        // A collision with different bytes must fail and identify the sources.
        try Data("different-5013-bundle".utf8).write(to: second)
        do {
            try REIN5013PatchWriter.create(
                name: "5013 conflicting duplicate regression",
                bundleID: "com.mobile.legends",
                files: [first, second],
                outputURL: root.appendingPathComponent("conflicting-duplicates.5013"),
                sourceRoot: sourceRoot
            )
            throw SmokeTestError.conflictingDuplicateWasAccepted
        } catch let error as REIN5013PatchWriter.WriterError {
            guard let message = error.errorDescription,
                  message.contains("Conflicting files target the same .5013 path"),
                  message.contains("hero.unity3d") else {
                throw error
            }
        }

        print("5013 WRITER DUPLICATE REGRESSION TEST PASSED")
        print("Identical canonical duplicate collapse: PASSED")
        print("Conflicting canonical duplicate diagnostics: PASSED")
    }

    enum SmokeTestError: Error {
        case identicalDuplicateWasNotCollapsed
        case conflictingDuplicateWasAccepted
    }
}
