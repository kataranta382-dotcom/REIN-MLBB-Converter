import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

/// Direct, reversible injection of already-converted iOS skin ZIPs into the
/// user-selected MLBB assets directory. Android conversion remains in the
/// existing converter pipeline; this view never guesses Android -> iOS paths.
struct REINAssetInjectionView: View {
    @State private var showFolderPicker = false
    @State private var showZIPPicker = false
    @State private var assetsFolder: URL?
    @State private var isInjecting = false
    @State private var status = "Piliin ang MLBB Documents/dragon2017/assets folder."
    @State private var records: [InjectionRecord] = []
    @State private var errorMessage: String?

    private let backupRoot = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("REIN/InjectionBackups", isDirectory: true)

    private struct BackupItem: Codable {
        let relativePath: String
        let backupPath: String?
        let fileWasCreated: Bool
    }
    private struct InjectionRecord: Codable, Identifiable {
        let id: UUID
        let archiveName: String
        let date: Date
        let items: [BackupItem]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("REIN FILE INJECTION")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 0.94, green: 0.12, blue: 0.18))
                Text("Direct folder injection • automatic backup • per-package restore")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
            }
            panel {
                Label(assetsFolder?.lastPathComponent ?? "No assets folder selected", systemImage: "folder")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    Button("SELECT MLBB ASSETS FOLDER") { showFolderPicker = true }
                        .font(.system(size: 10, weight: .black))
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                Text("Piliin ang eksaktong assets folder sa loob ng Documents/dragon2017. Hindi nito gagalawin ang ibang folder.")
                    .font(.system(size: 9)).foregroundColor(.gray)
            }
            Button {
                showZIPPicker = true
            } label: {
                Label(isInjecting ? "INJECTING…" : "INJECT CONVERTED iOS ZIP", systemImage: "arrow.down.to.line")
                    .font(.system(size: 11, weight: .black))
                    .frame(maxWidth: .infinity).padding(13)
            }
            .buttonStyle(.borderedProminent).tint(.red)
            .disabled(assetsFolder == nil || isInjecting)
            panel {
                Text("INJECTION LOG").font(.system(size: 10, weight: .black)).foregroundColor(.red)
                Text(status).font(.system(size: 10)).foregroundColor(.white.opacity(0.8))
                if !records.isEmpty {
                    Text("BACKUPS & RESTORE").font(.system(size: 10, weight: .black)).foregroundColor(.red)
                    ForEach(records.reversed()) { record in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(record.archiveName).font(.system(size: 10, weight: .bold)).foregroundColor(.white)
                            Text("\(record.items.count) target files • \(record.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 9)).foregroundColor(.gray)
                            Button("RESTORE THIS PACKAGE") { restore(record) }
                                .font(.system(size: 9, weight: .black))
                                .tint(.orange).buttonStyle(.bordered)
                        }
                        .padding(.vertical, 5)
                    }
                    Button("RESTORE ALL INJECTIONS") { restoreAll() }
                        .font(.system(size: 10, weight: .black))
                        .tint(.red).buttonStyle(.bordered)
                }
            }
        }
        .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let name = url.lastPathComponent
                guard name.caseInsensitiveCompare("assets") == .orderedSame else { throw InjectionError.wrongFolder }
                assetsFolder = url
                status = "Assets folder selected. Ready for an iOS-converted ZIP."
            } catch { errorMessage = error.localizedDescription }
        }
        .fileImporter(isPresented: $showZIPPicker, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                inject(url)
            } catch { errorMessage = error.localizedDescription }
        }
        .alert("Injection Error", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .onAppear { loadRecords() }
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9, content: content)
            .padding(13).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.075, green: 0.085, blue: 0.105))
            .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    private func inject(_ zipURL: URL) {
        guard let destination = assetsFolder else { return }
        isInjecting = true
        defer { isInjecting = false }
        let scoped = zipURL.startAccessingSecurityScopedResource()
        defer { if scoped { zipURL.stopAccessingSecurityScopedResource() } }
        let destinationScoped = destination.startAccessingSecurityScopedResource()
        defer { if destinationScoped { destination.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let backupID = UUID()
        let backupDirectory = backupRoot.appendingPathComponent(backupID.uuidString, isDirectory: true)
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            try fm.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: staging) }
            try fm.unzipItem(at: zipURL, to: staging)
            guard let enumerator = fm.enumerator(at: staging, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else {
                throw InjectionError.emptyArchive
            }
            var candidates: [(URL, String)] = []
            for case let file as URL in enumerator {
                let values = try file.resourceValues(forKeys: [.isRegularFileKey])
                guard values.isRegularFile == true else { continue }
                let parts = file.path.replacingOccurrences(of: staging.path + "/", with: "").split(separator: "/").map(String.init)
                guard let assetsIndex = parts.firstIndex(where: { $0.caseInsensitiveCompare("assets") == .orderedSame }),
                      assetsIndex + 2 < parts.count else { continue }
                let group = parts[assetsIndex + 1].lowercased()
                guard ["art", "ui", "audio"].contains(group) else { continue }
                var relativeParts = Array(parts[(assetsIndex + 1)...])
                relativeParts[0] = group == "art" ? "Art" : (group == "ui" ? "UI" : "Audio")
                if relativeParts.count > 1 && relativeParts[1].lowercased() == "android" {
                    throw InjectionError.androidPackage
                }
                if relativeParts.count > 1 && relativeParts[1].lowercased() == "ios" { relativeParts[1] = "ios" }
                else { relativeParts.insert("ios", at: 1) }
                let relative = relativeParts.joined(separator: "/")
                guard !relativeParts.contains(".."), !relative.hasPrefix("/") else { throw InjectionError.unsafePath }
                candidates.append((file, relative))
            }
            guard !candidates.isEmpty else { throw InjectionError.noSupportedAssets }
            var items: [BackupItem] = []
            for (source, relative) in candidates {
                let target = destination.appendingPathComponent(relative)
                let standardizedRoot = destination.standardizedFileURL.path + "/"
                guard target.standardizedFileURL.path.hasPrefix(standardizedRoot) else { throw InjectionError.unsafePath }
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                let backupPath: String?
                let created: Bool
                if fm.fileExists(atPath: target.path) {
                    let backup = backupDirectory.appendingPathComponent(relative)
                    try fm.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.copyItem(at: target, to: backup)
                    backupPath = relative
                    created = false
                } else {
                    backupPath = nil
                    created = true
                }
                try fm.copyItem(at: source, to: target)
                items.append(BackupItem(relativePath: relative, backupPath: backupPath, fileWasCreated: created))
            }
            let record = InjectionRecord(id: backupID, archiveName: zipURL.lastPathComponent, date: Date(), items: items)
            records.append(record)
            try saveRecords()
            status = "SUCCESS: \(items.count) files injected. Original files backed up before replacement."
        } catch {
            status = "FAILED: \(error.localizedDescription)"
            errorMessage = error.localizedDescription
        }
    }

    private func restore(_ record: InjectionRecord) {
        guard let destination = assetsFolder else { errorMessage = InjectionError.selectFolder.localizedDescription; return }
        let scoped = destination.startAccessingSecurityScopedResource()
        defer { if scoped { destination.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        do {
            for item in record.items.reversed() {
                let target = destination.appendingPathComponent(item.relativePath)
                if item.fileWasCreated {
                    try? fm.removeItem(at: target)
                } else if let relativeBackup = item.backupPath {
                    let backup = backupRoot.appendingPathComponent(record.id.uuidString).appendingPathComponent(relativeBackup)
                    guard fm.fileExists(atPath: backup.path) else { throw InjectionError.missingBackup(item.relativePath) }
                    try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try? fm.removeItem(at: target)
                    try fm.copyItem(at: backup, to: target)
                }
            }
            records.removeAll { $0.id == record.id }
            try saveRecords()
            try? fm.removeItem(at: backupRoot.appendingPathComponent(record.id.uuidString))
            status = "RESTORED: \(record.archiveName)"
        } catch { errorMessage = error.localizedDescription }
    }

    private func restoreAll() {
        for record in records.reversed() { restore(record) }
    }

    private func manifestURL() -> URL { backupRoot.appendingPathComponent("manifest.json") }
    private func loadRecords() {
        guard let data = try? Data(contentsOf: manifestURL()),
              let decoded = try? JSONDecoder().decode([InjectionRecord].self, from: data) else { return }
        records = decoded
    }
    private func saveRecords() throws {
        try FileManager.default.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(records)
        try data.write(to: manifestURL(), options: .atomic)
    }

    private enum InjectionError: LocalizedError {
        case accessDenied, wrongFolder, emptyArchive, noSupportedAssets, androidPackage, unsafePath, selectFolder, missingBackup(String)
        var errorDescription: String? {
            switch self {
            case .accessDenied: return "Hindi nabigyan ng access ang selected folder."
            case .wrongFolder: return "Piliin ang eksaktong assets folder."
            case .emptyArchive: return "Walang mabasang files sa ZIP."
            case .noSupportedAssets: return "Walang Art/ios, UI/ios, o Audio/ios assets sa ZIP."
            case .androidPackage: return "Android package ito. Patakbuhin muna sa existing REIN converter."
            case .unsafePath: return "Unsafe ZIP path detected; walang files na dapat isulat."
            case .selectFolder: return "Piliin muna ang MLBB assets folder."
            case .missingBackup(let path): return "Missing backup for \(path). Restore stopped."
            }
        }
    }
}
