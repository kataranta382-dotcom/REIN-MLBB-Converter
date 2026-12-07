import CryptoKit


import Foundation
import PythonKit
import Darwin

struct BatchConversionFailure: LocalizedError {
    let partialOutputs: [URL]
    let underlying: Error

    var errorDescription: String? {
        if partialOutputs.isEmpty {
            return "Batch conversion failed: \(underlying.localizedDescription)"
        }
        return "Batch stopped after \(partialOutputs.count) successful file(s). \(underlying.localizedDescription)"
    }
}

/// PythonKit 0.5.1 calls CPython directly and does not provide automatic
/// GIL/thread-state management for arbitrary DispatchQueue worker threads.
/// A serial DispatchQueue is not thread-affine: successive blocks may execute
/// on different OS threads. CPython's interpreter state is thread-sensitive,
/// so keep every PythonKit call on one long-lived worker thread.
private final class PythonThreadExecutor {
    private let condition = NSCondition()
    private var tasks: [() -> Void] = []
    private var worker: Thread?

    init() {
        let thread = Thread { [weak self] in
            self?.run()
        }
        thread.name = "com.rein.mlbbconverter.python"
        thread.qualityOfService = .userInitiated
        worker = thread
        thread.start()
    }

    func async(_ task: @escaping () -> Void) {
        condition.lock()
        tasks.append(task)
        condition.signal()
        condition.unlock()
    }

