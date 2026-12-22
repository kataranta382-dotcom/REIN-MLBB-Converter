import Foundation

/// Swift-facing replacement coordinator.
///
/// Swift owns input validation and the app-facing API. Unity AssetBundle
/// retargeting remains in the existing, tested skin_replacement_bridge until
/// a native UnityFS reader/writer is available; this avoids pretending that
/// copying opaque .unity3d payloads is a safe replacement.
final class REINSkinReplacementEngine {
    static let shared = REINSkinReplacementEngine()

    private init() {}

    func detectPlatform(
        of archive: URL,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        do {
            try validateZIP(archive)
        } catch {
            completion(.failure(error))
            return
        }
        PythonConverter.shared.detectSkinPackagePlatform(in: archive, completion: completion)
    }

    func replace(
        base: URL,
        donor: URL,
        output: URL,
        includeArt: Bool = true,
        includeUI: Bool = true,
        includeAudio: Bool = true,
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        do {
            try validateZIP(base)
            try validateZIP(donor)
            guard base.standardizedFileURL != donor.standardizedFileURL else {
                throw ReplacementError.sameArchive
            }
            guard includeArt || includeUI || includeAudio else {
                throw ReplacementError.noAssetGroups
            }
            try FileManager.default.createDirectory(
                at: output.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        } catch {
            completion(.failure(error))
            return
        }

        PythonConverter.shared.replaceSkinPackage(
            baseZIP: base,
            replacementZIP: donor,
            outputZIP: output,
            includeArt: includeArt,
            includeUI: includeUI,
            includeAudio: includeAudio,
            completion: completion
        )
    }

    private func validateZIP(_ url: URL) throws {
        guard url.pathExtension.lowercased() == "zip",
              FileManager.default.fileExists(atPath: url.path) else {
            throw ReplacementError.invalidArchive(url.lastPathComponent)
        }

        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true,
              let size = values.fileSize,
              size >= 4,
              size <= 1024 * 1024 * 1024 else {
            throw ReplacementError.unsafeArchive(url.lastPathComponent)
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let signature = try handle.read(upToCount: 4) ?? Data()
        guard signature.count == 4,
              signature[signature.startIndex] == 0x50,
              signature[signature.index(after: signature.startIndex)] == 0x4B else {
            throw ReplacementError.invalidArchive(url.lastPathComponent)
        }
    }

    private enum ReplacementError: LocalizedError {
        case invalidArchive(String)
        case unsafeArchive(String)
        case sameArchive
        case noAssetGroups

        var errorDescription: String? {
            switch self {
            case .invalidArchive(let name):
                return "Hindi valid na ZIP archive: \(name)."
            case .unsafeArchive(let name):
                return "Hindi ligtas buksan ang ZIP: \(name)."
            case .sameArchive:
                return "Pumili ng magkaibang target at donor ZIP."
            case .noAssetGroups:
                return "Walang napiling Art, UI, o Audio asset group."
            }
        }
    }
}
