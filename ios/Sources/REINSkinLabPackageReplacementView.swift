import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum SkinReplacementPickerTarget: Equatable {
    case base
    case replacement
}

private enum SkinReplacementFlowStage: Equatable {
    case idle
    case preparing
    case converting
    case matching
    case checking
    case ready
    case failed
}

private struct SkinReplacementShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

private enum SkinReplacementSheet: Identifiable {
    case share(SkinReplacementShareFile)
    case picker(SkinReplacementPickerTarget)

    var id: String {
        switch self {
        case .share(let file):
            return "share-\(file.id.uuidString)"
        case .picker(let target):
            return "picker-\(target)"
        }
    }
}

struct REINSkinLabPackageReplacementView: View {
    @State private var baseZIP: URL?
    @State private var replacementZIP: URL?
    @State private var activeSheet: SkinReplacementSheet?
    @State private var pickerTarget: SkinReplacementPickerTarget = .base
    @State private var isProcessing = false
    @State private var isImportingZIP = false
    @State private var stage: SkinReplacementFlowStage = .idle
    @State private var outputZIP: URL?
    @State private var restoreZIP: URL?
    @State private var recentSkinDownloads: [URL] = []
    @State private var showDetails = false
    @State private var report = "Pumili ng target/owned skin ZIP, pagkatapos ng donor skin ZIP."
    @State private var errorMessage: String?

    private let presetDescription: String?

    init(baseZIP: URL? = nil, replacementZIP: URL? = nil, presetDescription: String? = nil) {
        self._baseZIP = State(initialValue: baseZIP)
        self._replacementZIP = State(initialValue: replacementZIP)
        self.presetDescription = presetDescription
    }

    private let includeArt = true
    private let includeUI = true
    private let includeAudio = true
    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var replacementDiagnosticsURL: URL {
        documents
            .appendingPathComponent("Converted", isDirectory: true)
            .appendingPathComponent("conversion_diagnostics.log")
    }

    private func appendReplacementDiagnostic(_ message: String) {
        do {
            try FileManager.default.createDirectory(
                at: replacementDiagnosticsURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !FileManager.default.fileExists(atPath: replacementDiagnosticsURL.path) {
                FileManager.default.createFile(
                    atPath: replacementDiagnosticsURL.path,
                    contents: nil
                )
            }
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let data = Data("\(timestamp) SWIFT: SKIN_REPLACEMENT \(message)\n".utf8)
            let handle = try FileHandle(forWritingTo: replacementDiagnosticsURL)
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
            try handle.synchronize()
            try handle.close()
        } catch {
            // Diagnostics must never block the replacement flow.
        }
    }

    private var skinDownloadsDirectories: [URL] {
        let root = documents.appendingPathComponent("REINDownloads", isDirectory: true)
        return [
            root,
            root.appendingPathComponent("NIXVault", isDirectory: true)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("IMPORT SKIN  •  REPLACEMENT WORKSPACE")
                        .font(.system(size: 11, weight: .black))
                        .tracking(0.45)
                        .foregroundColor(accent)
                    Text("Unang piliin ang TARGET / BASE ZIP ng skin na pag-aari mo—pinakamainam ang native iOS Art/UI files nito. Pangalawa ang DONOR / SOURCE skin ZIP. Kapag Android ang donor, iko-convert muna ito sa iOS bago ilipat ang model, effects, portraits at sound banks sa target skin slot. Hihinto kapag walang tunay na hero model o ambiguous ang mapping.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.63))
                        .fixedSize(horizontal: false, vertical: true)
                    if let presetDescription, !presetDescription.isEmpty {
                        Label("UPGRADE CATALOG: \(presetDescription)", systemImage: "sparkles")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.green)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial)
                .background(panel.opacity(0.72))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.10), lineWidth: 1))

                inputCard(
                    title: "TARGET SKIN SLOT",
                    description: "Tap to choose ZIP",
                    file: baseZIP,
                    icon: "archivebox"
                ) {
                    openZIPPicker(for: .base)
                }

                inputCard(
                    title: "IMPORT SKIN",
                    description: "Tap to choose ZIP",
                    file: replacementZIP,
                    icon: "shippingbox"
                ) {
                    openZIPPicker(for: .replacement)
                }

                VStack(alignment: .leading, spacing: 9) {
                    Text("RECENT DOWNLOADED SKIN ZIPS")
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.45)
                        .foregroundColor(accent)

