import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation
import CryptoKit

private struct REINInjectionPlanFile: Identifiable {
    let sourceURL: URL
    let relativePath: String
    let byteCount: Int64
    let sha256: String
    let kind: String

    var id: String { relativePath + "|" + sha256 }
}

private struct REINBrowserItem: Identifiable {
    let relativePath: String
    let byteCount: Int64
    let modifiedDate: Date?
    var id: String { relativePath }
}

private struct REINFileSheet: Identifiable {
    let id = UUID()
    let mode: String
    let item: REINBrowserItem
}

private struct REINInjectionBackupItem: Codable {
    let relativePath: String
    let backupPath: String?
    let fileWasCreated: Bool
    let installedSHA256: String
    let byteCount: Int64
}

private struct REINInjectionRecord: Codable, Identifiable {
    let id: UUID
    let archiveName: String
    let date: Date
    let items: [REINInjectionBackupItem]

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.byteCount } }
}

private struct REINInjectionLogEntry: Codable, Identifiable {
    let id: UUID
    let date: Date
    let title: String
    let detail: String
    let succeeded: Bool
}

private struct REINInjectionScanResult {
    let stagingRoot: URL
    let files: [REINInjectionPlanFile]
    let conflicts: [String]
    let skippedCount: Int
    let pendingSpecialPaths: [String]
}

@MainActor
private final class REINInjectionManager: ObservableObject {
    @Published var assetsFolder: URL?
    @Published var archiveName = ""
    @Published var plan: [REINInjectionPlanFile] = []
    @Published var conflictPaths: [String] = []
    @Published var pendingSpecialPaths: [String] = []
    @Published var skippedCount = 0
    @Published var overwriteCount = 0
    @Published var backupRecords: [REINInjectionRecord] = []
    @Published var logs: [REINInjectionLogEntry] = []
    @Published var downloadedArchives: [URL] = []
    @Published var browserItems: [REINBrowserItem] = []
    @Published var favoritePaths: Set<String> = []
    @Published var isBusy = false
    @Published var status = "Piliin ang MLBB Documents/dragon2017/assets folder."
    @Published var errorMessage: String?

    private var stagingRoot: URL?

    private let fm = FileManager.default
    private let bookmarkKey = "REIN.FileInjection.AssetsFolderBookmark.v1"
    private let backupRoot = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("REIN/InjectionBackups", isDirectory: true)
    private let manifestURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("REIN/InjectionBackups/manifest.json")
    private let logURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("REIN/InjectionBackups/history.json")

    init() {
        loadSavedState()
    }

