import BackgroundTasks
import Foundation

extension Notification.Name {
    static let reinBackgroundConversionRecovered = Notification.Name(
        "com.rein.mlbbconverter.background-conversion-recovered"
    )
}

/// Durable recipe for recovering a conversion after iOS terminates the app.
/// The engine currently restarts from the original input; it does not resume
/// halfway through a Unity bundle.
struct REINBackgroundConversionJob: Codable {
    var version: Int
    var id: String
    let inputPath: String
    let outputDirectoryPath: String
    let heroHeight: Double
    let heroWidth: Double
    let heroDepth: Double
    let skinScaleDocumentPath: String?
    let skinID: Int?
    let skinScalePercent: Int
    let skinScaleEntriesJSON: String
    let createZIP: Bool
    let make3105: Bool
    let make5013: Bool
    let makeWorkspace: Bool
    var startedAt: Date?

    private enum CodingKeys: String, CodingKey {
        case version, id, inputPath, outputDirectoryPath
        case heroHeight, heroWidth, heroDepth, skinScaleDocumentPath
        case skinID, skinScalePercent, skinScaleEntriesJSON
        case createZIP, make3105, make5013, makeWorkspace, startedAt
    }

    init(
        version: Int = 1,
        id: String = UUID().uuidString,
        inputPath: String,
        outputDirectoryPath: String,
        heroHeight: Double,
        heroWidth: Double,
        heroDepth: Double,
        skinScaleDocumentPath: String? = nil,
        skinID: Int? = nil,
        skinScalePercent: Int,
        skinScaleEntriesJSON: String,
        createZIP: Bool,
        make3105: Bool,
        make5013: Bool,
        makeWorkspace: Bool = false,
        startedAt: Date? = Date()
    ) {
        self.version = version
        self.id = id
        self.inputPath = inputPath
        self.outputDirectoryPath = outputDirectoryPath
        self.heroHeight = heroHeight
        self.heroWidth = heroWidth
        self.heroDepth = heroDepth
        self.skinScaleDocumentPath = skinScaleDocumentPath
        self.skinID = skinID
        self.skinScalePercent = skinScalePercent
        self.skinScaleEntriesJSON = skinScaleEntriesJSON
        self.createZIP = createZIP
        self.make3105 = make3105
        self.make5013 = make5013
        self.makeWorkspace = makeWorkspace
        self.startedAt = startedAt
    }

    /// Older durable jobs did not store makeWorkspace; treat them as the
    /// original ZIP/patch workflow instead of discarding their recovery data.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(Int.self, forKey: .version) ?? 1
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        inputPath = try values.decode(String.self, forKey: .inputPath)
        outputDirectoryPath = try values.decode(String.self, forKey: .outputDirectoryPath)
        heroHeight = try values.decode(Double.self, forKey: .heroHeight)
        heroWidth = try values.decode(Double.self, forKey: .heroWidth)
        heroDepth = try values.decode(Double.self, forKey: .heroDepth)
        skinScaleDocumentPath = try values.decodeIfPresent(String.self, forKey: .skinScaleDocumentPath)
        skinID = try values.decodeIfPresent(Int.self, forKey: .skinID)
        skinScalePercent = try values.decode(Int.self, forKey: .skinScalePercent)
        skinScaleEntriesJSON = try values.decode(String.self, forKey: .skinScaleEntriesJSON)
        createZIP = try values.decode(Bool.self, forKey: .createZIP)
        make3105 = try values.decode(Bool.self, forKey: .make3105)
        make5013 = try values.decode(Bool.self, forKey: .make5013)
        makeWorkspace = try values.decodeIfPresent(Bool.self, forKey: .makeWorkspace) ?? false
        startedAt = try values.decodeIfPresent(Date.self, forKey: .startedAt)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(version, forKey: .version)
        try values.encode(id, forKey: .id)
        try values.encode(inputPath, forKey: .inputPath)
        try values.encode(outputDirectoryPath, forKey: .outputDirectoryPath)
        try values.encode(heroHeight, forKey: .heroHeight)
        try values.encode(heroWidth, forKey: .heroWidth)
        try values.encode(heroDepth, forKey: .heroDepth)
        try values.encodeIfPresent(skinScaleDocumentPath, forKey: .skinScaleDocumentPath)
        try values.encodeIfPresent(skinID, forKey: .skinID)
        try values.encode(skinScalePercent, forKey: .skinScalePercent)
        try values.encode(skinScaleEntriesJSON, forKey: .skinScaleEntriesJSON)
        try values.encode(createZIP, forKey: .createZIP)
        try values.encode(make3105, forKey: .make3105)
        try values.encode(make5013, forKey: .make5013)
        try values.encode(makeWorkspace, forKey: .makeWorkspace)
        try values.encodeIfPresent(startedAt, forKey: .startedAt)
    }

    var elapsedSeconds: Int {
        guard let startedAt = startedAt else { return 0 }
        return max(0, Int(Date().timeIntervalSince(startedAt)))
    }
}

