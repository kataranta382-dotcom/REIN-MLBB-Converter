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
    @State private var inputURL: URL?
    @State private var converterOutputURLs: [URL] = []
    @State private var outputMode = "ZIP"
    @State private var showImporter = false
    @State private var showShareSheet = false
    @State private var isConverting = false
    @State private var diagnosticsAvailable = false
    @State private var conversionLogText = "Wala pang conversion logs."
    @State private var showDiagnostics = false
    @State private var status = "Mag-import ng skin replacement ZIP file."
    @State private var errorMessage: String?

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


                ScrollView { converterPanel }
            }
            .background(backgroundArt)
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
        .sheet(isPresented: $showShareSheet) {
            if !converterOutputURLs.isEmpty { ActivityView(activityItems: converterOutputURLs) }
        }
        .sheet(isPresented: $showDiagnostics) {
            ActivityView(activityItems: [diagnosticsFile])
        }
    }

    private var backgroundArt: some View {
        ZStack {
            Color(red: 0.012, green: 0.012, blue: 0.018)
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: -30, y: proxy.size.height * 0.30))
                    path.addLine(to: CGPoint(x: proxy.size.width * 0.62, y: proxy.size.height * 0.02))
                    path.addLine(to: CGPoint(x: proxy.size.width + 35, y: proxy.size.height * 0.02))
                }
                .stroke(red.opacity(0.22), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Path { path in
                    path.move(to: CGPoint(x: -20, y: proxy.size.height * 0.94))
                    path.addLine(to: CGPoint(x: proxy.size.width * 0.42, y: proxy.size.height * 0.68))
                    path.addLine(to: CGPoint(x: proxy.size.width + 20, y: proxy.size.height * 0.68))
                }
                .stroke(red.opacity(0.16), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 13) {
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 29, weight: .black))
                .foregroundColor(.white)
                .frame(width: 58, height: 58)
                .background(LinearGradient(colors: [red, Color(red: 0.55, green: 0.0, blue: 0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 15))
                .shadow(color: red.opacity(0.28), radius: 12, y: 4)
            VStack(alignment: .leading, spacing: 3) {
                Text("REIN MLBB").font(.system(size: 21, weight: .black))
                Text("CONVERTER  •  3105 PATCH").font(.system(size: 10, weight: .bold)).tracking(1.15).foregroundColor(.gray)
            }
            Spacer(minLength: 4)
            Text("REIN").font(.system(size: 11, weight: .black)).foregroundColor(red)
                .padding(.horizontal, 11).padding(.vertical, 8)
                .overlay(Capsule().stroke(red.opacity(0.75), lineWidth: 1.4))
        }
        .padding(.horizontal, 20).padding(.top, 17).padding(.bottom, 20)
    }

    private func outputButton(_ title: String, mode: String, icon: String) -> some View {
        Button { outputMode = mode } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title).font(.system(size: 11, weight: .black))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(outputMode == mode ? red : Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(outputMode == mode ? red : Color.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(isConverting)
    }
    private var converterPanel: some View {
        VStack(spacing: 16) {
            panelCard {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("ANDROID → iOS", subtitle: "Convert Unity assets for MLBB iOS")
                    Button { showImporter = true } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "folder.fill").font(.system(size: 25, weight: .semibold))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(inputURL?.lastPathComponent ?? "IMPORT ZIP")
                                    .font(.system(size: 12, weight: .black)).lineLimit(1)
                                Text(inputURL == nil ? "Select a skin replacement ZIP file" : "ZIP selected and ready to convert")
                                    .font(.system(size: 10, weight: .medium)).foregroundColor(.gray)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill").font(.system(size: 21)).foregroundColor(red)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(Color.black.opacity(0.36))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(style: StrokeStyle(lineWidth: 1.3, dash: [6, 5])).foregroundColor(Color.white.opacity(0.30)))
                    }.buttonStyle(.plain).disabled(isConverting)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("CREATE OUTPUT").font(.system(size: 9, weight: .bold)).foregroundColor(.gray)
                        HStack(spacing: 10) {
                            outputButton("CREATE ZIP", mode: "ZIP", icon: "doc.zipper")
                            outputButton("CREATE 3105", mode: "3105", icon: "shippingbox")
                        }
                    }
                    Button(action: convert) {
                        HStack {
                            if isConverting { ProgressView().tint(.white) }
                            Text(isConverting ? "CONVERTING…" : "CONVERT TO iOS")
                        }
                        .font(.system(size: 13, weight: .black)).frame(maxWidth: .infinity).padding(16)
                        .background(LinearGradient(colors: [red, Color(red: 0.66, green: 0.0, blue: 0.075)], startPoint: .topLeading, endPoint: .bottomTrailing)).clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: red.opacity(0.28), radius: 12, y: 5)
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
                    .background(Color.black.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.18), lineWidth: 1))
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

    private func panelCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack { content() }.padding(16)
            .background(LinearGradient(colors: [Color(red: 0.075, green: 0.075, blue: 0.09), Color(red: 0.035, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(red.opacity(0.20), lineWidth: 1))
            .shadow(color: .black.opacity(0.30), radius: 12, y: 6)
    }

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                Capsule().fill(red).frame(width: 5, height: 25)
                Text(title).font(.system(size: 15, weight: .black))
            }
            Text(subtitle).font(.system(size: 10, weight: .medium)).foregroundColor(.gray)
        }
    }

    private func importFile(_ selected: URL) {
        let ext = selected.pathExtension.lowercased()
        guard ext == "zip" else {
            errorMessage = "Mag-import ng .zip file."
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
        let createZIP = selectedOutputMode == "ZIP"
        let keepOutputFolder = selectedOutputMode == "3105"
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
                            let outputs: [URL] = [patch]
                            let packagedFileCount = try Self.patchFiles(in: folder).count
                            DispatchQueue.main.async {
                                converterOutputURLs = outputs
                                isConverting = false
                                status = "Tapos na. Handa na ang .3105 patch (\(packagedFileCount) files)."
                            }
                        } catch {
                            DispatchQueue.main.async {
                                status = "Nagawa ang conversion pero pumalya ang .3105 packaging."
                                isConverting = false
                                errorMessage = error.localizedDescription
                            }
                        }
                    }
                } else {
                    status = "Hindi natuloy ang conversion."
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

    private static func patchFiles(in root: URL) throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey],
            options: []
        ) else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }

        var files: [URL] = []
        while let file = enumerator.nextObject() as? URL {
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey])
            if values.isSymbolicLink == true {
                throw REIN3105PatchWriter.WriterError.invalidInput
            }
            if values.isRegularFile == true {
                files.append(file)
            } else if values.isDirectory != true {
                // Do not silently omit sockets, aliases, or other unexpected filesystem entries.
                throw REIN3105PatchWriter.WriterError.invalidInput
            }
        }

        guard !files.isEmpty else { throw REIN3105PatchWriter.WriterError.invalidInput }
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
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.zip], asCopy: true)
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