    func loadSavedState() {
        if let data = UserDefaults.standard.data(forKey: bookmarkKey) {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) {
                assetsFolder = url
                if stale, let refreshed = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                    UserDefaults.standard.set(refreshed, forKey: bookmarkKey)
                }
            }
        }
        if let data = try? Data(contentsOf: manifestURL),
           let decoded = try? JSONDecoder().decode([REINInjectionRecord].self, from: data) {
            backupRecords = decoded
        }
        if let data = try? Data(contentsOf: logURL),
           let decoded = try? JSONDecoder().decode([REINInjectionLogEntry].self, from: data) {
            logs = decoded
        }
        favoritePaths = Set(UserDefaults.standard.stringArray(forKey: "REIN.FileInjection.Favorites.v1") ?? [])
        refreshDownloads()
        refreshBrowserFiles()
    }

    func setAssetsFolder(_ url: URL) {
        guard url.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame else {
            errorMessage = "Piliin ang assets folder sa loob ng Documents/dragon2017, hindi ang Documents o dragon2017 folder mismo."
            return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
            assetsFolder = url
            status = "MLBB assets folder selected. Pumili ng ZIP para ma-inspect muna."
            refreshBrowserFiles()
            appendLog("Destination selected", url.lastPathComponent, succeeded: true)
        } catch {
            errorMessage = "Hindi ma-save ang folder permission: \(error.localizedDescription)"
        }
    }

    func scanArchive(_ url: URL, battleConfigRelativePath: String) {
        guard !isBusy else { return }
        isBusy = true
        status = "Ini-inspect ang ZIP, paths, duplicate targets at file hashes…"
        let oldStaging = stagingRoot
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let result = try Self.makePlan(from: url, battleConfigRelativePath: battleConfigRelativePath)
                DispatchQueue.main.async {
                    if let oldStaging { try? self.fm.removeItem(at: oldStaging) }
                    self.stagingRoot = result.stagingRoot
                    self.archiveName = url.lastPathComponent
                    self.plan = result.files
                    self.conflictPaths = result.conflicts
                    self.pendingSpecialPaths = result.pendingSpecialPaths
                    self.skippedCount = result.skippedCount
                    self.overwriteCount = self.countExistingTargets(result.files)
                    self.isBusy = false
                    self.status = "PREVIEW READY: \(result.files.count) files • \(self.overwriteCount) overwrite targets • \(result.skippedCount) skipped."
                    self.appendLog("ZIP inspected", "\(url.lastPathComponent): \(result.files.count) targets; \(result.conflicts.count) duplicate conflicts; \(result.pendingSpecialPaths.count) special files awaiting a target.", succeeded: result.conflicts.isEmpty)
                    if !result.conflicts.isEmpty {
                        self.errorMessage = "May duplicate destination na magkaibang file contents. Hindi papayagang mag-inject hangga't may conflict."
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.isBusy = false
                    self.status = "INSPECTION FAILED: \(error.localizedDescription)"
                    self.errorMessage = error.localizedDescription
                    self.appendLog("ZIP inspection failed", error.localizedDescription, succeeded: false)
                }
            }
        }
    }

    func inject() {
        guard !isBusy, let folder = assetsFolder, let stagingRoot, !plan.isEmpty else { return }
        guard conflictPaths.isEmpty else {
            errorMessage = "Ayusin muna ang duplicate destination conflicts bago mag-inject."
            return
        }
        isBusy = true
        status = "Naghahanda ng backup ng lahat ng papalitang files…"
        let files = plan
        let currentRecords = backupRecords
        let packageName = archiveName
        let root = stagingRoot
        let backupRoot = self.backupRoot
        let manifestURL = self.manifestURL
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let updated = try Self.performInjection(
                    folder: folder,
                    stagingRoot: root,
                    files: files,
                    archiveName: packageName,
                    existingRecords: currentRecords,
                    backupRoot: backupRoot,
                    manifestURL: manifestURL
                )
                DispatchQueue.main.async {
                    self.backupRecords = updated
                    self.isBusy = false
                    self.status = "SUCCESS: \(files.count) files installed. Complete backup and restore record saved."
                    self.appendLog("Injection completed", "\(packageName): \(files.count) files, \(files.reduce(Int64(0)) { $0 + $1.byteCount }) bytes. Rollback backup saved.", succeeded: true)
                    self.plan = []
                    self.conflictPaths = []
                    self.pendingSpecialPaths = []
                    self.overwriteCount = 0
                    self.archiveName = ""
                    self.stagingRoot = nil
                    try? self.fm.removeItem(at: root)
                }
            } catch {
                DispatchQueue.main.async {
                    self.isBusy = false
                    self.status = "INJECTION FAILED / ROLLED BACK: \(error.localizedDescription)"
                    self.errorMessage = error.localizedDescription
                    self.appendLog("Injection failed", error.localizedDescription, succeeded: false)
                }
            }
        }
    }

    func restore(_ record: REINInjectionRecord) {
        guard !isBusy, let folder = assetsFolder else {
            errorMessage = "Piliin muna ulit ang MLBB assets folder bago mag-restore."
            return
        }
        isBusy = true
        status = "Preflight ng backups bago ibalik ang \(record.archiveName)…"
        let currentRecords = backupRecords
        let backupRoot = self.backupRoot
        let manifestURL = self.manifestURL
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let updated = try Self.performRestore(
                    folder: folder,
                    record: record,
                    existingRecords: currentRecords,
                    backupRoot: backupRoot,
                    manifestURL: manifestURL
                )
                DispatchQueue.main.async {
                    self.backupRecords = updated
                    self.isBusy = false
                    self.status = "RESTORED: \(record.archiveName). Original files returned; injected-only files removed."
                    self.appendLog("Package restored", "\(record.archiveName): \(record.items.count) paths reverted.", succeeded: true)
                }
            } catch {
                DispatchQueue.main.async {
                    self.isBusy = false
                    self.status = "RESTORE FAILED: \(error.localizedDescription)"
                    self.errorMessage = error.localizedDescription
                    self.appendLog("Restore failed", "\(record.archiveName): \(error.localizedDescription)", succeeded: false)
                }
            }
        }
    }

    func restoreAll() {
        guard !isBusy, let folder = assetsFolder else {
            errorMessage = "Piliin muna ulit ang MLBB assets folder bago mag-restore."
            return
        }
        guard !backupRecords.isEmpty else { return }
        isBusy = true
        status = "Ibinabalik ang packages nang paisa-isa…"
        let initialRecords = backupRecords
        let backupRoot = self.backupRoot
        let manifestURL = self.manifestURL
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                var remaining = initialRecords
                for record in initialRecords.reversed() {
                    remaining = try Self.performRestore(
                        folder: folder,
                        record: record,
                        existingRecords: remaining,
                        backupRoot: backupRoot,
                        manifestURL: manifestURL
                    )
                }
                DispatchQueue.main.async {
                    self.backupRecords = remaining
                    self.isBusy = false
                    self.status = "RESTORE ALL COMPLETED."
                    self.appendLog("Restore all completed", "\(initialRecords.count) packages restored.", succeeded: true)
                }
            } catch {
                DispatchQueue.main.async {
                    self.isBusy = false
                    // Each completed package remains safely restored and removed from the saved manifest.
                    if let data = try? Data(contentsOf: manifestURL),
                       let latest = try? JSONDecoder().decode([REINInjectionRecord].self, from: data) {
                        self.backupRecords = latest
                    }
                    self.status = "RESTORE ALL STOPPED: \(error.localizedDescription)"
                    self.errorMessage = error.localizedDescription
                    self.appendLog("Restore all stopped", error.localizedDescription, succeeded: false)
                }
            }
        }
    }

    func verify(_ record: REINInjectionRecord) {
        guard !isBusy, let folder = assetsFolder else {
            errorMessage = "Piliin muna ang assets folder para ma-verify ang installed files."
            return
        }
        isBusy = true
        status = "Kinukumpara ang installed files sa original install manifest…"
        DispatchQueue.global(qos: .utility).async {
            do {
                let scoped = folder.startAccessingSecurityScopedResource()
                defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
                var missing = 0
                var modified = 0
                for item in record.items {
                    let target = folder.appendingPathComponent(item.relativePath)
                    guard self.fm.fileExists(atPath: target.path) else { missing += 1; continue }
                    let digest = try Self.sha256(of: target)
                    if digest != item.installedSHA256 { modified += 1 }
                }
                DispatchQueue.main.async {
                    self.isBusy = false
                    self.status = "VERIFY \(record.archiveName): \(missing) missing • \(modified) modified • \(record.items.count - missing - modified) unchanged."
                    self.appendLog("Installed package verified", "\(record.archiveName): \(missing) missing; \(modified) modified.", succeeded: missing == 0 && modified == 0)
                }
            } catch {
                DispatchQueue.main.async {
                    self.isBusy = false
                    self.errorMessage = "Verification failed: \(error.localizedDescription)"
                    self.appendLog("Verification failed", error.localizedDescription, succeeded: false)
                }
            }
        }
    }

    func refreshDownloads() {
        let directory = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REINDownloads", isDirectory: true)
        let urls = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])) ?? []
        downloadedArchives = urls.filter { $0.pathExtension.lowercased() == "zip" }.sorted {
            $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    func exportDiagnostics() -> URL? {
        let root = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REIN/Diagnostics", isDirectory: true)
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            let output = root.appendingPathComponent("REIN-File-Injection-Diagnostics.txt")
            let formatter = ISO8601DateFormatter()
            let text = logs.reversed().map {
                "[\(formatter.string(from: $0.date))] \($0.succeeded ? "OK" : "ERROR") \($0.title) — \($0.detail)"
            }.joined(separator: "\n")
            try text.write(to: output, atomically: true, encoding: .utf8)
            return output
        } catch {
            errorMessage = "Hindi ma-export ang diagnostics: \(error.localizedDescription)"
            return nil
        }
    }

    func refreshBrowserFiles(search: String = "", favoritesOnly: Bool = false) {
        guard let folder = assetsFolder else {
            browserItems = []
            return
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            browserItems = []
            return
        }
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
        var found: [REINBrowserItem] = []
        for case let url as URL in enumerator {
            guard found.count < 5000 else { break }
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]),
                  values.isRegularFile == true,
                  values.isSymbolicLink != true else { continue }
            let relative = String(url.path.dropFirst(folder.path.count + 1))
            if !needle.isEmpty && !relative.localizedCaseInsensitiveContains(needle) { continue }
            if favoritesOnly && !favoritePaths.contains(relative) { continue }
            found.append(REINBrowserItem(
                relativePath: relative,
                byteCount: Int64(values.fileSize ?? 0),
                modifiedDate: values.contentModificationDate
            ))
        }
        browserItems = found.sorted {
            $0.relativePath.localizedCaseInsensitiveCompare($1.relativePath) == .orderedAscending
        }
    }

    func toggleFavorite(_ relativePath: String) {
        if favoritePaths.contains(relativePath) {
            favoritePaths.remove(relativePath)
        } else {
            favoritePaths.insert(relativePath)
        }
        UserDefaults.standard.set(Array(favoritePaths).sorted(), forKey: "REIN.FileInjection.Favorites.v1")
    }

    func previewDescription(for relativePath: String) -> String {
        guard let folder = assetsFolder,
              let safe = try? Self.safeRelativePath(relativePath) else {
            return "Hindi available ang selected file."
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        let url = folder.appendingPathComponent(safe)
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
              values.isRegularFile == true else {
            return "File not found or not a regular file: \(relativePath)"
        }
        var output = "PATH: \(relativePath)\nSIZE: \(ByteCountFormatter.string(fromByteCount: Int64(values.fileSize ?? 0), countStyle: .file))\nMODIFIED: \(values.contentModificationDate?.formatted() ?? "Unknown")\nTYPE: \(url.pathExtension.isEmpty ? "Unknown" : url.pathExtension.uppercased())"
        if Int64(values.fileSize ?? 0) <= 32768,
           ["txt", "json", "xml", "plist", "md", "log", "csv"].contains(url.pathExtension.lowercased()),
           let data = try? Data(contentsOf: url),
           let text = String(data: data, encoding: .utf8) {
            output += "\n\nCONTENT PREVIEW\n" + text
        }
        return output
    }

    func renameFile(_ relativePath: String, to newName: String) {
        guard let folder = assetsFolder else { errorMessage = "Piliin muna ang assets folder."; return }
        let cleanName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, cleanName != ".", cleanName != "..",
              !cleanName.contains("/"), !cleanName.contains("\\"), !cleanName.contains("\0") else {
            errorMessage = "Invalid filename."
            return
        }
        guard !isTrackedInstalledPath(relativePath) else {
            errorMessage = "Tracked installed files ay i-restore sa Installed Library; huwag silang i-rename para manatiling valid ang backup manifest."
            return
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let safe = try Self.safeRelativePath(relativePath)
            let source = folder.appendingPathComponent(safe)
            try Self.validateTarget(source, rootPath: folder.standardizedFileURL.path, fileManager: fm)
            let target = source.deletingLastPathComponent().appendingPathComponent(cleanName)
            guard !fm.fileExists(atPath: target.path) else {
                throw NSError(domain: "REINFileManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "May file na kapareho ang pangalan."])
            }
            try fm.moveItem(at: source, to: target)
            appendLog("File renamed", "\(relativePath) → \(target.lastPathComponent)", succeeded: true)
            refreshBrowserFiles()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func copyOrMoveFile(_ relativePath: String, toFolder destinationFolder: String, move: Bool) {
        guard let folder = assetsFolder else { errorMessage = "Piliin muna ang assets folder."; return }
        if move && isTrackedInstalledPath(relativePath) {
            errorMessage = "Tracked installed files ay hindi inililipat; gamitin ang Restore para hindi masira ang backup record."
            return
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let safeSource = try Self.safeRelativePath(relativePath)
            let cleanFolder = destinationFolder.trimmingCharacters(in: .whitespacesAndNewlines)
            let safeFolder = cleanFolder.isEmpty ? "" : try Self.safeRelativePath(cleanFolder)
            let source = folder.appendingPathComponent(safeSource)
            try Self.validateTarget(source, rootPath: folder.standardizedFileURL.path, fileManager: fm)
            let filename = source.lastPathComponent
            let target = safeFolder.isEmpty
                ? folder.appendingPathComponent(filename)
                : folder.appendingPathComponent(safeFolder).appendingPathComponent(filename)
            try Self.validateTarget(target, rootPath: folder.standardizedFileURL.path, fileManager: fm)
            guard !fm.fileExists(atPath: target.path) else {
                throw NSError(domain: "REINFileManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "May existing file na sa destination: \(target.lastPathComponent)"])
            }
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if move { try fm.moveItem(at: source, to: target) } else { try fm.copyItem(at: source, to: target) }
            appendLog(move ? "File moved" : "File copied", "\(relativePath) → \(safeFolder.isEmpty ? "/" : safeFolder)", succeeded: true)
            refreshBrowserFiles()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteFile(_ relativePath: String) {
        guard let folder = assetsFolder else { errorMessage = "Piliin muna ang assets folder."; return }
        guard !isTrackedInstalledPath(relativePath) else {
            errorMessage = "Tracked installed files ay ibalik gamit ang Restore; hindi sila direktang dini-delete."
            return
        }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let safe = try Self.safeRelativePath(relativePath)
            let target = folder.appendingPathComponent(safe)
            try Self.validateTarget(target, rootPath: folder.standardizedFileURL.path, fileManager: fm)
            guard fm.fileExists(atPath: target.path) else { throw CocoaError(.fileNoSuchFile) }
            try fm.removeItem(at: target)
            appendLog("File deleted", safe, succeeded: true)
            refreshBrowserFiles()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func isTrackedInstalledPath(_ path: String) -> Bool {
        backupRecords.contains { record in record.items.contains { $0.relativePath == path } }
    }

    private func countExistingTargets(_ files: [REINInjectionPlanFile]) -> Int {
        guard let assetsFolder else { return 0 }
        return files.reduce(0) { total, item in
            total + (fm.fileExists(atPath: assetsFolder.appendingPathComponent(item.relativePath).path) ? 1 : 0)
        }
    }

    private func appendLog(_ title: String, _ detail: String, succeeded: Bool) {
        let entry = REINInjectionLogEntry(id: UUID(), date: Date(), title: title, detail: detail, succeeded: succeeded)
        logs.append(entry)
        if logs.count > 500 { logs = Array(logs.suffix(500)) }
        do {
            try fm.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(logs)
            try data.write(to: logURL, options: .atomic)
        } catch {
            status += " (Hindi na-save ang history log.)"
        }
    }

    private static func makePlan(from zipURL: URL, battleConfigRelativePath: String) throws -> REINInjectionScanResult {
        let fm = FileManager.default
        let scoped = zipURL.startAccessingSecurityScopedResource()
        defer { if scoped { zipURL.stopAccessingSecurityScopedResource() } }
        let staging = fm.temporaryDirectory
            .appendingPathComponent("REIN-ZIP-Preview", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            guard let archive = Archive(url: zipURL, accessMode: .read) else {
                throw InjectionError.invalidArchive
            }
            var entryCount = 0
            for entry in archive {
                entryCount += 1
                guard entryCount <= 8000 else { throw InjectionError.tooManyEntries }
                let safePath = try safeZipPath(entry.path)
                if entry.type == .symlink { throw InjectionError.symlink }
                guard entry.type == .file else { continue }
                if Int64(entry.uncompressedSize) > 1024 * 1024 * 1024 {
                    throw InjectionError.fileTooLarge(safePath)
                }
                let destination = staging.appendingPathComponent(safePath)
                try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try archive.extract(entry, to: destination)
            }

            guard let enumerator = fm.enumerator(
                at: staging,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            ) else { throw InjectionError.emptyArchive }

            var candidates: [String: REINInjectionPlanFile] = [:]
            var conflicts = Set<String>()
            var skipped = 0
            var pendingSpecial: [String] = []
            var expandedBytes: Int64 = 0

            for case let fileURL as URL in enumerator {
                let values = try fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true else { continue }
                guard values.isSymbolicLink != true else { throw InjectionError.symlink }
                let size = Int64(values.fileSize ?? 0)
                expandedBytes += size
                guard expandedBytes <= 2 * 1024 * 1024 * 1024 else { throw InjectionError.archiveTooLarge }
                let sourcePath = String(fileURL.path.dropFirst(staging.path.count + 1))
                let leaf = fileURL.lastPathComponent.lowercased()
                let relative: String
                let kind: String

                if leaf == "document.unity3d" {
                    relative = "Document/ios/Document.unity3d"
                    kind = "Document"
                } else if leaf == "battleconfig.unity3d" || leaf == "battlesystemconfig.unity3d" {
                    let rawTarget = battleConfigRelativePath.trimmingCharacters(in: .whitespacesAndNewlines)
                    if rawTarget.isEmpty {
                        pendingSpecial.append(sourcePath)
                        skipped += 1
                        continue
                    }
                    relative = try safeRelativePath(rawTarget)
                    kind = "BattleConfig"
                } else {
                    let parts = sourcePath.split(separator: "/").map(String.init)
                    guard let assetsIndex = parts.firstIndex(where: { $0.caseInsensitiveCompare("assets") == .orderedSame }),
                          assetsIndex + 2 < parts.count else {
                        skipped += 1
                        continue
                    }
                    let group = parts[assetsIndex + 1].lowercased()
                    guard ["art", "ui", "audio"].contains(group) else {
                        skipped += 1
                        continue
                    }
                    var relativeParts = Array(parts[(assetsIndex + 1)...])
                    relativeParts[0] = group == "art" ? "Art" : (group == "ui" ? "UI" : "Audio")
                    if relativeParts.count > 1 && relativeParts[1].lowercased() == "android" {
                        throw InjectionError.androidPackage
                    }
                    if relativeParts.count > 1 && relativeParts[1].lowercased() == "ios" {
                        relativeParts[1] = "ios"
                    } else {
                        relativeParts.insert("ios", at: 1)
                    }
                    relative = try safeRelativePath(relativeParts.joined(separator: "/"))
                    kind = relativeParts[0]
                }

                let digest = try sha256(of: fileURL)
                let item = REINInjectionPlanFile(
                    sourceURL: fileURL,
                    relativePath: relative,
                    byteCount: size,
                    sha256: digest,
                    kind: kind
                )
                if let previous = candidates[relative] {
                    if previous.sha256 != digest { conflicts.insert(relative) }
                    else { skipped += 1 }
                } else {
                    candidates[relative] = item
                }
            }
            guard !candidates.isEmpty || !pendingSpecial.isEmpty else {
                throw InjectionError.noSupportedAssets
            }
            let ordered = candidates.values.sorted { $0.relativePath.localizedCaseInsensitiveCompare($1.relativePath) == .orderedAscending }
            return REINInjectionScanResult(
                stagingRoot: staging,
                files: ordered,
                conflicts: conflicts.sorted(),
                skippedCount: skipped,
                pendingSpecialPaths: pendingSpecial.sorted()
            )
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    private static func performInjection(
        folder: URL,
        stagingRoot: URL,
        files: [REINInjectionPlanFile],
        archiveName: String,
        existingRecords: [REINInjectionRecord],
        backupRoot: URL,
        manifestURL: URL
    ) throws -> [REINInjectionRecord] {
        let fm = FileManager.default
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        guard folder.lastPathComponent.caseInsensitiveCompare("assets") == .orderedSame else {
            throw InjectionError.wrongFolder
        }
        let rootPath = folder.standardizedFileURL.path
        let backupID = UUID()
        let backupDirectory = backupRoot.appendingPathComponent(backupID.uuidString, isDirectory: true)
        try fm.createDirectory(at: backupDirectory, withIntermediateDirectories: true)

        var items: [REINInjectionBackupItem] = []
        do {
            // Full preflight: no target is modified until every existing original has been backed up.
            for file in files {
                let relative = try safeRelativePath(file.relativePath)
                let target = folder.appendingPathComponent(relative)
                try validateTarget(target, rootPath: rootPath, fileManager: fm)
                let exists = fm.fileExists(atPath: target.path)
                var backupPath: String? = nil
                if exists {
                    backupPath = relative
                    let backup = backupDirectory.appendingPathComponent(relative)
                    try fm.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.copyItem(at: target, to: backup)
                }
                items.append(REINInjectionBackupItem(
                    relativePath: relative,
                    backupPath: backupPath,
                    fileWasCreated: !exists,
                    installedSHA256: file.sha256,
                    byteCount: file.byteCount
                ))
            }

            // Persist a recovery journal before the first live write. If the app is terminated
            // halfway through, the Library still has enough information to restore this package.
            let record = REINInjectionRecord(id: backupID, archiveName: archiveName, date: Date(), items: items)
            let updated = existingRecords + [record]
            try persist(updated, to: manifestURL)

            // All originals are safe and the recovery journal is durable.
            for (file, item) in zip(files, items) {
                let target = folder.appendingPathComponent(item.relativePath)
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try replaceFile(from: file.sourceURL, to: target, fileManager: fm)
            }
            return updated
        } catch {
            // Roll back every destination, including the file whose replacement may have failed midway.
            let originalError = error
            do {
                try rollbackInjection(folder: folder, items: items, backupDirectory: backupDirectory, fileManager: fm)
                try persist(existingRecords, to: manifestURL)
                try? fm.removeItem(at: backupDirectory)
            } catch {
                // Keep both the backup folder and pending manifest entry for manual recovery.
                throw InjectionError.rollbackRecoveryRequired(
                    originalError.localizedDescription,
                    error.localizedDescription
                )
            }
            throw originalError
        }
    }

    private static func performRestore(
        folder: URL,
        record: REINInjectionRecord,
        existingRecords: [REINInjectionRecord],
        backupRoot: URL,
        manifestURL: URL
    ) throws -> [REINInjectionRecord] {
        let fm = FileManager.default
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        let backupDirectory = backupRoot.appendingPathComponent(record.id.uuidString, isDirectory: true)
        let rootPath = folder.standardizedFileURL.path

        // Verify every required backup before changing a single live file.
        for item in record.items where !item.fileWasCreated {
            guard let backupPath = item.backupPath else { throw InjectionError.missingBackup(item.relativePath) }
            let backup = backupDirectory.appendingPathComponent(try safeRelativePath(backupPath))
            guard fm.fileExists(atPath: backup.path) else { throw InjectionError.missingBackup(item.relativePath) }
        }

        let rollbackDirectory = fm.temporaryDirectory
            .appendingPathComponent("REIN-Restore-Rollback", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: rollbackDirectory, withIntermediateDirectories: true)
        var snapshots: [(relativePath: String, existed: Bool)] = []
        do {
            for item in record.items {
                let relative = try safeRelativePath(item.relativePath)
                let target = folder.appendingPathComponent(relative)
                try validateTarget(target, rootPath: rootPath, fileManager: fm)
                let existed = fm.fileExists(atPath: target.path)
                snapshots.append((relative, existed))
                if existed {
                    let snapshot = rollbackDirectory.appendingPathComponent(relative)
                    try fm.createDirectory(at: snapshot.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.copyItem(at: target, to: snapshot)
                }
            }

            for item in record.items.reversed() {
                let target = folder.appendingPathComponent(item.relativePath)
                if item.fileWasCreated {
                    if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
                } else if let backupPath = item.backupPath {
                    let backup = backupDirectory.appendingPathComponent(backupPath)
                    try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try replaceFile(from: backup, to: target, fileManager: fm)
                }
            }

            let updated = existingRecords.filter { $0.id != record.id }
            try persist(updated, to: manifestURL)
            try? fm.removeItem(at: backupDirectory)
            try? fm.removeItem(at: rollbackDirectory)
            return updated
        } catch {
            // A failed restore returns the live state to the state immediately before restoration.
            for snapshot in snapshots.reversed() {
                let target = folder.appendingPathComponent(snapshot.relativePath)
                if snapshot.existed {
                    let source = rollbackDirectory.appendingPathComponent(snapshot.relativePath)
                    if fm.fileExists(atPath: source.path) {
                        try? fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try? replaceFile(from: source, to: target, fileManager: fm)
                    }
                } else if fm.fileExists(atPath: target.path) {
                    try? fm.removeItem(at: target)
                }
            }
            try? fm.removeItem(at: rollbackDirectory)
            throw error
        }
    }

    private static func rollbackInjection(
        folder: URL,
        items: [REINInjectionBackupItem],
        backupDirectory: URL,
        fileManager fm: FileManager
    ) throws {
        var failures: [String] = []
        for item in items.reversed() {
            let target = folder.appendingPathComponent(item.relativePath)
            do {
                if item.fileWasCreated {
                    if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
                } else if let backupPath = item.backupPath {
                    let backup = backupDirectory.appendingPathComponent(backupPath)
                    guard fm.fileExists(atPath: backup.path) else {
                        throw InjectionError.missingBackup(item.relativePath)
                    }
                    try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try replaceFile(from: backup, to: target, fileManager: fm)
                }
            } catch {
                failures.append("\(item.relativePath): \(error.localizedDescription)")
            }
        }
        if !failures.isEmpty {
            throw InjectionError.rollbackRecoveryRequired("write failure", failures.joined(separator: "; "))
        }
    }

    private static func validateTarget(_ target: URL, rootPath: String, fileManager fm: FileManager) throws {
        let standardized = target.standardizedFileURL.path
        guard standardized.hasPrefix(rootPath.hasSuffix("/") ? rootPath : rootPath + "/") else {
            throw InjectionError.unsafePath
        }
        let relative = String(standardized.dropFirst(rootPath.count + 1))
        let components = relative.split(separator: "/").map(String.init)
        guard !components.isEmpty, !components.contains("..") else { throw InjectionError.unsafePath }
        var cursor = URL(fileURLWithPath: rootPath, isDirectory: true)
        for component in components.dropLast() {
            cursor.appendPathComponent(component, isDirectory: true)
            if fm.fileExists(atPath: cursor.path) {
                let values = try cursor.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard values.isDirectory == true, values.isSymbolicLink != true else {
                    throw InjectionError.unsafePath
                }
            }
        }
        if fm.fileExists(atPath: target.path) {
            let values = try target.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw InjectionError.unsafePath
            }
        }
    }

    private static func replaceFile(from source: URL, to target: URL, fileManager fm: FileManager) throws {
        let temporary = target.deletingLastPathComponent()
            .appendingPathComponent(".\(target.lastPathComponent).rein-\(UUID().uuidString).tmp")
        defer { try? fm.removeItem(at: temporary) }
        try fm.copyItem(at: source, to: temporary)
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
        try fm.moveItem(at: temporary, to: target)
    }

    private static func persist(_ records: [REINInjectionRecord], to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(records)
        try data.write(to: url, options: .atomic)
    }

    private static func safeZipPath(_ raw: String) throws -> String {
        guard !raw.isEmpty, !raw.hasPrefix("/"), !raw.contains("\\"), !raw.contains("\0") else {
            throw InjectionError.unsafeArchivePath(raw)
        }
        let parts = raw.split(separator: "/").map(String.init)
        guard !parts.isEmpty, !parts.contains(".."), !parts.contains("."), !parts[0].hasSuffix(":") else {
            throw InjectionError.unsafeArchivePath(raw)
        }
        return parts.joined(separator: "/")
    }

    private static func safeRelativePath(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("/"), !trimmed.contains("\\"), !trimmed.contains("\0") else {
            throw InjectionError.unsafeArchivePath(raw)
        }
        let parts = trimmed.split(separator: "/").map(String.init)
        guard !parts.isEmpty, !parts.contains(".."), !parts.contains("."), !parts[0].hasSuffix(":") else {
            throw InjectionError.unsafeArchivePath(raw)
        }
        return parts.joined(separator: "/")
    }

    private static func sha256(of url: URL) throws -> String {
        var hasher = SHA256()
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        while true {
            let chunk = try handle.read(upToCount: 1024 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private enum InjectionError: LocalizedError {
        case invalidArchive, emptyArchive, tooManyEntries, archiveTooLarge, fileTooLarge(String)
        case symlink, androidPackage, wrongFolder, noSupportedAssets, specialTargetRequired
        case unsafePath, unsafeArchivePath(String), missingBackup(String)
        case rollbackRecoveryRequired(String, String)

        var errorDescription: String? {
            switch self {
            case .invalidArchive: return "Hindi mabuksan ang ZIP archive."
            case .emptyArchive: return "Walang regular files sa ZIP."
            case .tooManyEntries: return "Lampas 8,000 entries ang ZIP; tinanggihan ang package."
            case .archiveTooLarge: return "Lampas 2 GB ang expanded ZIP; tinanggihan para maiwasan ang storage exhaustion."
            case .fileTooLarge(let path): return "Sobrang laki ng archive entry: \(path)"
            case .symlink: return "May symbolic link sa ZIP. Tinanggihan para mapigilan ang path escape."
            case .androidPackage: return "Android package ito. Gamitin muna ang existing REIN Android-to-iOS converter."
            case .wrongFolder: return "Piliin ang eksaktong MLBB assets folder."
            case .noSupportedAssets: return "Walang supported Art, UI, Audio, Document o naka-map na BattleConfig files sa ZIP."
            case .specialTargetRequired: return "May BattleConfig file, pero kailangan ang eksaktong destination path nito sa loob ng assets folder."
            case .unsafePath: return "Unsafe target path o symbolic link ang nakita. Walang files na isinulat."
            case .unsafeArchivePath(let path): return "Unsafe path sa ZIP o destination: \(path)"
            case .missingBackup(let path): return "Missing backup para sa \(path). Itinigil ang restore bago magbago ng files."
            case .rollbackRecoveryRequired(let original, let recovery):
                return "Hindi nakumpleto ang automatic rollback (\(original)). Nanatili ang recovery backup at pending Library record. Recovery issue: \(recovery)"
            }
        }
    }
}

struct REINAssetInjectionView: View {
    @StateObject private var manager = REINInjectionManager()
    @State private var selectedSection = "Inject"
    @State private var showFolderPicker = false
    @State private var showZIPPicker = false
    @State private var showPatchCreator = false
    @State private var showShareSheet = false
    @State private var shareURL: URL?
    @State private var battleConfigRelativePath = ""
    @State private var browserSearch = ""
    @State private var showFavoritesOnly = false
    @State private var destinationRelativeFolder = ""
    @State private var activeFileSheet: REINFileSheet?
    @State private var renameValue = ""
    @State private var pendingDelete: REINBrowserItem?
    @State private var showDeleteConfirmation = false

    private let red = Color(red: 0.66, green: 0.33, blue: 0.97)
    private let panelColor = Color(red: 0.075, green: 0.060, blue: 0.095)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("REIN SKIN MANAGER")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(red)
                Text("Inspect • inject • backup • restore • verify")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.64))
            }
            sectionPicker
            ScrollView {
                Group {
                    switch selectedSection {
                    case "Files": fileBrowserSection
                    case "Library": librarySection
                    case "Downloads": downloadsSection
                    case "Patch Export": patchSection
                    case "Diagnostics": diagnosticsSection
                    default: injectSection
                    }
                }
                .padding(.bottom, 18)
            }
        }
        .padding(.horizontal, 2)
        .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                manager.setAssetsFolder(url)
            } catch { manager.errorMessage = error.localizedDescription }
        }
        .fileImporter(isPresented: $showZIPPicker, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                manager.scanArchive(url, battleConfigRelativePath: battleConfigRelativePath)
            } catch { manager.errorMessage = error.localizedDescription }
        }
        .sheet(isPresented: $showPatchCreator) {
            NavigationView { REINPatchCreatorView() }
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL { ActivityView(activityItems: [shareURL]) }
        }
        .sheet(item: $activeFileSheet) { sheet in
            NavigationView {
                VStack(alignment: .leading, spacing: 12) {
                    if sheet.mode == "preview" {
                        ScrollView {
                            Text(manager.previewDescription(for: sheet.item.relativePath))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                        }
                    } else {
                        Text("New filename")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(.gray)
                        TextField("Filename including extension", text: $renameValue)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(panelColor)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                            .foregroundColor(.white)
                        Button("SAVE RENAME") {
                            manager.renameFile(sheet.item.relativePath, to: renameValue)
                            activeFileSheet = nil
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(red)
                        Spacer()
                    }
                }
                .padding()
                .background(Color(red: 0.018, green: 0.022, blue: 0.028).ignoresSafeArea())
                .navigationTitle(sheet.mode == "preview" ? "File Preview" : "Rename File")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("CLOSE") { activeFileSheet = nil }
                    }
                }
            }
        }
        .confirmationDialog(
            "Delete \(pendingDelete?.relativePath ?? "selected file")?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("DELETE FILE", role: .destructive) {
                if let pendingDelete { manager.deleteFile(pendingDelete.relativePath) }
                pendingDelete = nil
            }
            Button("CANCEL", role: .cancel) { pendingDelete = nil }
        }
        .onChange(of: browserSearch) { value in manager.refreshBrowserFiles(search: value, favoritesOnly: showFavoritesOnly) }
        .onChange(of: showFavoritesOnly) { value in manager.refreshBrowserFiles(search: browserSearch, favoritesOnly: value) }
        .alert("REIN File Manager", isPresented: Binding(
            get: { manager.errorMessage != nil },
            set: { if !$0 { manager.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { manager.errorMessage = nil }
        } message: {
            Text(manager.errorMessage ?? "")
        }
    }

    private var sectionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(["Inject", "Files", "Library", "Downloads", "Patch Export", "Diagnostics"], id: \.self) { section in
                    Button {
                        selectedSection = section
                        if section == "Downloads" { manager.refreshDownloads() }
                        if section == "Files" { manager.refreshBrowserFiles(search: browserSearch, favoritesOnly: showFavoritesOnly) }
                    } label: {
                        Text(section.uppercased())
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(selectedSection == section ? .white : .gray)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .background(selectedSection == section ? red : panelColor)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var injectSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            panel {
                Label(manager.assetsFolder?.lastPathComponent ?? "No MLBB assets folder selected", systemImage: "folder")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Button { showFolderPicker = true } label: {
                    Label("SELECT MLBB ASSETS FOLDER", systemImage: "folder.badge.plus")
                        .font(.system(size: 10, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(11)
                }
                .buttonStyle(.borderedProminent)
                .tint(red)
                Text("Piliin ang Documents/dragon2017/assets folder na available sa iOS Files. Ang app ay hindi nakakabukas ng nakatagong private container ng MLBB kung hindi ito inilalantad ng iOS Files.")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.62))
            }

            panel {
                Text("SPECIAL ASSET ROUTING")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(red)
                Text("Awtomatikong tinatarget ang Document.unity3d sa Document/ios/Document.unity3d. Para sa battleconfig.unity3d o BattleSystemConfig.unity3d, ilagay ang eksaktong target path relative sa assets folder. Kapag blank, hindi ito isasama.")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.66))
                TextField("BattleConfig target path inside assets", text: $battleConfigRelativePath)
                    .font(.system(size: 10))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(11)
                    .background(Color.black.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.white)
            }

            Button { showZIPPicker = true } label: {
                Label(manager.isBusy ? "WORKING…" : "SELECT / INSPECT CONVERTED ZIP", systemImage: "doc.zipper")
                    .font(.system(size: 11, weight: .black))
                    .frame(maxWidth: .infinity)
                    .padding(14)
            }
            .buttonStyle(.borderedProminent)
            .tint(red)
            .disabled(manager.isBusy || manager.assetsFolder == nil)

            panel {
                Text("ZIP PREVIEW & CONFLICT CHECK")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(red)
                Text(manager.archiveName.isEmpty ? "Wala pang ZIP na na-inspect." : manager.archiveName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                Text(manager.status)
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.72))
                if !manager.plan.isEmpty || !manager.pendingSpecialPaths.isEmpty {
                    if !manager.plan.isEmpty { 
                        HStack(spacing: 8) {
                            metric("\(manager.plan.count)", "TARGET FILES")
                            metric("\(manager.overwriteCount)", "OVERWRITES")
                            metric("\(manager.skippedCount)", "SKIPPED")
                        }
                    }
                    if !manager.pendingSpecialPaths.isEmpty {
                        Text("BATTLECONFIG AWAITING TARGET: \(manager.pendingSpecialPaths.joined(separator: ", "))")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.orange)
                    }
                    if !manager.conflictPaths.isEmpty {
                        Text("DUPLICATE DESTINATIONS — INJECTION BLOCKED")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.red)
                        ForEach(manager.conflictPaths.prefix(12), id: \.self) { path in
                            Text("• \(path)").font(.system(size: 8)).foregroundColor(.orange)
                        }
                    }
                    Divider().overlay(Color.white.opacity(0.12))
                    ForEach(manager.plan.prefix(40)) { item in
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: item.kind == "Document" ? "doc.text" : (item.kind == "BattleConfig" ? "gearshape.2" : "doc.zipper"))
                                .foregroundColor(red)
                                .font(.system(size: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.relativePath)
                                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white)
                                    .textSelection(.enabled)
                                Text("\(ByteCountFormatter.string(fromByteCount: item.byteCount, countStyle: .file)) • SHA-256 \(String(item.sha256.prefix(12)))…")
                                    .font(.system(size: 8))
                                    .foregroundColor(.gray)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    if manager.plan.count > 40 {
                        Text("+ \(manager.plan.count - 40) more files")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.gray)
                    }
                    Button { manager.inject() } label: {
                        Label("INJECT WITH FULL BACKUP", systemImage: "arrow.down.to.line")
                            .font(.system(size: 11, weight: .black))
                            .frame(maxWidth: .infinity)
                            .padding(13)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(red)
                    .disabled(manager.isBusy || manager.conflictPaths.count > 0 || manager.plan.isEmpty || manager.assetsFolder == nil)
                }
            }
        }
    }

    private var fileBrowserSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            panel {
                Text("ADVANCED ASSET FILE BROWSER")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(red)
                Text("Browse at searchin ang files sa napiling assets folder. Copy, move, rename, delete, preview at favorites ay limitado sa folder na pinili mo.")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.65))
                TextField("Search filename or folder path", text: $browserSearch)
                    .font(.system(size: 10))
                    .padding(10)
                    .background(Color.black.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.white)
                TextField("Destination folder inside assets (blank = assets root)", text: $destinationRelativeFolder)
                    .font(.system(size: 9))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(10)
                    .background(Color.black.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .foregroundColor(.white)
                Toggle("FAVORITES ONLY", isOn: $showFavoritesOnly)
                    .font(.system(size: 9, weight: .bold))
                    .toggleStyle(SwitchToggleStyle(tint: red))
                Button("REFRESH FILE LIST") {
                    manager.refreshBrowserFiles(search: browserSearch, favoritesOnly: showFavoritesOnly)
                }
                .font(.system(size: 9, weight: .black))
                .buttonStyle(.bordered)
                .tint(red)
                Text("\(manager.browserItems.count) visible file(s) • up to 5,000 files shown")
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
            }
            panel {
                if manager.browserItems.isEmpty {
                    Text("Walang file na tugma. Piliin muna ang assets folder at pindutin ang refresh.")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                }
                ForEach(manager.browserItems.prefix(250)) { item in
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.relativePath)
                                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(2)
                            Text("\(ByteCountFormatter.string(fromByteCount: item.byteCount, countStyle: .file)) • \(item.modifiedDate?.formatted(date: .numeric, time: .shortened) ?? "date unknown")")
                                .font(.system(size: 7))
                                .foregroundColor(.gray)
                        }
                        Spacer(minLength: 2)
                        Button {
                            manager.toggleFavorite(item.relativePath)
                        } label: {
                            Image(systemName: manager.favoritePaths.contains(item.relativePath) ? "star.fill" : "star")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(manager.favoritePaths.contains(item.relativePath) ? .yellow : .gray)
                        }
                        .buttonStyle(.plain)
                        Menu {
                            Button("PREVIEW") { activeFileSheet = REINFileSheet(mode: "preview", item: item) }
                            Button("COPY TO DESTINATION") {
                                manager.copyOrMoveFile(item.relativePath, toFolder: destinationRelativeFolder, move: false)
                            }
                            Button("MOVE TO DESTINATION") {
                                manager.copyOrMoveFile(item.relativePath, toFolder: destinationRelativeFolder, move: true)
                            }
                            Button("RENAME") {
                                renameValue = item.relativePath.split(separator: "/").last.map(String.init) ?? item.relativePath
                                activeFileSheet = REINFileSheet(mode: "rename", item: item)
                            }
                            Button("DELETE", role: .destructive) {
                                pendingDelete = item
                                showDeleteConfirmation = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(red)
                        }
                    }
                    .padding(.vertical, 6)
                    Divider().overlay(Color.white.opacity(0.08))
                }
                if manager.browserItems.count > 250 {
                    Text("Showing first 250 matches. Use search to narrow the list.")
                        .font(.system(size: 8))
                        .foregroundColor(.gray)
                }
            }
        }
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 11) {
            panel {
                Text("INSTALLED SKINS LIBRARY")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(red)
                Text("\(manager.backupRecords.count) reversible package record(s) • \(manager.backupRecords.reduce(0) { $0 + $1.items.count }) tracked files")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.65))
                if manager.backupRecords.isEmpty {
                    Text("Wala pang package na na-inject gamit ang REIN File Manager.")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                ForEach(manager.backupRecords.reversed()) { record in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(record.archiveName)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                        Text("\(record.items.count) files • \(ByteCountFormatter.string(fromByteCount: record.totalBytes, countStyle: .file)) • \(record.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 8))
                            .foregroundColor(.gray)
                        HStack {
                            Button("VERIFY") { manager.verify(record) }
                                .font(.system(size: 8, weight: .black))
                                .buttonStyle(.bordered)
                                .tint(.blue)
                            Button("RESTORE PACKAGE") { manager.restore(record) }
                                .font(.system(size: 8, weight: .black))
                                .buttonStyle(.bordered)
                                .tint(.orange)
                        }
                    }
                    .padding(.vertical, 7)
                    Divider().overlay(Color.white.opacity(0.10))
                }
                if !manager.backupRecords.isEmpty {
                    Button("RESTORE ALL PACKAGES") { manager.restoreAll() }
                        .font(.system(size: 9, weight: .black))
                        .buttonStyle(.borderedProminent)
                        .tint(red)
                        .disabled(manager.isBusy)
                }
            }
            Text("Ang restore ay para lamang sa mga file na minanage ng REIN at may valid backup manifest. Hindi nito binubura ang ibang installed skins.")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.6))
        }
    }

    private var downloadsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            panel {
                Text("DOWNLOAD CENTER")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(red)
                Text("Gamitin ang existing REIN skin catalog downloads. Naka-download muna ang ZIP sa Documents/REINDownloads; walang automatic injection.")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.68))
                Button("REFRESH LOCAL DOWNLOADS") { manager.refreshDownloads() }
                    .font(.system(size: 9, weight: .black))
                    .buttonStyle(.bordered)
                    .tint(red)
                Text("\(manager.downloadedArchives.count) ZIP file(s) saved locally")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                ForEach(manager.downloadedArchives, id: \.self) { url in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(url.lastPathComponent)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text("Documents/REINDownloads")
                                .font(.system(size: 8))
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        Button("INSPECT") {
                            manager.scanArchive(url, battleConfigRelativePath: battleConfigRelativePath)
                            selectedSection = "Inject"
                        }
                        .font(.system(size: 8, weight: .black))
                        .buttonStyle(.bordered)
                        .tint(red)
                    }
                }
            }
            REINSkinDownloadsView(
                onDownloaded: { _, _ in manager.refreshDownloads() },
                onDownloadedWithSkinID: { _, _, _ in manager.refreshDownloads() },
                initialCategory: "All",
                downloadOnly: true,
                categoryChoices: ["All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Radiant Kits", "Vulcan Skins", "Anime Skins", "Skin Slots"],
                allowedCategories: ["Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Radiant Kits", "Vulcan Skins", "Anime Skins", "Skin Slots"]
            )
        }
    }

    private var patchSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            panel {
                Text("PATCH EXPORT")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(red)
                Text("Buksan ang existing REIN schema-v9 .3105 package creator. Puwede mong i-export ang converted assets kasama ang exact target bundle identifier at relative folder; hindi nito direktang sinusulatan ang private MLBB container.")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.68))
                Button { showPatchCreator = true } label: {
                    Label("OPEN PATCH EXPORT WORKSPACE", systemImage: "shippingbox")
                        .font(.system(size: 10, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                }
                .buttonStyle(.borderedProminent)
                .tint(red)
            }
        }
    }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            panel {
                Text("INSTALLATION HISTORY & DIAGNOSTICS")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(red)
                Text(manager.status)
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.68))
                Button {
                    if let url = manager.exportDiagnostics() {
                        shareURL = url
                        showShareSheet = true
                    }
                } label: {
                    Label("EXPORT DIAGNOSTIC LOG", systemImage: "square.and.arrow.up")
                        .font(.system(size: 9, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(11)
                }
                .buttonStyle(.bordered)
                .tint(red)
                ForEach(manager.logs.reversed().prefix(100)) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Image(systemName: entry.succeeded ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                .foregroundColor(entry.succeeded ? .green : .red)
                            Text(entry.title)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text(entry.date.formatted(date: .numeric, time: .shortened))
                                .font(.system(size: 7))
                                .foregroundColor(.gray)
                        }
                        Text(entry.detail)
                            .font(.system(size: 8))
                            .foregroundColor(.white.opacity(0.62))
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9, content: content)
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panelColor)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(size: 14, weight: .black, design: .rounded)).foregroundColor(.white)
            Text(label).font(.system(size: 7, weight: .bold)).foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.black.opacity(0.20))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
