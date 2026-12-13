import SwiftUI
import UniformTypeIdentifiers
import UIKit
import SceneKit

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
    @State private var conversionLogLines: [String] = []
    @State private var detectedAudioCount = 0
    @State private var packagedAudioCount = 0
    @State private var status = "Select an Android Unity bundle or ZIP archive."
    @State private var errorMessage: String?
    @State private var batchPatchInputURLs: [URL] = []
    @State private var batchPatchOutputURLs: [URL] = []
    @State private var showBatchPatchImporter = false
    @State private var showBatchPatchShareSheet = false
    @State private var isBatchPatchConverting = false
    @State private var batchPatchStatus = "Select multiple ZIP skin archives."
    @State private var batchPatchOutputMode = "Both"
    @State private var replacementReport: [String] = []
    @State private var selectedTab = "Converter"
    @State private var heroScale = 1.0
    @State private var heroScalePercentText = "100"
    @State private var previewFolderURL: URL?
    @State private var previewStatus = ""
    @State private var show3DPreview = false
    @State private var requiredUpdate: RequiredAppUpdate?


    private let red = Color(red: 0.92, green: 0.055, blue: 0.095)
    private let panel = Color(red: 0.055, green: 0.045, blue: 0.055)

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
                    dashboardBanner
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
            .sheet(isPresented: $showBatchPatchShareSheet) {
                ActivityView(activityItems: batchPatchOutputURLs.map { $0 as Any })
            }
            .sheet(isPresented: $show3DPreview) {
                if let previewFolderURL {
                    REIN3DModelPreviewView(folderURL: previewFolderURL)
                } else {
                    Text("3D preview is not available for this conversion.")
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.black.ignoresSafeArea())
                }
            }
            .onOpenURL { url in
                importFile(url)
            }
            .fullScreenCover(item: $requiredUpdate) { release in
                RequiredUpdateView(release: release)
                    .interactiveDismissDisabled(true)
            }
            .task {
                await checkRequiredAppUpdate()
            }
            .onAppear {
                diagnosticsAvailable = FileManager.default.fileExists(
                    atPath: diagnosticsFile.path
                )
            }
        }
        .navigationViewStyle(.stack)
    }


    private func checkRequiredAppUpdate() async {
        guard let endpoint = URL(string: "https://lilrcrtxkiefvdbrxozl.supabase.co/functions/v1/public-app-update") else { return }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("sb_publishable_sqAJeDZt4HVDWUM4JDXaMg_5acfYcBa", forHTTPHeaderField: "apikey")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return }
            let release = try JSONDecoder().decode(RequiredAppUpdate.self, from: data)
            let currentInfo = Bundle.main.infoDictionary ?? [:]
            let currentVersion = currentInfo["CFBundleShortVersionString"] as? String ?? "0.0.0"
            let currentBuild = Int(currentInfo["CFBundleVersion"] as? String ?? "0") ?? 0
            let versionComparison = Self.compareVersions(currentVersion, release.minimumVersion)
            let needsUpdate = versionComparison == .orderedAscending ||
                (versionComparison == .orderedSame && currentBuild < release.build)
            guard needsUpdate,
                  let downloadURL = URL(string: release.downloadURL),
                  downloadURL.scheme?.lowercased() == "https",
                  downloadURL.host != nil else { return }
            await MainActor.run { requiredUpdate = release }
        } catch {
            // Do not lock users out when the update service is temporarily unavailable.
        }
    }

    private static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = lhs.split(separator: ".").compactMap { Int($0) }
        let right = rhs.split(separator: ".").compactMap { Int($0) }
        let count = max(left.count, right.count)
        for index in 0..<count {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l < r { return .orderedAscending }
            if l > r { return .orderedDescending }
        }
        return .orderedSame
    }

    private let appTabs = ["Converter", "Skin Browser", "Skin-to-Skin", "Batch Patch", "Tools"]

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(appTabs, id: \.self) { tab in
                    tabButton(tab)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    private func tabButton(_ tab: String) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = tab
            }
        } label: {
            Text(tab.uppercased())
                .font(.system(size: 10, weight: .black))
                .tracking(0.7)
                .foregroundColor(isSelected ? .white : .gray)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Capsule().fill(isSelected ? red.opacity(0.32) : panel.opacity(0.82)))
                .overlay(
                    Capsule().stroke(
                        isSelected ? red.opacity(0.55) : Color.white.opacity(0.06),
                        lineWidth: 1
                    )
                )
                .shadow(color: isSelected ? red.opacity(0.22) : .clear, radius: 10, y: 3)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch selectedTab {
        case "Skin Browser":
            REINHeroBrowserView { packageURL, title in
                startAutomaticConversion(packageURL, title: title)
            }
        case "Skin-to-Skin":
            REINSkinToSkinView { baseURL, replacementURL, title in
                startAutomaticSkinReplacement(baseURL, replacementURL: replacementURL, title: title)
            }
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
                heroScalePanel
                if (createZIPOutput && outputURL != nil) || patchOutputURL != nil { outputPanel(outputURL) }
                if previewFolderURL != nil || !previewStatus.isEmpty { modelPreviewPanel }
                statusPanel
                if diagnosticsAvailable { diagnosticsButton }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(red.opacity(0.16))
                    .frame(width: 46, height: 46)
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 21, weight: .black))
                    .foregroundColor(red)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("REIN")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .tracking(2.5)
                    .foregroundColor(.white)
                Text("MLBB CONVERTER")
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(1.8)
                    .foregroundColor(red)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(Color.green).frame(width: 7, height: 7)
                Text(isConverting ? "WORKING" : "READY")
                    .font(.system(size: 9, weight: .black))
                    .tracking(0.8)
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.06))
            .clipShape(Capsule())
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var dashboardBanner: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TRANSFORM YOUR MLBB")
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.3)
                    .foregroundColor(red)
                Text("MAKE IT YOURS.")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("Browse skins • Replace • Scale • Convert")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "flame.fill")
                .font(.system(size: 38, weight: .black))
                .foregroundColor(red.opacity(0.9))
                .shadow(color: red.opacity(0.55), radius: 12)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color(red: 0.19, green: 0.025, blue: 0.04), Color(red: 0.055, green: 0.045, blue: 0.055), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(red.opacity(0.28), lineWidth: 1))
        .padding(.horizontal, 20)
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
                        colors: [red, Color(red: 0.48, green: 0.015, blue: 0.045)],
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
    private var heroScalePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("FULL XYZ SCALE", icon: "arrow.up.left.and.arrow.down.right")
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("UNIFORM X · Y · Z")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                    Text("Scales detected rig roots, attached meshes and rig offsets")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                Spacer()
                HStack(spacing: 4) {
                    TextField("100", text: $heroScalePercentText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(red)
                        .frame(width: 62)
                        .disabled(isConverting)
                        .onChange(of: heroScalePercentText) { value in
                            let digits = value.filter(\.isNumber)
                            if digits != value { heroScalePercentText = digits }
                            if let percent = Double(digits), (1...1000).contains(percent) {
                                heroScale = percent / 100.0
                            }
                        }
                    Text("%")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(red)
                }
            }
            Slider(value: $heroScale, in: 0.01...10.0, step: 0.01)
                .tint(red)
                .disabled(isConverting)
                .onChange(of: heroScale) { value in
                    heroScalePercentText = String(format: "%.0f", value * 100)
                }
            HStack {
                Text("1%")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
                Button {
                    heroScale = 1.0
                    heroScalePercentText = "100"
                } label: {
                    Label("RESET 100%", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(red)
                }
                .buttonStyle(.plain)
                .disabled(isConverting)
                Spacer()
                Text("1000%")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
            }
            Text("Enter a custom percentage or drag the slider. Applies uniformly to X, Y and Z; ground contact and skill persistence still require in-game verification.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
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

            if !conversionLogLines.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("CONVERSION LOG").font(.system(size: 10, weight: .black)).foregroundColor(red)
                    ForEach(Array(conversionLogLines.suffix(4).enumerated()), id: \.offset) { _, line in
                        Text(line).font(.system(size: 10, design: .monospaced)).foregroundColor(.white.opacity(0.82)).lineLimit(1)
                    }
                    HStack {
                        Text("BNK detected: \(detectedAudioCount)")
                        Spacer()
                        Text("In 3105: \(packagedAudioCount)")
                    }.font(.system(size: 10, weight: .bold)).foregroundColor(packagedAudioCount == detectedAudioCount ? .green : .orange)
                }.padding(10).background(Color.black.opacity(0.22)).cornerRadius(10)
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

    private var modelPreviewPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("CONVERTED 3D MODEL PREVIEW", icon: "cube.transparent")
            Text("Preview exports real OBJ geometry from converted bundles in assets/Art/ios/h. Export status is displayed here.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
            if !previewStatus.isEmpty {
                Text(previewStatus)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(previewFolderURL == nil ? .orange : .green)
                    .textSelection(.enabled)
            }
            if previewFolderURL != nil {
                Button {
                    show3DPreview = true
                } label: {
                    Label("OPEN REAL 3D PREVIEW", systemImage: "view.3d")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(red)
                        .cornerRadius(11)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(panel)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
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

    /// Extract BNK count from diagnostic text without mistaking the timestamp for the count.
    /// Supports both "Preserved 10 BNK audio..." and
    /// "preserved 10 original BNK audio..." emitted by the Python bridge.
    private func preservedBNKCount(in diagnostics: String) -> Int? {
        guard let expression = try? NSRegularExpression(
            pattern: #"(?i)\bpreserved\s+(\d+)\s+(?:original\s+)?bnk\b"#
        ) else { return nil }
        let lines = diagnostics.components(separatedBy: .newlines).reversed()
        for line in lines {
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            if let match = expression.firstMatch(in: line, range: range),
               let countRange = Range(match.range(at: 1), in: line),
               let count = Int(line[countRange]) {
                return count
            }
        }
        return nil
    }

    /// Collect every regular file in the canonical iOS game folders for 3105.
    /// ZIP and .3105 must contain the same converted assets/Art, assets/UI and
    /// assets/Audio payloads; filtering only .unity3d and .bnk silently omitted
    /// portraits, UI resources, metadata and other game files.
    private func replacementPatchFiles(in root: URL) throws -> [URL] {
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

        let rootComponents = root.standardizedFileURL.pathComponents
        var files: [URL] = []
        var hasArtUnityBundle = false

        while let item = enumerator.nextObject() as? URL {
            let values = try item.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                continue
            }

            let standardized = item.standardizedFileURL.pathComponents
            guard standardized.count > rootComponents.count,
                  Array(standardized.prefix(rootComponents.count)) == rootComponents else {
                throw REIN3105PatchWriter.WriterError.invalidTargetPath
            }
            let relative = Array(standardized.dropFirst(rootComponents.count))

            // The normalized converter tree keeps the app container prefix
            // (com.mobile.legends), while 3105 rule paths are relative to that
            // container. Accept that exact optional prefix before validating
            // the game-required Documents/dragon2017/assets path.
            var gameRelative = relative
            if gameRelative.first == "com.mobile.legends" {
                gameRelative.removeFirst()
            }
            guard gameRelative.count >= 6,
                  gameRelative[0] == "Documents",
                  gameRelative[1] == "dragon2017",
                  gameRelative[2].caseInsensitiveCompare("assets") == .orderedSame,
                  ["Art", "UI", "Audio", "Document"].contains(gameRelative[3]),
                  gameRelative[4] == "ios" else {
                continue
            }

            if gameRelative[3] == "Art" && item.pathExtension.lowercased() == "unity3d" {
                hasArtUnityBundle = true
            }
            // Include zero-byte files too: 3105 uses them as explicit empty
            // replacements, and the ZIP and .3105 must preserve the same tree.
            files.append(item)
        }

        files.sort {
            $0.standardizedFileURL.path < $1.standardizedFileURL.path
        }
        guard hasArtUnityBundle, !files.isEmpty else {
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

    private func startAutomaticSkinReplacement(_ baseURL: URL, replacementURL: URL, title: String) {
        inputURL = replacementURL
        selectedTab = "Converter"
        createZIPOutput = true
        direct3105Patch = true
        errorMessage = nil
        convert(sourceURL: replacementURL, baseSkinURL: baseURL, createZip: true, makePatch: true)
    }

    private func convert(sourceURL: URL, baseSkinURL: URL? = nil, createZip: Bool, makePatch: Bool) {
        guard createZip || makePatch else {
            errorMessage = "Select at least one output: ZIP or 3105."
            return
        }

        isConverting = true
        progressValue = 0
        progressMessage = "Starting conversion..."
        conversionLogLines = ["Conversion started"]
        detectedAudioCount = 0
        packagedAudioCount = 0
        outputURL = nil
        patchOutputURL = nil
        previewFolderURL = nil
        previewStatus = "Exporting 3D model preview from converted h/ bundles…"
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

        let progressHandler: (Double, String) -> Void = { value, message in
            progressValue = value
            progressMessage = message
            status = message
            if let contents = try? String(contentsOf: diagnosticsFile, encoding: .utf8) {
                let useful = contents.components(separatedBy: .newlines).filter { line in
                    let lower = line.lowercased()
                    return lower.contains("preserved") || lower.contains("validation passed") || lower.contains("conversion error") || lower.contains("warning:") || lower.contains("starting bundle") || lower.contains("finished bundle") || lower.contains("creating zip")
                }
                conversionLogLines = Array(useful.suffix(4))
                if let count = preservedBNKCount(in: contents) { detectedAudioCount = count }
            }
        }
        let completionHandler: (Result<URL, Error>) -> Void = { result in
            isConverting = false
            diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
            switch result {
            case .success(let url):
                let sourceRoot = url.deletingPathExtension()
                let candidatePreview = sourceRoot.deletingLastPathComponent()
                    .appendingPathComponent(sourceRoot.lastPathComponent + "_3DPreview", isDirectory: true)
                let previewManifest = candidatePreview.appendingPathComponent("preview_manifest.json")
                previewFolderURL = FileManager.default.fileExists(atPath: previewManifest.path)
                    ? candidatePreview : nil
                if previewFolderURL != nil {
                    previewStatus = "Ready: exported 3D model preview is available."
                } else if let log = try? String(contentsOf: diagnosticsFile, encoding: .utf8),
                          let detail = log.components(separatedBy: .newlines).last(where: {
                              $0.contains("3D preview unavailable:") || $0.contains("3D preview export warning:")
                          }) {
                    previewStatus = detail
                } else {
                    previewStatus = "No preview manifest was produced. The converted archive may not contain renderable Unity meshes under assets/Art/ios/h."
                }
                outputURL = createZip ? url : nil
                if makePatch {
                    do {
                        let replacementFiles = try replacementPatchFiles(in: sourceRoot)
                        // BNK files are not converted. The Python bridge preserves/copies
                        // them byte-for-byte into assets/Audio/ios; the patch writer then
                        // packages every regular file found in the converted tree.
                        // Do not compare against the diagnostic copy count: it can be
                        // zero when the source archive layout differs, even though BNKs
                        // are already present in the final output tree.
                        let audioFiles = replacementFiles.filter { $0.pathExtension.lowercased() == "bnk" }
                        packagedAudioCount = audioFiles.count
                        detectedAudioCount = packagedAudioCount
                        conversionLogLines = Array((conversionLogLines + ["3105 files: \(replacementFiles.count)", "BNK files included unchanged: \(packagedAudioCount)"]).suffix(4))
                        replacementReport = replacementFiles.map {
                            $0.path.replacingOccurrences(of: sourceRoot.path + "/", with: "")
                        }
                        let patchDirectory = documents.appendingPathComponent("Patches", isDirectory: true)
                        try FileManager.default.createDirectory(at: patchDirectory, withIntermediateDirectories: true)
                        let patchName = url.deletingPathExtension().lastPathComponent
                        let safeName = patchName.replacingOccurrences(of: "/", with: "_")
                            .replacingOccurrences(of: "\\", with: "_")
                        var patchURL = patchDirectory.appendingPathComponent(safeName + ".3105")
                        var suffix = 2
                        while FileManager.default.fileExists(atPath: patchURL.path) {
                            patchURL = patchDirectory.appendingPathComponent("\(safeName) (\(suffix)).3105")
                            suffix += 1
                        }
                        try REIN3105PatchWriter.create(
                            name: patchName, bundleID: "com.mobile.legends", targetFolder: "",
                            files: replacementFiles, outputURL: patchURL, sourceRoot: sourceRoot
                        )
                        patchOutputURL = patchURL
                        if !createZip {
                            try FileManager.default.removeItem(at: url)
                            try FileManager.default.removeItem(at: sourceRoot)
                        }
                        status = createZip ? "Conversion complete. ZIP and .3105 patch are ready." : "Conversion complete. .3105 patch is ready."
                    } catch {
                        if !createZip {
                            try? FileManager.default.removeItem(at: url)
                            try? FileManager.default.removeItem(at: sourceRoot)
                        }
                        outputURL = createZip ? url : nil
                        patchOutputURL = nil
                        replacementReport = []
                        status = createZip ? "ZIP is ready, but .3105 creation failed." : "Conversion completed, but .3105 creation failed."
                        errorMessage = error.localizedDescription
                    }
                } else {
                    status = "Conversion complete. ZIP output is ready."
                }
            case .failure(let error):
                status = "Conversion failed."
                errorMessage = error.localizedDescription
                conversionLogLines = Array((conversionLogLines + [error.localizedDescription]).suffix(4))
            }
        }
        if let baseSkinURL {
            PythonConverter.shared.convertSkinReplacement(
                base: baseSkinURL, replacement: sourceURL,
                outputDirectory: outputDirectory, heroScale: heroScale,
                progress: progressHandler, completion: completionHandler
            )
        } else {
            PythonConverter.shared.convert(
                input: sourceURL, outputDirectory: outputDirectory,
                heroScale: heroScale, progress: progressHandler,
                completion: completionHandler
            )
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

            Text("Converts each ZIP once. Converted .unity3d bundles and preserved .bnk files from assets/Audio/ios are included in the .3105 package.")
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
            heroScale: heroScale,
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
                        let replacementFiles = try replacementPatchFiles(in: sourceRoot)

                        guard !replacementFiles.isEmpty else {
                            throw REIN3105PatchWriter.WriterError.invalidInput
                        }

                        let patchName = zipURL.deletingPathExtension().lastPathComponent
                        var patchURL = outputDirectory.appendingPathComponent(patchName + ".3105")
                        var suffix = 2
                        while FileManager.default.fileExists(atPath: patchURL.path) {
                            patchURL = outputDirectory.appendingPathComponent("\(patchName) (\(suffix)).3105")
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


private struct RequiredAppUpdate: Decodable, Identifiable {
    let version: String
    let build: Int
    let minimumVersion: String
    let downloadURL: String
    let releaseNotes: String
    var id: String { "\(version)-\(build)" }
    enum CodingKeys: String, CodingKey {
        case version, build
        case minimumVersion = "minimum_version"
        case downloadURL = "download_url"
        case releaseNotes = "release_notes"
    }
}

private struct RequiredUpdateView: View {
    let release: RequiredAppUpdate

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.025, green: 0.015, blue: 0.035), Color(red: 0.22, green: 0.015, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(Color(red: 0.96, green: 0.12, blue: 0.18))
                Text("UPDATE REQUIRED")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("REIN MLBB Converter v\(release.minimumVersion) or later is required to continue.")
                    .font(.system(size: 15, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white.opacity(0.88))
                if !release.releaseNotes.isEmpty {
                    ScrollView {
                        Text(release.releaseNotes)
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.72))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 180)
                }
                Button {
                    guard let url = URL(string: release.downloadURL) else { return }
                    UIApplication.shared.open(url)
                } label: {
                    Label("DOWNLOAD UPDATE", systemImage: "arrow.down.to.line")
                        .font(.system(size: 14, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(red: 0.82, green: 0.06, blue: 0.12), in: RoundedRectangle(cornerRadius: 13))
                }
                Text("This update is mandatory. Return here after installing the new version.")
                    .font(.system(size: 11))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white.opacity(0.55))
            }
            .padding(26)
        }
    }
}