enum REINBackgroundConversionStore {
    private static var jobURL: URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        return support
            .appendingPathComponent("REINConversion", isDirectory: true)
            .appendingPathComponent("pending-job.json")
    }

    static func save(_ job: REINBackgroundConversionJob) throws {
        let folder = jobURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(job)
        try data.write(to: jobURL, options: .atomic)
    }

    static func load() -> REINBackgroundConversionJob? {
        guard let data = try? Data(contentsOf: jobURL) else { return nil }
        guard let job = try? JSONDecoder().decode(REINBackgroundConversionJob.self, from: data),
              FileManager.default.fileExists(atPath: job.inputPath) else {
            clear()
            return nil
        }
        return job
    }

    static func clear() {
        try? FileManager.default.removeItem(at: jobURL)
    }
}

/// BGProcessingTask is a recovery opportunity requested from iOS. It is not
/// an unlimited background-execution entitlement; iOS decides when it runs.
final class REINBackgroundConversionScheduler {
    static let shared = REINBackgroundConversionScheduler()
    static let identifier = "com.rein.mlbbconverter.background-conversion"

    private let registrationLock = NSLock()
    private var didRegister = false
    private let recoveryLock = NSLock()
    private var recoveryActive = false

    private init() {}

    func register() {
        registrationLock.lock()
        let shouldRegister = !didRegister
        didRegister = true
        registrationLock.unlock()
        guard shouldRegister else { return }

        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.identifier,
            using: nil
        ) { [weak self] task in
            guard let processingTask = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self?.handle(processingTask)
        }
    }

    func schedule() {
        let request = BGProcessingTaskRequest(identifier: Self.identifier)
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // The ordinary finite UIApplication background task remains the
            // first line of defence when iOS declines the processing request.
        }
    }

    @discardableResult
    func resumePendingJobIfNeeded(
        progress: @escaping (Double, String) -> Void,
        completion: @escaping (Result<(URL, [URL], URL?), Error>) -> Void
    ) -> Bool {
        recoveryLock.lock()
        guard !recoveryActive else {
            recoveryLock.unlock()
            return false
        }
        recoveryActive = true
        recoveryLock.unlock()

        guard let job = REINBackgroundConversionStore.load(),
              !PythonConverter.shared.isConversionActive else {
            recoveryLock.lock()
            recoveryActive = false
            recoveryLock.unlock()
            return false
        }

        PythonConverter.shared.resumePendingBackgroundConversion(
            job: job,
            progress: progress
        ) { result in
            switch result {
            case .success(let zipURL):
                DispatchQueue.global(qos: .utility).async {
                    do {
                        let finalized = try REINBackgroundOutputBuilder.finalize(
                            zipURL: zipURL,
                            job: job
                        )
                        let patchURLs = finalized.patchURLs
                        let workspaceURL = finalized.workspaceURL
                        let shouldKeepZIP = job.createZIP && !job.makeWorkspace
                        let recoveredOutputs = (shouldKeepZIP ? [zipURL.path] : [])
                            + (workspaceURL.map { [$0.path] } ?? [])
                            + patchURLs.map(\.path)
                        REINConversionHistoryStore.append(
                            REINConversionHistoryEntry(
                                sourceName: URL(fileURLWithPath: job.inputPath).lastPathComponent,
                                outcome: "Success",
                                outputPaths: recoveredOutputs,
                                elapsedSeconds: job.elapsedSeconds,
                                message: "Interrupted conversion was recovered and finalized.",
                                sourcePath: job.inputPath,
                                zipOutput: shouldKeepZIP,
                                make3105: job.make3105,
                                make5013: job.make5013,
                                makeWorkspace: job.makeWorkspace,
                                wasSkinFlow: job.skinID != nil
                            )
                        )
                        REINCompletionNotifier.send(
                            title: "REIN conversion recovered",
                            body: "\(URL(fileURLWithPath: job.inputPath).lastPathComponent) was recovered successfully."
                        )
                        if #available(iOS 16.1, *) {
                            Task { @MainActor in
                                await REINLiveActivityController.end(
                                    phase: "Recovered",
                                    progress: 100,
                                    elapsedSeconds: 0
                                )
                            }
                        }
                        REINBackgroundConversionStore.clear()
                        self.recoveryLock.lock()
                        self.recoveryActive = false
                        self.recoveryLock.unlock()
                        DispatchQueue.main.async {
                            NotificationCenter.default.post(
                                name: .reinBackgroundConversionRecovered,
                                object: nil,
                                userInfo: [
                                    "success": true,
                                    "zipPath": shouldKeepZIP ? zipURL.path : "",
                                    "patchPaths": patchURLs.map(\.path),
                                    "createZIP": shouldKeepZIP,
                                    "workspacePath": workspaceURL?.path ?? ""
                                ]
                            )
                            completion(.success((zipURL, patchURLs, workspaceURL)))
                        }
                    } catch {
                        // Keep the converted ZIP as a recovery output even if
                        // optional patch packaging fails.
                        let keptZIP = FileManager.default.fileExists(atPath: zipURL.path)
                        let recoveryOutcome = keptZIP ? "Partial" : "Failed"
                        let recoveryOutputs = keptZIP ? [zipURL.path] : []
                        REINConversionHistoryStore.append(
                            REINConversionHistoryEntry(
                                sourceName: URL(fileURLWithPath: job.inputPath).lastPathComponent,
                                outcome: recoveryOutcome,
                                outputPaths: recoveryOutputs,
                                elapsedSeconds: job.elapsedSeconds,
                                message: "Recovery completed the conversion, but final packaging failed: \(error.localizedDescription)",
                                sourcePath: job.inputPath,
                                zipOutput: job.createZIP,
                                make3105: job.make3105,
                                make5013: job.make5013,
                                makeWorkspace: job.makeWorkspace,
                                wasSkinFlow: job.skinID != nil
                            )
                        )
                        REINCompletionNotifier.send(
                            title: "REIN conversion \(recoveryOutcome.lowercased())",
                            body: "\(URL(fileURLWithPath: job.inputPath).lastPathComponent): \(error.localizedDescription)"
                        )
                        if #available(iOS 16.1, *) {
                            Task { @MainActor in
                                await REINLiveActivityController.end(
                                    phase: recoveryOutcome,
                                    progress: keptZIP ? 80 : 0,
                                    elapsedSeconds: 0
                                )
                            }
                        }
                        REINBackgroundConversionStore.clear()
                        self.recoveryLock.lock()
                        self.recoveryActive = false
                        self.recoveryLock.unlock()
                        DispatchQueue.main.async {
                            NotificationCenter.default.post(
                                name: .reinBackgroundConversionRecovered,
                                object: nil,
                                userInfo: ["success": false, "error": error.localizedDescription]
                            )
                            completion(.failure(error))
                        }
                    }
                }

            case .failure(let error):
                REINConversionHistoryStore.append(
                    REINConversionHistoryEntry(
                        sourceName: URL(fileURLWithPath: job.inputPath).lastPathComponent,
                        outcome: "Failed",
                        outputPaths: [],
                        elapsedSeconds: job.elapsedSeconds,
                        message: "Interrupted conversion recovery failed: \(error.localizedDescription)",
                        sourcePath: job.inputPath,
                        zipOutput: job.createZIP,
                        make3105: job.make3105,
                        make5013: job.make5013,
                        makeWorkspace: job.makeWorkspace,
                        wasSkinFlow: job.skinID != nil
                    )
                )
                REINCompletionNotifier.send(
                    title: "REIN conversion recovery failed",
                    body: "\(URL(fileURLWithPath: job.inputPath).lastPathComponent): \(error.localizedDescription)"
                )
                if #available(iOS 16.1, *) {
                    Task { @MainActor in
                        await REINLiveActivityController.end(
                            phase: "Recovery failed",
                            progress: 0,
                            elapsedSeconds: 0
                        )
                    }
                }
                REINBackgroundConversionStore.clear()
                self.recoveryLock.lock()
                self.recoveryActive = false
                self.recoveryLock.unlock()
                NotificationCenter.default.post(
                    name: .reinBackgroundConversionRecovered,
                    object: nil,
                    userInfo: ["success": false, "error": error.localizedDescription]
                )
                completion(.failure(error))
            }
        }
        return true
    }

    private func handle(_ task: BGProcessingTask) {
        // Keep a replacement request queued in case iOS expires this attempt.
        schedule()

        let finishLock = NSLock()
        var didFinish = false
        let finish: (Bool) -> Void = { success in
            finishLock.lock()
            let shouldFinish = !didFinish
            didFinish = true
            finishLock.unlock()
            if shouldFinish {
                task.setTaskCompleted(success: success)
            }
        }

        task.expirationHandler = {
            // Do not delete the durable job record. If iOS terminates this
            // process, the next processing opportunity can restart the job.
            finish(false)
        }

        guard REINBackgroundConversionStore.load() != nil else {
            finish(true)
            return
        }

        if PythonConverter.shared.isConversionActive {
            PythonConverter.shared.whenCurrentConversionFinishes {
                finish(true)
            }
            return
        }

        let started = resumePendingJobIfNeeded(
            progress: { _, _ in }
        ) { result in
            switch result {
            case .success:
                finish(true)
            case .failure:
                finish(false)
            }
        }
        if !started {
            finish(false)
        }
    }
}