    private func run() {
        while true {
            condition.lock()
            while tasks.isEmpty {
                condition.wait()
            }
            let task = tasks.removeFirst()
            condition.unlock()

            autoreleasepool {
                task()
            }
        }
    }
}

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

    private let queue = PythonThreadExecutor()

    private var pythonStarted = false

    private init() {}

    func convert(
        input: URL,
        outputDirectory: URL,
        heroScale: Double = 1.0,
        progress: @escaping (Double, String) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        queue.async {
            let logFile = outputDirectory
                .appendingPathComponent("conversion_diagnostics.log")

            let timer = DispatchSource.makeTimerSource(
                queue: DispatchQueue.global(qos: .utility)
            )

            timer.schedule(
                deadline: .now(),
                repeating: .milliseconds(500)
            )

            timer.setEventHandler {
                guard
                    let contents = try? String(
                        contentsOf: logFile,
                        encoding: .utf8
                    )
                else { return }

                for line in contents.components(separatedBy: "\n").reversed() {
                    guard let marker = line.range(of: "PROGRESS ") else {
                        continue
                    }

                    let payload = String(line[marker.upperBound...])
                    let parts = payload.components(separatedBy: "%: ")

                    guard parts.count >= 2, let value = Double(parts[0]) else {
                        continue
                    }

                    let message = parts.dropFirst().joined(separator: "%: ")

                    DispatchQueue.main.async {
                        progress(value, message)
                    }
                    break
                }
            }

            timer.resume()
            defer { timer.cancel() }

            do {
                let output = try self.performConversion(
                    input: input,
                    outputDirectory: outputDirectory,
                    heroScale: heroScale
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

    /// Merge a replacement skin package into a base package before running the
    /// normal Android-to-iOS conversion pipeline. The Python bridge only replaces
    /// bundles with a unique path/basename match; ambiguous matches are rejected.
    func convertSkinReplacement(
        base: URL,
        replacement: URL,
        outputDirectory: URL,
        heroScale: Double = 1.0,
        progress: @escaping (Double, String) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        queue.async {
            do {
                DispatchQueue.main.async { progress(2, "Preparing skin replacement…") }
                let runtime = Bundle.main.resourceURL!
                    .appendingPathComponent("REINRuntime", isDirectory: true)
                let pythonRoot = runtime.appendingPathComponent("python", isDirectory: true)
                let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
                let packagesRoot = runtime.appendingPathComponent("app_packages", isDirectory: true)
                let pythonLibrary = Bundle.main.privateFrameworksURL!
                    .appendingPathComponent("Python.framework/Python")

                guard FileManager.default.fileExists(atPath: pythonLibrary.path),
                      FileManager.default.fileExists(atPath: appRoot.appendingPathComponent("skin_replacement_bridge.py").path),
                      FileManager.default.fileExists(atPath: packagesRoot.appendingPathComponent("UnityPy").path) else {
                    throw ConverterError.runtimeMissing("The skin replacement bridge or embedded Python runtime is missing.")
                }

                setenv("PYTHON_VERSION", "3.14", 1)
                setenv("PYTHON_LIBRARY", pythonLibrary.path, 1)
                setenv("PYTHONHOME", pythonRoot.path, 1)
                setenv("PYTHONPATH", "\(packagesRoot.path):\(appRoot.path)", 1)
                if !self.pythonStarted {
                    let sys = Python.import("sys")
                    sys.path.insert(0, appRoot.path)
                    sys.path.insert(0, packagesRoot.path)
                    self.pythonStarted = true
                }

                try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
                let mergedURL = outputDirectory.appendingPathComponent("SkinReplacement-\(UUID().uuidString).zip")
                let merger = Python.import("skin_replacement_bridge")
                let mergeResponse = try merger.merge_skin_packages_json.throwing.dynamicallyCall(
                    withArguments: [base.path, replacement.path, mergedURL.path]
                )
                guard let mergeData = mergeResponse.description.data(using: .utf8),
                      let mergeResult = try JSONSerialization.jsonObject(with: mergeData) as? [String: Any],
                      mergeResult["ok"] as? Bool == true,
                      FileManager.default.fileExists(atPath: mergedURL.path) else {
                    throw ConverterError.conversionFailed("Skin replacement mapping failed. Check that both ZIPs contain matching Unity bundle paths.")
                }

                DispatchQueue.main.async { progress(8, "Matched \(mergeResult["replacedBundles"] ?? 0) Unity bundle(s). Starting iOS conversion…") }
                let converted = try self.performConversion(
                    input: mergedURL,
                    outputDirectory: outputDirectory,
                    heroScale: heroScale
                )
                try? FileManager.default.removeItem(at: mergedURL)
                DispatchQueue.main.async {
                    progress(100, "Skin replacement conversion complete.")
                    completion(.success(converted))
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }


    func detectHeroScale(input: URL, completion: @escaping (String) -> Void) {
        queue.async {
            do {
                let runtime = Bundle.main.resourceURL!.appendingPathComponent("REINRuntime", isDirectory: true)
                let pythonRoot = runtime.appendingPathComponent("python", isDirectory: true)
                let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
                let packagesRoot = runtime.appendingPathComponent("app_packages", isDirectory: true)
                let pythonLibrary = Bundle.main.privateFrameworksURL!.appendingPathComponent("Python.framework/Python")
                guard FileManager.default.fileExists(atPath: pythonLibrary.path),
                      FileManager.default.fileExists(atPath: packagesRoot.appendingPathComponent("UnityPy").path),
                      FileManager.default.fileExists(atPath: appRoot.appendingPathComponent("converter_bridge.py").path) else {
                    throw ConverterError.runtimeMissing("UnityPy and converter_bridge.py are required for automatic scale detection.")
                }
                setenv("PYTHON_VERSION", "3.14", 1)
                setenv("PYTHON_LIBRARY", pythonLibrary.path, 1)
                setenv("PYTHONHOME", pythonRoot.path, 1)
                setenv("PYTHONPATH", "\(packagesRoot.path):\(appRoot.path)", 1)
                if !self.pythonStarted {
                    let sys = Python.import("sys")
                    sys.path.insert(0, appRoot.path)
                    sys.path.insert(0, packagesRoot.path)
                    self.pythonStarted = true
                }
                let bridge = Python.import("converter_bridge")
                let response = try bridge.inspect_hero_scale_json.throwing.dynamicallyCall(withArguments: [input.path])
                guard let data = response.description.data(using: .utf8),
                      let result = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw ConverterError.invalidResponse
                }
                guard result["ok"] as? Bool == true,
                      let scale = result["scale"] as? Double,
                      let xyz = result["xyz"] as? [String: Any],
                      let x = xyz["x"] as? Double,
                      let y = xyz["y"] as? Double,
                      let z = xyz["z"] as? Double else {
                    throw ConverterError.conversionFailed(result["error"] as? String ?? "No renderer-linked hero rig scale detected.")
                }
                let label = result["classification"] as? String ?? "CUSTOM"
                let message = String(format: "Detected %@ · %.6fx  |  X %.6f · Y %.6f · Z %.6f", label, scale, x, y, z)
                DispatchQueue.main.async { completion(message) }
            } catch {
                DispatchQueue.main.async { completion("Scale detection unavailable: \(error.localizedDescription)") }
            }
        }
    }

    private func performConversion(
        input: URL,
        outputDirectory: URL,
        heroScale: Double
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
                input.lastPathComponent,
                heroScale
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

        let convertedURL = URL(fileURLWithPath: outputPath)
        let convertedRoot = convertedURL.deletingPathExtension()
        let previewDirectory = convertedRoot.deletingLastPathComponent()
            .appendingPathComponent(convertedRoot.lastPathComponent + "_3DPreview", isDirectory: true)
        do {
            let previewResponse = try bridge.export_model_preview_json.throwing.dynamicallyCall(
                withArguments: [convertedRoot.path, previewDirectory.path]
            )
            if let previewData = previewResponse.description.data(using: .utf8),
               let previewResult = try JSONSerialization.jsonObject(with: previewData) as? [String: Any],
               previewResult["ok"] as? Bool == true {
                let count = previewResult["modelCount"] as? Int ?? 0
                let logURL = outputDirectory.appendingPathComponent("conversion_diagnostics.log")
                let line = "3D preview exported: \(count) real OBJ model file(s) from converted h/ bundles.\n"
                if let handle = try? FileHandle(forWritingTo: logURL) {
                    try? handle.seekToEnd()
                    try? handle.write(contentsOf: Data(line.utf8))
                    try? handle.close()
                } else {
                    try? line.write(to: logURL, atomically: true, encoding: .utf8)
                }
            } else {
                let detail = (try? JSONSerialization.jsonObject(with: Data(previewResponse.description.utf8)) as? [String: Any])?["error"] as? String
                    ?? "No exportable model was found in h/."
                let logURL = outputDirectory.appendingPathComponent("conversion_diagnostics.log")
                let line = "3D preview unavailable: \(detail)\n"
                if let handle = try? FileHandle(forWritingTo: logURL) {
                    try? handle.seekToEnd()
                    try? handle.write(contentsOf: Data(line.utf8))
                    try? handle.close()
                }
            }
        } catch {
            // Preview failure must not invalidate an otherwise verified conversion.
            let logURL = outputDirectory.appendingPathComponent("conversion_diagnostics.log")
            let line = "3D preview export warning: \(error.localizedDescription)\n"
            if let handle = try? FileHandle(forWritingTo: logURL) {
                try? handle.seekToEnd()
                try? handle.write(contentsOf: Data(line.utf8))
                try? handle.close()
            }
        }
        return convertedURL
    }
}

// MARK: - Batch 3105 Converter

extension PythonConverter {

    func convert3105Batch(
        inputs: [URL],
        outputDirectory: URL,
        progress: @escaping (Int, String) -> Void,
        completion: @escaping (Result<[URL], Error>) -> Void
    ) {
        queue.async {
            do {
                let outputs = try self.perform3105Batch(
                    inputs: inputs,
                    outputDirectory: outputDirectory,
                    progress: progress
                )

                DispatchQueue.main.async {
                    completion(.success(outputs))
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    private func perform3105Batch(
        inputs: [URL],
        outputDirectory: URL,
        progress: @escaping (Int, String) -> Void
    ) throws -> [URL] {

        guard !inputs.isEmpty else {
            throw ConverterError.conversionFailed("Walang napiling .3105 files.")
        }

        let runtime = Bundle.main.resourceURL!
            .appendingPathComponent("REINRuntime", isDirectory: true)

        let pythonRoot = runtime.appendingPathComponent("python", isDirectory: true)
        let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
        let packagesRoot = runtime.appendingPathComponent("app_packages", isDirectory: true)

        let pythonLibrary = Bundle.main.privateFrameworksURL!
            .appendingPathComponent("Python.framework/Python")

        guard
            FileManager.default.fileExists(atPath: pythonLibrary.path),
            FileManager.default.fileExists(atPath: pythonRoot.appendingPathComponent("lib/python3.14").path),
            FileManager.default.fileExists(atPath: appRoot.appendingPathComponent("3105_batch_bridge.py").path)
        else {
            throw ConverterError.runtimeMissing(
                "Missing Python runtime or 3105_batch_bridge.py."
            )
        }

        try FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

        setenv("PYTHON_VERSION", "3.14", 1)
        setenv("PYTHON_LIBRARY", pythonLibrary.path, 1)
        setenv("PYTHONHOME", pythonRoot.path, 1)
        setenv("PYTHONPATH", "\(packagesRoot.path):\(appRoot.path)", 1)

        if !pythonStarted {
            let sys = Python.import("sys")
            sys.path.insert(0, appRoot.path)
            sys.path.insert(0, packagesRoot.path)
            pythonStarted = true
        }

        let bridge = Python.import("3105_batch_bridge")
        let manager = FileManager.default
        let workDirectory = manager.temporaryDirectory
            .appendingPathComponent("REIN3105-\(UUID().uuidString)", isDirectory: true)

        try manager.createDirectory(
            at: workDirectory,
            withIntermediateDirectories: true
        )

        defer {
            try? manager.removeItem(at: workDirectory)
        }

        var outputs: [URL] = []

        do {
            for (index, input) in inputs.enumerated() {
            guard input.pathExtension.lowercased() == "3105" else {
                throw ConverterError.conversionFailed(
                    "Unsupported file: \(input.lastPathComponent)"
                )
            }

            progress(index, "Reading v9 package envelope")

            // Read the binary plist directly. Passing a multi-megabyte encrypted
            // payload through PythonKit as Base64 JSON can corrupt or truncate
            // the string before CryptoKit authenticates it.
            let sourceBytes = try Data(contentsOf: input, options: .mappedIfSafe)
            let magic = Data("3105PATCH\0".utf8)

            guard sourceBytes.count > magic.count,
                  sourceBytes.prefix(magic.count) == magic else {
                throw ConverterError.conversionFailed("Invalid .3105 package signature.")
            }

            let sourceEnvelopeData = Data(sourceBytes.dropFirst(magic.count))
            guard
                let sourceEnvelope = try PropertyListSerialization.propertyList(
                    from: sourceEnvelopeData,
                    options: [],
                    format: nil
                ) as? [String: Any],
                let schemaVersion = sourceEnvelope["schemaVersion"] as? Int,
                schemaVersion == 9,
                let packageIDValue = sourceEnvelope["packageID"] as? String,
                let packageUUID = UUID(uuidString: packageIDValue),
                let isPasswordProtected = sourceEnvelope["isPasswordProtected"] as? Bool,
                isPasswordProtected == false,
                let keyData = sourceEnvelope["publicContentKey"] as? Data,
                keyData.count == 32,
                let keyFingerprint = sourceEnvelope["keyFingerprint"] as? Data,
                let encryptedData = sourceEnvelope["encryptedPayload"] as? Data,
                encryptedData.count >= 28
            else {
                throw ConverterError.conversionFailed(
                    "Invalid or unsupported unprotected schema-v9 .3105 envelope."
                )
            }

            guard Data(SHA256.hash(data: keyData)) == keyFingerprint else {
                throw ConverterError.conversionFailed("The v9 content-key fingerprint does not match.")
            }

            let packageID = packageUUID.uuidString
            let oldKey = SymmetricKey(data: keyData)
            let oldBox = try AES.GCM.SealedBox(combined: encryptedData)
            let oldAAD = Data("3105PATCH/v9/payload/\(packageID)".utf8)

            let plaintext: Data
            do {
                plaintext = try AES.GCM.open(
                    oldBox,
                    using: oldKey,
                    authenticating: oldAAD
                )
            } catch {
                throw ConverterError.conversionFailed(
                    "Original v9 AES-GCM authentication failed. The package key, payload, or package ID may be invalid. Details: \(error.localizedDescription)"
                )
            }

            let plaintextURL = workDirectory.appendingPathComponent("v9-payload.plist")
            try plaintext.write(to: plaintextURL, options: .atomic)

            progress(index, "Converting project structure")

            let payloadURL = workDirectory.appendingPathComponent("v3-payload.plist")
            let buildResponse = try bridge.build_v3_payload.throwing.dynamicallyCall(
                withArguments: [plaintextURL.path, payloadURL.path]
            )

            guard
                let buildData = buildResponse.description.data(using: .utf8),
                let build = try JSONSerialization.jsonObject(with: buildData) as? [String: Any],
                build["ok"] as? Bool == true,
                let payloadByteCount = build["payloadBytes"] as? Int,
                FileManager.default.fileExists(atPath: payloadURL.path)
            else {
                throw ConverterError.invalidResponse
            }

            let payload = try Data(contentsOf: payloadURL, options: .mappedIfSafe)
            guard payload.count == payloadByteCount else {
                throw ConverterError.conversionFailed("The Python bridge wrote an incomplete v3 payload.")
            }

            progress(index, "Encrypting v3 package")

            let newKey = SymmetricKey(size: .bits256)
            let newKeyData = newKey.withUnsafeBytes { Data($0) }
            let fingerprint = Data(SHA256.hash(data: newKeyData))
            let aad = Data("3105PATCH/v3/payload/\(packageID)".utf8)

            let sealed = try AES.GCM.seal(
                payload,
                using: newKey,
                authenticating: aad
            )

            guard let combined = sealed.combined else {
                throw ConverterError.conversionFailed("Could not create AES-GCM payload.")
            }

            let envelope: [String: Any] = [
                "schemaVersion": 3,
                "packageID": packageID,
                "isPasswordProtected": false,
                "publicContentKey": newKeyData,
                "keyFingerprint": fingerprint,
                "encryptedPayload": combined
            ]

            let envelopeData = try PropertyListSerialization.data(
                fromPropertyList: envelope,
                format: .binary,
                options: 0
            )

            var package = Data("3105PATCH\u{0}".utf8)
            package.append(envelopeData)

            // Verify the newly encrypted package before writing it.
            let parsedEnvelope = try PropertyListSerialization.propertyList(
                from: package.dropFirst(10),
                options: [],
                format: nil
            ) as? [String: Any]

            guard
                let verifyKeyData = parsedEnvelope?["publicContentKey"] as? Data,
                let verifyEncrypted = parsedEnvelope?["encryptedPayload"] as? Data
            else {
                throw ConverterError.conversionFailed("v3 envelope self-check failed.")
            }

            let verifyBox = try AES.GCM.SealedBox(combined: verifyEncrypted)
            let verifyPlain = try AES.GCM.open(
                verifyBox,
                using: SymmetricKey(data: verifyKeyData),
                authenticating: aad
            )

            guard verifyPlain == payload else {
                throw ConverterError.conversionFailed("v3 encryption self-check failed.")
            }

            progress(index, "Checking replacement SHA-256 digests")

            let verifyResponse = try bridge.verify_v3_payload.throwing.dynamicallyCall(
                withArguments: [payloadURL.path, packageID]
            )

            guard
                let verifyData = verifyResponse.description.data(using: .utf8),
                let verification = try JSONSerialization.jsonObject(with: verifyData) as? [String: Any],
                verification["ok"] as? Bool == true
            else {
                throw ConverterError.conversionFailed("v3 SHA-256 verification failed.")
            }

            let baseName = input.deletingPathExtension().lastPathComponent
            var outputURL = outputDirectory.appendingPathComponent(
                "\(baseName)-converted.3105"
            )

            var suffix = 2
            while manager.fileExists(atPath: outputURL.path) {
                outputURL = outputDirectory.appendingPathComponent(
                    "\(baseName)-converted-\(suffix).3105"
                )
                suffix += 1
            }

            try package.write(to: outputURL, options: .atomic)

            let reportURL = outputURL.appendingPathExtension("json")
            do {
                let report: [String: Any] = [
                    "status": "converted_and_self_verified",
                    "source": input.lastPathComponent,
                    "output": outputURL.lastPathComponent,
                    "schemaVersion": 3,
                    "packageID": packageID,
                    "directories": build["directories"] ?? 0,
                    "rules": build["rules"] ?? 0,
                    "emptyReplacementFiles": build["emptyFiles"] ?? [],
                    "packageBytes": package.count,
                    "selfVerification": "passed"
                ]

                let reportData = try JSONSerialization.data(
                    withJSONObject: report,
                    options: [.prettyPrinted, .sortedKeys]
                )
                try reportData.write(to: reportURL, options: .atomic)
            } catch {
                try? manager.removeItem(at: outputURL)
                try? manager.removeItem(at: reportURL)
                throw error
            }

            outputs.append(outputURL)
            progress(index + 1, "Completed \(input.lastPathComponent)")
            }
        } catch {
            throw BatchConversionFailure(
                partialOutputs: outputs,
                underlying: error
            )
        }

        return outputs
    }
}
