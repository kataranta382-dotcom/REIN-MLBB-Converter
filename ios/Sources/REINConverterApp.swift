import SwiftUI
import UniformTypeIdentifiers
import UIKit

@main
struct REINConverterApp: App {
    var body: some Scene {
        WindowGroup {
            ConverterView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ConverterView: View {
    @State private var inputURL: URL?
    @State private var outputURL: URL?
    @State private var showImporter = false
    @State private var showShareSheet = false
    @State private var showDiagnostics = false
    @State private var isConverting = false
    @State private var direct3105Patch = true
    @State private var patchOutputURL: URL?
    @State private var progressValue = 0.0
    @State private var progressMessage = "Waiting..."
    @State private var diagnosticsAvailable = false
    @State private var status = "Select an Android Unity bundle or ZIP archive."
    @State private var errorMessage: String?
    @State private var batchInputURLs: [URL] = []
    @State private var batchOutputURLs: [URL] = []
    @State private var showBatchImporter = false
    @State private var showBatchShareSheet = false
    @State private var isBatchConverting = false
    @State private var batchStatus = "Select multiple .3105 packages."


    private let red = Color(red: 1, green: 0.12, blue: 0.20)
    private let panel = Color(red: 0.085, green: 0.085, blue: 0.11)

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var diagnosticsFile: URL {
        documents.appendingPathComponent("Converted", isDirectory: true)
            .appendingPathComponent("conversion_diagnostics.log")
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.035, green: 0.035, blue: 0.05)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        header
                        converterPanel
                        NavigationLink {
                            REINPatchCreatorView(convertedFilename: outputURL?.lastPathComponent)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "shippingbox.fill")
                                    .foregroundColor(red)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("3105 PATCH CREATOR")
                                        .font(.system(size: 13, weight: .black))
                                        .foregroundColor(.white)
                                    Text("Create .3105 patch using converted file name")
                                        .font(.system(size: 10))
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.gray)
                            }
                            .padding(17)
                            .background(panel)
                            .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                        batchPanel
                        optionsPanel
                        statusPanel

                        if let outputURL {
                            outputPanel(outputURL)
                        }

                        if diagnosticsAvailable {
                            diagnosticsButton
                        }

                        footer
                    }
                    .padding(20)
                }
            }
            .navigationBarHidden(true)
            .alert("Conversion Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(isPresented: $showImporter) {
                AssetDocumentPicker { selected in
                    importFile(selected)
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let outputURL {
                    ActivityView(activityItems: [outputURL] + (patchOutputURL.map { [$0] } ?? []))
                }
            }
            .sheet(isPresented: $showDiagnostics) {
                ActivityView(activityItems: [diagnosticsFile])
            }
            .sheet(isPresented: $showBatchImporter) {
                Batch3105DocumentPicker { selected in
                    importBatchFiles(selected)
                }
            }
            .sheet(isPresented: $showBatchShareSheet) {
                ActivityView(activityItems: batchOutputURLs.map { $0 as Any })
            }
            .onOpenURL { url in
                importFile(url)
            }
            .onAppear {
                diagnosticsAvailable = FileManager.default.fileExists(
                    atPath: diagnosticsFile.path
                )
            }
        }
        .navigationViewStyle(.stack)
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(red.opacity(0.13))
                    .frame(width: 76, height: 76)

                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 32, weight: .black))
                    .foregroundColor(red)
            }

            Text("REIN")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .tracking(5)
                .foregroundColor(.white)

            Text("MLBB ASSET CONVERTER")
                .font(.system(size: 11, weight: .bold))
                .tracking(3)
                .foregroundColor(red)

            Text("ANDROID ASSETS  →  iOS")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }

    private var converterPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("CONVERTER", icon: "square.3.layers.3d")

            Button {
                showImporter = true
            } label: {
                HStack(spacing: 13) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 25))
                        .foregroundColor(red)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(inputURL?.lastPathComponent ?? "SELECT ASSET FILE")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(2)

                        Text("Supported: .unity3d and .zip")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .foregroundColor(.gray)
                }
                .padding(16)
                .background(Color.black.opacity(0.35))
                .overlay(
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(isConverting)

            Button(action: convert) {
                HStack(spacing: 10) {
                    if isConverting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }

                    Text(isConverting ? "CONVERTING..." : "START CONVERSION")
                        .font(.system(size: 14, weight: .black))
                        .tracking(1.5)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(
                    LinearGradient(
                        colors: [red, Color(red: 0.65, green: 0.02, blue: 0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(inputURL == nil || isConverting)
            .opacity(inputURL == nil ? 0.45 : 1)
        }
        .padding(18)
        .background(panel)
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }
    private var batchPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("BATCH 3105 CONVERTER", icon: "square.stack.3d.up")

            Button {
                showBatchImporter = true
            } label: {
                HStack {
                    Image(systemName: "doc.badge.plus")
                        .foregroundColor(red)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SELECT MULTIPLE .3105 FILES")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text("\(batchInputURLs.count) file(s) selected")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundColor(.gray)
                }
                .padding(14)
                .background(Color.black.opacity(0.35))
                .cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(isConverting || isBatchConverting)

            Text(batchStatus)
                .font(.system(size: 11))
                .foregroundColor(.gray)

            Button {
                convertBatch3105()
            } label: {
                HStack {
                    if isBatchConverting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(isBatchConverting ? "CONVERTING..." : "CONVERT BATCH TO V3")
                        .font(.system(size: 13, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(red)
                .cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(batchInputURLs.isEmpty || isConverting || isBatchConverting)
            .opacity(batchInputURLs.isEmpty ? 0.45 : 1)

            if !batchOutputURLs.isEmpty {
                Text("\(batchOutputURLs.count) converted file(s) ready")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)

                Button("SHARE CONVERTED FILES") {
                    showBatchShareSheet = true
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
            }
        }
        .padding(18)
        .background(panel)
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    private var optionsPanel: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("CONVERSION SETTINGS", icon: "slider.horizontal.3")

            optionRow(
                icon: "archivebox",
                title: "ZIP OUTPUT",
                detail: "Create a compressed output archive"
            )

            Divider().overlay(Color.white.opacity(0.08))

            optionRow(
                icon: "sun.max",
                title: "PRESERVE SHADOWS",
                detail: "Preserve supported shadow data"
            )

            Divider().overlay(Color.white.opacity(0.08))

            HStack(spacing: 12) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 18))
                    .foregroundColor(red)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text("3105 DIRECT PATCH")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text("Automatically create an unprotected .3105 patch after conversion")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                Spacer()
                Toggle("3105 Direct Patch", isOn: $direct3105Patch)
                    .labelsHidden()
                    .tint(red)
            }

            Text("The .3105 package is saved beside the converted ZIP in REIN Documents/Patches. Use Share to save it into the 3105 app workspace.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(18)
        .background(panel)
        .cornerRadius(18)
    }

    private func optionRow(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(red)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)

                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("STATUS", icon: "activity")

            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(isConverting ? .orange : red)
                    .frame(width: 8, height: 8)
                    .padding(.top, 5)

                Text(status)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isConverting {
                HStack {
                    Text(progressMessage)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .lineLimit(2)

                    Spacer()

                    Text("\(Int(progressValue))%")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(red)
                        .monospacedDigit()
                }

                ProgressView(
                    value: min(max(progressValue, 0), 100),
                    total: 100
                )
                .tint(red)
            }
        }
        .padding(18)
        .background(panel)
        .cornerRadius(18)
    }

    private func outputPanel(_ url: URL) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("CONVERSION RESULT", icon: "checkmark.seal")

            Text(url.lastPathComponent)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(2)

            if let patchOutputURL {
                Label("3105 PATCH READY", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
                Text(patchOutputURL.lastPathComponent)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }

            Button {
                showShareSheet = true
            } label: {
                Label("SAVE / SHARE RESULT", systemImage: "square.and.arrow.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(red)
                    .cornerRadius(12)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(panel)
        .cornerRadius(18)
    }

    private var diagnosticsButton: some View {
        Button {
            showDiagnostics = true
        } label: {
            Label("SHARE DIAGNOSTIC LOG", systemImage: "doc.text.magnifyingglass")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(panel)
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        VStack(spacing: 5) {
            Text("REIN MLBB CONVERTER")
                .font(.system(size: 10, weight: .bold))
                .tracking(2)
                .foregroundColor(red)

            Text("Android assets to iOS • Built for REIN")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .foregroundColor(red)

            Text(title)
                .font(.system(size: 12, weight: .black))
                .tracking(1.5)
                .foregroundColor(.white)
        }
    }

    private func importFile(_ selected: URL) {
        let ext = selected.pathExtension.lowercased()

        guard ext == "unity3d" || ext == "zip" else {
            errorMessage = "Choose a .unity3d or .zip file."
            return
        }

        status = "Importing \(selected.lastPathComponent)..."
        errorMessage = nil

        let destinationDirectory = documents.appendingPathComponent(
            "Imported",
            isDirectory: true
        )

        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = selected.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    selected.stopAccessingSecurityScopedResource()
                }
            }

            var coordinationError: NSError?
            var copyError: Error?
            var importedURL: URL?

            let coordinator = NSFileCoordinator()

            coordinator.coordinate(
                readingItemAt: selected,
                options: [],
                error: &coordinationError
            ) { readableURL in
                do {
                    try FileManager.default.createDirectory(
                        at: destinationDirectory,
                        withIntermediateDirectories: true
                    )

                    let destination = destinationDirectory.appendingPathComponent(
                        UUID().uuidString + "_" + selected.lastPathComponent
                    )

                    do {
                        try FileManager.default.copyItem(
                            at: readableURL,
                            to: destination
                        )
                    } catch {
                        try FileManager.default.copyItem(
                            at: selected,
                            to: destination
                        )
                    }

                    importedURL = destination
                } catch {
                    copyError = error
                }
            }

            let failure = coordinationError ?? copyError

            DispatchQueue.main.async {
                if let failure {
                    status = "Import failed."
                    errorMessage = failure.localizedDescription
                    return
                }

                guard let importedURL else {
                    status = "Import failed."
                    errorMessage = "Could not read the selected file."
                    return
                }

                inputURL = importedURL
                outputURL = nil
                status = "Ready: \(selected.lastPathComponent)"
            }
        }
    }

    private func convert() {
        guard let inputURL else { return }

        isConverting = true
        progressValue = 0
        progressMessage = "Starting conversion..."
        outputURL = nil
        patchOutputURL = nil
        status = "Reading shaders and converting Unity bundles..."

        let outputDirectory = documents.appendingPathComponent(
            "Converted",
            isDirectory: true
        )

        try? FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

        let started = """
        === CONVERSION STARTED ===
        \(Date().formatted())
        Input: \(inputURL.lastPathComponent)

        """

        try? started.write(
            to: diagnosticsFile,
            atomically: true,
            encoding: .utf8
        )

        PythonConverter.shared.convert(
            input: inputURL,
            outputDirectory: outputDirectory,
            progress: { value, message in
                progressValue = value
                progressMessage = message
                status = message
            }
        ) { result in
            isConverting = false
            diagnosticsAvailable = FileManager.default.fileExists(
                atPath: diagnosticsFile.path
            )

            switch result {
            case .success(let url):
                outputURL = url
                if direct3105Patch {
                    do {
                        let sourceRoot = url.deletingPathExtension()
                        let enumerator = FileManager.default.enumerator(
                            at: sourceRoot,
                            includingPropertiesForKeys: [.isRegularFileKey],
                            options: [.skipsHiddenFiles]
                        )
                        let replacementFiles = (enumerator?.allObjects as? [URL] ?? [])
                            .filter { $0.pathExtension.lowercased() == "unity3d" }
                            .sorted { $0.path < $1.path }
                        guard !replacementFiles.isEmpty else {
                            throw REIN3105PatchWriter.WriterError.invalidInput
                        }
                        let patchDirectory = documents.appendingPathComponent("Patches", isDirectory: true)
                        try FileManager.default.createDirectory(
                            at: patchDirectory,
                            withIntermediateDirectories: true
                        )
                        let patchName = url.deletingPathExtension().lastPathComponent
                        let safeName = patchName
                            .replacingOccurrences(of: "/", with: "_")
                            .replacingOccurrences(of: "\\", with: "_")
                        let patchURL = patchDirectory.appendingPathComponent(safeName + ".3105")
                        try REIN3105PatchWriter.create(
                            name: patchName,
                            bundleID: "com.mobile.legends",
                            targetFolder: "",
                            files: replacementFiles,
                            outputURL: patchURL,
                            sourceRoot: sourceRoot
                        )
                        patchOutputURL = patchURL
                        status = "Conversion complete. Automatic .3105 patch created: \(patchURL.lastPathComponent)"
                    } catch {
                        status = "Conversion complete, but automatic .3105 patch failed: \(error.localizedDescription)"
                    }
                } else {
                    status = "Conversion complete. ZIP output is ready."
                }

            case .failure(let error):
                status = "Conversion failed."
                errorMessage = error.localizedDescription
            }
        }
    }

    private func importBatchFiles(_ selected: [URL]) {
        guard !selected.isEmpty else { return }

        let folder = documents.appendingPathComponent(
            "Imported3105", isDirectory: true
        )

        do {
            try FileManager.default.createDirectory(
                at: folder,
                withIntermediateDirectories: true
            )

            var imported: [URL] = []

            for source in selected {
                guard source.pathExtension.lowercased() == "3105" else {
                    continue
                }

                let access = source.startAccessingSecurityScopedResource()
                defer {
                    if access { source.stopAccessingSecurityScopedResource() }
                }

                let destination = folder.appendingPathComponent(
                    UUID().uuidString + "-" + source.lastPathComponent
                )

                try FileManager.default.copyItem(
                    at: source,
                    to: destination
                )
                imported.append(destination)
            }

            batchInputURLs = imported
            batchOutputURLs = []
            batchStatus = "\(imported.count) .3105 file(s) imported."

            if imported.isEmpty {
                batchStatus = "No valid .3105 files selected."
            }
        } catch {
            batchStatus = "Import failed."
            errorMessage = error.localizedDescription
        }
    }


    private func convertBatch3105() {
        guard !batchInputURLs.isEmpty else { return }

        isBatchConverting = true
        batchOutputURLs = []
        batchStatus = "Preparing batch conversion..."

        let outputDirectory = documents.appendingPathComponent(
            "Converted3105", isDirectory: true
        )

        do {
            try FileManager.default.createDirectory(
                at: outputDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            isBatchConverting = false
            batchStatus = "Could not create output folder."
            errorMessage = error.localizedDescription
            return
        }

        PythonConverter.shared.convert3105Batch(
            inputs: batchInputURLs,
            outputDirectory: outputDirectory,
            progress: { index, message in
                DispatchQueue.main.async {
                    batchStatus = message
                }
            },
            completion: { result in
                isBatchConverting = false

                switch result {
                case .success(let urls):
                    batchOutputURLs = urls
                    batchStatus = "Batch complete: \(urls.count) converted file(s)."

                case .failure(let error):
                    if let batchFailure = error as? BatchConversionFailure {
                        batchOutputURLs = batchFailure.partialOutputs
                        if batchFailure.partialOutputs.isEmpty {
                            batchStatus = "Batch conversion failed."
                        } else {
                            batchStatus = "Partial batch: \(batchFailure.partialOutputs.count) file(s) converted."
                        }
                    } else {
                        batchStatus = "Batch conversion failed."
                    }
                    errorMessage = error.localizedDescription
                }
            }
        )
    }

}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}

private struct AssetDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(
        context: Context
    ) -> UIDocumentPickerViewController {
        let unityBundle = UTType(filenameExtension: "unity3d") ?? .data

        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.zip, unityBundle],
            asCopy: true
        )

        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(
        _ controller: UIDocumentPickerViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

private struct Batch3105DocumentPicker: UIViewControllerRepresentable {
    let onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let packageType = UTType(filenameExtension: "3105") ?? .data
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [packageType],
            asCopy: true
        )
        picker.allowsMultipleSelection = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(
        _ controller: UIDocumentPickerViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: ([URL]) -> Void

        init(onPick: @escaping ([URL]) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            onPick(urls)
        }
    }
}
