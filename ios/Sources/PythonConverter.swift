

import Foundation
import PythonKit
import Darwin

/// Runs the recovered Python conversion engine using the CPython runtime
/// extracted locally from the owner's original IPA.
final class PythonConverter {
    static let shared = PythonConverter()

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

    private let queue = DispatchQueue(
        label: "com.rein.mlbbconverter.python",
        qos: .userInitiated
    )

    private var pythonStarted = false

    private init() {}


    func detectSkinID(in archive: URL, completion: @escaping (Result<Int, Error>) -> Void) {
        queue.async {
            do {
                let bridge = try self.preparePythonBridge()
                let response = try bridge.detect_skin_id.throwing.dynamicallyCall(
                    withArguments: [archive.path]
                )
                guard let data = response.description.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      object["ok"] as? Bool == true,
                      let skinID = object["skinID"] as? Int, skinID > 0 else {
                    throw ConverterError.invalidResponse
                }
                DispatchQueue.main.async { completion(.success(skinID)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func applySkinScale(
        document: URL,
        outputDirectory: URL,
        skinID: Int,
        percent: Int,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        queue.async {
            do {
                let bridge = try self.preparePythonBridge()
                try FileManager.default.createDirectory(
                    at: outputDirectory,
                    withIntermediateDirectories: true
                )
                let response = try bridge.apply_skin_scale.throwing.dynamicallyCall(
                    withArguments: [document.path, outputDirectory.path, skinID, percent]
                )
                guard let data = response.description.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      object["ok"] as? Bool == true,
                      object["verified"] as? Bool == true,
                      let path = object["output"] as? String,
                      FileManager.default.fileExists(atPath: path) else {
                    throw ConverterError.invalidResponse
                }
                DispatchQueue.main.async { completion(.success(URL(fileURLWithPath: path))) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func preparePythonBridge() throws -> PythonObject {
        guard let resources = Bundle.main.resourceURL,
              let frameworks = Bundle.main.privateFrameworksURL else {
            throw ConverterError.runtimeMissing("Hindi makita ang app runtime folders.")
        }
        let runtime = resources.appendingPathComponent("REINRuntime", isDirectory: true)
        let pythonRoot = runtime.appendingPathComponent("python", isDirectory: true)
        let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
        let packagesRoot = runtime.appendingPathComponent("app_packages", isDirectory: true)
        let pythonLibrary = frameworks.appendingPathComponent("Python.framework/Python")
        guard FileManager.default.fileExists(atPath: pythonLibrary.path),
              FileManager.default.fileExists(atPath: pythonRoot.appendingPathComponent("lib/python3.14").path),
              FileManager.default.fileExists(atPath: appRoot.appendingPathComponent("converter_bridge.py").path),
              FileManager.default.fileExists(atPath: packagesRoot.appendingPathComponent("UnityPy").path) else {
            throw ConverterError.runtimeMissing("Kailangan ang Python 3.14, UnityPy, at converter_bridge.py sa bundled runtime.")
        }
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
        return Python.import("converter_bridge")
    }

    func convert(
        input: URL,
        outputDirectory: URL,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        queue.async {
            do {
                let output = try self.performConversion(
                    input: input,
                    outputDirectory: outputDirectory
                )

                DispatchQueue.main.async {
                    completion(.success(output))
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    private func performConversion(
        input: URL,
        outputDirectory: URL
    ) throws -> URL {
        let runtime = Bundle.main.resourceURL!
            .appendingPathComponent("REINRuntime", isDirectory: true)

        let pythonRoot = runtime
            .appendingPathComponent("python", isDirectory: true)

        let appRoot = runtime
            .appendingPathComponent("app", isDirectory: true)

        let packagesRoot = runtime
            .appendingPathComponent("app_packages", isDirectory: true)

        let pythonLibrary = Bundle.main.privateFrameworksURL!
            .appendingPathComponent("Python.framework/Python")

        guard
            FileManager.default.fileExists(atPath: pythonLibrary.path),
            FileManager.default.fileExists(
                atPath: pythonRoot.appendingPathComponent("lib/python3.14").path
            ),
            FileManager.default.fileExists(
                atPath: appRoot.appendingPathComponent("converter_bridge.py").path
            ),
            FileManager.default.fileExists(
                atPath: packagesRoot.appendingPathComponent("UnityPy").path
            )
        else {
            throw ConverterError.runtimeMissing(
                "The local Python 3.14 runtime, UnityPy packages, and converter scripts are required."
            )
        }

        let shaderFile = appRoot
            .appendingPathComponent("ios_shaders/ShaderVariants.unity3d")

        guard FileManager.default.fileExists(atPath: shaderFile.path) else {
            throw ConverterError.shaderMissing(shaderFile.path)
        }

        try FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

        let shaderFolder = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(
                "REIN Converter iOS/Shaders",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: shaderFolder,
            withIntermediateDirectories: true
        )

        // PythonKit reads these before its first Python import.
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

        // Run the recovered Python conversion bridge.
        let bridge = Python.import("converter_bridge")

        let response = try bridge.run_conversion.throwing.dynamicallyCall(
            withArguments: [
                input.path,
                shaderFile.path,
                outputDirectory.path,
                input.lastPathComponent
            ]
        )

        let responseText = response.description

        guard
            let data = responseText.data(using: .utf8),
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let ok = object["ok"] as? Bool
        else {
            throw ConverterError.invalidResponse
        }

        guard ok else {
            let message = object["error"] as? String
                ?? "Unknown Python conversion error."

            throw ConverterError.conversionFailed(message)
        }

        guard
            let outputPath = object["output"] as? String,
            FileManager.default.fileExists(atPath: outputPath)
        else {
            throw ConverterError.invalidResponse
        }

        return URL(fileURLWithPath: outputPath)
    }
}
