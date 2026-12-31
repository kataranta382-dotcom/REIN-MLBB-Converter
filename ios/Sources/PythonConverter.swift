import CryptoKit


import Foundation
import PythonKit
import Darwin

struct REINSkinIDDetection {
    let skinID: Int
    let heroID: Int?
    let detectionSource: String
    let verifiedMetadata: Bool
}

struct REINSkinReplacementReport {
    let output: URL
    let artBundleCount: Int
    let uiBundleCount: Int
    let audioFileCount: Int
    let replacementMode: String
    let bundlePayloadInspected: Bool
    let bundlePayloadModified: Bool
    let internalRetargetedBundleCount: Int
    let internalInspectedBundleCount: Int
    let uninspectedUnityBundleCount: Int
    let renamedPackagePathCount: Int
    let heroFamilyAlias: [String: String]?
    let retargetedDependencyCount: Int
    let unscannedDependencyCount: Int
    let targetHero: String?
    let sourceSkinSlot: String?
    let targetSkinSlot: String?
    let targetIsDefault: Bool
    let wrapperCount: Int
    let splitCount: Int
    let resolvedSplitReferenceCount: Int
    let unresolvedSplitReferenceCount: Int
    let resourceRedirectCount: Int
    let effectPrefixCount: Int
}

struct AetherFXArchiveScan {
    let skinID: String?
    let heroID: String?
    let defSID: String?
    let replaceSID: String?
    let detectionSource: String
    let metadataFilesScanned: Int
    let unityBundlesFound: Int
    let mlbbContainersInspected: Int
    let containerSummaries: [String]
}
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

private final class ConversionProgressLogReader {
    private let lock = NSLock()
    private var offset: UInt64 = 0
    private var pending = Data()

    func latestProgress(from url: URL) -> (Double, String)? {
        lock.lock()
        defer { lock.unlock() }

        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            let currentSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
            if currentSize < offset {
                offset = 0
                pending.removeAll(keepingCapacity: true)
            }
            guard currentSize > offset else { return nil }

            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            try handle.seek(toOffset: offset)
            let chunk = try handle.read(upToCount: 64 * 1024) ?? Data()
            guard !chunk.isEmpty else { return nil }
            offset += UInt64(chunk.count)
            pending.append(chunk)

            guard let newline = pending.lastIndex(of: 0x0A) else {
                if pending.count > 64 * 1024 {
                    pending = Data(pending.suffix(8 * 1024))
                }
                return nil
            }

            let completeLines = Data(pending.prefix(through: newline))
            pending = Data(pending.suffix(from: pending.index(after: newline)))
            let lines = String(decoding: completeLines, as: UTF8.self).split(separator: "\n")
            for line in lines.reversed() {
                guard let marker = line.range(of: "PROGRESS ") else { continue }
                let payload = String(line[marker.upperBound...])
                let parts = payload.components(separatedBy: "%: ")
                guard parts.count >= 2, let value = Double(parts[0]) else { continue }
                return (value, parts.dropFirst().joined(separator: "%: "))
            }
        } catch {
            return nil
        }
        return nil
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
        case cancelled
        case conversionFailed(String)

