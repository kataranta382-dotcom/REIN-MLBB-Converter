import Foundation
import PythonKit
import Darwin

/// Runs the recovered Python conversion engine using the CPython runtime
/// extracted locally from the owner's original IPA.
///
/// The runtime is intentionally not committed to the public repository.
final class PythonConverter {
    static let shared = PythonConverter()

    struct ConversionOutput {
        let zipURL: URL?
        let folderURL: URL?
    }

    enum ConverterError: LocalizedError {
        case runtimeMissing(String)
        case shaderMissing(String)
        case invalidResponse
        case conversionFailed(String)

        var errorDescription: String? {
            switch self {
            case .runtimeMissing(let detail):
                return "REIN Python runtime is not installed. \(detail)"
            case .shaderMissing(let path):
                return "Missing shader reference: \(path). Run scripts/prepare_runtime.sh using your original IPA."
            case .invalidResponse:
                return "The Python converter returned an unreadable response. Check conversion_diagnostics.log."
            case .conversionFailed(let message):
                return message
            }
        }
    }

    private let queue = DispatchQueue(label: "com.rein.mlbbconverter.python", qos: .userInitiated)
    private var pythonStarted = false

    private init() {}

    func convert(
        input: URL,
        outputDirectory: URL,
        createZIP: Bool,
        keepOutputFolder: Bool,
        completion: @escaping (Result<ConversionOutput, Error>) -> Void
    ) {
        queue.async {
            do {
                let output = try self.performConversion(
                    input: input,
                    outputDirectory: outputDirectory,
                    createZIP: createZIP,
                    keepOutputFolder: keepOutputFolder
                )
                DispatchQueue.main.async { completion(.success(output)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func performConversion(
        input: URL,
        outputDirectory: URL,
        createZIP: Bool,
        keepOutputFolder: Bool
    ) throws -> ConversionOutput {
        let runtime = Bundle.main.resourceURL!.appendingPathComponent("REINRuntime", isDirectory: true)
        let pythonRoot = runtime.appendingPathComponent("python", isDirectory: true)
        let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
        let packagesRoot = runtime.appendingPathComponent("app_packages", isDirectory: true)
        let pythonLibrary = Bundle.main.privateFrameworksURL!
            .appendingPathComponent("Python.framework/Python")

        guard FileManager.default.fileExists(atPath: pythonLibrary.path),
              FileManager.default.fileExists(atPath: pythonRoot.appendingPathComponent("lib/python3.14").path),
              FileManager.default.fileExists(atPath: appRoot.appendingPathComponent("converter_bridge.py").path),
              FileManager.default.fileExists(atPath: packagesRoot.appendingPathComponent("UnityPy").path) else {
            throw ConverterError.runtimeMissing("The local Python 3.14 runtime, UnityPy packages, and converter scripts are required.")
        }

        let shaderFile = appRoot.appendingPathComponent("ios_shaders/ShaderVariants.unity3d")
        guard FileManager.default.fileExists(atPath: shaderFile.path) else {
            throw ConverterError.shaderMissing(shaderFile.path)
        }

        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let shaderFolder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REIN Converter iOS/Shaders", isDirectory: true)
        try FileManager.default.createDirectory(at: shaderFolder, withIntermediateDirectories: true)

        // PythonKit reads these before its first Python import. The Python 3.14
        // iOS framework and packages come from the owner's supplied IPA.
        setenv("PYTHON_VERSION", "3.14", 1)
        setenv("PYTHON_LIBRARY", pythonLibrary.path, 1)
        setenv("PYTHONHOME", pythonRoot.path, 1)
        setenv("PYTHONPATH", "\(packagesRoot.path):\(appRoot.path)", 1)
        setenv("PYTHON_LOADER_LOGGING", "TRUE", 0)

        if !pythonStarted {
            let sys = Python.import("sys")
            sys.path.insert(0, appRoot.path)
            sys.path.insert(0, packagesRoot.path)
            pythonStarted = true
        }

        // The recovered Python engine currently uses its own fixed conversion defaults.
        let bridge = Python.import("converter_bridge")
        let response = try bridge.run_conversion.throwing.dynamicallyCall(
            withArguments: [
                input.path,
                shaderFile.path,
                outputDirectory.path,
                input.lastPathComponent,
                createZIP,
                keepOutputFolder
            ]
        )
        let responseText: String = response.description
        guard let data = responseText.data(using: String.Encoding.utf8),
              let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let ok = object["ok"] as? Bool else {
            throw ConverterError.invalidResponse
        }
        guard ok else {
            let message = object["error"] as? String ?? "Unknown Python conversion error."
            throw ConverterError.conversionFailed(message)
        }
        let outputPath = object["output"] as? String
        let folderPath = object["outputFolder"] as? String
        let zipURL = outputPath.map { URL(fileURLWithPath: $0) }
        let folderURL = folderPath.map { URL(fileURLWithPath: $0) }

        if createZIP {
            guard let zipURL, FileManager.default.fileExists(atPath: zipURL.path) else {
                throw ConverterError.invalidResponse
            }
        } else if zipURL != nil {
            throw ConverterError.invalidResponse
        }
        if keepOutputFolder {
            guard let folderURL, FileManager.default.fileExists(atPath: folderURL.path) else {
                throw ConverterError.invalidResponse
            }
        } else if folderURL != nil {
            throw ConverterError.invalidResponse
        }
        return ConversionOutput(zipURL: zipURL, folderURL: folderURL)
    }
}
