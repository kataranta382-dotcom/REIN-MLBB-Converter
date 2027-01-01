import Foundation

@main
struct REIN3105WorkspaceExporterSmokeTest {
    static func main() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("REIN-3105-workspace-test-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: root) }

        let converted = root.appendingPathComponent("converted", isDirectory: true)
        let art = converted.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d"
        )
        let audio = converted.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/Banks/voice.bnk"
        )
        try fileManager.createDirectory(at: art.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: audio.deletingLastPathComponent(), withIntermediateDirectories: true)
        let artBytes = Data("unity asset bytes".utf8)
        let audioBytes = Data("wwise bank bytes".utf8)
        try artBytes.write(to: art)
        try audioBytes.write(to: audio)

        let first = try REIN3105WorkspaceExporter.export(
            from: converted,
            named: "Test Skin/Unsafe",
            documentsDirectory: root
        )
        guard first.lastPathComponent == "Test Skin_Unsafe",
              !fileManager.fileExists(atPath: converted.path) else {
            throw TestError.workspaceMoveFailed
        }
        let exportedArt = first.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Art/ios/hero.unity3d"
        )
        let exportedAudio = first.appendingPathComponent(
            "com.mobile.legends/Documents/dragon2017/assets/Audio/ios/Banks/voice.bnk"
        )
        guard try Data(contentsOf: exportedArt) == artBytes,
              try Data(contentsOf: exportedAudio) == audioBytes else {
            throw TestError.workspaceContentsChanged
        }

        let secondSource = root.appendingPathComponent("second", isDirectory: true)
        let secondFile = secondSource.appendingPathComponent("hero.unity3d")
        try fileManager.createDirectory(at: secondSource, withIntermediateDirectories: true)
        try Data("second".utf8).write(to: secondFile)
        let second = try REIN3105WorkspaceExporter.export(
            from: secondSource,
            named: "Test Skin_Unsafe",
            documentsDirectory: root
        )
        guard second.lastPathComponent == "Test Skin_Unsafe (2)" else {
            throw TestError.workspaceCollisionWasOverwritten
        }

        let empty = root.appendingPathComponent("empty", isDirectory: true)
        try fileManager.createDirectory(at: empty, withIntermediateDirectories: true)
        do {
            _ = try REIN3105WorkspaceExporter.export(
                from: empty,
                named: "Empty",
                documentsDirectory: root
            )
            throw TestError.emptyWorkspaceWasAccepted
        } catch REIN3105WorkspaceExporter.ExportError.emptyWorkspace {
            // Expected: never publish an empty workspace.
        }

        print("3105 WORKSPACE EXPORTER TESTS PASSED")
    }

    enum TestError: Error {
        case workspaceMoveFailed
        case workspaceContentsChanged
        case workspaceCollisionWasOverwritten
        case emptyWorkspaceWasAccepted
    }
}
