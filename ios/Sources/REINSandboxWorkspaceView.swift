import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

/// Safe, app-scoped workspace for MLBB files the user explicitly imports or
/// selects through the iOS document picker. This does not bypass another app's
/// iOS container or claim direct access to Mobile Legends' private data.
struct REINSandboxWorkspaceView: View {
    let initialPatchURL: URL?

    init(initialPatchURL: URL? = nil) {
        self.initialPatchURL = initialPatchURL
    }

    @State private var showFileImporter = false
    @State private var showFolderImporter = false
    @State private var showBackupImporter = false
    @State private var showShareSheet = false
    @State private var selectedFolderURL: URL?
    @State private var selectedFolderAccessActive = false
    @State private var folderEntries: [URL] = []
    @State private var stagedFiles: [URL] = []
    @State private var selectedPatchName = ""
    @State private var isApplyingPatch = false
    @State private var backupURL: URL?
    @State private var scanSummary = "Not scanned yet."
    @State private var appliedHistory: [String] = []
    @State private var status = "Choose MLBB files or a folder exposed by the iOS Files picker."
    @State private var errorMessage: String?

    private let red = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var workspace: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REINSandbox", isDirectory: true)
    }

    private var selectedFolderBookmarkURL: URL {
        workspace.appendingPathComponent("selected-assets-folder.bookmark")
    }

    private var appliedHistoryURL: URL {
        workspace.appendingPathComponent("AppliedHistory.json")
    }

    private var patchArchives: [URL] {
        stagedFiles.filter { $0.pathExtension.caseInsensitiveCompare("zip") == .orderedSame }
    }

    private var selectedPatchURL: URL? {
        if let selected = patchArchives.first(where: { $0.lastPathComponent == selectedPatchName }) {
            return selected
        }
        return patchArchives.count == 1 ? patchArchives.first : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("REIN SANDBOX")
                    .font(.system(size: 24, weight: .black))
                    .tracking(1.2)
                    .foregroundColor(red)
                Text("iOS 15+ workspace • user-authorized files only")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
            }

            accessNotice

            HStack(spacing: 10) {
                actionButton("IMPORT FILES", icon: "doc.badge.plus") {
                    showFileImporter = true
                }
                actionButton("SELECT FOLDER", icon: "folder.badge.plus") {
                    showFolderImporter = true
                }
            }

            if selectedFolderURL != nil {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("SELECTED TARGET FOLDER")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(red)
                        Spacer()
                        Button("SCAN ASSETS") { scanSelectedAssets() }
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(red)
                        Button("REFRESH") { refreshFolder() }
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(red)
                    }
                    Text(selectedFolderURL?.lastPathComponent ?? "")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text(scanSummary)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.66))
                    if folderEntries.isEmpty {
                        Text("No visible items, or the selected folder is not readable.")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    } else {
                        ForEach(folderEntries, id: \.self) { item in
                            Button {
                                stageFolderItem(item)
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: isDirectory(item) ? "folder.fill" : "doc.fill")
                                        .foregroundColor(red)
                                    Text(item.lastPathComponent)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundColor(red)
                                }
                                .padding(.vertical, 5)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(13)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))

                VStack(alignment: .leading, spacing: 9) {
                    Text("PATCH PACKAGE")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(red)
                    if patchArchives.isEmpty {
                        Text("Import the converted patch ZIP first.")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    } else {
                        Picker("Patch ZIP", selection: $selectedPatchName) {
                            Text("Choose patch ZIP").tag("")
                            ForEach(patchArchives, id: \.self) { archive in
                                Text(archive.lastPathComponent).tag(archive.lastPathComponent)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.white)
                    }
                    Button {
                        applySelectedPatch()
                    } label: {
                        HStack {
                            if isApplyingPatch {
                                ProgressView().tint(.white)
                            }
                            Label(isApplyingPatch ? "APPLYING PATCH…" : "APPLY PATCH", systemImage: "arrow.down.doc.fill")
                                .font(.system(size: 12, weight: .black))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(red)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedPatchURL == nil || isApplyingPatch)
                    Text("Writes only to this folder after validation and a pre-apply backup. iOS must grant write access to the folder.")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.58))
                }
            }

            if !appliedHistory.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("APPLY / RESTORE HISTORY")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(red)
                        Spacer()
                        Button("CLEAR") { clearAppliedHistory() }
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.gray)
                    }
                    ForEach(Array(appliedHistory.prefix(6).enumerated()), id: \.offset) { item in
                        Text(item.element)
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.72))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(13)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("REIN WORKSPACE")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(red)
                    Spacer()
                    Text("\(stagedFiles.count) ITEMS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                if stagedFiles.isEmpty {
                    Text("No files staged yet. Import a ZIP, .unity3d, or other file.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                } else {
                    ForEach(stagedFiles, id: \.self) { file in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.zipper")
                                .foregroundColor(red)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.lastPathComponent)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(fileSize(file))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            Button {
                                removeStagedFile(file)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundColor(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(13)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 13))

            HStack(spacing: 10) {
                actionButton("CREATE BACKUP", icon: "archivebox") {
                    createBackup()
                }
                .disabled(stagedFiles.isEmpty)
                actionButton("RESTORE BACKUP", icon: "arrow.uturn.backward") {
                    showBackupImporter = true
                }
            }

            if let backupURL {
                Button {
                    showShareSheet = true
                } label: {
                    Label("EXPORT BACKUP • \(backupURL.lastPathComponent)", systemImage: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(red)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
            }

            Text(status)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): importFiles(urls)
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $showFolderImporter, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                guard url.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame else {
                    errorMessage = "Piliin ang mismong MLBB assets folder, hindi ang parent Documents folder."
                    return
                }
                let accessActive = url.startAccessingSecurityScopedResource()
                do {
                    try saveSelectedFolderBookmark(url)
                } catch {
                    if accessActive { url.stopAccessingSecurityScopedResource() }
                    errorMessage = "Hindi ma-save ang authorized folder access: \(error.localizedDescription)"
                    return
                }
                if let previous = selectedFolderURL, selectedFolderAccessActive {
                    previous.stopAccessingSecurityScopedResource()
                }
                selectedFolderAccessActive = accessActive
                selectedFolderURL = url
                refreshFolder()
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $showBackupImporter, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { restoreBackup(from: url) }
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let backupURL { ActivityView(activityItems: [backupURL]) }
        }
        .alert("Sandbox Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            reloadWorkspace()
            loadAppliedHistory()
            restoreSelectedFolderBookmark()
            if let initialPatchURL {
                stageInitialPatchIfNeeded(initialPatchURL)
            }
        }
        .onDisappear {
            if selectedFolderAccessActive {
                selectedFolderURL?.stopAccessingSecurityScopedResource()
                selectedFolderAccessActive = false
            }
        }
    }

    private var accessNotice: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("iOS FILE ACCESS", systemImage: "lock.shield")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(red)
            Text("iOS grants REIN access only to files or folders selected and exposed through the Files picker. A folder visible only in Filza is not automatically available to a sideloaded REIN app. Apply Patch writes only to the selected folder when iOS grants write access.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(red.opacity(0.25), lineWidth: 1))
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 10, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(12)
                .background(red.opacity(0.88))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func saveSelectedFolderBookmark(_ url: URL) throws {
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        let bookmark = try url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        try bookmark.write(to: selectedFolderBookmarkURL, options: .atomic)
    }

    private func restoreSelectedFolderBookmark() {
        guard FileManager.default.fileExists(atPath: selectedFolderBookmarkURL.path) else { return }

        if selectedFolderAccessActive {
            selectedFolderURL?.stopAccessingSecurityScopedResource()
            selectedFolderAccessActive = false
        }

        do {
            let bookmark = try Data(contentsOf: selectedFolderBookmarkURL)
            var isStale = false
            let restoredURL = try URL(
                resolvingBookmarkData: bookmark,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            guard restoredURL.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame else {
                throw NSError(
                    domain: "REINSandbox",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "The saved folder is no longer the MLBB assets directory."]
                )
            }
            selectedFolderURL = restoredURL
            selectedFolderAccessActive = restoredURL.startAccessingSecurityScopedResource()
            if isStale {
                try saveSelectedFolderBookmark(restoredURL)
            }
            refreshFolder()
        } catch {
            selectedFolderURL = nil
            folderEntries = []
            status = "Saved folder permission expired. Select the MLBB assets folder again."
            errorMessage = error.localizedDescription
        }
    }

    private func loadAppliedHistory() {
        guard FileManager.default.fileExists(atPath: appliedHistoryURL.path) else {
            appliedHistory = []
            return
        }
        do {
            appliedHistory = try JSONDecoder().decode([String].self, from: Data(contentsOf: appliedHistoryURL))
        } catch {
            appliedHistory = []
            status = "Applied history could not be read; new entries can still be recorded."
        }
    }

    private func appendAppliedHistory(_ description: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short)
        appliedHistory.insert("\(timestamp) • \(description)", at: 0)
        appliedHistory = Array(appliedHistory.prefix(30))
        do {
            try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(appliedHistory)
            try data.write(to: appliedHistoryURL, options: .atomic)
        } catch {
            status = "Operation finished, but history could not be saved: \(error.localizedDescription)"
        }
    }

    private func clearAppliedHistory() {
        appliedHistory = []
        try? FileManager.default.removeItem(at: appliedHistoryURL)
    }

    private func scanSelectedAssets() {
        guard let folder = selectedFolderURL else {
            scanSummary = "Select an assets folder first."
            return
        }
        do {
            let root = folder.standardizedFileURL
            guard root.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame else {
                throw NSError(domain: "REINSandbox", code: 11, userInfo: [NSLocalizedDescriptionKey: "The selected folder is not named assets."])
            }
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            )
            var counts = ["art": 0, "ui": 0, "document": 0, "audio": 0]
            var fileCount = 0
            var totalBytes: Int64 = 0
            var unityBundles = 0
            var banks = 0
            while let item = enumerator?.nextObject() as? URL {
                let values = try item.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true else { continue }
                fileCount += 1
                totalBytes += Int64(values.fileSize ?? 0)
                let relative = String(item.standardizedFileURL.path.dropFirst(root.path.count + 1))
                let top = relative.split(separator: "/").first.map(String.init)?.lowercased() ?? ""
                if counts[top] != nil { counts[top, default: 0] += 1 }
                if item.pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame { unityBundles += 1 }
                if item.pathExtension.caseInsensitiveCompare("bnk") == .orderedSame { banks += 1 }
            }
            let size = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            scanSummary = "SCAN OK • \(fileCount) files • \(size) • Art \(counts["art", default: 0]) / UI \(counts["ui", default: 0]) / Document \(counts["document", default: 0]) / Audio \(counts["audio", default: 0]) • Unity \(unityBundles) • BNK \(banks)"
            status = "Authorized assets folder scan completed. Only the selected folder was enumerated."
        } catch {
            scanSummary = "SCAN FAILED • \(error.localizedDescription)"
            status = "The selected folder could not be scanned."
        }
    }

    private func reloadWorkspace() {
        do {
            try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
            let imported = workspace.appendingPathComponent("Imported", isDirectory: true)
            try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
            stagedFiles = (try FileManager.default.contentsOfDirectory(
                at: imported,
                includingPropertiesForKeys: [.fileSizeKey],
                options: [.skipsHiddenFiles]
            )).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func stageInitialPatchIfNeeded(_ source: URL) {
        guard source.pathExtension.caseInsensitiveCompare("zip") == .orderedSame,
              FileManager.default.fileExists(atPath: source.path) else {
            status = "The converted output is not a ZIP patch supported by Sandbox."
            return
        }
        do {
            let imported = workspace.appendingPathComponent("Imported", isDirectory: true)
            try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
            let destination = imported.appendingPathComponent("Converted-" + source.lastPathComponent)
            if !FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.copyItem(at: source, to: destination)
            }
            selectedPatchName = destination.lastPathComponent
            reloadWorkspace()
            status = "Converted ZIP is ready. Select a writable destination folder, then Apply Patch."
        } catch {
            errorMessage = "Could not stage converted ZIP: \(error.localizedDescription)"
        }
    }

    private func importFiles(_ urls: [URL]) {
        do {
            let imported = workspace.appendingPathComponent("Imported", isDirectory: true)
            try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
            var count = 0
            for source in urls {
                let hasAccess = source.startAccessingSecurityScopedResource()
                defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }
                let destination = imported.appendingPathComponent(UUID().uuidString + "_" + source.lastPathComponent)
                try FileManager.default.copyItem(at: source, to: destination)
                if destination.pathExtension.caseInsensitiveCompare("zip") == .orderedSame {
                    selectedPatchName = destination.lastPathComponent
                }
                count += 1
            }
            reloadWorkspace()
            status = "Imported \(count) file(s) into REIN's private workspace."
            backupURL = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshFolder() {
        guard let folder = selectedFolderURL else { return }
        do {
            folderEntries = try FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            ).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
            status = "Showing \(folderEntries.count) item(s) exposed by the selected folder."
        } catch {
            folderEntries = []
            status = "Folder access failed: \(error.localizedDescription)"
        }
    }

    private func stageFolderItem(_ source: URL) {
        do {
            let imported = workspace.appendingPathComponent("Imported", isDirectory: true)
            try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
            let destination = imported.appendingPathComponent(UUID().uuidString + "_" + source.lastPathComponent)
            try FileManager.default.copyItem(at: source, to: destination)
            reloadWorkspace()
            status = "Copied \(source.lastPathComponent) into REIN workspace. Original file was not changed."
            backupURL = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applySelectedPatch() {
        guard let patchURL = selectedPatchURL, let targetURL = selectedFolderURL else {
            status = "Pumili ng patch ZIP at target folder bago mag-apply."
            return
        }

        isApplyingPatch = true
        let patchAccess = patchURL.startAccessingSecurityScopedResource()
        let targetAccess = targetURL.startAccessingSecurityScopedResource()
        let workspaceURL = workspace

        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<REINSandboxPatchApplier.Report, Error>
            do {
                let report = try REINSandboxPatchApplier.apply(
                    archiveURL: patchURL,
                    destinationFolder: targetURL,
                    workspace: workspaceURL
                )
                result = .success(report)
            } catch {
                result = .failure(error)
            }

            DispatchQueue.main.async {
                isApplyingPatch = false

                switch result {
                case .success(let report):
                    backupURL = report.backupURL
                    appendAppliedHistory("APPLIED \(patchURL.lastPathComponent) • \(report.appliedFiles) verified files")
                    refreshFolder()
                    scanSelectedAssets()
                    status = "Applied \(report.appliedFiles) file(s); SHA-256 checks passed. Pre-apply backup is ready to export."
                case .failure(let error):
                    errorMessage = error.localizedDescription
                    status = "Patch was not confirmed. Check the error and backup before retrying."
                }

                if patchAccess { patchURL.stopAccessingSecurityScopedResource() }
                if targetAccess { targetURL.stopAccessingSecurityScopedResource() }
            }
        }
    }

    private func createBackup() {
        do {
            let backupDirectory = workspace.appendingPathComponent("Backups", isDirectory: true)
            try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
            let output = backupDirectory.appendingPathComponent("REIN-Sandbox-Backup-\(Int(Date().timeIntervalSince1970)).zip")
            let archive = try Archive(url: output, accessMode: .create)
            for file in stagedFiles {
                try archive.addEntry(
                    with: file.lastPathComponent,
                    fileURL: file,
                    compressionMethod: .deflate
                )
            }
            backupURL = output
            status = "Backup created from \(stagedFiles.count) staged file(s). Export it to Files for safekeeping."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restoreBackup(from source: URL) {
        let sourceAccess = source.startAccessingSecurityScopedResource()

        // With an authorized destination, restore through the validated writer.
        if let targetURL = selectedFolderURL {
            isApplyingPatch = true
            let targetAccess = targetURL.startAccessingSecurityScopedResource()
            let workspaceURL = workspace
            DispatchQueue.global(qos: .userInitiated).async {
                let result: Result<REINSandboxPatchApplier.Report, Error>
                do {
                    let report = try REINSandboxPatchApplier.restore(
                        archiveURL: source,
                        destinationFolder: targetURL,
                        workspace: workspaceURL
                    )
                    result = .success(report)
                } catch {
                    result = .failure(error)
                }
                DispatchQueue.main.async {
                    isApplyingPatch = false
                    switch result {
                    case .success(let report):
                        backupURL = report.backupURL
                        appendAppliedHistory("RESTORED \(source.lastPathComponent) • \(report.appliedFiles) verified files")
                        refreshFolder()
                        scanSelectedAssets()
                        status = "Restored \(report.appliedFiles) target(s): originals were returned and patch-created files were removed. SHA-256 checks passed."
                    case .failure(let error):
                        errorMessage = "Restore did not complete: \(error.localizedDescription)"
                        status = "Restore failed safely; the selected assets folder was not confirmed as restored."
                    }
                    if targetAccess { targetURL.stopAccessingSecurityScopedResource() }
                    if sourceAccess { source.stopAccessingSecurityScopedResource() }
                }
            }
            return
        }

        defer { if sourceAccess { source.stopAccessingSecurityScopedResource() } }

        // Without a target folder, retain the backup in REIN's private workspace.
        do {
            let archive = try Archive(url: source, accessMode: .read)
            let restoreDirectory = workspace.appendingPathComponent("Restored", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: restoreDirectory, withIntermediateDirectories: true)
            var restored = 0
            for entry in archive {
                let parts = entry.path.split(separator: "/", omittingEmptySubsequences: false)
                guard !entry.path.hasPrefix("/"),
                      !parts.isEmpty,
                      !parts.contains(".."),
                      !parts.contains("."),
                      !entry.path.contains("\\") else {
                    throw NSError(domain: "REINSandbox", code: 3, userInfo: [NSLocalizedDescriptionKey: "Backup contains an unsafe path: \(entry.path)"])
                }
                let destination = restoreDirectory.appendingPathComponent(entry.path)
                try FileManager.default.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try archive.extract(entry, to: destination)
                restored += 1
            }
            reloadWorkspace()
            status = "Restored \(restored) entries into REIN's private workspace. Select the assets folder to apply a restore archive to MLBB."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func removeStagedFile(_ file: URL) {
        do {
            try FileManager.default.removeItem(at: file)
            reloadWorkspace()
            status = "Removed from REIN workspace only."
            backupURL = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }

    private func fileSize(_ url: URL) -> String {
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
