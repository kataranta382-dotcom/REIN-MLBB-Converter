import SwiftUI
import UniformTypeIdentifiers
import UIKit
import Combine

@main
struct REINConverterApp: App {
    var body: some Scene {
        WindowGroup { ConverterView().preferredColorScheme(.dark) }
    }
}

struct ConverterView: View {
    @State private var selectedTab = 0
    @State private var inputURL: URL?
    @State private var converterOutputURLs: [URL] = []
    @State private var outputMode = "ZIP"
    @State private var showImporter = false
    @State private var showShareSheet = false
    @State private var isConverting = false
    @State private var diagnosticsAvailable = false
    @State private var conversionLogText = "Wala pang conversion logs."
    @State private var showDiagnostics = false
    @State private var status = "Pumili ng Android Unity bundle (.unity3d) o ZIP file."
    @State private var errorMessage: String?
    @State private var patchFolderURL: URL?
    @State private var patchURL: URL?
    @State private var patchName = ""
    @State private var showFolderPicker = false
    @State private var showPatchShare = false
    @State private var isCreatingPatch = false
    @State private var patchStatus = "Pumili ng converted iOS folder para gumawa ng .3105 patch."

    private let red = Color(red: 0.92, green: 0.055, blue: 0.095)
    private var documents: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    private let logRefreshTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    private var diagnosticsFile: URL {
        documents.appendingPathComponent("Converted", isDirectory: true)
            .appendingPathComponent("conversion_diagnostics.log")
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                header
                HStack(spacing: 0) {
                    tabButton("CONVERTER", icon: "arrow.left.arrow.right", index: 0)
                    tabButton("3105 PATCH", icon: "shippingbox", index: 1)
                }
                .padding(5)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 13))
                .padding(.horizontal, 18)
                .padding(.bottom, 14)

                ScrollView {
                    if selectedTab == 0 { converterPanel } else { patchPanel }
                }
            }
            .background(Color(red: 0.035, green: 0.025, blue: 0.045).ignoresSafeArea())
            .navigationBarHidden(true)
            .alert("Hindi natuloy", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .onReceive(logRefreshTimer) { _ in
            if isConverting { refreshConversionLogs() }
        }
        .onOpenURL { url in importFile(url) }
        .onAppear {
            refreshConversionLogs()
            if let log = try? String(contentsOf: diagnosticsFile, encoding: .utf8),
               log.contains("=== CONVERSION STARTED ==="),
               !log.contains("=== RESULT: SUCCESS ==="),
               !log.contains("=== RESULT: ERROR ===") {
                status = "Huling conversion natigil: " + (log.split(separator: "\n").last.map(String.init) ?? "Walang detalye.")
            }
        }
        .sheet(isPresented: $showImporter) {
            AssetDocumentPicker { importFile($0) }
        }
        .sheet(isPresented: $showFolderPicker) {
            FolderDocumentPicker { folder in
                patchFolderURL = folder
                patchName = folder.lastPathComponent
                patchURL = nil
                patchStatus = "Napili: \(folder.lastPathComponent)"
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if !converterOutputURLs.isEmpty { ActivityView(activityItems: converterOutputURLs) }
        }
        .sheet(isPresented: $showPatchShare) {
            if let patchURL { ActivityView(activityItems: [patchURL]) }
        }
        .sheet(isPresented: $showDiagnostics) {
            ActivityView(activityItems: [diagnosticsFile])
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.left.arrow.right.square")
                .font(.system(size: 28, weight: .bold)).foregroundColor(red)
            VStack(alignment: .leading, spacing: 3) {
                Text("REIN MLBB").font(.system(size: 19, weight: .black))
                Text("CONVERTER  •  3105 PATCH").font(.system(size: 9, weight: .bold)).tracking(1.5).foregroundColor(.gray)
            }
            Spacer()
            Text("REIN").font(.system(size: 11, weight: .black)).foregroundColor(red)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .overlay(Capsule().stroke(red.opacity(0.5), lineWidth: 1))
        }
        .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 18)
    }

    private func tabButton(_ title: String, icon: String, index: Int) -> some View {
        Button { selectedTab = index } label: {
            HStack(spacing: 7) {
                Image(systemName: icon)
                Text(title).font(.system(size: 11, weight: .black))
            }
            .foregroundColor(selectedTab == index ? .white : .gray)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(selectedTab == index ? red : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
    }

    private var converterPanel: some View {
        VStack(spacing: 16) {
            panelCard {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("ANDROID → iOS", subtitle: "Convert Unity assets for MLBB iOS")
                    Button { showImporter = true } label: {
                        Label(inputURL?.lastPathComponent ?? "PUMILI NG UNITY3D / ZIP", systemImage: "doc.badge.plus")
                            .font(.system(size: 12, weight: .bold)).frame(maxWidth: .infinity).padding(15)
                            .background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain).disabled(isConverting)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("OUTPUT FORMAT").font(.system(size: 9, weight: .bold)).foregroundColor(.gray)
                        Picker("OUTPUT FORMAT", selection: $outputMode) {
                            Text("ZIP").tag("ZIP")
                            Text("3105").tag("3105")
                            Text("BOTH").tag("BOTH")
                        }
                        .pickerStyle(.segmented)
                        .tint(red)
                        .disabled(isConverting)
                    }
                    Button(action: convert) {
                        HStack {
                            if isConverting { ProgressView().tint(.white) }
                            Text(isConverting ? "CONVERTING…" : "CONVERT TO iOS")
                        }
                        .font(.system(size: 13, weight: .black)).frame(maxWidth: .infinity).padding(16)
                        .background(red).clipShape(RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain).disabled(inputURL == nil || isConverting)
                    Text(status).font(.system(size: 11)).foregroundColor(.gray).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            panelCard {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader("CONVERSION LOGS", subtitle: "Live converter diagnostics and packaging details")
                    ScrollView {
                        Text(conversionLogText)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.82))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(10)
                    }
                    .frame(maxHeight: 210)
                    .background(Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    if !converterOutputURLs.isEmpty {
                        Button { showShareSheet = true } label: {
                            Label("SAVE CONVERTED FILES", systemImage: "square.and.arrow.up")
                                .font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity).padding(12)
                        }.buttonStyle(.borderedProminent).tint(red)
                    }
                    if diagnosticsAvailable {
                        Button { showDiagnostics = true } label: {
                            Label("SHARE FULL LOG FILE", systemImage: "doc.text.magnifyingglass")
                                .font(.system(size: 10, weight: .bold)).frame(maxWidth: .infinity)
                        }.buttonStyle(.plain).foregroundColor(.gray)
                    }
                }
            }
        }.padding(18)
    }

    private var patchPanel: some View {
        VStack(spacing: 16) {
            panelCard {
                VStack(alignment: .leading, spacing: 13) {
                    sectionHeader("3105 PATCH MANAGER", subtitle: "Create a YangJii-compatible .3105 replacement patch")
                    Button { showFolderPicker = true } label: {
                        Label(patchFolderURL?.lastPathComponent ?? "PUMILI NG CONVERTED iOS FOLDER", systemImage: "folder")
                            .font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity).padding(15)
                            .background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain).disabled(isCreatingPatch)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PATCH NAME").font(.system(size: 9, weight: .bold)).foregroundColor(.gray)
                        TextField("Patch name", text: $patchName)
                            .textFieldStyle(.roundedBorder)
                    }
                    Button(action: createPatch) {
                        HStack {
                            if isCreatingPatch { ProgressView().tint(.white) }
                            Text(isCreatingPatch ? "CREATING…" : "CREATE .3105 PATCH")
                        }
                        .font(.system(size: 12, weight: .black)).frame(maxWidth: .infinity).padding(15)
                        .background(red).clipShape(RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain).disabled(patchFolderURL == nil || patchName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isCreatingPatch)
                    Text(patchStatus).font(.system(size: 11)).foregroundColor(.gray)
                }
            }
            if let patchURL {
                panelCard {
                    Button { showPatchShare = true } label: {
                        Label("SAVE / SHARE .3105 PATCH", systemImage: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .bold)).frame(maxWidth: .infinity).padding(13)
                    }.buttonStyle(.borderedProminent).tint(red)
                    Text(patchURL.lastPathComponent).font(.system(size: 10)).foregroundColor(.gray)
                }
            }
        }.padding(18)
    }

    private func panelCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack { content() }.padding(16)
            .background(Color(red: 0.075, green: 0.06, blue: 0.085))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 14, weight: .black))
            Text(subtitle).font(.system(size: 10)).foregroundColor(.gray)
        }
    }

    private func importFile(_ selected: URL) {
        let ext = selected.pathExtension.lowercased()
        guard ext == "unity3d" || ext == "zip" else {
            errorMessage = "Pumili ng .unity3d o .zip file."
            return
        }
        status = "Ini-import ang \(selected.lastPathComponent)…"
        let destinationDirectory = documents.appendingPathComponent("Imported", isDirectory: true)
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = selected.startAccessingSecurityScopedResource()
            defer { if scoped { selected.stopAccessingSecurityScopedResource() } }
            var coordinationError: NSError?
            var copyError: Error?
            var importedURL: URL?
            NSFileCoordinator().coordinate(readingItemAt: selected, options: [], error: &coordinationError) { readableURL in
                do {
                    try FileManager.default.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
                    let destination = destinationDirectory.appendingPathComponent(UUID().uuidString + "_" + selected.lastPathComponent)
                    do { try FileManager.default.copyItem(at: readableURL, to: destination) }
                    catch { try FileManager.default.copyItem(at: selected, to: destination) }
                    importedURL = destination
                } catch { copyError = error }
            }
            DispatchQueue.main.async {
                if let failure = coordinationError ?? copyError {
                    status = "Hindi na-import ang file."
                    errorMessage = failure.localizedDescription
                } else if let importedURL {
                    inputURL = importedURL
                    converterOutputURLs = []
                    status = "Handa nang i-convert: \(selected.lastPathComponent)"
                } else {
                    errorMessage = "Walang na-import na file."
                }
            }
        }
    }

    private func refreshConversionLogs() {
        diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
        if let contents = try? String(contentsOf: diagnosticsFile, encoding: .utf8), !contents.isEmpty {
            conversionLogText = contents
        }
    }

    private func convert() {
        guard let inputURL else { return }
        isConverting = true
        converterOutputURLs = []
        let selectedOutputMode = outputMode
        let createZIP = selectedOutputMode != "3105"
        let keepOutputFolder = selectedOutputMode != "ZIP"
        status = "Binabasa ang shaders at kino-convert ang Unity bundles…"
        let outputDirectory = documents.appendingPathComponent("Converted", isDirectory: true)
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let started = "=== CONVERSION STARTED ===\n\(Date().formatted())\nInput: \(inputURL.lastPathComponent)\n"
        try? started.write(to: diagnosticsFile, atomically: true, encoding: .utf8)
        conversionLogText = started
        diagnosticsAvailable = true
        PythonConverter.shared.convert(
            input: inputURL,
            outputDirectory: outputDirectory,
            createZIP: createZIP,
            keepOutputFolder: keepOutputFolder
        ) { result in
            refreshConversionLogs()
            switch result {
            case .success(let converted):
                if selectedOutputMode == "ZIP" {
                    guard let zip = converted.zipURL else {
                        isConverting = false
                        status = "Hindi natuloy ang conversion."
                        errorMessage = "Walang ZIP output na ginawa."
                        return
                    }
                    converterOutputURLs = [zip]
                    isConverting = false
                    status = "Tapos na. Handa na ang converted ZIP."
                } else if let folder = converted.folderURL {
                    status = "Conversion complete. Ginagawa ang .3105 patch…"
                    DispatchQueue.global(qos: .userInitiated).async {
                        do {
                            let patch = try Self.create3105Patch(
                                from: folder,
                                name: folder.lastPathComponent,
                                documents: documents
                            )
                            var outputs: [URL] = []
                            if selectedOutputMode == "BOTH", let zip = converted.zipURL {
                                outputs.append(zip)
                            }
                            outputs.append(patch)
                            DispatchQueue.main.async {
                                converterOutputURLs = outputs
                                isConverting = false
                                status = selectedOutputMode == "BOTH"
                                    ? "Tapos na. Handa na ang ZIP at .3105 patch."
                                    : "Tapos na. Handa na ang .3105 patch."
                            }
                        } catch {
                            DispatchQueue.main.async {
                                if selectedOutputMode == "BOTH", let zip = converted.zipURL {
                                    converterOutputURLs = [zip]
                                    status = "Handa ang ZIP, pero pumalya ang .3105 packaging."
                                } else {
                                    status = "Nagawa ang conversion pero pumalya ang .3105 packaging."
                                }
                                isConverting = false
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
                } else {
                    if selectedOutputMode == "BOTH", let zip = converted.zipURL {
                        converterOutputURLs = [zip]
                        status = "Handa ang ZIP, pero walang converted folder para sa .3105 packaging."
                    } else {
                        status = "Hindi natuloy ang conversion."
                    }
                    isConverting = false
                    errorMessage = "Walang retained converted folder para sa .3105 packaging."
                }
            case .failure(let error):
                isConverting = false
                status = "Hindi natuloy ang conversion."
                errorMessage = error.localizedDescription
            }
        }
    }

    private static func create3105Patch(from root: URL, name: String, documents: URL) throws -> URL {
        let files = try patchFiles(in: root)
        guard files.contains(where: { $0.pathExtension.lowercased() == "unity3d" }) else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }

        let outDir = documents.appendingPathComponent("3105Patches", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let safeName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !safeName.isEmpty else { throw REIN3105PatchWriter.WriterError.invalidInput }
        var output = outDir.appendingPathComponent(safeName + ".3105")
        if FileManager.default.fileExists(atPath: output.path) {
            output = outDir.appendingPathComponent(safeName + "-" + String(UUID().uuidString.prefix(8)) + ".3105")
        }
        try REIN3105PatchWriter.create(
            name: safeName,
            bundleID: "com.mobile.legends",
            targetFolder: "",
            files: files,
            outputURL: output,
            sourceRoot: root
        )
        return output
    }

    private func createPatch() {
        guard let root = patchFolderURL else { return }
        isCreatingPatch = true
        patchURL = nil
        patchStatus = "Ini-scan ang converted folder…"
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = root.startAccessingSecurityScopedResource()
            defer { if scoped { root.stopAccessingSecurityScopedResource() } }
            do {
                let files = try Self.patchFiles(in: root)
                guard files.contains(where: { $0.pathExtension.lowercased() == "unity3d" }) else {
                    throw REIN3105PatchWriter.WriterError.invalidInput
                }
                let safeName = patchName.trimmingCharacters(in: .whitespacesAndNewlines)
                let outDir = documents.appendingPathComponent("3105Patches", isDirectory: true)
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
                let out = outDir.appendingPathComponent(safeName + ".3105")
                try REIN3105PatchWriter.create(name: safeName, bundleID: "com.mobile.legends",
                    targetFolder: "", files: files, outputURL: out, sourceRoot: root)
                DispatchQueue.main.async {
                    isCreatingPatch = false
                    patchURL = out
                    patchStatus = "Patch created: \(files.count) replacement file(s)."
                }
            } catch {
                DispatchQueue.main.async {
                    isCreatingPatch = false
                    patchStatus = "Hindi nagawa ang .3105 patch."
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private static func patchFiles(in root: URL) throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]) else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }
        var files: [URL] = []
        while let file = enumerator.nextObject() as? URL {
            let ext = file.pathExtension.lowercased()
            let parts = file.pathComponents.map { $0.lowercased() }
            let inAudioIOS = parts.indices.dropLast().contains { i in
                parts[i] == "audio" && i + 1 < parts.count && parts[i + 1] == "ios" && i > 0 && parts[i - 1] == "assets"
            }
            guard ext == "unity3d" || (ext == "bnk" && inAudioIOS) else { continue }
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            if values.isRegularFile == true && values.isSymbolicLink != true { files.append(file) }
        }
        return files.sorted { $0.path < $1.path }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct AssetDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let unity = UTType(filenameExtension: "unity3d") ?? .data
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.zip, unity], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { onPick(url) }
        }
    }
}

private struct FolderDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { onPick(url) }
        }
    }
}