private enum REINBackgroundOutputBuilder {
    private static func uniqueOutputURL(
        in directory: URL,
        name: String,
        fileExtension: String,
        fileManager: FileManager
    ) -> URL {
        var candidate = directory.appendingPathComponent(name)
            .appendingPathExtension(fileExtension)
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(name) (\(suffix))")
                .appendingPathExtension(fileExtension)
            suffix += 1
        }
        return candidate
    }

    static func finalize(
        zipURL: URL,
        job: REINBackgroundConversionJob
    ) throws -> (patchURLs: [URL], workspaceURL: URL?) {
        let sourceRoot = zipURL.deletingPathExtension()
        var patchURLs: [URL] = []
        let manager = FileManager.default
        guard manager.fileExists(atPath: sourceRoot.path) else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }

        if job.make3105 || job.make5013 {
            let files = try replacementAssets(in: sourceRoot)
            guard !files.isEmpty else {
                throw REIN3105PatchWriter.WriterError.invalidInput
            }

            let documents = manager.urls(
                for: .documentDirectory,
                in: .userDomainMask
            )[0]
            let patchDirectory = documents.appendingPathComponent(
                "Patches",
                isDirectory: true
            )
            try manager.createDirectory(
                at: patchDirectory,
                withIntermediateDirectories: true
            )
            let patchName = zipURL.deletingPathExtension().lastPathComponent
            let safeName = patchName
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "\\", with: "_")

            if job.make3105 {
                let patchURL = uniqueOutputURL(
                    in: patchDirectory,
                    name: safeName,
                    fileExtension: "3105",
                    fileManager: manager
                )
                try REIN3105PatchWriter.create(
                    name: patchName,
                    bundleID: "com.mobile.legends",
                    targetFolder: "",
                    files: files,
                    outputURL: patchURL,
                    sourceRoot: sourceRoot
                )
                patchURLs.append(patchURL)
            }

            if job.make5013 {
                let patchURL = patchDirectory.appendingPathComponent(safeName + ".5013")
                try? manager.removeItem(at: patchURL)
                try REIN5013PatchWriter.create(
                    name: patchName,
                    bundleID: "com.mobile.legends",
                    files: files,
                    outputURL: patchURL,
                    sourceRoot: sourceRoot
                )
                let checked = try REIN5013PatchWriter.inspect(patchURL)
                guard checked.rules > 0 else {
                    throw REIN5013PatchWriter.WriterError.invalidPackage
                }
                patchURLs.append(patchURL)
            }
        }

        var workspaceURL: URL?
        if job.makeWorkspace {
            let documents = manager.urls(
                for: .documentDirectory,
                in: .userDomainMask
            )[0]
            workspaceURL = try REIN3105WorkspaceExporter.export(
                from: sourceRoot,
                named: zipURL.deletingPathExtension().lastPathComponent,
                documentsDirectory: documents,
                fileManager: manager
            )
            try? manager.removeItem(at: zipURL)
        } else if !job.createZIP {
            try? manager.removeItem(at: zipURL)
            try? manager.removeItem(at: sourceRoot)
        }
        return (patchURLs, workspaceURL)
    }

    private static func replacementAssets(in root: URL) throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: root.path, isDirectory: &isDirectory),
              isDirectory.boolValue,
              let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
              ) else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }

        var files: [URL] = []
        while let item = enumerator.nextObject() as? URL {
            let isUnityBundle = item.pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame
            let components = item.standardizedFileURL.path
                .replacingOccurrences(of: root.standardizedFileURL.path + "/", with: "")
                .split(separator: "/")
                .map(String.init)

            var hasExplicitAndroidPlatform = false
            if let categoryIndex = components.firstIndex(where: {
                ["art", "ui", "document", "audio"].contains($0.lowercased())
            }), categoryIndex + 1 < components.count {
                hasExplicitAndroidPlatform = components[categoryIndex + 1]
                    .caseInsensitiveCompare("Android") == .orderedSame
            }

            let isAudioAsset = components.contains(where: {
                ["audio", "audio-ios", "audio-ios-bnk"].contains($0.lowercased())
            })
            guard (isUnityBundle || isAudioAsset), !hasExplicitAndroidPlatform else {
                continue
            }

            let values = try item.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                continue
            }
            files.append(item)
        }
        files.sort { $0.path < $1.path }
        return files
    }
}