                    if recentSkinDownloads.isEmpty {
                        Text("Walang downloaded ZIP. Mag-download muna sa Skin Browser o NIX Vault.")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.gray)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(11)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    } else {
                        VStack(spacing: 7) {
                            ForEach(recentSkinDownloads, id: \.path) { item in
                                Button {
                                    importLocalSkinZIP(item)
                                } label: {
                                    HStack(spacing: 9) {
                                        Image(systemName: "doc.zipper")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundColor(accent)
                                        Text(item.lastPathComponent)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text("USE ZIP")
                                            .font(.system(size: 8, weight: .black))
                                            .foregroundColor(accent)
                                    }
                                    .padding(11)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.ultraThinMaterial)
                                    .background(panel.opacity(0.68))
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.08), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .disabled(isProcessing || isImportingZIP)
                            }
                        }
                    }
                }
                .padding(.top, 3)

                Button {
                    runReplacement()
                } label: {
                    HStack(spacing: 8) {
                        if isProcessing {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(isProcessing ? "WORKING..." : "REPLACE SKIN → iOS ZIP")
                            .font(.system(size: 11, weight: .black))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(canStart ? accent : accent.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
                .disabled(!canStart)

                progressPanel

                if let outputZIP {
                    Button {
                        activeSheet = .share(SkinReplacementShareFile(url: outputZIP))
                    } label: {
                        Label("SHARE READY ZIP", systemImage: "square.and.arrow.up")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(Color(red: 0.12, green: 0.38, blue: 0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }

                if let restoreZIP {
                    Button {
                        activeSheet = .share(SkinReplacementShareFile(url: restoreZIP))
                    } label: {
                        Label("SHARE ORIGINAL / RESTORE ZIP", systemImage: "arrow.uturn.backward")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }

                DisclosureGroup(isExpanded: $showDetails) {
                    Text(report)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)

                    Text("Ginagamit ng REIN ang archive paths at skin identifiers para itugma ang Art/UI bundles. Hindi file size ang matching key. Ang matching Audio BNK files ay kinokopya nang unchanged. Hindi binabago ang original ZIP.")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)

                    Button {
                        activeSheet = .share(SkinReplacementShareFile(url: replacementDiagnosticsURL))
                    } label: {
                        Label("SHARE REPLACEMENT DIAGNOSTICS", systemImage: "doc.text.magnifyingglass")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                    .disabled(!FileManager.default.fileExists(atPath: replacementDiagnosticsURL.path))
                } label: {
                    Label("Details and diagnostics", systemImage: "text.alignleft")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                }
                .tint(accent)
                .padding(11)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial)
        .background(Color(red: 0.018, green: 0.022, blue: 0.03).opacity(0.92))
        .onAppear {
            appendReplacementDiagnostic("SCREEN_OPENED")
            refreshNIXDownloads()
        }
        .onReceive(NotificationCenter.default.publisher(
            for: UIApplication.didReceiveMemoryWarningNotification
        )) { _ in
            appendReplacementDiagnostic("MEMORY_WARNING_RECEIVED")
        }
        .onChange(of: errorMessage) { value in
            if value != nil { REINSoundEffects.shared.play(.error) }
        }
        .sheet(item: $activeSheet) { item in
            switch item {
            case .share(let file):
                ActivityView(activityItems: [file.url])
            case .picker(let target):
                SkinReplacementDocumentPicker(target: target) { result in
                    activeSheet = nil
                    handlePick(result, target: target)
                }
                .ignoresSafeArea()
            }
        }
        .alert("Skin Replacement Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var canStart: Bool {
        !isProcessing && !isImportingZIP && baseZIP != nil && replacementZIP != nil
    }

    private var progressPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("REPLACEMENT PROGRESS")
                    .font(.system(size: 9, weight: .black))
                    .tracking(0.5)
                    .foregroundColor(accent)
                Spacer()
                Text(stageLabel)
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(stage == .failed ? .red : .white.opacity(0.7))
            }

            HStack(spacing: 5) {
                progressDot(title: "PREPARE", done: stageOrder > 1, active: stage == .preparing || stage == .converting)
                progressConnector(done: stageOrder > 1)
                progressDot(title: "REPLACE", done: stageOrder > 2, active: stage == .matching)
                progressConnector(done: stageOrder > 2)
                progressDot(title: "CHECK", done: stage == .ready, active: stage == .checking)
            }

            Text(report)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var stageOrder: Int {
        switch stage {
        case .idle: return 0
        case .preparing: return 1
        case .converting: return 1
        case .matching: return 2
        case .checking: return 3
        case .ready: return 4
        case .failed: return 0
        }
    }

    private var stageLabel: String {
        switch stage {
        case .idle: return "READY"
        case .preparing: return "PREPARING"
        case .converting: return "CONVERTING"
        case .matching: return "REPLACING"
        case .checking: return "FILE CHECK"
        case .ready: return "COMPLETE"
        case .failed: return "STOPPED"
        }
    }

    private func progressDot(title: String, done: Bool, active: Bool) -> some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(done || active ? accent : Color.white.opacity(0.12))
                    .frame(width: 21, height: 21)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                } else {
                    Circle()
                        .fill(active ? Color.white : Color.clear)
                        .frame(width: 6, height: 6)
                }
            }
            Text(title)
                .font(.system(size: 7, weight: .black))
                .foregroundColor(done || active ? .white : .gray)
        }
        .frame(minWidth: 48)
    }

    private func progressConnector(done: Bool) -> some View {
        Rectangle()
            .fill(done ? accent : Color.white.opacity(0.14))
            .frame(height: 2)
            .padding(.bottom, 13)
    }

    private func inputCard(
        title: String,
        description: String,
        file: URL?,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(accent)
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                    Text(file?.lastPathComponent ?? description)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(file == nil ? .gray : .white.opacity(0.85))
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: file == nil ? "folder" : "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(file == nil ? .gray : accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(panel)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(file == nil ? Color.white.opacity(0.08) : accent.opacity(0.5), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(isProcessing || isImportingZIP)
    }

    private func openZIPPicker(for target: SkinReplacementPickerTarget) {
        guard !isProcessing, !isImportingZIP else { return }
        REINSoundEffects.shared.play(.tap)
        pickerTarget = target
        activeSheet = .picker(target)
    }

    private func refreshNIXDownloads() {
        let directories = skinDownloadsDirectories
        DispatchQueue.global(qos: .utility).async {
            let keys: Set<URLResourceKey> = [.contentModificationDateKey]
            let files = directories.flatMap { directory in
                (try? FileManager.default.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: Array(keys),
                    options: [.skipsHiddenFiles]
                )) ?? []
            }
            var seen = Set<String>()
            let recent = files
                .filter { $0.pathExtension.lowercased() == "zip" }
                .filter { seen.insert($0.standardizedFileURL.path).inserted }
                .sorted {
                    let left = (try? $0.resourceValues(forKeys: keys).contentModificationDate) ?? .distantPast
                    let right = (try? $1.resourceValues(forKeys: keys).contentModificationDate) ?? .distantPast
                    return left > right
                }
                .prefix(8)
                .map { $0 }
            DispatchQueue.main.async {
                recentSkinDownloads = recent
            }
        }
    }

    private func importLocalSkinZIP(_ source: URL) {
        REINSoundEffects.shared.play(.tap)
        beginZIPImport(source, target: .replacement)
    }

    private func handlePick(
        _ result: Result<[URL], Error>,
        target: SkinReplacementPickerTarget
    ) {
        let selectedURLs: [URL]
        do {
            selectedURLs = try result.get()
        } catch {
            let nsError = error as NSError
            if error is CancellationError || nsError.code == NSUserCancelledError {
                return
            }
            stage = .failed
            errorMessage = error.localizedDescription
            return
        }
        // An empty result is a user cancellation, not a conversion error.
        guard let source = selectedURLs.first else { return }
        beginZIPImport(source, target: target)
    }

    private func beginZIPImport(
        _ source: URL,
        target: SkinReplacementPickerTarget
    ) {
        guard !isProcessing, !isImportingZIP else { return }
        guard source.pathExtension.lowercased() == "zip" else {
            stage = .failed
            errorMessage = "Pumili ng .zip file. Ipinapakita ng Files ang lahat ng file para hindi maitago ang ZIP ng provider."
            return
        }

        isImportingZIP = true
        report = "Importing ZIP safely..."
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let imported = try copyIntoImports(source)
                DispatchQueue.main.async {
                    let expanded = ByteCountFormatter.string(
                        fromByteCount: Int64(imported.expandedBytes),
                        countStyle: .file
                    )
                    switch target {
                    case .base:
                        baseZIP = imported.url
                        report = "Base ZIP verified: \(imported.url.lastPathComponent) • \(imported.fileCount) files • \(expanded)"
                    case .replacement:
                        replacementZIP = imported.url
                        report = "Replacement ZIP verified: \(imported.url.lastPathComponent) • \(imported.fileCount) files • \(expanded)"
                    }
                    isImportingZIP = false
                    REINSoundEffects.shared.play(.imported)
                    outputZIP = nil
                    restoreZIP = nil
                    stage = .idle
                    refreshNIXDownloads()
                }
            } catch {
                appendReplacementDiagnostic("ZIP_IMPORT_FAILED target=\(target) file=\(source.lastPathComponent) error=\(error.localizedDescription)")
                DispatchQueue.main.async {
                    isImportingZIP = false
                    stage = .failed
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func copyIntoImports(_ source: URL) throws -> (url: URL, fileCount: Int, expandedBytes: UInt64) {
        guard source.pathExtension.lowercased() == "zip" else {
            throw NSError(
                domain: "REINSkinReplacement",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Pumili ng .zip file."]
            )
        }
        let access = source.startAccessingSecurityScopedResource()
        defer {
            if access { source.stopAccessingSecurityScopedResource() }
        }

        let folder = documents
            .appendingPathComponent("SkinLab", isDirectory: true)
            .appendingPathComponent("Imports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let destination = folder.appendingPathComponent("\(UUID().uuidString)-\(source.lastPathComponent)")
        var coordinationError: NSError?
        var copyError: Error?

        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
            do {
                let values = try coordinatedURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true,
                      let size = values.fileSize, size > 0,
                      size <= 1024 * 1024 * 1024 else {
                    throw NSError(
                        domain: "REINSkinReplacement",
                        code: 4,
                        userInfo: [NSLocalizedDescriptionKey: "ZIP file is empty, not a regular file, or larger than the 1 GB safety limit."]
                    )
                }
                try FileManager.default.copyItem(at: coordinatedURL, to: destination)
            } catch {
                copyError = error
            }
        }

        if let coordinationError {
            try? FileManager.default.removeItem(at: destination)
            throw coordinationError
        }
        if let copyError {
            try? FileManager.default.removeItem(at: destination)
            throw copyError
        }
        do {
            let handle = try FileHandle(forReadingFrom: destination)
            defer { try? handle.close() }
            let signature = try handle.read(upToCount: 4) ?? Data()
            guard signature.count >= 4,
                  signature[signature.startIndex] == 0x50,
                  signature[signature.index(after: signature.startIndex)] == 0x4B else {
                throw NSError(
                    domain: "REINSkinReplacement",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid ZIP archive: hindi tugma ang ZIP file signature."]
                )
            }

            // Validate the central directory, safe paths, expanded-size limits,
            // regular entries and each member CRC before handing the ZIP to UnityPy.
            let preflight = try REINSkinZIPPreflight.inspect(at: destination)
            return (
                url: destination,
                fileCount: preflight.fileCount,
                expandedBytes: preflight.expandedBytes
            )
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    private func runReplacement() {
        guard let baseZIP, let replacementZIP else { return }
        guard baseZIP.standardizedFileURL != replacementZIP.standardizedFileURL else {
            stage = .failed
            errorMessage = "Pumili ng magkaibang original at replacement ZIP."
            return
        }
        guard !isProcessing else { return }

        REINSoundEffects.shared.play(.conversionStarted)
        isProcessing = true
        stage = .preparing
        outputZIP = nil
        restoreZIP = nil
        errorMessage = nil
        report = "Sinusuri ang target at donor platforms bago simulan ang conversion..."
        appendReplacementDiagnostic(
            "START base=\(baseZIP.lastPathComponent) donor=\(replacementZIP.lastPathComponent)"
        )
        appendReplacementDiagnostic("DETECT_BASE_PLATFORM_BEGIN")

        REINSkinReplacementEngine.shared.detectPlatform(of: baseZIP) { baseResult in
            switch baseResult {
            case .success(let basePlatform):
                appendReplacementDiagnostic("DETECT_BASE_PLATFORM_OK platform=\(basePlatform)")
                guard basePlatform == "android" || basePlatform == "ios" else {
                    appendReplacementDiagnostic("DETECT_BASE_PLATFORM_UNSUPPORTED platform=\(basePlatform)")
                    isProcessing = false
                    stage = .failed
                    report = "Hindi suportado ang platform ng base ZIP."
                    errorMessage = "Pumili ng valid na ZIP bilang Target/Base package."
                    return
                }

                appendReplacementDiagnostic("DETECT_DONOR_PLATFORM_BEGIN")
                REINSkinReplacementEngine.shared.detectPlatform(of: replacementZIP) { replacementResult in
                    switch replacementResult {
                    case .success(let replacementPlatform):
                        appendReplacementDiagnostic("DETECT_DONOR_PLATFORM_OK platform=\(replacementPlatform)")
                        if basePlatform == "ios" && replacementPlatform == "android" {
                            // Verde-style flow: convert the Android donor first,
                            // then retarget its iOS bundles onto the user's owned
                            // iOS skin slot. Never overlay Android bundles into iOS.
                            beginReplacement(
                                baseZIP: baseZIP,
                                replacementZIP: replacementZIP,
                                platform: "ios-target-android-donor"
                            )
                        } else if basePlatform == "android" && replacementPlatform == "android" {
                            // Preserve the existing Android-to-Android path for
                            // users who selected an Android target package.
                            beginReplacement(
                                baseZIP: baseZIP,
                                replacementZIP: replacementZIP,
                                platform: "android-base"
                            )
                        } else if basePlatform == "ios" && replacementPlatform == "ios" {
                            beginReplacement(
                                baseZIP: baseZIP,
                                replacementZIP: replacementZIP,
                                platform: "ios"
                            )
                        } else {
                            isProcessing = false
                            stage = .failed
                            report = "Hindi tugma ang target at donor platforms."
                            errorMessage = "Supported: iOS owned-skin target + Android/iOS donor, o Android target + Android donor. Hindi puwedeng direktang ilipat ang Android assets sa iOS nang walang conversion."
                        }
                    case .failure(let error):
                        appendReplacementDiagnostic("DETECT_DONOR_PLATFORM_FAILED error=\(error.localizedDescription)")
                        isProcessing = false
                        stage = .failed
                        report = "Hindi ligtas matukoy ang replacement ZIP. Walang conversion o replacement na sinimulan."
                        errorMessage = error.localizedDescription
                    }
                }

            case .failure(let error):
                appendReplacementDiagnostic("DETECT_BASE_PLATFORM_FAILED error=\(error.localizedDescription)")
                isProcessing = false
                stage = .failed
                report = "Hindi ligtas matukoy ang Target/Base ZIP. Walang replacement na sinimulan."
                errorMessage = error.localizedDescription
            }
        }
    }

    private func beginReplacement(
        baseZIP: URL,
        replacementZIP: URL,
        platform: String
    ) {
        appendReplacementDiagnostic(
            "RESTORE_COPY_BEGIN mode=\(platform) base=\(baseZIP.lastPathComponent) donor=\(replacementZIP.lastPathComponent)"
        )
        let root = documents.appendingPathComponent("SkinReplacement", isDirectory: true)
        let work = root
            .appendingPathComponent("Work", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let outputFolder = root.appendingPathComponent("Output", isDirectory: true)
        let name = baseZIP.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "[^A-Za-z0-9._-]+", with: "_", options: .regularExpression)
        let token = String(UUID().uuidString.prefix(8))
        let output = outputFolder.appendingPathComponent("\(name)-REIN-Replacement-\(token).zip")
        let restore = outputFolder.appendingPathComponent("Restore-\(name)-\(token).zip")

        stage = .preparing
        report = "Preparing the original restore ZIP without blocking the screen..."
        DispatchQueue.global(qos: .utility).async {
            do {
                try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
                try FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: baseZIP, to: restore)
                DispatchQueue.main.async {
                    appendReplacementDiagnostic("RESTORE_COPY_OK file=\(restore.lastPathComponent)")
                    restoreZIP = restore
                    continueReplacementAfterRestore(
                        baseZIP: baseZIP,
                        replacementZIP: replacementZIP,
                        platform: platform,
                        work: work,
                        output: output
                    )
                }
            } catch {
                appendReplacementDiagnostic("RESTORE_COPY_FAILED error=\(error.localizedDescription)")
                DispatchQueue.main.async {
                    isProcessing = false
                    stage = .failed
                    report = "Could not prepare a restore copy. No replacement was started."
                    errorMessage = error.localizedDescription
                    DispatchQueue.global(qos: .utility).async {
                        try? FileManager.default.removeItem(at: work)
                    }
                }
            }
        }
    }

    private func continueReplacementAfterRestore(
        baseZIP: URL,
        replacementZIP: URL,
        platform: String,
        work: URL,
        output: URL
    ) {
        if platform == "ios" {
            appendReplacementDiagnostic("PATH_IOS_TARGET_IOS_DONOR")
            stage = .matching
            report = "iOS-ready replacement detected. Skipping Android conversion..."
            mergeReplacement(
                base: baseZIP,
                donor: replacementZIP,
                output: output,
                didConvert: false,
                workDirectory: work
            )
            return
        }

        if platform == "android-base" {
            appendReplacementDiagnostic("PATH_ANDROID_BASE_TO_IOS")
            mergeAndroidThenConvertToIOS(
                base: baseZIP,
                donor: replacementZIP,
                output: output,
                workDirectory: work
            )
            return
        }

        let convertedFolder = work.appendingPathComponent("Converted", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: convertedFolder, withIntermediateDirectories: true)
        } catch {
            isProcessing = false
            stage = .failed
            report = "Could not create the conversion workspace."
            errorMessage = error.localizedDescription
            DispatchQueue.global(qos: .utility).async {
                try? FileManager.default.removeItem(at: work)
            }
            return
        }

        appendReplacementDiagnostic("ANDROID_DONOR_CONVERSION_BEGIN")
        stage = .converting
        report = "Converting the Android donor to iOS before target-slot replacement..."
        PythonConverter.shared.convert(
            input: replacementZIP,
            outputDirectory: convertedFolder,
            heroHeight: 1.0,
            heroWidth: 1.0,
            heroDepth: 1.0,
            progress: { value, message in
                stage = .converting
                report = "Convert \(Int(value))% — \(message)"
            }
        ) { result in
            switch result {
            case .success(let convertedZIP):
                appendReplacementDiagnostic("ANDROID_DONOR_CONVERSION_OK file=\(convertedZIP.lastPathComponent)")
                stage = .matching
                report = "Donor conversion complete. Mapping the converted assets onto the selected iOS skin slot..."
                mergeReplacement(
                    base: baseZIP,
                    donor: convertedZIP,
                    output: output,
                    didConvert: true,
                    workDirectory: work
                )
            case .failure(let error):
                appendReplacementDiagnostic("ANDROID_DONOR_CONVERSION_FAILED error=\(error.localizedDescription)")
                isProcessing = false
                stage = .failed
                report = "Conversion stopped. The original ZIP remains unchanged."
                errorMessage = error.localizedDescription
                DispatchQueue.global(qos: .utility).async {
                    try? FileManager.default.removeItem(at: work)
                }
            }
        }
    }

    private func mergeAndroidThenConvertToIOS(
        base: URL,
        donor: URL,
        output: URL,
        workDirectory: URL
    ) {
        let mergedFolder = workDirectory.appendingPathComponent("AndroidMerged", isDirectory: true)
        let convertedFolder = workDirectory.appendingPathComponent("Converted", isDirectory: true)
        let mergedZIP = mergedFolder.appendingPathComponent("SkinReplacement-Merged-Android.zip")

        do {
            try FileManager.default.createDirectory(at: mergedFolder, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: convertedFolder, withIntermediateDirectories: true)
        } catch {
            failReplacement("Could not create the Android replacement workspace.", error: error, workDirectory: workDirectory)
            return
        }

        appendReplacementDiagnostic("ANDROID_BASE_REPLACEMENT_BEGIN")
        stage = .matching
        report = "Inspecting Unity bundles and retargeting model/effect names, skill references and dependencies..."
        REINSkinReplacementEngine.shared.replace(
            base: base,
            donor: donor,
            output: mergedZIP,
            includeArt: includeArt,
            includeUI: includeUI,
            includeAudio: includeAudio
        ) { result in
            switch result {
            case .failure(let error):
                failReplacement(
                    "Android skin replacement stopped. The original ZIP and restore copy are unchanged.",
                    error: error,
                    workDirectory: workDirectory
                )
            case .success(let data):
                removeGeneratedRestore(data)
                stage = .converting
                report = "Android target and donor assets replaced and checked. Converting the merged package to iOS..."
                PythonConverter.shared.convert(
                    input: mergedZIP,
                    outputDirectory: convertedFolder,
                    heroHeight: 1.0,
                    heroWidth: 1.0,
                    heroDepth: 1.0,
                    progress: { value, message in
                        stage = .converting
                        report = "iOS conversion \(Int(value))% — \(message)"
                    }
                ) { conversionResult in
                    switch conversionResult {
                    case .success(let convertedZIP):
                        do {
                            if FileManager.default.fileExists(atPath: output.path) {
                                try FileManager.default.removeItem(at: output)
                            }
                            try FileManager.default.copyItem(at: convertedZIP, to: output)
                            finishReplacement(
                                data: data,
                                output: output,
                                didConvert: true
                            )
                            DispatchQueue.global(qos: .utility).async {
                                try? FileManager.default.removeItem(at: workDirectory)
                            }
                        } catch {
                            failReplacement(
                                "The iOS-converted ZIP could not be moved into the output folder.",
                                error: error,
                                workDirectory: workDirectory
                            )
                        }
                    case .failure(let error):
                        failReplacement(
                            "The merged Android package could not be converted to iOS. The original ZIP and restore copy are unchanged.",
                            error: error,
                            workDirectory: workDirectory
                        )
                    }
                }
            }
        }
    }

    private func mergeReplacement(
        base: URL,
        donor: URL,
        output: URL,
        didConvert: Bool,
        workDirectory: URL?
    ) {
        stage = .checking
        report = "Inspecting Unity bundles and retargeting internal model/effect names, skill references and package paths..."
        appendReplacementDiagnostic(
            "MERGE_BEGIN base=\(base.lastPathComponent) donor=\(donor.lastPathComponent) converted=\(didConvert)"
        )
        REINSkinReplacementEngine.shared.replace(
            base: base,
            donor: donor,
            output: output,
            includeArt: includeArt,
            includeUI: includeUI,
            includeAudio: includeAudio
        ) { result in
            if let workDirectory {
                DispatchQueue.global(qos: .utility).async {
                    try? FileManager.default.removeItem(at: workDirectory)
                }
            }
            switch result {
            case .success(let data):
                appendReplacementDiagnostic("MERGE_OK output=\(output.lastPathComponent)")
                removeGeneratedRestore(data)
                finishReplacement(data: data, output: output, didConvert: didConvert)
            case .failure(let error):
                appendReplacementDiagnostic("MERGE_FAILED error=\(error.localizedDescription)")
                failReplacement(
                    "Replacement stopped. No partial output was accepted. The original ZIP and restore copy are unchanged.",
                    error: error,
                    workDirectory: nil
                )
            }
        }
    }

    private func removeGeneratedRestore(_ data: [String: Any]) {
        guard let path = data["restoreOutput"] as? String else { return }
        let generated = URL(fileURLWithPath: path).standardizedFileURL
        if generated != restoreZIP?.standardizedFileURL {
            try? FileManager.default.removeItem(at: generated)
        }
    }

    private func finishReplacement(
        data: [String: Any],
        output: URL,
        didConvert: Bool
    ) {
        appendReplacementDiagnostic("COMPLETE output=\(output.lastPathComponent)")
        REINSoundEffects.shared.play(.completed)
        isProcessing = false
        stage = .ready
        outputZIP = output
        let replaced = data["replacedBundles"] as? Int ?? 0
        let added = data["addedBundleCount"] as? Int ?? 0
        let counts = data["counts"] as? [String: Int] ?? [:]
        let renamedAudioPaths = (data["retargetedAudioPaths"] as? [[String: Any]] ?? []).count
        let renamedPackagePaths = data["renamedPackagePathCount"] as? Int ?? 0
        let familyAlias = data["heroFamilyAlias"] as? [String: String] ?? [:]
        let familyAliasSummary: String
        if let sourceFamily = familyAlias["from"], let targetFamily = familyAlias["to"] {
            familyAliasSummary = " Hero family: \\(sourceFamily) → \\(targetFamily)."
        } else {
            familyAliasSummary = ""
        }
        let heroInfo = data["detectedHeroFamilies"] as? [String: [String]] ?? [:]
        let heroNames = heroInfo["replacement"]?.joined(separator: ", ") ?? "not identified"
        let plan = data["skinReplacementPlan"] as? [String: Any] ?? [:]
        let slot = plan["skinSlot"] as? [String: Any] ?? [:]
        let sourceSlot = slot["sourceSkinSlot"] as? String
        let targetSlot = slot["targetSkinSlot"] as? String
        let targetHero = slot["hero"] as? String
        let targetIsDefault = slot["targetIsDefault"] as? Bool ?? false
        let slotSummary: String
        if let targetHero, targetIsDefault {
            slotSummary = " Target: \(targetHero) default (model-only Art)."
        } else if let targetHero, let sourceSlot, let targetSlot {
            slotSummary = " Target slot: \(targetHero) skin\(targetSlot) ← donor skin\(sourceSlot)."
        } else {
            slotSummary = ""
        }
        let completion = didConvert
            ? "Complete. Android donor conversion and iOS target-slot replacement succeeded."
            : "Complete. iOS-ready replacement ZIP created."
        let internalRows = data["internalEdits"] as? [[String: Any]] ?? []
        let internalRetargetedCount = internalRows.filter { ($0["retargeted"] as? Bool) == true }.count
        let internalInspectedCount = data["internalInspectedBundleCount"] as? Int ?? 0
        let uninspectedUnityCount = data["uninspectedUnityBundleCount"] as? Int ?? 0
        let payloadNote: String
        if (data["bundlePayloadInspected"] as? Bool) == true {
            if internalRetargetedCount > 0 {
                payloadNote = " UnityFS internals inspected: \\(internalInspectedCount); \\(internalRetargetedCount) edited bundle(s) were rebuilt and read-back validated. \\(uninspectedUnityCount) opaque companion(s) were preserved unchanged."
            } else {
                payloadNote = " UnityFS internals inspected: \\(internalInspectedCount); no internal changes were required. \\(uninspectedUnityCount) opaque companion(s) were preserved unchanged."
            }
        } else if uninspectedUnityCount > 0 {
            payloadNote = " \\(uninspectedUnityCount) opaque .unity3d companion(s) could not be parsed and were preserved unchanged; no internal retargeting was claimed for those files."
        } else {
            payloadNote = " No donor-to-target Unity identity alias was needed; bundle payloads were left unchanged."
        }
        let resourceDatabase = data["skinResourceDatabase"] as? [String: Any] ?? [:]
        let resourceValidation = resourceDatabase["validation"] as? [String: Any] ?? [:]
        let indexedResources = resourceDatabase["entryCount"] as? Int ?? 0
        let indexedHeroSlots = resourceDatabase["heroSlotCount"] as? Int ?? 0
        let indexedSkinTags = resourceDatabase["catalogSkinTagCount"] as? Int ?? 0
        let unresolvedSplits = resourceValidation["unresolvedSplitReferenceCount"] as? Int ?? 0
        let resourceCheckPassed = resourceValidation["ok"] as? Bool ?? false
        let resourceDatabaseNote = resourceDatabase.isEmpty
            ? " REIN resource index was not returned."
            : " REIN resource index: \(indexedResources) package entries, \(indexedHeroSlots) hero/skin slots, \(indexedSkinTags) catalog skin tags; redirect validation \(resourceCheckPassed ? "passed" : "reported unresolved paths"), unresolved split references: \(unresolvedSplits)."
        report = "\(completion) Mapped \(replaced) Unity bundle(s), added \(added) dependency path(s), and retargeted \(renamedPackagePaths) additional asset path(s) — Art: \(counts["art"] ?? 0), UI: \(counts["ui"] ?? 0), Audio BNK: \(counts["audio"] ?? 0), audio path renames: \(renamedAudioPaths). Hero: \(heroNames).\(familyAliasSummary)\(slotSummary)\(payloadNote)\(resourceDatabaseNote)"
        appendHistory(output: output, restore: restoreZIP, converted: didConvert, replaced: replaced)
    }

    private func failReplacement(
        _ message: String,
        error: Error,
        workDirectory: URL?
    ) {
        appendReplacementDiagnostic("FAILED stage=\(stageLabel) error=\(error.localizedDescription)")
        isProcessing = false
        stage = .failed
        outputZIP = nil
        report = message
        errorMessage = error.localizedDescription
        if let workDirectory {
            DispatchQueue.global(qos: .utility).async {
                try? FileManager.default.removeItem(at: workDirectory)
            }
        }
    }

    private func appendHistory(output: URL, restore: URL?, converted: Bool, replaced: Int) {
        let folder = documents
            .appendingPathComponent("SkinReplacement", isDirectory: true)
            .appendingPathComponent("History", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let log = folder.appendingPathComponent("replacement-history.log")
            let line = "\(ISO8601DateFormatter().string(from: Date())) | converted=\(converted) | replaced=\(replaced) | output=\(output.lastPathComponent) | restore=\(restore?.lastPathComponent ?? "none")\n"
            if FileManager.default.fileExists(atPath: log.path),
               let handle = try? FileHandle(forWritingTo: log) {
                try handle.seekToEnd()
                try handle.write(contentsOf: Data(line.utf8))
                try handle.close()
            } else {
                try Data(line.utf8).write(to: log, options: .atomic)
            }
        } catch {
            // History logging must not invalidate an otherwise verified ZIP.
        }
    }
}




// Use the native document picker with an explicit ZIP content type and
// asCopy=true. This makes Files return a concrete app-readable copy instead
// of a provider URL that may open in preview but fail to hand back selection.
private struct SkinReplacementDocumentPicker: UIViewControllerRepresentable {
    let target: SkinReplacementPickerTarget
    let onPick: (Result<[URL], Error>) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [UTType.zip],
            asCopy: true
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (Result<[URL], Error>) -> Void

        init(onPick: @escaping (Result<[URL], Error>) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(.success(urls))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(.success([]))
        }
    }
}
