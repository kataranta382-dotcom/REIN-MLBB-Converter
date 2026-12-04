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
    @State private var createZIPOutput = true
    @State private var direct3105Patch = false
    @State private var patchOutputURL: URL?
    @State private var progressValue = 0.0
    @State private var progressMessage = "Waiting..."
    @State private var diagnosticsAvailable = false
    @State private var status = "Select an Android Unity bundle or ZIP archive."
    @State private var errorMessage: String?
    @State private var batchPatchInputURLs: [URL] = []
    @State private var batchPatchOutputURLs: [URL] = []
    @State private var showBatchPatchImporter = false
    @State private var showBatchPatchShareSheet = false
    @State private var isBatchPatchConverting = false
    @State private var batchPatchStatus = "Select multiple ZIP skin archives."
    @State private var batchPatchOutputMode = "Both"
    @State private var heroSizeInputURL: URL?
    @State private var heroSizeOutputURL: URL?
    @State private var heroSizeKey = ""
    @State private var detectedHeroKeys: [String] = []
    @State private var selectedTab = "Converter"
    @State private var catalogHeroFilter: String? = nil
    @State private var heroSizePercent = 100.0
    @State private var heroSizeStockHeight: Double?
    @State private var isHeroSizeProcessing = false
    @State private var showHeroSizeImporter = false
    @State private var showHeroSizeShareSheet = false
    @State private var heroSizeStatus = "Select a converted skin ZIP archive."
    @State private var replacementReport: [String] = []


    private let red = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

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
                ZStack {
                    Color(red: 0.018, green: 0.012, blue: 0.038)
                    LinearGradient(
                        colors: [Color(red: 0.16, green: 0.06, blue: 0.30).opacity(0.72), .clear, Color.black.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                    tabBar
                    ScrollView {
                        VStack(spacing: 18) {
                            activeTabContent
                            footer
                        }
                        .padding(20)
                    }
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
                ActivityView(activityItems:
                    ((createZIPOutput ? outputURL.map { [$0 as Any] } : nil) ?? [])
                    + (patchOutputURL.map { [$0 as Any] } ?? [])
                )
            }
            .sheet(isPresented: $showDiagnostics) {
                ActivityView(activityItems: [diagnosticsFile])
            }
            .sheet(isPresented: $showBatchPatchImporter) {
                BatchZIPDocumentPicker { selected in
                    importBatchPatchZIPs(selected)
                }
            }
            .sheet(isPresented: $showHeroSizeImporter) {
                HeroSizeZIPDocumentPicker { selected in
                    importHeroSizeZIP(selected)
                }
            }
            .sheet(isPresented: $showHeroSizeShareSheet) {
                if let heroSizeOutputURL {
                    ActivityView(activityItems: [heroSizeOutputURL])
                }
            }
            .sheet(isPresented: $showBatchPatchShareSheet) {
                ActivityView(activityItems: batchPatchOutputURLs.map { $0 as Any })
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

    private let appTabs = ["Converter", "Hero Browser", "Skin Gallery", "Skin-to-Skin", "Hero Size", "Batch Patch", "Tools"]

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(appTabs, id: \.self) { tab in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { selectedTab = tab }
                    } label: {
                        Text(tab.uppercased())
                            .font(.system(size: 10, weight: .black))
                            .tracking(0.7)
                            .foregroundColor(selectedTab == tab ? .white : .gray)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                             .background(
                                Capsule().fill(
                                    selectedTab == tab
                                    ? LinearGradient(colors: [red, Color(red: 0.38, green: 0.12, blue: 0.78)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : LinearGradient(colors: [panel, panel.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                                )
                            )
                            .overlay(Capsule().stroke(Color.white.opacity(selectedTab == tab ? 0.22 : 0.06), lineWidth: 1))
                            .shadow(color: selectedTab == tab ? red.opacity(0.28) : .clear, radius: 10, y: 3)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch selectedTab {
        case "Hero Browser":
            REINHeroBrowserView { hero in
                catalogHeroFilter = hero
                withAnimation(.easeInOut(duration: 0.18)) { selectedTab = "Skin Gallery" }
            }
        case "Skin Gallery":
            REINSkinDownloadsView(onDownloaded: { downloadedURL, title in
                startAutomaticConversion(downloadedURL, title: title)
            }, selectedHero: catalogHeroFilter)
        case "Skin-to-Skin":
            REINSkinToSkinView { replacementURL, title in
                startAutomaticConversion(replacementURL, title: title)
            }
        case "Hero Size":
            heroSizePanel
        case "Batch Patch":
            batchPatchPanel
        case "Tools":
            VStack(spacing: 18) {
                optionsPanel
                if diagnosticsAvailable { diagnosticsButton }
            }
        default:
            VStack(spacing: 18) {
                converterPanel
                statusPanel
                if (createZIPOutput && outputURL != nil) || patchOutputURL != nil { outputPanel(outputURL) }
                if diagnosticsAvailable { diagnosticsButton }
            }
        }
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
                .shadow(color: red.opacity(0.65), radius: 12)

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

            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("OUTPUT OPTIONS", icon: "checklist")
                outputToggle(title: "CREATE ZIP", detail: "Create the converted ZIP archive", isOn: $createZIPOutput)
                outputToggle(title: "CREATE 3105", detail: "Create a patch package for the 3105 app", isOn: $direct3105Patch)
            }
            .padding(14)
            .background(Color.black.opacity(0.25))
            .cornerRadius(12)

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
                        colors: [red, Color(red: 0.38, green: 0.12, blue: 0.78)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(inputURL == nil || isConverting || (!createZIPOutput && !direct3105Patch))
            .opacity(inputURL == nil || (!createZIPOutput && !direct3105Patch) ? 0.45 : 1)
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }
    private func outputToggle(title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .tint(red)
                .disabled(isConverting)
        }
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
    }

    private func outputPanel(_ url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("CONVERSION RESULT", icon: "checkmark.seal")

            if createZIPOutput, let url {
                Label("ZIP READY", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
                Text(url.lastPathComponent)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }

            if let patchOutputURL {
                Label("3105 PATCH READY", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
                Text(patchOutputURL.lastPathComponent)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Label("VALIDATED: \(replacementReport.count) REPLACEMENT FILE(S)",
                      systemImage: "checkmark.shield.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
                ForEach(replacementReport, id: \.self) { path in
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundColor(red)
                        Text(path)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.white)
                            .textSelection(.enabled)
                    }
                }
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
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
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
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
                patchOutputURL = nil
                status = "Ready: \(selected.lastPathComponent)"
            }
        }
    }

    /// Enumerate replacement bundles without relying on NSArray.allObjects bridging
    /// to cast successfully to [URL] on every supported iOS runtime.
    private func replacementUnityFiles(in root: URL) throws -> [URL] {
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
            guard item.pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame else {
                continue
            }
            let values = try item.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                continue
            }
            files.append(item)
        }
        files.sort { $0.path < $1.path }
        guard !files.isEmpty else {
            throw REIN3105PatchWriter.WriterError.invalidInput
        }
        return files
    }

    private func convert() {
        guard let inputURL else { return }
        convert(sourceURL: inputURL, createZip: createZIPOutput, makePatch: direct3105Patch)
    }

    private func startAutomaticConversion(_ sourceURL: URL, title: String) {
        inputURL = sourceURL
        selectedTab = "Converter"
        createZIPOutput = true
        direct3105Patch = true
        errorMessage = nil
        convert(sourceURL: sourceURL, createZip: true, makePatch: true)
    }

    private func convert(sourceURL: URL, createZip: Bool, makePatch: Bool) {
        guard createZip || makePatch else {
            errorMessage = "Select at least one output: ZIP or 3105."
            return
        }

        isConverting = true
        progressValue = 0
        progressMessage = "Starting conversion..."
        outputURL = nil
        patchOutputURL = nil
        replacementReport = []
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
        Input: \(sourceURL.lastPathComponent)

        """

        try? started.write(
            to: diagnosticsFile,
            atomically: true,
            encoding: .utf8
        )

        PythonConverter.shared.convert(
            input: sourceURL,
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
                let sourceRoot = url.deletingPathExtension()
                outputURL = createZip ? url : nil

                if makePatch {
                    do {
                        let replacementFiles = try replacementUnityFiles(in: sourceRoot)
                        replacementReport = replacementFiles.map {
                            $0.path.replacingOccurrences(of: sourceRoot.path + "/", with: "")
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
                        var patchURL = patchDirectory.appendingPathComponent(safeName + ".3105")
                        var suffix = 2
                        while FileManager.default.fileExists(atPath: patchURL.path) {
                            patchURL = patchDirectory.appendingPathComponent("\(safeName)-\(suffix).3105")
                            suffix += 1
                        }
                        try REIN3105PatchWriter.create(
                            name: patchName,
                            bundleID: "com.mobile.legends",
                            targetFolder: "",
                            files: replacementFiles,
                            outputURL: patchURL,
                            sourceRoot: sourceRoot
                        )
                        patchOutputURL = patchURL

                        if !createZip {
                            try FileManager.default.removeItem(at: url)
                            try FileManager.default.removeItem(at: sourceRoot)
                        }
                        status = createZip
                            ? "Conversion complete. ZIP and .3105 patch are ready."
                            : "Conversion complete. .3105 patch is ready."
                    } catch {
                        if !createZip {
                            try? FileManager.default.removeItem(at: url)
                            try? FileManager.default.removeItem(at: sourceRoot)
                        }
                        outputURL = createZip ? url : nil
                        patchOutputURL = nil
                        replacementReport = []
                        status = createZip
                            ? "ZIP is ready, but .3105 creation failed."
                            : "Conversion completed, but .3105 creation failed."
                        errorMessage = error.localizedDescription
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

    private var heroSizePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("HERO SIZE", icon: "arrow.up.left.and.arrow.down.right")

            Button { showHeroSizeImporter = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "doc.badge.plus").foregroundColor(red)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(heroSizeInputURL?.lastPathComponent ?? "SELECT CONVERTED SKIN ZIP")
                            .font(.system(size: 12, weight: .bold)).foregroundColor(.white).lineLimit(2)
                        Text("Calibrates to stock head-bone height; scales matching body bundles only")
                            .font(.system(size: 10)).foregroundColor(.gray)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundColor(.gray)
                }
                .padding(14).background(Color.black.opacity(0.35)).cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(isHeroSizeProcessing || isConverting || isBatchPatchConverting)

            VStack(alignment: .leading, spacing: 7) {
                Text("AUTOMATIC HERO DETECTION")
                    .font(.system(size: 10, weight: .bold)).foregroundColor(.gray)
                HStack(spacing: 9) {
                    Image(systemName: detectedHeroKeys.count == 1 ? "checkmark.seal.fill" : "sparkles")
                        .foregroundColor(detectedHeroKeys.count == 1 ? .green : red)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(detectedHeroKeys.count == 1 ? detectedHeroKeys[0].uppercased() : "WAITING FOR ZIP SCAN")
                            .font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                        Text(detectedHeroKeys.count > 1 ? "More than one hero found: " + detectedHeroKeys.joined(separator: ", ") : "Hero key is read from matching Unity bundle names.")
                            .font(.system(size: 10)).foregroundColor(.gray)
                    }
                    Spacer()
                    if isHeroSizeProcessing { ProgressView().tint(red) }
                }
                .padding(12).background(Color.black.opacity(0.35)).cornerRadius(10)
            }

            HStack {
                Text("SIZE VS STOCK").font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                Spacer()
                Text("\(Int(heroSizePercent))%")
                    .font(.system(size: 18, weight: .black, design: .rounded)).foregroundColor(red).monospacedDigit()
            }
            Slider(value: $heroSizePercent, in: 50...150, step: 1).tint(red).disabled(isHeroSizeProcessing)
            HStack(spacing: 7) {
                ForEach([70.0, 80.0, 90.0, 100.0, 110.0, 120.0], id: \.self) { value in
                    Button("\(Int(value))%") { heroSizePercent = value }
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(heroSizePercent == value ? .white : .gray)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(heroSizePercent == value ? red.opacity(0.75) : Color.black.opacity(0.3))
                        .cornerRadius(8).disabled(isHeroSizeProcessing)
                }
            }

            Text(heroSizeStockHeight.map { String(format: "Stock head-bone reference: %.3f game units", $0) } ?? "Stock reference lookup uses the supplied hero-height table.")
                .font(.system(size: 10)).foregroundColor(.gray)
            Text(heroSizeStatus).font(.system(size: 11)).foregroundColor(.gray)

            Button { applyHeroSize() } label: {
                HStack {
                    if isHeroSizeProcessing { ProgressView().tint(.white) }
                    else { Image(systemName: "arrow.down.right.and.arrow.up.left") }
                    Text(isHeroSizeProcessing ? "APPLYING HERO SIZE..." : "APPLY HERO SIZE")
                        .font(.system(size: 13, weight: .black))
                }
                .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 15)
                .background(red).cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(heroSizeInputURL == nil || detectedHeroKeys.count != 1 || isHeroSizeProcessing || isConverting || isBatchPatchConverting)
            .opacity(heroSizeInputURL == nil || detectedHeroKeys.count != 1 ? 0.45 : 1)

            if let heroSizeOutputURL {
                Label("SCALED ZIP READY", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .bold)).foregroundColor(.green)
                Text(heroSizeOutputURL.lastPathComponent).font(.system(size: 11)).foregroundColor(.white).lineLimit(2)
                Button { showHeroSizeShareSheet = true } label: {
                    Label("SAVE / SHARE SCALED ZIP", systemImage: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(12)
                        .background(Color.white.opacity(0.10)).cornerRadius(10)
                }.buttonStyle(.plain)
            }
        }
        .padding(18).background(panel).cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func importHeroSizeZIP(_ selected: URL) {
        guard selected.pathExtension.lowercased() == "zip" else {
            errorMessage = "Choose a converted .zip archive."
            return
        }
        let folder = documents.appendingPathComponent("ImportedHeroSize", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent(UUID().uuidString + "-" + selected.lastPathComponent)
            try FileManager.default.copyItem(at: selected, to: destination)
            heroSizeInputURL = destination
            heroSizeOutputURL = nil
            heroSizeStockHeight = nil
            heroSizeKey = ""
            detectedHeroKeys = []
            heroSizeStatus = "Scanning ZIP for hero bundle names..."
            detectHeroSizeKey(in: destination)
        } catch {
            heroSizeStatus = "ZIP import failed."
            errorMessage = error.localizedDescription
        }
    }

    private func detectHeroSizeKey(in zipURL: URL) {
        PythonConverter.shared.detectHeroKeys(input: zipURL) { result in
            switch result {
            case .success(let keys):
                detectedHeroKeys = keys
                if keys.count == 1 {
                    heroSizeKey = keys[0]
                    let saved = UserDefaults.standard.double(forKey: "rein.heroSize.\(keys[0])")
                    heroSizePercent = saved > 0 ? saved : 100
                    heroSizeStatus = "Detected \(keys[0].uppercased()). Set percentage, then apply."
                } else if keys.isEmpty {
                    heroSizeStatus = "No supported hero found in this ZIP. Check that it contains hero .unity3d bundles."
                } else {
                    heroSizeStatus = "Multiple heroes found. Use a ZIP containing one target hero skin at a time."
                }
            case .failure(let error):
                detectedHeroKeys = []
                heroSizeStatus = "Hero scan failed: \(error.localizedDescription)"
            }
        }
    }

    private func applyHeroSize() {
        guard let heroSizeInputURL else { return }
        guard detectedHeroKeys.count == 1, let key = detectedHeroKeys.first else { return }
        heroSizeKey = key
        isHeroSizeProcessing = true
        heroSizeOutputURL = nil
        heroSizeStatus = "Inspecting hero body roots and applying uniform scale..."
        let folder = documents.appendingPathComponent("HeroSize", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            isHeroSizeProcessing = false
            errorMessage = error.localizedDescription
            heroSizeStatus = "Could not create output folder."
            return
        }
        PythonConverter.shared.applyHeroSize(
            input: heroSizeInputURL, outputDirectory: folder, heroKey: key, percent: heroSizePercent
        ) { result in
            isHeroSizeProcessing = false
            switch result {
            case .success(let result):
                heroSizeOutputURL = result.outputURL
                heroSizeStockHeight = result.stockHeight
                let measured = String(format: "%.3f", result.measuredBaselineHeadHeight)
                let target = String(format: "%.3f", result.targetHeadHeight)
                let factor = String(format: "%.3f", result.rootScaleFactor)
                heroSizeStatus = "\(result.message)\nMeasured head: \(measured) • Target: \(target) • Root ×\(factor) • \(result.patchedCount) bundle(s) validated."
                UserDefaults.standard.set(result.percent, forKey: "rein.heroSize.\(result.heroKey)")
            case .failure(let error):
                heroSizeStatus = "Hero Size failed."
                errorMessage = error.localizedDescription
            }
        }
    }

    private var batchPatchPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("BATCH PATCH", icon: "square.stack.3d.up.fill")

            Button {
                showBatchPatchImporter = true
            } label: {
                HStack {
                    Image(systemName: "doc.badge.plus")
                        .foregroundColor(red)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SELECT MULTIPLE ZIP FILES")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text("\(batchPatchInputURLs.count) ZIP file(s) selected")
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
            .disabled(isBatchPatchConverting || isConverting)

            VStack(alignment: .leading, spacing: 7) {
                Text("OUTPUT")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.gray)
                Picker("Output", selection: $batchPatchOutputMode) {
                    Text("ZIP only").tag("ZIP")
                    Text("3105 only").tag("3105")
                    Text("Both").tag("Both")
                }
                .pickerStyle(.segmented)
                .tint(red)
                .disabled(isBatchPatchConverting)
            }

            Text("Converts each ZIP once. Only .unity3d files are included in the .3105 package; original relative folders are preserved.")
                .font(.system(size: 10))
                .foregroundColor(.gray)

            Text(batchPatchStatus)
                .font(.system(size: 11))
                .foregroundColor(.gray)

            Button {
                convertBatchPatchZIPs()
            } label: {
                HStack {
                    if isBatchPatchConverting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(isBatchPatchConverting ? "CONVERTING BATCH..." : "START BATCH PATCH")
                        .font(.system(size: 13, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(red)
                .cornerRadius(12)
            }
            .buttonStyle(.plain)
            .disabled(batchPatchInputURLs.isEmpty || isBatchPatchConverting || isConverting)
            .opacity(batchPatchInputURLs.isEmpty ? 0.45 : 1)

            if !batchPatchOutputURLs.isEmpty {
                Text("\(batchPatchOutputURLs.count) output file(s) ready")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)

                Button("SHARE BATCH PATCH OUTPUTS") {
                    showBatchPatchShareSheet = true
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
            }
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    private func importBatchPatchZIPs(_ selected: [URL]) {
        guard !selected.isEmpty else { return }
        let folder = documents.appendingPathComponent("ImportedBatchZIPs", isDirectory: true)

        do {
            try FileManager.default.createDirectory(
                at: folder,
                withIntermediateDirectories: true
            )
            var imported: [URL] = []
            for source in selected {
                guard source.pathExtension.lowercased() == "zip" else { continue }
                let access = source.startAccessingSecurityScopedResource()
                defer {
                    if access { source.stopAccessingSecurityScopedResource() }
                }
                let destination = folder.appendingPathComponent(
                    UUID().uuidString + "-" + source.lastPathComponent
                )
                try FileManager.default.copyItem(at: source, to: destination)
                imported.append(destination)
            }
            batchPatchInputURLs = imported
            batchPatchOutputURLs = []
            batchPatchStatus = imported.isEmpty
                ? "No valid ZIP files selected."
                : "\(imported.count) ZIP file(s) imported."
        } catch {
            batchPatchStatus = "ZIP import failed."
            errorMessage = error.localizedDescription
        }
    }

    private func convertBatchPatchZIPs() {
        guard !batchPatchInputURLs.isEmpty, !isBatchPatchConverting else { return }
        isBatchPatchConverting = true
        batchPatchOutputURLs = []
        batchPatchStatus = "Starting batch conversion..."

        let outputDirectory = documents.appendingPathComponent(
            "BatchPatch", isDirectory: true
        )
        do {
            try FileManager.default.createDirectory(
                at: outputDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            isBatchPatchConverting = false
            batchPatchStatus = "Could not create output folder."
            errorMessage = error.localizedDescription
            return
        }

        processBatchPatchZIP(at: 0, outputs: [], outputDirectory: outputDirectory)
    }

    private func processBatchPatchZIP(
        at index: Int,
        outputs: [URL],
        outputDirectory: URL
    ) {
        guard index < batchPatchInputURLs.count else {
            batchPatchOutputURLs = outputs
            isBatchPatchConverting = false
            batchPatchStatus = "Batch complete: \(outputs.count) output file(s) created."
            return
        }

        let input = batchPatchInputURLs[index]
        let workDirectory = outputDirectory.appendingPathComponent(
            "Work-\(UUID().uuidString)", isDirectory: true
        )
        do {
            try FileManager.default.createDirectory(
                at: workDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            isBatchPatchConverting = false
            batchPatchOutputURLs = outputs
            batchPatchStatus = "Stopped at \(input.lastPathComponent)."
            errorMessage = error.localizedDescription
            return
        }

        batchPatchStatus = "Converting \(index + 1)/\(batchPatchInputURLs.count): \(input.lastPathComponent)"

        PythonConverter.shared.convert(
            input: input,
            outputDirectory: workDirectory,
            progress: { value, message in
                batchPatchStatus = "\(index + 1)/\(batchPatchInputURLs.count): \(message)"
            }
        ) { result in
            switch result {
            case .success(let zipURL):
                do {
                    var created = [URL]()
                    if batchPatchOutputMode == "ZIP" || batchPatchOutputMode == "Both" {
                        created.append(zipURL)
                    }

                    if batchPatchOutputMode == "3105" || batchPatchOutputMode == "Both" {
                        let sourceRoot = zipURL.deletingPathExtension()
                        let replacementFiles = try replacementUnityFiles(in: sourceRoot)

                        guard !replacementFiles.isEmpty else {
                            throw REIN3105PatchWriter.WriterError.invalidInput
                        }

                        let patchName = zipURL.deletingPathExtension().lastPathComponent
                        var patchURL = outputDirectory.appendingPathComponent(patchName + ".3105")
                        var suffix = 2
                        while FileManager.default.fileExists(atPath: patchURL.path) {
                            patchURL = outputDirectory.appendingPathComponent("\(patchName)-\(suffix).3105")
                            suffix += 1
                        }

                        try REIN3105PatchWriter.create(
                            name: patchName,
                            bundleID: "com.mobile.legends",
                            targetFolder: "",
                            files: replacementFiles,
                            outputURL: patchURL,
                            sourceRoot: sourceRoot
                        )
                        created.append(patchURL)

                        if batchPatchOutputMode == "3105" {
                            try? FileManager.default.removeItem(at: zipURL)
                            try? FileManager.default.removeItem(at: sourceRoot)
                        }
                    }

                    processBatchPatchZIP(
                        at: index + 1,
                        outputs: outputs + created,
                        outputDirectory: outputDirectory
                    )
                } catch {
                    isBatchPatchConverting = false
                    batchPatchOutputURLs = outputs
                    batchPatchStatus = "Stopped: package creation failed for \(input.lastPathComponent)."
                    errorMessage = error.localizedDescription
                }

            case .failure(let error):
                isBatchPatchConverting = false
                batchPatchOutputURLs = outputs
                batchPatchStatus = "Stopped at \(input.lastPathComponent)."
                errorMessage = error.localizedDescription
            }
        }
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

private struct HeroSizeZIPDocumentPicker: UIViewControllerRepresentable {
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
        private let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

private struct BatchZIPDocumentPicker: UIViewControllerRepresentable {
    let onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.zip],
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
