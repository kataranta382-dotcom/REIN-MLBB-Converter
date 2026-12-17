import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum SkinReplacementPickerTarget: Equatable {
    case base
    case replacement
}

private struct SkinReplacementShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct REINSkinLabPackageReplacementView: View {
    @State private var baseZIP: URL?
    @State private var replacementZIP: URL?
    @State private var showZIPPicker = false
    @State private var pickerTarget: SkinReplacementPickerTarget = .base
    @State private var convertAndroidFirst = true
    @State private var includeArt = true
    @State private var includeUI = true
    @State private var includeAudio = true
    @State private var isProcessing = false
    @State private var outputZIP: URL?
    @State private var restoreZIP: URL?
    @State private var shareFile: SkinReplacementShareFile?
    @State private var recentNIXDownloads: [URL] = []
    @State private var report = "Piliin ang base iOS ZIP at Android replacement ZIP. Iko-convert muna ng REIN ang Android ZIP."
    @State private var errorMessage: String?

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var nixDownloadsDirectory: URL {
        documents
            .appendingPathComponent("REINDownloads", isDirectory: true)
            .appendingPathComponent("NIXVault", isDirectory: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("ANDROID ZIP → REIN CONVERTER → SKIN REPLACEMENT")
                .font(.system(size: 12, weight: .black))
                .tracking(0.7)
                .foregroundColor(accent)

            Text("Pumili ng original/base iOS ZIP at replacement ZIP. Default na ipinapadaan muna ang Android script sa existing REIN converter bago i-map at i-replace ang Art/UI Unity bundles.")
                .font(.system(size: 10))
                .foregroundColor(.gray)

            fileButton(title: "BASE / ORIGINAL iOS ZIP", file: baseZIP, icon: "archivebox") {
                openZIPPicker(for: .base)
            }
            fileButton(title: "ANDROID / REPLACEMENT ZIP", file: replacementZIP, icon: "shippingbox") {
                openZIPPicker(for: .replacement)
            }

            if !recentNIXDownloads.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    Text("RECENT NIX VAULT DOWNLOADS")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                    ForEach(recentNIXDownloads, id: \.path) { item in
                        Button {
                            importLocalNIXZIP(item)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "doc.zipper")
                                    .foregroundColor(accent)
                                Text(item.lastPathComponent)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text("USE ZIP")
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(accent)
                            }
                            .padding(9)
                            .background(Color.black.opacity(0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(isProcessing)
                    }
                }
                .padding(11)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Text("NIX Vault downloads stay download-only. Kapag may na-download na ZIP, lalabas ito rito bilang puwedeng piliing replacement.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }

            VStack(alignment: .leading, spacing: 8) {
                Toggle("CONVERT ANDROID ZIP THROUGH REIN FIRST", isOn: $convertAndroidFirst)
                    .tint(accent)
                    .font(.system(size: 10, weight: .bold))
                Text(convertAndroidFirst
                     ? "REIN will attempt the existing Android-to-iOS conversion before replacement."
                     : "Use this only when the selected replacement ZIP is already in the target iOS bundle layout.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }
            .padding(11)
            .background(Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 8) {
                Text("ASSET GROUPS TO REPLACE")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.gray)
                Toggle("Models + Skill Effects (Art)", isOn: $includeArt)
                    .tint(accent)
                    .font(.system(size: 10, weight: .semibold))
                Toggle("UI (Assets/UI)", isOn: $includeUI)
                    .tint(accent)
                    .font(.system(size: 10, weight: .semibold))
                Toggle("Audio BNK (copy unchanged)", isOn: $includeAudio)
                    .tint(accent)
                    .font(.system(size: 10, weight: .semibold))
                Text("BNK files are copied byte-for-byte into matching Audio/ios base slots. Other non-selected files stay from the base ZIP. Original inputs are never modified.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }
            .padding(11)
            .background(Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Button {
                runReplacement()
            } label: {
                HStack(spacing: 8) {
                    if isProcessing {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    Text(isProcessing ? "CONVERTING / BUILDING REPLACEMENT..." : "BUILD REPLACEMENT ZIP")
                        .font(.system(size: 10, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(accent)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isProcessing || baseZIP == nil || replacementZIP == nil || (!includeArt && !includeUI && !includeAudio))

            Text(report)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let outputZIP {
                Button {
                    shareFile = SkinReplacementShareFile(url: outputZIP)
                } label: {
                    Label("SHARE REPLACEMENT ZIP", systemImage: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                }
            }
            if let restoreZIP {
                Button {
                    shareFile = SkinReplacementShareFile(url: restoreZIP)
                } label: {
                    Label("SHARE RESTORE / ORIGINAL ZIP", systemImage: "arrow.uturn.backward.circle")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                }
            }

            Text("The replacement bridge maps numbered donor bundle names to base bundle names, retargets readable UnityFS serialized references, verifies the rebuilt bundle, and stops on ambiguous or unsupported matches. Cross-hero rig/animation compatibility still requires in-game testing.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(14)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .onAppear(perform: refreshNIXDownloads)
        .sheet(isPresented: $showZIPPicker) {
            ZIPDocumentPicker(isPresented: $showZIPPicker) { result in
                handlePick(result, target: pickerTarget)
            }
        }
        .sheet(item: $shareFile) { item in
            ActivityView(activityItems: [item.url])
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

    private func fileButton(title: String, file: URL?, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundColor(accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                    Text(file?.lastPathComponent ?? "Tap to choose ZIP")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "folder").foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
        .disabled(isProcessing)
    }

    private func openZIPPicker(for target: SkinReplacementPickerTarget) {
        guard !isProcessing else { return }
        pickerTarget = target
        showZIPPicker = true
    }

    private func refreshNIXDownloads() {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(
            at: nixDownloadsDirectory,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []
        recentNIXDownloads = files
            .filter { $0.pathExtension.lowercased() == "zip" }
            .sorted {
                let left = (try? $0.resourceValues(forKeys: keys).contentModificationDate) ?? .distantPast
                let right = (try? $1.resourceValues(forKeys: keys).contentModificationDate) ?? .distantPast
                return left > right
            }
            .prefix(8)
            .map { $0 }
    }

    private func importLocalNIXZIP(_ source: URL) {
        do {
            replacementZIP = try copyIntoImports(source)
            outputZIP = nil
            restoreZIP = nil
            report = "NIX Vault ZIP selected: \(replacementZIP?.lastPathComponent ?? source.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handlePick(
        _ result: Result<[URL], Error>,
        target: SkinReplacementPickerTarget
    ) {
        do {
            guard let source = try result.get().first else { return }
            guard source.pathExtension.lowercased() == "zip" else {
                errorMessage = "Pumili ng .zip file para sa napiling slot."
                return
            }

            let copied = try copyIntoImports(source)
            switch target {
            case .base:
                baseZIP = copied
                report = "Base/original ZIP selected: \(copied.lastPathComponent)"
            case .replacement:
                replacementZIP = copied
                report = "Android/replacement ZIP selected: \(copied.lastPathComponent)"
            }
            outputZIP = nil
            restoreZIP = nil
            refreshNIXDownloads()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func copyIntoImports(_ source: URL) throws -> URL {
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
                try FileManager.default.copyItem(at: coordinatedURL, to: destination)
            } catch {
                copyError = error
            }
        }

        if let coordinationError { throw coordinationError }
        if let copyError { throw copyError }
        return destination
    }

    private func runReplacement() {
        guard let baseZIP, let replacementZIP else { return }
        guard baseZIP.standardizedFileURL != replacementZIP.standardizedFileURL else {
            errorMessage = "Pumili ng magkaibang base at replacement ZIP."
            return
        }

        isProcessing = true
        outputZIP = nil
        restoreZIP = nil
        report = "Preparing a restore copy of the original base ZIP..."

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

        do {
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: baseZIP, to: restore)
            restoreZIP = restore
        } catch {
            isProcessing = false
            report = "Could not prepare a restore package. No replacement was started."
            errorMessage = error.localizedDescription
            return
        }

        if convertAndroidFirst {
            let convertedFolder = work.appendingPathComponent("Converted", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: convertedFolder, withIntermediateDirectories: true)
            } catch {
                isProcessing = false
                report = "Could not create the conversion workspace."
                errorMessage = error.localizedDescription
                return
            }
            report = "Sending \(replacementZIP.lastPathComponent) through the existing REIN Android-to-iOS converter..."
            PythonConverter.shared.convert(
                input: replacementZIP,
                outputDirectory: convertedFolder,
                heroHeight: 1.0,
                heroWidth: 1.0,
                heroDepth: 1.0,
                progress: { value, message in
                    report = "REIN conversion \(Int(value))% — \(message)"
                }
            ) { result in
                switch result {
                case .success(let convertedZIP):
                    report = "Android ZIP converted. Mapping converted Art/UI bundles into the base package..."
                    mergeReplacement(base: baseZIP, donor: convertedZIP, output: output, didConvert: true)
                case .failure(let error):
                    isProcessing = false
                    report = "Android-to-iOS conversion failed. No replacement ZIP was created; the original ZIP is unchanged."
                    errorMessage = error.localizedDescription
                }
            }
        } else {
            report = "Using the selected replacement ZIP as an already-converted iOS package..."
            mergeReplacement(base: baseZIP, donor: replacementZIP, output: output, didConvert: false)
        }
    }

    private func mergeReplacement(base: URL, donor: URL, output: URL, didConvert: Bool) {
        PythonConverter.shared.replaceSkinPackage(
            baseZIP: base,
            replacementZIP: donor,
            outputZIP: output,
            includeArt: includeArt,
            includeUI: includeUI,
            includeAudio: includeAudio
        ) { result in
            isProcessing = false
            switch result {
            case .success(let data):
                outputZIP = output
                let replaced = data["replacedBundles"] as? Int ?? 0
                let counts = data["counts"] as? [String: Int] ?? [:]
                let retargeted = (data["internalEdits"] as? [[String: Any]] ?? []).count
                report = "Replacement ZIP ready. Converted through REIN: \(didConvert ? "YES" : "NO"). Replaced \(replaced) bundle(s) — Art: \(counts["art"] ?? 0), UI: \(counts["ui"] ?? 0), Audio BNK: \(counts["audio"] ?? 0) unchanged. Unity bundles retargeted: \(retargeted). Restore ZIP is ready."
                appendHistory(output: output, restore: restoreZIP, converted: didConvert, replaced: replaced)
            case .failure(let error):
                report = "Replacement stopped. No partial replacement ZIP was accepted. The original base ZIP and restore copy remain unchanged."
                errorMessage = error.localizedDescription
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


private struct ZIPDocumentPicker: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let onPick: (Result<[URL], Error>) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Import only ZIP archives so Files presents them as selectable documents.
        // The legacy UTI initializer remains reliable with iCloud Drive and Files providers.
        let picker = UIDocumentPickerViewController(
            documentTypes: ["public.zip-archive"],
            in: .import
        )
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let parent: ZIPDocumentPicker

        init(parent: ZIPDocumentPicker) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.isPresented = false
            parent.onPick(.success(urls))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.isPresented = false
        }
    }
}
