import SwiftUI
import UniformTypeIdentifiers
import CryptoKit
import Foundation
import UIKit

/// MLBB-only patch manager. A user-authorized MLBB data folder is remembered
/// with an iOS security-scoped bookmark, so it does not need to be selected
/// for every patch.
struct REINPatchManagerView: View {
    @State private var showPackageImporter = false
    @State private var showFolderImporter = false
    @State private var package: DecodedPackage?
    @State private var packageName = ""
    @State private var packageBundle = ""
    @State private var packageURL: URL?
    @State private var targetFolderURL: URL?
    @State private var status = "Import a .3105 patch package to begin."
    @State private var isBusy = false
    @State private var errorMessage: String?

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)
    private let mlbbBundleIdentifier = "com.mobile.legends"
    private let targetBookmarkKey = "REIN.MLBB.TargetFolderBookmark"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Label("PATCH MANAGER", systemImage: "shippingbox.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(accent)
                Text("Import an MLBB .3105 package, then apply it to your saved MLBB data folder.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }

            Button { status = "Opening Files… Select a .3105 patch package."; showPackageImporter = true } label: {
                Label(packageURL?.lastPathComponent ?? "IMPORT .3105 PATCH", systemImage: "square.and.arrow.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(accent)
                    .cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(isBusy)

            if let package {
                VStack(alignment: .leading, spacing: 10) {
                    Label("PACKAGE VALIDATED", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.green)
                    infoRow("Patch", package.project.name)
                    infoRow("Bundle ID", package.project.allBundleIdentifiers.joined(separator: ", "))
                    infoRow("Replacement files", "\(package.project.rules.count)")
                    infoRow("Schema", "v\(package.schemaVersion)")
                }
                .padding(15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(13)
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)

                if let targetFolderURL {
                    HStack(spacing: 10) {
                        Label("MLBB FOLDER CONNECTED", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.green)
                        Spacer()
                        Text(targetFolderURL.lastPathComponent)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.gray)
                            .lineLimit(1)
                        Button("Change") { showFolderImporter = true }
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(accent)
                            .disabled(isBusy)
                    }
                } else {
                    Button { showFolderImporter = true } label: {
                        Label("CONNECT MLBB FOLDER ONCE", systemImage: "folder.badge.plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(Color.white.opacity(0.10))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                }

                Button(action: applyPatch) {
                    HStack {
                        if isBusy { ProgressView().tint(.white) }
                        Image(systemName: "checkmark.circle.fill")
                        Text(isBusy ? "APPLYING PATCH..." : "APPLY PATCH")
                    }
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(17)
                    .background(targetFolderURL == nil ? Color.gray : accent)
                    .cornerRadius(13)
                }
                .buttonStyle(.plain)
                .disabled(targetFolderURL == nil || isBusy)
            }

            Text(status)
                .font(.system(size: 11))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)

            Text("Existing files are backed up before replacement. REIN remembers the folder you explicitly authorize. iOS does not let an ordinary app open MLBB's private container unless that location is exposed to the Files document picker.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .sheet(isPresented: $showPackageImporter) {
            PatchPackageDocumentPicker { selectedURL in
                importPackage(.success([selectedURL]))
            }
        }
        .fileImporter(
            isPresented: $showFolderImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            connectMLBBFolder(result)
        }
        .onAppear(perform: restoreMLBBFolderBookmark)
        .alert("Patch Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundColor(.gray)
            Spacer(minLength: 12)
            Text(value).foregroundColor(.white).multilineTextAlignment(.trailing)
        }
        .font(.system(size: 11, weight: .medium))
    }

    private func importPackage(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else {
                throw PatchError.invalidPackage
            }
            guard url.pathExtension.lowercased() == "3105" else {
                throw PatchError.invalidPackage
            }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let decoded = try decodePackage(Data(contentsOf: url))
            package = decoded
            packageName = decoded.project.name
            packageBundle = decoded.project.allBundleIdentifiers.joined(separator: ", ")
            packageURL = url
            status = targetFolderURL == nil
                ? "MLBB patch validated. Connect your MLBB data folder once to enable Apply Patch."
                : "MLBB patch validated. Your saved MLBB folder is ready."
        } catch {
            package = nil
            packageURL = nil
            status = "Import failed: " + error.localizedDescription
            errorMessage = error.localizedDescription
        }
    }

    private func connectMLBBFolder(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else {
                throw PatchError.permissionDenied
            }
            let access = url.startAccessingSecurityScopedResource()
            guard access else { throw PatchError.permissionDenied }
            defer { url.stopAccessingSecurityScopedResource() }

            let bookmark = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(bookmark, forKey: targetBookmarkKey)
            targetFolderURL = url
            status = "MLBB folder connected and saved. Future patches can use Apply Patch without selecting the folder again."
        } catch {
            errorMessage = error.localizedDescription
            status = "Could not save MLBB folder access."
        }
    }

    private func restoreMLBBFolderBookmark() {
        guard let bookmark = UserDefaults.standard.data(forKey: targetBookmarkKey) else { return }
        do {
            var isStale = false
            let url = try URL(
                resolvingBookmarkData: bookmark,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            if isStale {
                let access = url.startAccessingSecurityScopedResource()
                guard access else { throw PatchError.permissionDenied }
                defer { url.stopAccessingSecurityScopedResource() }
                let renewed = try url.bookmarkData(
                    options: .withSecurityScope,
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                UserDefaults.standard.set(renewed, forKey: targetBookmarkKey)
            }
            targetFolderURL = url
            if package == nil {
                status = "Saved MLBB folder restored. Import an MLBB .3105 patch."
            }
        } catch {
            targetFolderURL = nil
            UserDefaults.standard.removeObject(forKey: targetBookmarkKey)
            status = "Saved MLBB folder access expired. Connect the folder again."
        }
    }

    private func applyPatch() {
        guard let package, let destinationURL = targetFolderURL else { return }
        isBusy = true
        status = "Validating patch destinations..."
        let access = destinationURL.startAccessingSecurityScopedResource()
        guard access else {
            isBusy = false
            status = "MLBB folder permission is no longer available. Connect the folder again."
            errorMessage = PatchError.permissionDenied.localizedDescription
            return
        }
        defer {
            destinationURL.stopAccessingSecurityScopedResource()
            isBusy = false
        }

        do {
            let fm = FileManager.default
            let root = destinationURL.standardizedFileURL
            let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
            let backupRoot = root.appendingPathComponent(".REINBackups", isDirectory: true)
                .appendingPathComponent("\(Int(Date().timeIntervalSince1970))_\(safeName(package.project.name))", isDirectory: true)

            // Preflight every operation before changing any destination file.
            var planned: [(rule: Rule, relative: String, target: URL)] = []
            var destinations = Set<String>()
            for rule in package.project.rules {
                let relative = try safeRelativePath(rule.relativePath)
                let target = root.appendingPathComponent(relative).standardizedFileURL
                guard target.path.hasPrefix(rootPath),
                      destinations.insert(target.path).inserted else {
                    throw PatchError.unsafePath
                }
                var isDirectory: ObjCBool = false
                if fm.fileExists(atPath: target.path, isDirectory: &isDirectory), isDirectory.boolValue {
                    throw PatchError.destinationIsDirectory
                }
                planned.append((rule, relative, target))
            }

            // Keep a transaction log so a failed operation restores the previous state.
            var backedUp: [(target: URL, backup: URL)] = []
            var newlyCreated: [URL] = []
            do {
                try fm.createDirectory(at: backupRoot, withIntermediateDirectories: true)
                for item in planned {
                    let parent = item.target.deletingLastPathComponent()
                    try fm.createDirectory(at: parent, withIntermediateDirectories: true)

                    if fm.fileExists(atPath: item.target.path) {
                        let backup = backupRoot.appendingPathComponent(item.relative)
                        try fm.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try fm.copyItem(at: item.target, to: backup)
                        backedUp.append((item.target, backup))
                    } else {
                        newlyCreated.append(item.target)
                    }
                    try item.rule.replacementData.write(to: item.target, options: .atomic)
                }
            } catch {
                // Roll back in reverse order; preserve the original apply error.
                for target in newlyCreated.reversed() where fm.fileExists(atPath: target.path) {
                    try? fm.removeItem(at: target)
                }
                for entry in backedUp.reversed() {
                    if fm.fileExists(atPath: entry.target.path) {
                        try? fm.removeItem(at: entry.target)
                    }
                    try? fm.copyItem(at: entry.backup, to: entry.target)
                }
                throw error
            }

            status = "Apply complete: \(planned.count) file(s) written. Backup saved in .REINBackups."
        } catch {
            status = "Apply failed. REIN attempted to restore files changed by this operation."
            errorMessage = error.localizedDescription
        }
    }

    private func decodePackage(_ data: Data) throws -> DecodedPackage {
        let magic = Data("3105PATCH\0".utf8)
        guard data.count > magic.count, data.prefix(magic.count) == magic else {
            throw PatchError.invalidPackage
        }
        let envelope = try PropertyListDecoder().decode(Envelope.self, from: Data(data.dropFirst(magic.count)))
        guard (1...3).contains(envelope.schemaVersion), !envelope.isPasswordProtected,
              let key = envelope.publicContentKey, key.count == 32,
              Data(SHA256.hash(data: key)) == envelope.keyFingerprint else {
            throw PatchError.unsupportedOrProtected
        }
        let aad = Data("3105PATCH/v\(envelope.schemaVersion)/payload/\(envelope.packageID.uuidString)".utf8)
        let sealed = try AES.GCM.SealedBox(combined: envelope.encryptedPayload)
        let clear = try AES.GCM.open(sealed, using: SymmetricKey(data: key), authenticating: aad)
        let payload = try PropertyListDecoder().decode(Payload.self, from: clear)
        guard payload.project.allBundleIdentifiers.contains(mlbbBundleIdentifier),
              payload.project.rules.allSatisfy({ $0.bundleID == mlbbBundleIdentifier }),
              payload.project.directories.allSatisfy({ $0.bundleID == mlbbBundleIdentifier }) else {
            throw PatchError.wrongTargetApp
        }
        guard payload.project.id == envelope.packageID,
              !payload.project.isPrivate,
              !payload.project.rules.isEmpty,
              payload.project.rules.count <= 10000,
              !payload.project.allBundleIdentifiers.isEmpty,
              payload.replacementDigests.count == payload.project.rules.count else {
            throw PatchError.invalidPackage
        }
        for rule in payload.project.rules {
            let path = try safeRelativePath(rule.relativePath)
            guard payload.project.allBundleIdentifiers.contains(rule.bundleID),
                  !rule.replacementFilename.isEmpty,
                  !rule.replacementFilename.contains("/"),
                  !rule.replacementFilename.contains("\\"),
                  payload.replacementDigests[rule.id.uuidString] == Data(SHA256.hash(data: rule.replacementData)),
                  !path.isEmpty else {
                throw PatchError.integrityFailure
            }
        }
        return DecodedPackage(schemaVersion: envelope.schemaVersion, project: payload.project)
    }

    private func safeRelativePath(_ raw: String) throws -> String {
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard !raw.isEmpty, raw.utf8.count <= 4096, !raw.hasPrefix("/"), !raw.contains("\\"),
              !raw.contains("//"),
              !raw.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
            throw PatchError.unsafePath
        }
        return parts.joined(separator: "/")
    }

    private func safeName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return String(raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
    }

    private struct DecodedPackage {
        let schemaVersion: Int
        let project: Project
    }
    private struct Envelope: Codable {
        let schemaVersion: Int
        let keyAADVersion: Int?
        let packageID: UUID
        let isPasswordProtected: Bool
        let kdfSalt: Data?
        let kdfIterations: Int?
        let wrappedContentKey: Data?
        let publicContentKey: Data?
        let keyFingerprint: Data
        let encryptedPayload: Data
    }
    private struct Payload: Codable {
        let project: Project
        let replacementDigests: [String: Data]
    }
    private struct Project: Codable {
        let id: UUID
        let name: String
        let author: String
        let isPrivate: Bool
        let createdAt: Date
        let updatedAt: Date
        let bundleIdentifiers: [String]
        let directories: [Directory]
        let rules: [Rule]

        // Match Yangjii's decoder: metadata and top-level bundle/directory arrays
        // are optional in older package revisions.
        private enum CodingKeys: String, CodingKey {
            case id, name, author, isPrivate, createdAt, updatedAt
            case bundleIdentifiers, directories, rules
        }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            id = try values.decode(UUID.self, forKey: .id)
            name = try values.decode(String.self, forKey: .name)
            author = try values.decodeIfPresent(String.self, forKey: .author) ?? ""
            isPrivate = try values.decodeIfPresent(Bool.self, forKey: .isPrivate) ?? false
            createdAt = try values.decode(Date.self, forKey: .createdAt)
            updatedAt = try values.decode(Date.self, forKey: .updatedAt)
            bundleIdentifiers = try values.decodeIfPresent([String].self, forKey: .bundleIdentifiers) ?? []
            directories = try values.decodeIfPresent([Directory].self, forKey: .directories) ?? []
            rules = try values.decode([Rule].self, forKey: .rules)
        }

        /// Yangjii can store bundle IDs on rules/directories rather than the top-level list.
        var allBundleIdentifiers: [String] {
            var seen = Set<String>()
            return (bundleIdentifiers + directories.map(\.bundleID) + rules.map(\.bundleID))
                .filter { seen.insert($0).inserted }
        }
    }
    private struct Directory: Codable {
        let id: UUID
        let bundleID: String
        let relativePath: String
    }
    private struct Rule: Codable {
        let id: UUID
        let bundleID: String
        let relativePath: String
        let replacementFilename: String
        let replacementData: Data
    }
    private enum PatchError: LocalizedError {
        case invalidPackage, unsupportedOrProtected, integrityFailure, unsafePath, destinationIsDirectory, wrongTargetApp, permissionDenied
        var errorDescription: String? {
            switch self {
            case .invalidPackage: return "This file is not a valid REIN-readable .3105 package."
            case .unsupportedOrProtected: return "This package is password-protected or uses an unsupported schema. Supported formats: unprotected Yangjii schema v1, v2, and v3."
            case .integrityFailure: return "Package integrity check failed. The replacement digest or rule metadata does not match. No files were applied."
            case .unsafePath: return "The package contains an unsafe or duplicate destination path." 
            case .destinationIsDirectory: return "A patch destination is a folder, but the package expects a file."
            case .wrongTargetApp: return "This .3105 package is not for Mobile Legends: Bang Bang (com.mobile.legends)."
            case .permissionDenied: return "REIN could not access that folder. Select an MLBB data folder that iOS makes available through Files."
            }
        }
    }
}


private struct PatchPackageDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let packageType = UTType(filenameExtension: "3105", conformingTo: .data) ?? .data
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [packageType, .data], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}