        var errorDescription: String? {
            switch self {
            case .runtimeMissing(let detail):
                return "REIN Python runtime is not installed. \(detail)"
            case .shaderMissing(let path):
                return "Missing shader reference: \(path). Run scripts/prepare_runtime.sh using your original IPA."
            case .invalidResponse:
                return "The Python converter returned an unreadable response. Check conversion_diagnostics.log."
            case .cancelled:
                return "Conversion cancelled by user."
            case .conversionFailed(let message):
                return message
            }
        }
    }

    private let queue = PythonThreadExecutor()
    private let conversionActivityLock = NSLock()
    private var conversionActive = false
    private var conversionIdleObservers: [() -> Void] = []
    private var conversionCancelSignalURL: URL?
    private var conversionCancellationRequested = false

    private var pythonStarted = false
    private var conversionEngineWarmed = false

    private init() {}

    var isConversionActive: Bool {
        conversionActivityLock.lock()
        defer { conversionActivityLock.unlock() }
        return conversionActive
    }

    private func beginConversion(cancelSignalURL: URL) -> Bool {
        conversionActivityLock.lock()
        defer { conversionActivityLock.unlock() }
        guard !conversionActive else { return false }
        conversionActive = true
        conversionCancellationRequested = false
        conversionCancelSignalURL = cancelSignalURL
        try? FileManager.default.removeItem(at: cancelSignalURL)
        return true
    }

    private func endConversion() -> [() -> Void] {
        conversionActivityLock.lock()
        conversionActive = false
        conversionCancellationRequested = false
        let signal = conversionCancelSignalURL
        conversionCancelSignalURL = nil
        let observers = conversionIdleObservers
        conversionIdleObservers.removeAll()
        conversionActivityLock.unlock()
        if let signal {
            try? FileManager.default.removeItem(at: signal)
        }
        return observers
    }

    /// Requests a cooperative stop. ZIP import checks between archive entries;
    /// the Unity engine checks between completed bundle jobs, then cleans staging.
    func cancelConversion() {
        conversionActivityLock.lock()
        guard conversionActive else {
            conversionActivityLock.unlock()
            return
        }
        conversionCancellationRequested = true
        let signal = conversionCancelSignalURL
        conversionActivityLock.unlock()

        guard let signal else { return }
        do {
            try Data("cancel".utf8).write(to: signal, options: .atomic)
        } catch {
            // The in-memory flag still stops native ZIP extraction.
        }
    }

    private var isCancellationRequested: Bool {
        conversionActivityLock.lock()
        let requested = conversionCancellationRequested
        let signal = conversionCancelSignalURL
        conversionActivityLock.unlock()
        return requested || signal.map { FileManager.default.fileExists(atPath: $0.path) } == true
    }

    /// Registers a one-shot callback for the active conversion. BGProcessingTask
    /// uses this instead of starting a duplicate conversion in the same process.
    func whenCurrentConversionFinishes(_ callback: @escaping () -> Void) {
        conversionActivityLock.lock()
        if conversionActive {
            conversionIdleObservers.append(callback)
            conversionActivityLock.unlock()
        } else {
            conversionActivityLock.unlock()
            callback()
        }
    }

    /// Re-runs a durable job recipe after iOS has relaunched the app for a
    /// BGProcessingTask. The current Unity conversion engine is not resumable
    /// inside a bundle, so recovery starts again from the original local input.
    func resumePendingBackgroundConversion(
        job: REINBackgroundConversionJob,
        progress: @escaping (Double, String) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let input = URL(fileURLWithPath: job.inputPath)
        guard FileManager.default.fileExists(atPath: input.path) else {
            DispatchQueue.main.async {
                completion(.failure(ConverterError.conversionFailed(
                    "The saved conversion input is no longer available. Import the ZIP again."
                )))
            }
            return
        }
        convert(
            input: input,
            outputDirectory: URL(fileURLWithPath: job.outputDirectoryPath, isDirectory: true),
            heroHeight: job.heroHeight,
            heroWidth: job.heroWidth,
            heroDepth: job.heroDepth,
            skinScaleDocument: job.skinScaleDocumentPath.map {
                URL(fileURLWithPath: $0)
            },
            skinID: job.skinID,
            skinScalePercent: job.skinScalePercent,
            skinScaleEntriesJSON: job.skinScaleEntriesJSON,
            progress: progress,
            completion: completion
        )
    }

    /// Pre-initialize the embedded Python runtime on its dedicated worker thread.
    /// This keeps interpreter startup out of the user's first Convert tap.
    func warmUp() {
        queue.async {
            guard !self.conversionEngineWarmed else { return }
            do {
                let bridge = try self.preparePythonBridge()
                // Warm the same Unity modules used by Convert while the app is idle.
                // Their import cost must not be paid after the user taps Convert.
                _ = try bridge.warmup_conversion_engine.throwing.dynamicallyCall(
                    withArguments: []
                )
                self.conversionEngineWarmed = true
            } catch {
                // The normal lazy import path remains available if warm-up fails.
                self.conversionEngineWarmed = false
            }
        }
    }

    func convert(
        input: URL,
        outputDirectory: URL,
        heroHeight: Double = 1.0,
        heroWidth: Double = 1.0,
        heroDepth: Double = 1.0,
        skinScaleDocument: URL? = nil,
        skinID: Int? = nil,
        skinScalePercent: Int = 100,
        skinScaleEntriesJSON: String = "[]",
        progress: @escaping (Double, String) -> Void,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let cancelSignalURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("REIN-Cancel-\(UUID().uuidString).signal")
        guard beginConversion(cancelSignalURL: cancelSignalURL) else {
            DispatchQueue.main.async {
                completion(.failure(ConverterError.conversionFailed(
                    "Another conversion is already running."
                )))
            }
            return
        }

        let isZIP = input.pathExtension.caseInsensitiveCompare("zip") == .orderedSame
        DispatchQueue.main.async {
            progress(1, isZIP ? "Starting fast ZIP import..." : "Starting conversion engine...")
        }

        // Stage ZIPs with ZIPFoundation off the Python worker. Python can finish
        // its idle Unity-engine warm-up while native extraction and CRC checks run.
        DispatchQueue.global(qos: .userInitiated).async {
            let logFile = outputDirectory.appendingPathComponent("conversion_diagnostics.log")
            do {
                try FileManager.default.createDirectory(
                    at: outputDirectory,
                    withIntermediateDirectories: true
                )
                let phase = isZIP ? "Starting native ZIP import..." : "Starting conversion engine..."
                let line = "\(ISO8601DateFormatter().string(from: Date())) SWIFT: PROGRESS 1%: \(phase)\n"
                try Data(line.utf8).write(to: logFile, options: .atomic)
            } catch {
                let idleObservers = self.endConversion()
                DispatchQueue.main.async {
                    completion(.failure(error))
                    idleObservers.forEach { $0() }
                }
                return
            }

            if isZIP {
                self.appendFastImportProgress(
                    outputDirectory: outputDirectory,
                    value: 1.5,
                    message: "Fast ZIP import started; preparing files and checking integrity..."
                )
                DispatchQueue.main.async {
                    progress(1.5, "Fast ZIP import started; preparing files and checking integrity...")
                }
            }

            let preparationStarted = ProcessInfo.processInfo.systemUptime
            let preparedResult: Result<REINFastZIPImporter.PreparedInput, Error>
            do {
                preparedResult = .success(try REINFastZIPImporter.prepare(
                    input: input,
                    shouldCancel: { self.isCancellationRequested }
                ) { value, message in
                    self.appendFastImportProgress(
                        outputDirectory: outputDirectory,
                        value: value,
                        message: message
                    )
                    DispatchQueue.main.async {
                        progress(value, message)
                    }
                })
            } catch {
                preparedResult = .failure(error)
            }

            switch preparedResult {
            case .failure(let error):
                let idleObservers = self.endConversion()
                DispatchQueue.main.async {
                    completion(.failure(error))
                    idleObservers.forEach { $0() }
                }

            case .success(let preparedInput):
                if isZIP {
                    let elapsed = ProcessInfo.processInfo.systemUptime - preparationStarted
                    let message = String(format: "ZIP ready in %.1fs; starting Unity preflight and conversion.", elapsed)
                    self.appendFastImportProgress(
                        outputDirectory: outputDirectory,
                        value: 2.98,
                        message: message
                    )
                    DispatchQueue.main.async {
                        progress(2.98, message)
                    }
                }

                self.queue.async {
                    defer { preparedInput.cleanup() }
                    let progressReader = ConversionProgressLogReader()
                    let progressLock = NSLock()
                    var highestProgress = isZIP ? 2.98 : 1.0
                    let timer = DispatchSource.makeTimerSource(
                        queue: DispatchQueue.global(qos: .utility)
                    )
                    timer.schedule(
                        deadline: .now(),
                        repeating: .milliseconds(500)
                    )
                    timer.setEventHandler {
                        guard let update = progressReader.latestProgress(from: logFile) else {
                            return
                        }
                        progressLock.lock()
                        let shouldReport = update.0 >= highestProgress
                        if shouldReport {
                            highestProgress = update.0
                        }
                        progressLock.unlock()
                        guard shouldReport else { return }
                        DispatchQueue.main.async {
                            progress(update.0, update.1)
                        }
                    }
                    timer.resume()
                    defer { timer.cancel() }

                    do {
                        guard !self.isCancellationRequested else {
                            throw ConverterError.cancelled
                        }
                        let output = try self.performConversion(
                            input: preparedInput.url,
                            displayName: input.lastPathComponent,
                            outputDirectory: outputDirectory,
                            heroHeight: heroHeight,
                            heroWidth: heroWidth,
                            heroDepth: heroDepth,
                            skinScaleDocument: skinScaleDocument,
                            skinID: skinID,
                            skinScalePercent: skinScalePercent,
                            skinScaleEntriesJSON: skinScaleEntriesJSON,
                            cancelSignalURL: cancelSignalURL
                        )

                        let idleObservers = self.endConversion()
                        DispatchQueue.main.async {
                            completion(.success(output))
                            idleObservers.forEach { $0() }
                        }
                    } catch {
                        let idleObservers = self.endConversion()
                        DispatchQueue.main.async {
                            completion(.failure(error))
                            idleObservers.forEach { $0() }
                        }
                    }
                }
            }
        }
    }

    func detectSkinID(
        in archive: URL,
        contextTitle: String? = nil,
        completion: @escaping (Result<REINSkinIDDetection, Error>) -> Void
    ) {
        queue.async {
            do {
                let bridge = try self.preparePythonBridge()
                let response = try bridge.detect_skin_id.throwing.dynamicallyCall(
                    withArguments: [archive.path, contextTitle ?? ""]
                )
                guard let data = response.description.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      object["ok"] as? Bool == true,
                      let skinID = object["skinID"] as? Int, skinID > 0,
                      let detectionSource = object["detectionSource"] as? String else {
                    throw ConverterError.invalidResponse
                }
                let detection = REINSkinIDDetection(
                    skinID: skinID,
                    heroID: object["heroID"] as? Int,
                    detectionSource: detectionSource,
                    verifiedMetadata: object["verifiedMetadata"] as? Bool ?? false
                )
                DispatchQueue.main.async { completion(.success(detection)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
    func detectSkinPackagePlatform(
        in archive: URL,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        queue.async {
            do {
                guard archive.pathExtension.lowercased() == "zip",
                      FileManager.default.fileExists(atPath: archive.path) else {
                    throw ConverterError.conversionFailed("Pumili ng valid replacement ZIP.")
                }
                _ = try self.preparePythonBridge()
                let detector = Python.import("skin_replacement_bridge")
                let response = try detector.detect_skin_package_platform_json.throwing.dynamicallyCall(
                    withArguments: [archive.path]
                )
                guard let data = response.description.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw ConverterError.invalidResponse
                }
                guard object["ok"] as? Bool == true,
                      let platform = object["platform"] as? String,
                      platform == "android" || platform == "ios" else {
                    let detail = object["error"] as? String ?? "Hindi matukoy ang platform ng replacement ZIP."
                    throw ConverterError.conversionFailed(detail)
                }
                DispatchQueue.main.async { completion(.success(platform)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func scanAetherFXArchive(
        in archive: URL,
        completion: @escaping (Result<AetherFXArchiveScan, Error>) -> Void
    ) {
        queue.async {
            do {
                _ = try self.preparePythonBridge()
                let scanner = Python.import("aetherfx_zip_scanner")
                let response = try scanner.scan_aetherfx_archive_json.throwing.dynamicallyCall(
                    withArguments: [archive.path]
                )
                guard let data = response.description.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw ConverterError.invalidResponse
                }
                guard object["ok"] as? Bool == true else {
                    let detail = object["error"] as? String ?? "AetherFX ZIP metadata scan failed."
                    throw ConverterError.conversionFailed(detail)
                }
                let result = AetherFXArchiveScan(
                    skinID: object["skinID"] as? String,
                    heroID: object["heroID"] as? String,
                    defSID: object["defSid"] as? String,
                    replaceSID: object["replaceSid"] as? String,
                    detectionSource: object["detectionSource"] as? String ?? "unknown",
                    metadataFilesScanned: object["metadataFilesScanned"] as? Int ?? 0,
                    unityBundlesFound: object["unityBundlesFound"] as? Int ?? 0,
                    mlbbContainersInspected: object["mlbbContainersInspected"] as? Int ?? 0,
                    containerSummaries: object["containerSummaries"] as? [String] ?? []
                )
                DispatchQueue.main.async { completion(.success(result)) }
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
                    at: outputDirectory, withIntermediateDirectories: true
                )
                let response = try bridge.apply_skin_scale_safe.throwing.dynamicallyCall(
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


    func applySkinScaleBatch(
        document: URL,
        outputDirectory: URL,
        entriesJSON: String,
        completion: @escaping (Result<(URL, [String: Any]), Error>) -> Void
    ) {
        queue.async {
            self.appendScaleDiagnostic(
                "SAVE SIZE Swift batch entered: document=\(document.lastPathComponent)",
                to: outputDirectory
            )
            do {
                self.appendScaleDiagnostic("SAVE SIZE Swift batch preparing Python bridge", to: outputDirectory)
                let bridge = try self.preparePythonBridge()
                self.appendScaleDiagnostic("SAVE SIZE Swift batch Python bridge ready", to: outputDirectory)
                try FileManager.default.createDirectory(
                    at: outputDirectory,
                    withIntermediateDirectories: true
                )
                self.appendScaleDiagnostic("SAVE SIZE Swift batch calling one-pass streaming writer", to: outputDirectory)
                let response = try bridge.apply_skin_scale_batch_safe.throwing.dynamicallyCall(
                    withArguments: [document.path, outputDirectory.path, entriesJSON]
                )
                let responseText = response.description
                self.appendScaleDiagnostic(
                    "SAVE SIZE Swift batch Python returned; chars=\(responseText.count)",
                    to: outputDirectory
                )
                guard let data = responseText.data(using: String.Encoding.utf8),
                      let report = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      report["ok"] as? Bool == true,
                      report["verified"] as? Bool == true,
                      let path = report["output"] as? String,
                      FileManager.default.fileExists(atPath: path) else {
                    throw ConverterError.invalidResponse
                }
                let output = URL(fileURLWithPath: path)
                self.appendScaleDiagnostic("SAVE SIZE Swift batch output verified: \(output.lastPathComponent)", to: outputDirectory)
                DispatchQueue.main.async {
                    completion(.success((output, report)))
                }
            } catch {
                self.appendScaleDiagnostic(
                    "SAVE SIZE Swift batch error: \(error.localizedDescription)",
                    to: outputDirectory
                )
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func applySkinScaleToSelectedSkinArchive(
        document: URL,
        skinArchive: URL,
        outputDirectory: URL,
        skinID: Int,
        percent: Int,
        completion: @escaping (Result<(output: URL, accumulatedDocument: URL), Error>) -> Void
    ) {
        queue.async {
            self.appendScaleDiagnostic("SAVE SIZE Swift entered: document=\(document.lastPathComponent), skinZIP=\(skinArchive.lastPathComponent), skinID=\(skinID), percent=\(percent)", to: outputDirectory)
            do {
                self.appendScaleDiagnostic("SAVE SIZE Swift preparing Python bridge", to: outputDirectory)
                let bridge = try self.preparePythonBridge()
                self.appendScaleDiagnostic("SAVE SIZE Swift Python bridge ready", to: outputDirectory)
                try FileManager.default.createDirectory(
                    at: outputDirectory, withIntermediateDirectories: true
                )
                self.appendScaleDiagnostic("SAVE SIZE Swift calling Python ZIP bridge", to: outputDirectory)
                let response = try bridge.apply_skin_scale_to_selected_skin_zip.throwing.dynamicallyCall(
                    withArguments: [document.path, skinArchive.path, outputDirectory.path, skinID, percent]
                )
                self.appendScaleDiagnostic("SAVE SIZE Swift Python call returned", to: outputDirectory)
                let responseText = response.description
                self.appendScaleDiagnostic("SAVE SIZE Swift response description captured; chars=\(responseText.count)", to: outputDirectory)
                guard let data = responseText.data(using: .utf8),
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      object["ok"] as? Bool == true,
                      object["verified"] as? Bool == true,
                      let path = object["output"] as? String,
                      let documentPath = object["documentPath"] as? String,
                      FileManager.default.fileExists(atPath: path),
                      FileManager.default.fileExists(atPath: documentPath) else {
                    throw ConverterError.invalidResponse
                }
                let result = (
                    output: URL(fileURLWithPath: path),
                    accumulatedDocument: URL(fileURLWithPath: documentPath)
                )
                self.appendScaleDiagnostic("SAVE SIZE Swift verified output ZIP and accumulated Document", to: outputDirectory)
                DispatchQueue.main.async { completion(.success(result)) }
            } catch {
                self.appendScaleDiagnostic("SAVE SIZE Swift error: \(error.localizedDescription)", to: outputDirectory)
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func appendScaleDiagnostic(_ message: String, to directory: URL) {
        var targets = [directory]
        if directory.lastPathComponent == "SelectedSkinScale" {
            targets.append(directory.deletingLastPathComponent())
        }
        for target in targets {
            do {
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
                let logURL = target.appendingPathComponent("conversion_diagnostics.log")
                let timestamp = ISO8601DateFormatter().string(from: Date())
                let line = Data("\(timestamp) SWIFT: \(message)\n".utf8)
                if !FileManager.default.fileExists(atPath: logURL.path) {
                    FileManager.default.createFile(atPath: logURL.path, contents: nil)
                }
                let handle = try FileHandle(forWritingTo: logURL)
                try handle.seekToEnd()
                try handle.write(contentsOf: line)
                try handle.synchronize()
                try handle.close()
            } catch {
                // Diagnostics must never prevent the conversion path from running.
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
        if !pythonStarted {
            let sys = Python.import("sys")
            sys.path.insert(0, appRoot.path)
            sys.path.insert(0, packagesRoot.path)
            pythonStarted = true
        }
        return Python.import("converter_bridge")
    }

    private func performConversion(
        input: URL,
        displayName: String,
        outputDirectory: URL,
        heroHeight: Double,
        heroWidth: Double,
        heroDepth: Double,
        skinScaleDocument: URL?,
        skinID: Int?,
        skinScalePercent: Int,
        skinScaleEntriesJSON: String,
        cancelSignalURL: URL
    ) throws -> URL {
        guard let resources = Bundle.main.resourceURL else {
            throw ConverterError.runtimeMissing("Hindi makita ang app resource folder.")
        }
        let runtime = resources.appendingPathComponent("REINRuntime", isDirectory: true)
        let appRoot = runtime.appendingPathComponent("app", isDirectory: true)
        let bridge = try preparePythonBridge()

        let bundledShaderFolder = appRoot.appendingPathComponent("ios_shaders", isDirectory: true)
        let requiredShaderBundles = [
            "ShaderVariants.unity3d",
            "ShaderVariants_add.unity3d",
            "ShaderVariantsInBattle.unity3d",
            "ShaderVariants_add.pdl"
        ]
        for name in requiredShaderBundles {
            let path = bundledShaderFolder.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: path.path) else {
                throw ConverterError.shaderMissing(path.path)
            }
        }

        try FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

        // The source has already been staged by REINFastZIPImporter. Pass its
        // private expanded folder to Python so it does not extract the ZIP again.
        let converterInput = input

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

        // The shared initializer validates and configures PythonKit once on
        // its dedicated worker thread. Keep loader diagnostics non-fatal.
        setenv("PYTHON_LOADER_LOGGING", "TRUE", 0)

        let response = try bridge.run_conversion.throwing.dynamicallyCall(
            withArguments: [
                converterInput.path,
                shaderFolder.path,
                outputDirectory.path,
                displayName,
                heroHeight,
                heroWidth,
                heroDepth,
                skinScaleDocument?.path ?? "",
                skinID ?? 0,
                skinScalePercent,
                "high",
                skinScaleEntriesJSON,
                cancelSignalURL.path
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

        if object["cancelled"] as? Bool == true {
            throw ConverterError.cancelled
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
        // Read-only H-folder inventory. Failure is diagnostic-only and must
        // never turn a successful Android-to-iOS conversion into a failure.
        do {
            let scannerPath = appRoot.appendingPathComponent("h_folder_skin_assets.py")
            if FileManager.default.fileExists(atPath: scannerPath.path) {
                let scanner = Python.import("h_folder_skin_assets")
                let scanResponse = try scanner.inspect_h_folder_skin_assets.throwing.dynamicallyCall(
                    withArguments: [
                        converterInput.path,
                        convertedURL.deletingPathExtension().path,
                        outputDirectory.path,
                        convertedURL.lastPathComponent
                    ]
                )
                let scanText = scanResponse.description
                if let data = scanText.data(using: .utf8),
                   let report = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let sourceCount = report["sourceCount"] as? Int ?? 0
                    let convertedCount = report["convertedCount"] as? Int ?? 0
                    appendHFolderInspectionLog(
                        "PROGRESS 99%: H-folder inspection complete: \(sourceCount) Android base skin asset(s), \(convertedCount) converted H-folder asset(s). Sidecar: \(report["sidecar"] as? String ?? "not available")"
                    )
                } else {
                    appendHFolderInspectionLog("H-folder inspection returned an unreadable report: \(scanText.prefix(300))")
                }
            } else {
                appendHFolderInspectionLog("WARNING: h_folder_skin_assets.py is missing; H-folder inspection was skipped.")
            }
        } catch {
            appendHFolderInspectionLog("WARNING: H-folder inspection failed without affecting converted output: \(error.localizedDescription)")
        }
        return convertedURL
    }

    private func appendFastImportProgress(
        outputDirectory: URL,
        value: Double,
        message: String
    ) {
        let logFile = outputDirectory.appendingPathComponent("conversion_diagnostics.log")
        let formattedValue = String(format: "%.1f", value)
        let line = Data(
            "\(ISO8601DateFormatter().string(from: Date())) SWIFT: PROGRESS \(formattedValue)%: \(message)\n".utf8
        )
        do {
            if !FileManager.default.fileExists(atPath: logFile.path) {
                try FileManager.default.createDirectory(
                    at: logFile.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                FileManager.default.createFile(atPath: logFile.path, contents: nil)
            }
            let handle = try FileHandle(forWritingTo: logFile)
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
            try handle.synchronize()
            try handle.close()
        } catch {
            // Progress logging is diagnostic-only; it must not abort import.
        }
    }

    private func appendHFolderInspectionLog(_ message: String) {
        let logFile = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Converted/conversion_diagnostics.log")
        let line = Data("\(ISO8601DateFormatter().string(from: Date())) SWIFT: \(message)\n".utf8)
        do {
            if !FileManager.default.fileExists(atPath: logFile.path) {
                try FileManager.default.createDirectory(at: logFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                FileManager.default.createFile(atPath: logFile.path, contents: nil)
            }
            let handle = try FileHandle(forWritingTo: logFile)
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
            try handle.synchronize()
            try handle.close()
        } catch {
            // Diagnostic sidecar logging is non-blocking by design.
        }
    }
}


 // MARK: - Automatic Skin Package Replacement

 extension PythonConverter {
     func replaceSkinPackages(
         base: URL,
         replacement: URL,
         outputDirectory: URL,
         includeArt: Bool,
         includeUI: Bool,
         includeAudio: Bool,
         completion: @escaping (Result<REINSkinReplacementReport, Error>) -> Void
     ) {
         queue.async {
             do {
                 guard let resources = Bundle.main.resourceURL else {
                     throw ConverterError.runtimeMissing("Hindi makita ang app resource folder.")
                 }
                 let appRoot = resources
                     .appendingPathComponent("REINRuntime", isDirectory: true)
                     .appendingPathComponent("app", isDirectory: true)
                 guard FileManager.default.fileExists(
                     atPath: appRoot.appendingPathComponent("skin_replacement_bridge.py").path
                 ) else {
                     throw ConverterError.runtimeMissing("Missing skin_replacement_bridge.py in the bundled runtime.")
                 }
                 _ = try self.preparePythonBridge()
                 guard base.pathExtension.lowercased() == "zip",
                       replacement.pathExtension.lowercased() == "zip",
                       base != replacement else {
                     throw ConverterError.conversionFailed("Pumili ng dalawang magkaibang ZIP: base package at replacement skin.")
                 }
                 guard includeArt || includeUI || includeAudio else {
                     throw ConverterError.conversionFailed("Piliin ang Art, UI, o Audio BNK replacement.")
                 }

                 try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
                 let safeBase = base.deletingPathExtension().lastPathComponent
                     .replacingOccurrences(of: "/", with: "-")
                 let safeReplacement = replacement.deletingPathExtension().lastPathComponent
                     .replacingOccurrences(of: "/", with: "-")
                 let output = outputDirectory.appendingPathComponent("\(safeBase)-to-\(safeReplacement)-SkinReplacement.zip")
                 let bridge = Python.import("skin_replacement_bridge")
                 let response = try bridge.merge_skin_packages_json.throwing.dynamicallyCall(
                     withArguments: [base.path, replacement.path, output.path, includeArt, includeUI, includeAudio]
                 )
                 guard let data = response.description.data(using: .utf8),
                       let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       object["ok"] as? Bool == true,
                       let outputPath = object["output"] as? String,
                       FileManager.default.fileExists(atPath: outputPath),
                       let counts = object["counts"] as? [String: Any] else {
                     let detail = response.description
                     throw ConverterError.conversionFailed("Skin replacement failed: \(detail)")
                 }
                 let plan = object["skinReplacementPlan"] as? [String: Any] ?? [:]
                 let slot = plan["skinSlot"] as? [String: Any] ?? [:]
                 let wrapperSplit = plan["wrapperSplit"] as? [String: Any] ?? [:]
                 let effectNames = plan["effectNames"] as? [String: Any] ?? [:]
                 let resolvedSplits = wrapperSplit["resolvedReferences"] as? [[String: Any]] ?? []
                 let unresolvedSplits = wrapperSplit["unresolvedReferences"] as? [[String: Any]] ?? []
                 let sourcePrefixes = effectNames["sourcePrefixes"] as? [String] ?? []
                 let targetPrefixes = effectNames["targetPrefixes"] as? [String] ?? []
                 let report = REINSkinReplacementReport(
                     output: URL(fileURLWithPath: outputPath),
                     artBundleCount: counts["art"] as? Int ?? 0,
                     uiBundleCount: counts["ui"] as? Int ?? 0,
                     audioFileCount: counts["audio"] as? Int ?? 0,
                     replacementMode: object["replacementMode"] as? String ?? "path-map-only",
                     bundlePayloadInspected: object["bundlePayloadInspected"] as? Bool ?? false,
                     bundlePayloadModified: object["bundlePayloadModified"] as? Bool ?? false,
                     internalRetargetedBundleCount: object["internalRetargetedBundleCount"] as? Int ?? 0,
                     internalInspectedBundleCount: object["internalInspectedBundleCount"] as? Int ?? 0,
                     uninspectedUnityBundleCount: object["uninspectedUnityBundleCount"] as? Int ?? 0,
                     renamedPackagePathCount: object["renamedPackagePathCount"] as? Int ?? 0,
                     heroFamilyAlias: object["heroFamilyAlias"] as? [String: String],
                     retargetedDependencyCount: object["retargetedDependencyCount"] as? Int ?? 0,
                     unscannedDependencyCount: object["unscannedDependencyCount"] as? Int ?? 0,
                     targetHero: slot["hero"] as? String,
                     sourceSkinSlot: slot["sourceSkinSlot"] as? String,
                     targetSkinSlot: slot["targetSkinSlot"] as? String,
                     targetIsDefault: slot["targetIsDefault"] as? Bool ?? false,
                     wrapperCount: wrapperSplit["wrapperCount"] as? Int ?? 0,
                     splitCount: wrapperSplit["splitCount"] as? Int ?? 0,
                     resolvedSplitReferenceCount: resolvedSplits.count,
                     unresolvedSplitReferenceCount: unresolvedSplits.count,
                     resourceRedirectCount: (plan["resourceRedirects"] as? [[String: Any]] ?? []).count,
                     effectPrefixCount: Set(sourcePrefixes + targetPrefixes).count
                 )
                 DispatchQueue.main.async {
                     completion(.success(report))
                 }
             } catch {
                 DispatchQueue.main.async { completion(.failure(error)) }
             }
         }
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

        guard let resources = Bundle.main.resourceURL else {
            throw ConverterError.runtimeMissing("Hindi makita ang app resource folder.")
        }
        let appRoot = resources
            .appendingPathComponent("REINRuntime", isDirectory: true)
            .appendingPathComponent("app", isDirectory: true)
        guard FileManager.default.fileExists(
            atPath: appRoot.appendingPathComponent("3105_batch_bridge.py").path
        ) else {
            throw ConverterError.runtimeMissing("Missing 3105_batch_bridge.py in the bundled runtime.")
        }
        _ = try preparePythonBridge()

        try FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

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

            let rawBaseName = input.deletingPathExtension().lastPathComponent
            let cleanedBaseName = rawBaseName.replacingOccurrences(
                of: #"^\d+(?:sk\d+)?[\s._-]*"#,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            let baseName = cleanedBaseName.isEmpty ? rawBaseName : cleanedBaseName
            var outputURL = outputDirectory.appendingPathComponent(
                "\(baseName).3105"
            )

            var suffix = 2
            while manager.fileExists(atPath: outputURL.path) {
                outputURL = outputDirectory.appendingPathComponent(
                    "\(baseName)-\(suffix).3105"
                )
                suffix += 1
            }

            try package.write(to: outputURL, options: .atomic)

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


// MARK: - Skin Lab Art/UI Package Replacement

extension PythonConverter {
    func replaceSkinPackage(
        baseZIP: URL,
        replacementZIP: URL,
        outputZIP: URL,
        includeArt: Bool,
        includeUI: Bool,
        includeAudio: Bool = true,
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        queue.async {
            do {
                guard let resources = Bundle.main.resourceURL else {
                    throw ConverterError.runtimeMissing("Hindi makita ang app resource folder.")
                }
                let appRoot = resources
                    .appendingPathComponent("REINRuntime", isDirectory: true)
                    .appendingPathComponent("app", isDirectory: true)
                let bridgeFile = appRoot.appendingPathComponent("skin_replacement_bridge.py")
                guard FileManager.default.fileExists(atPath: bridgeFile.path) else {
                    throw ConverterError.runtimeMissing("Missing Skin Lab replacement bridge in the bundled runtime.")
                }
                _ = try self.preparePythonBridge()
                guard FileManager.default.fileExists(atPath: baseZIP.path),
                      FileManager.default.fileExists(atPath: replacementZIP.path) else {
                    throw ConverterError.conversionFailed("Both base and replacement ZIP files must be selected.")
                }

                try FileManager.default.createDirectory(at: outputZIP.deletingLastPathComponent(), withIntermediateDirectories: true)
                let bridge = Python.import("skin_replacement_bridge")
                let response = try bridge.merge_skin_packages_json.throwing.dynamicallyCall(withArguments: [
                    baseZIP.path, replacementZIP.path, outputZIP.path, includeArt, includeUI, includeAudio
                ])
                guard let data = response.description.data(using: .utf8),
                      let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      result["ok"] as? Bool == true,
                      FileManager.default.fileExists(atPath: outputZIP.path) else {
                    let detail = (try? JSONSerialization.jsonObject(with: Data(response.description.utf8)) as? [String: Any])?["error"] as? String
                    throw ConverterError.conversionFailed(detail ?? "Skin Lab returned an invalid replacement report.")
                }
                DispatchQueue.main.async { completion(.success(result)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}
