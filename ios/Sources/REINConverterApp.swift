import SwiftUI
import UniformTypeIdentifiers
import UIKit
import Security
import Darwin

private enum REINLicenseConfig {
    static let projectURL = URL(string: "https://lilrcrtxkiefvdbrxozl.supabase.co")!
    static let keychainService = "com.rein.mlbbconverter.license"
    static let publishableKey = "sb_publishable_sqAJeDZt4HVDWUM4JDXaMg_5acfYcBa"
    static let licenseKeyName = "license-key"
    static let deviceIDName = "device-id"

    static func read(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static var deviceID: String {
        if let existing = read(deviceIDName), !existing.isEmpty { return existing }
        let created = UUID().uuidString.lowercased()
        save(created, account: deviceIDName)
        return created
    }

    static var deviceModel: String {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        guard size > 0 else { return "Unknown" }
        var machine = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.machine", &machine, &size, nil, 0)
        return String(cString: machine)
    }

    static var deviceName: String { UIDevice.current.name }
    static var iosVersion: String { UIDevice.current.systemVersion }
    static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }
}

private struct LicenseValidationResponse: Decodable {
    let valid: Bool
    let status: String
    let message: String?
    let expires_at: String?
}

private struct LicenseGate<Content: View>: View {
    let content: () -> Content
    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }
    @State private var licenseKey = REINLicenseConfig.read(REINLicenseConfig.licenseKeyName) ?? ""
    @State private var isValidating = false
    @State private var isLicensed = false
    @State private var status = "Ilagay ang license key para ma-activate ang REIN Converter."
    @AppStorage("reinLicenseExpiresAt") private var savedLicenseExpiry = ""

    var body: some View {
        Group {
            if isLicensed {
                content()
            } else {
                NavigationView {
                    VStack(spacing: 16) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 48)).foregroundColor(.red)
                        Text("REIN LICENSE").font(.title2.bold())
                        Text("One license • One device")
                            .font(.subheadline).foregroundColor(.secondary)
                        SecureField("REIN License Key", text: $licenseKey)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                        Button(action: validateLicense) {
                            HStack {
                                if isValidating { ProgressView().tint(.white) }
                                Text(isValidating ? "Vine-verify…" : "ACTIVATE LICENSE")
                            }.frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isValidating || licenseKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Text(status)
                            .font(.footnote).foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Text("Kailangan ng internet para sa activation at license check. Ang license ay naka-bind sa unang device na matagumpay na gumamit nito.")
                            .font(.caption2).foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .padding(24)
                    .navigationTitle("REIN Converter")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
        .onAppear {
            if !licenseKey.isEmpty {
                validateLicense()
            }
        }
    }

    private func validateLicense() {
        let key = licenseKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !key.isEmpty else {
            status = "Ilagay ang REIN license key."
            return
        }
        isValidating = true
        status = "Kinukumpirma ang license at device binding…"
        var request = URLRequest(url: REINLicenseConfig.projectURL.appendingPathComponent("functions/v1/validate-license"))
        request.httpMethod = "POST"
        request.setValue(REINLicenseConfig.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(REINLicenseConfig.publishableKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "license_key": key,
            "device_id": REINLicenseConfig.deviceID,
            "device_model": REINLicenseConfig.deviceModel,
            "device_name": REINLicenseConfig.deviceName,
            "ios_version": REINLicenseConfig.iosVersion,
            "app_version": REINLicenseConfig.appVersion
        ])
        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                isValidating = false
                guard error == nil, let http = response as? HTTPURLResponse, let data else {
                    status = error?.localizedDescription ?? "Hindi maabot ang license server."
                    return
                }
                guard let decoded = try? JSONDecoder().decode(LicenseValidationResponse.self, from: data) else {
                    status = "Hindi mabasa ang license server response (HTTP \(http.statusCode))."
                    return
                }
                if http.statusCode == 200 && decoded.valid {
                    REINLicenseConfig.save(key, account: REINLicenseConfig.licenseKeyName)
                    savedLicenseExpiry = decoded.expires_at ?? ""
                    isLicensed = true
                    status = decoded.message ?? "License activated."
                } else {
                    isLicensed = false
                    status = decoded.message ?? "License \(decoded.status)."
                }
            }
        }.resume()
    }
}



@main
struct REINConverterApp: App {
    init() {
        REINBackgroundConversionScheduler.shared.register()
        REINCompletionNotifier.configure()
    }

    var body: some Scene {
        WindowGroup {
            LicenseGate { ConverterView() }
                .preferredColorScheme(.dark)
        }
    }
}

/// Requests a finite iOS background execution window for an active conversion.
private final class REINConversionBackgroundWindow {
    static let shared = REINConversionBackgroundWindow()
    private var task: UIBackgroundTaskIdentifier = .invalid

    func begin() {
        end()
        task = UIApplication.shared.beginBackgroundTask(withName: "REIN Conversion") { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard task != .invalid else { return }
        let current = task
        task = .invalid
        UIApplication.shared.endBackgroundTask(current)
    }
}

struct ConverterView: View {
    @State private var inputURL: URL?
    @State private var outputURL: URL?
    @State private var showImporter = false
    @State private var showShareSheet = false
    @State private var showDiagnostics = false
    @State private var showQueueImporter = false
    @State private var showConversionHistory = false
    @State private var isConverting = false
    @State private var isPreflightingZIP = false
    @State private var isCancellationRequested = false
    @State private var zipPreflightSummary = ""
    @State private var queueURLs: [URL] = []
    @State private var queueStatus = "Add ZIP files to build a conversion queue."
    @State private var isImportingQueue = false
    @AppStorage("reinConversionQueuePaths.v1") private var savedQueuePathsJSON = "[]"
    @AppStorage("reinConversionQueueRunning.v1") private var savedQueueIsRunning = false
    @State private var preflightedZIPPaths: Set<String> = []
    @State private var conversionStartedAt: Date?
    @State private var lastConversionSeconds: Int?
    @State private var createZIPOutput = true
    @State private var patchOutputURL: URL?
    @State private var convertedRootURL: URL?
    @State private var conversionTotalFiles = 0
    @State private var conversionMappedFiles = 0
    @State private var conversionUnsupportedFiles = 0
    @State private var exportShareURLs: [URL] = []
    @State private var showExportShareSheet = false
    @State private var isCreatingExport = false
    @State private var exportStatusMessage: String?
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
    @State private var replacementReport: [String] = []
    @State private var selectedTab = "For You"
    @State private var selectedMoreTool: String? = nil
    @State private var upgradeBaseZIP: URL?
    @State private var upgradeDonorZIP: URL?
    @State private var upgradeSelectionDescription: String?
    @State private var documentURL: URL?
    @State private var skinArchiveURL: URL?
    @State private var skinPackageImportReady = false
    @State private var skinPreviewImageURL: URL?
    @State private var detectedSkinID: Int?
    @State private var detectedHeroID: Int?
    @State private var skinIDSlot = ""
    @State private var skinIDOffset = 1000
    @State private var skinBrowserScriptOffset = 1000
    @State private var skinScalePercent = 100.0
    @AppStorage("reinSavedSSkinScaleSkinID") private var savedSSkinScaleSkinID = ""
    @AppStorage("reinSavedSSkinScalePercent") private var savedSSkinScalePercent = 100
    @AppStorage("reinSavedSSkinScaleHeroID") private var savedSSkinScaleHeroID = ""
    @State private var showDocumentImporter = false
    @State private var isDetectingSkinID = false
    @State private var isApplyingSkinScale = false
    @State private var skinScaleOutputURL: URL?
    @State private var skinScalePatchURL: URL?
    @State private var skinScaleStatus = "Built-in Document.unity3d is ready for Hero Size batch conversion."
    @AppStorage("reinSSkinScaleEntries.v1") private var savedHeroSizeEntriesJSON = "[]"

    @AppStorage("reinLicenseExpiresAt") private var licenseExpiresAt = ""


    private let red = Color(red: 0.65, green: 0.43, blue: 1.0)
    private let panel = Color(red: 0.10, green: 0.095, blue: 0.13)

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var selectedSSkinScaleID: String? {
        let raw = skinIDSlot.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.range(of: #"^[0-9]{1,9}$"#, options: .regularExpression) != nil,
              let base = Int(raw), base > 0,
              [0, 1000, 2000].contains(skinIDOffset),
              base + skinIDOffset <= 999_999_999 else {
            return nil
        }
        return skinIDOffset == 0 ? raw : String(base + skinIDOffset)
    }

    private var savedSSkinScaleDocumentURL: URL {
        documents.appendingPathComponent(
            "Converted/SSkinScale/com.mobile.legends/Documents/dragon2017/assets/Document/ios/Document.unity3d"
        )
    }

    private var diagnosticsFile: URL {
        documents.appendingPathComponent("Converted", isDirectory: true)
            .appendingPathComponent("conversion_diagnostics.log")
    }

    private func appendConversionDiagnostic(_ message: String) {
        do {
            try FileManager.default.createDirectory(
                at: diagnosticsFile.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !FileManager.default.fileExists(atPath: diagnosticsFile.path) {
                FileManager.default.createFile(atPath: diagnosticsFile.path, contents: nil)
            }
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let line = Data("\(timestamp) SWIFT: \(message)\n".utf8)
            let handle = try FileHandle(forWritingTo: diagnosticsFile)
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
            try handle.synchronize()
            try handle.close()
            diagnosticsAvailable = true
        } catch {
            // Diagnostic logging must never block an import or conversion.
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                ZStack {
                    Color(red: 0.012, green: 0.015, blue: 0.022)
                    LinearGradient(
                        colors: [Color(red: 0.13, green: 0.055, blue: 0.25).opacity(0.62), .clear, Color.black.opacity(0.48)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [Color(red: 0.48, green: 0.22, blue: 0.92).opacity(0.22), .clear],
                        center: .topTrailing,
                        startRadius: 12,
                        endRadius: 420
                    )
                }
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 14) {
                            if selectedTab != "For You" && selectedTab != "More" {
                                REINJuanchoSectionHeader(
                                    title: selectedTab,
                                    subtitle: selectedSectionSubtitle,
                                    symbol: selectedSectionSymbol
                                )
                            }
                            activeTabContent
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 20)
                    }
                    REINJuanchoBottomNavigation(selected: selectedTab) { nextTab in
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTab = nextTab
                            selectedMoreTool = nil
                        }
                    }
                }

                // The converter's work runs on PythonConverter.shared's dedicated
                // worker thread. Keep a route-independent progress shortcut visible
                // whenever the user backs out of the Converter tool.
                if isConverting && (selectedTab != "More" || selectedMoreTool != "Converter") {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        conversionProgressShortcut
                            .padding(.horizontal, 14)
                            .padding(.bottom, 76)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
                }
            }
            .navigationBarHidden(true)
            .onChange(of: errorMessage) { value in
                if value != nil { REINSoundEffects.shared.play(.error) }
            }
            .onReceive(NotificationCenter.default.publisher(
                for: .reinBackgroundConversionRecovered
            )) { notification in
                isConverting = false
                conversionStartedAt = nil
                REINConversionBackgroundWindow.shared.end()
                diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)

                let values = notification.userInfo ?? [:]
                if values["success"] as? Bool == true {
                    let shouldKeepZIP = values["createZIP"] as? Bool ?? true
                    if shouldKeepZIP, let path = values["zipPath"] as? String {
                        let recoveredZIP = URL(fileURLWithPath: path)
                        outputURL = recoveredZIP
                        convertedRootURL = recoveredZIP.deletingPathExtension()
                        loadConversionSummary(from: recoveredZIP.deletingLastPathComponent())
                    } else {
                        outputURL = nil
                        convertedRootURL = nil
                    }
                    let paths = values["patchPaths"] as? [String] ?? []
                    let recoveredPatches = paths.map { URL(fileURLWithPath: $0) }
                    patchOutputURL = recoveredPatches.first(where: {
                        $0.pathExtension.caseInsensitiveCompare("3105") == .orderedSame
                    })

                    status = "Recovered conversion complete. Saved outputs are ready."
                } else {
                    status = "Automatic recovery failed."
                    errorMessage = values["error"] as? String ?? "The saved conversion could not be recovered."
                }
                if savedQueueIsRunning {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        startNextQueuedConversion()
                    }
                }
            }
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
            .sheet(isPresented: $showDocumentImporter) {
                AssetDocumentPicker { importDocumentForSkinScale($0) }
            }
            .sheet(isPresented: $showShareSheet) {
                ActivityView(activityItems:
                    (outputURL.map { [$0 as Any] } ?? [])
                    + (patchOutputURL.map { [$0 as Any] } ?? [])
                )
            }
            .sheet(isPresented: $showExportShareSheet) {
                ActivityView(activityItems: exportShareURLs.map { $0 as Any })
            }
            .sheet(isPresented: $showDiagnostics) {
                ActivityView(activityItems: [diagnosticsFile])
            }
            .sheet(isPresented: $showQueueImporter) {
                QueueZIPDocumentPicker { selected in
                    importQueueZIPs(selected)
                }
            }
            .sheet(isPresented: $showConversionHistory) {
                REINConversionHistoryView(onRetry: { entry in
                    retryHistoryConversion(entry)
                })
            }
            .sheet(isPresented: $showBatchPatchImporter) {
                BatchZIPDocumentPicker { selected in
                    importBatchPatchZIPs(selected)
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
                REINCompletionNotifier.requestAuthorizationIfNeeded()
                restoreConversionQueue()
                prepareBundledDocumentIfNeeded()
                PythonConverter.shared.warmUp()
                if let pendingJob = REINBackgroundConversionStore.load() {
                    REINBackgroundConversionScheduler.shared.schedule()
                    if !PythonConverter.shared.isConversionActive {
                        isConverting = true
                        conversionStartedAt = Date()
                        progressValue = 0
                        progressMessage = "Recovering interrupted conversion..."
                        status = "Recovering the saved conversion job from its original ZIP..."
                        REINConversionBackgroundWindow.shared.begin()
                        if #available(iOS 16.1, *) {
                            Task { @MainActor in
                                await REINLiveActivityController.start(
                                    inputName: URL(fileURLWithPath: pendingJob.inputPath).lastPathComponent,
                                    progress: 0,
                                    phase: "Recovering interrupted conversion"
                                )
                            }
                        }

                        let didStartRecovery = REINBackgroundConversionScheduler.shared.resumePendingJobIfNeeded(
                            progress: { value, message in
                                progressValue = value
                                progressMessage = message
                                status = message
                                let elapsed = max(0, Int(Date().timeIntervalSince(conversionStartedAt ?? Date())))
                                if #available(iOS 16.1, *) {
                                    Task { @MainActor in
                                        await REINLiveActivityController.update(
                                            progress: value,
                                            phase: message,
                                            elapsedSeconds: elapsed
                                        )
                                    }
                                }
                            }
                        ) { result in
                            let elapsed = max(
                                1,
                                Int(Date().timeIntervalSince(conversionStartedAt ?? Date()).rounded(.up))
                            )
                            lastConversionSeconds = elapsed
                            conversionStartedAt = nil
                            REINConversionBackgroundWindow.shared.end()
                            isConverting = false
                            diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)

                            switch result {
                            case .success(let recovered):
                                outputURL = pendingJob.createZIP ? recovered.0 : nil
                                patchOutputURL = recovered.1.first(where: {
                                    $0.pathExtension.caseInsensitiveCompare("3105") == .orderedSame
                                })

                                status = "Recovered conversion complete. Saved outputs are ready."
                            case .failure(let error):
                                status = "Automatic recovery failed."
                                errorMessage = error.localizedDescription
                            }
                        }

                        if !didStartRecovery {
                            if PythonConverter.shared.isConversionActive {
                                status = "The saved conversion is already running in the background."
                            } else {
                                isConverting = false
                                conversionStartedAt = nil
                                REINConversionBackgroundWindow.shared.end()
                            }
                        }
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private let appTabs = ["Converter", "Skin Browser", "Custom Skins", "Skin Lab", "Batch Patch", "Tools"]

    private var selectedSectionSubtitle: String {
        switch selectedTab {
        case "Heroes": return "Browse the hero index and open each hero's available skin packages."
        case "Upgrades": return "Choose a target skin and a compatible replacement package."
        case "Effects": return "Browse downloadable recalls, emotes and battle effects."
        case "Fields": return "Browse available battle maps and downloadable variants."
        case "NutCracker": return "Browse NutCracker original skins and verified replacement ZIP downloads."
        default: return "REIN tools and asset management workspace."
        }
    }

    private var selectedSectionSymbol: String {
        switch selectedTab {
        case "Heroes": return "person.3.fill"
        case "Upgrades": return "arrow.up.right"
        case "Effects": return "wand.and.stars"
        case "Fields": return "map.fill"
        case "NutCracker": return "square.grid.3x3.fill"
        default: return "square.grid.2x2.fill"
        }
    }

    private var licenseCountdownCard: some View {
        Group {
            if let expiry = parseLicenseExpiry(licenseExpiresAt) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = max(0, Int(expiry.timeIntervalSince(context.date)))
                    let days = remaining / 86_400
                    let hours = (remaining % 86_400) / 3_600
                    let minutes = (remaining % 3_600) / 60
                    let seconds = remaining % 60
                    HStack(spacing: 12) {
                        Image(systemName: remaining == 0 ? "exclamationmark.shield.fill" : "timer")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundColor(remaining == 0 ? .red : red)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(remaining == 0 ? "LICENSE EXPIRED" : "LICENSE TIME REMAINING")
                                .font(.system(size: 9, weight: .black))
                                .tracking(1.1)
                                .foregroundColor(.gray)
                            Text(String(format: "%dD  %02dH  %02dM  %02dS", days, hours, minutes, seconds))
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundColor(remaining == 0 ? .red : .white)
                                .monospacedDigit()
                        }
                        Spacer(minLength: 4)
                        Text(expiry.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(12)
                    .background(panel.opacity(0.95))
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(red.opacity(0.3), lineWidth: 1))
                }
            }
        }
    }

    private func parseLicenseExpiry(_ value: String) -> Date? {
        guard !value.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) { return date }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: value)
    }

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
        case "For You":
            REINJuanchoForYouView { tool in
                withAnimation(.easeInOut(duration: 0.18)) {
                    selectedTab = "More"
                    selectedMoreTool = tool
                }
            }
        case "Upgrades":
            REINUpgradeSkinsView { baseZIP, donorZIP, baseName, donorName in
                upgradeBaseZIP = baseZIP
                upgradeDonorZIP = donorZIP
                upgradeSelectionDescription = "\(baseName) → \(donorName)"
                withAnimation(.easeInOut(duration: 0.18)) {
                    selectedTab = "More"
                    selectedMoreTool = "Skin Replacement"
                }
            }
        case "Heroes":
            REINHeroBrowserView { sourceURL, title, sourceSkinID, scriptOffset in
                startSelectedSkinConversion(
                    sourceURL,
                    title: title,
                    sourceSkinID: sourceSkinID,
                    scriptOffset: scriptOffset
                )
            }
        case "NutCracker":
            REINNutcrackerSkinsView()
                .frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)
        case "Effects":
            REINNIXCustomizationView(effectsOnly: true)
        case "Fields":
            VStack(alignment: .leading, spacing: 12) {
                Text("Battle Fields")
                    .font(.system(size: 24, weight: .black))
                    .foregroundColor(red)
                Text("Map previews and available ZIP variants.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
                REINSkinDownloadsView(
                    onDownloaded: { url, title in
                        inputURL = url
                        startGenericAssetConversion(url, title: title)
                    },
                    initialCategory: "Maps",
                    downloadOnly: false,
                    categoryChoices: ["All", "Maps"],
                    allowedCategories: ["Maps"]
                )
            }
        case "More":
            moreSection
        default:
            moreSection
        }
    }

    private func moreToolSubtitle(_ tool: String) -> String {
        let subtitles: [String: String] = [
            "Converter": "Android ZIP and Unity bundle conversion workspace.",
            "Skin Browser": "Browse, preview and download skin ZIP packages.",
            "Ryuza Official": "Verified public catalog and ZIP download handoff.",
            "NIX Vault": "Bundled skin and asset index with source metadata.",
            "File Injection": "Asset inspection, backup and restore tools.",
            "Skin Replacement": "Import a donor skin and replace a selected target slot.",
            "Custom Skins": "Manage downloaded and user-provided skin packages.",
            "Skin Lab": "Inspect source slots and prepare skin conversions.",
            "AetherFX": "Browse and inspect AetherFX package metadata.",
            "Batch Patch": "Create 3105 and 5013 patch outputs.",
            "Tools": "Diagnostics, settings and advanced options.",
            "Sacred Statues": "Browse verified Mobile Legends Sacred Statue previews and collection artwork."
        ]
        return subtitles[tool] ?? "REIN asset management workspace."
    }

    private func moreToolSymbol(_ tool: String) -> String {
        let symbols: [String: String] = [
            "Converter": "arrow.left.arrow.right",
            "Skin Browser": "person.crop.rectangle.stack",
            "Ryuza Official": "shield.lefthalf.filled",
            "NIX Vault": "shippingbox.fill",
            "File Injection": "folder.badge.plus",
            "Skin Replacement": "arrow.triangle.2.circlepath",
            "Custom Skins": "person.crop.square",
            "Skin Lab": "slider.horizontal.3",
            "AetherFX": "sparkles",
            "Batch Patch": "square.stack.3d.up",
            "Sacred Statues": "crown.fill"
        ]
        return symbols[tool] ?? "wrench.and.screwdriver"
    }

    /// Persistent mini-controller shown after backing out of the Converter page.
    /// Tapping it returns to the converter without cancelling or restarting the job.
    private var conversionProgressShortcut: some View {
        Button {
            REINSoundEffects.shared.play(.tap)
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = "More"
                selectedMoreTool = "Converter"
            }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(red)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("CONVERSION RUNNING")
                            .font(.system(size: 11, weight: .black))
                            .tracking(0.8)
                            .foregroundColor(.white)
                        Text(progressMessage)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.68))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Text("\(Int(min(max(progressValue, 0), 100)))%")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .foregroundColor(red)
                        .monospacedDigit()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white.opacity(0.55))
                }

                ProgressView(value: min(max(progressValue, 0), 100), total: 100)
                    .tint(red)

                HStack(spacing: 6) {
                    Text("TAP TO OPEN CONVERTER")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(0.7)
                        .foregroundColor(.white.opacity(0.52))

                    Spacer()

                    if let conversionStartedAt {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                        Text(conversionStartedAt, style: .timer)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.78))
                            .monospacedDigit()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(panel.opacity(0.97))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(red.opacity(0.52), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 14, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Conversion running, \(Int(min(max(progressValue, 0), 100))) percent")
        .accessibilityHint("Opens the Converter screen without stopping the current conversion.")
    }

    @ViewBuilder
    private var moreSection: some View {
        if let tool = selectedMoreTool {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button {
                        REINSoundEffects.shared.play(.tap)
                        selectedMoreTool = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(red)
                            .frame(width: 38, height: 38)
                            .background(panel)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    REINJuanchoSectionHeader(
                        title: tool,
                        subtitle: moreToolSubtitle(tool),
                        symbol: moreToolSymbol(tool)
                    )
                }
                licenseCountdownCard
                moreToolContent(tool)
            }
        } else {
            VStack(spacing: 16) {
                licenseCountdownCard
                REINJuanchoMoreMenuView { tool in
                    selectedMoreTool = tool
                }

            }
        }
    }

    @ViewBuilder
    private func moreToolContent(_ tool: String) -> some View {
        switch tool {
        case "Skin Browser":
            VStack(alignment: .leading, spacing: 12) {
                Text("Skin Browser")
                    .font(.system(size: 24, weight: .black))
                    .foregroundColor(red)
                Text("Pumili at i-download ang skin ZIP. Naka-save lang ito sa Documents/REINDownloads; walang automatic import o conversion.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
                Button {
                    selectedMoreTool = "Ryuza Official"
                } label: {
                    Label("RYUZA OFFICIAL • IN-APP SFILE DOWNLOAD", systemImage: "shield.lefthalf.filled")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(red.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 7) {
                    Text("SCRIPT OFFSET")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .tracking(0.8)
                        .foregroundColor(red)
                    Picker("Script Offset", selection: $skinBrowserScriptOffset) {
                        Text("+1000").tag(1000)
                        Text("+2000").tag(2000)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .tint(red)
                    Text("Cards show the verified source slot and matching script iSkinID. Unknown IDs stay unverified.")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.white.opacity(0.58))
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                REINSkinDownloadsView(
                    onDownloaded: { _, _ in },
                    onDownloadedWithSkinID: { _, _, _ in },
                    initialCategory: "All",
                    downloadOnly: true,
                    categoryChoices: ["All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Most Popular", "Unreleased", "Radiant Kits", "Vulcan Skins"],
                    allowedCategories: ["Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Most Popular", "Unreleased", "Radiant Kits", "Vulcan Skins"],
                    scriptOffset: skinBrowserScriptOffset
                )
            }
        case "Ryuza Official":
            VStack(alignment: .leading, spacing: 10) {
                Button("BACK TO SKIN BROWSER") {
                    selectedMoreTool = "Skin Browser"
                }
                .font(.system(size: 10, weight: .black))
                .foregroundColor(red)
                REINRyuzaOfficialCatalogView { _, _ in }
            }
        case "NIX Vault":
            REINNIXVaultView()
        case "Skin Replacement":
            REINSkinLabPackageReplacementView(
                baseZIP: upgradeBaseZIP,
                replacementZIP: upgradeDonorZIP,
                presetDescription: upgradeSelectionDescription
            )
        case "File Injection":
            REINAssetInjectionView()
        case "Converter":
            VStack(spacing: 18) {
                if convertedRootURL != nil {
                    conversionCompletePanel
                } else {
                    converterPanel
                    statusPanel
                    if outputURL != nil || patchOutputURL != nil {
                        outputPanel(outputURL)
                    }
                }
                if diagnosticsAvailable { diagnosticsButton }
            }
        case "Custom Skins":
            REINCustomSkinsView()
        case "Skin Lab":
            REINSkinLabView(
                onConvertSkin: { replacementURL, title, sourceSkinID, scriptOffset, selectedSkinName in
                    appendConversionDiagnostic("SKIN-TO-SKIN selected slot name=\(selectedSkinName); base Skin ID Slot=\(sourceSkinID); scriptOffset=+\(scriptOffset)")
                    startSelectedSkinConversion(
                        replacementURL,
                        title: title,
                        sourceSkinID: sourceSkinID,
                        scriptOffset: scriptOffset
                    )
                },
                onConvertAsset: { assetURL, title in
                    startGenericAssetConversion(assetURL, title: title)
                }
            )
        case "AetherFX":
            REINAetherFXView()
        case "Sacred Statues":
            REINSacredStatuesView()
        case "Batch Patch":
            batchPatchPanel
        default:
            VStack(spacing: 18) {
                optionsPanel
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

            Text("ANDROID ASSETS  →  iOS  •  OBSIDIAN VIOLET")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray)
            Button {
                showConversionHistory = true
            } label: {
                Label("CONVERSION HISTORY", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(red)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(panel)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(red.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }

    private var converterPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                sectionTitle("CONVERTER", icon: "square.3.layers.3d")
                Spacer()
                Button {
                    showConversionHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(red)
                        .frame(width: 34, height: 34)
                        .background(red.opacity(0.15))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open conversion history")
            }

            Button {
                showImporter = true
            } label: {
                HStack(spacing: 13) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 25))
                        .foregroundColor(red)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(inputURL?.lastPathComponent ?? "IMPORT ZIP / ASSET")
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
                .background(.ultraThinMaterial)
                .background(Color(red: 0.10, green: 0.095, blue: 0.13).opacity(0.90))
                .overlay(
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(LinearGradient(colors: [red.opacity(0.36), Color.white.opacity(0.14), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(isConverting)

            if skinPackageImportReady {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SKIN BROWSER IMPORT READY")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.green)
                    Text("SKIN ID SLOT: \(skinIDSlot)  •  SCRIPT ID: \(selectedSSkinScaleID ?? "UNVERIFIED")")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    Text("Package is staged. The Unity converter starts only after you press START SKIN CONVERSION.")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.72))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.green.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .stroke(Color.green.opacity(0.24), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            VStack(alignment: .leading, spacing: 10) {
                REINSkinScaleManagerView()

                sectionTitle("EXPORT OPTIONS", icon: "square.and.arrow.up")
                Text("After conversion, choose an iOS assets ZIP, a 3105 workspace, a ready-to-import .3105 patch, or both.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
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

                    Text(isConverting ? "CONVERTING..." : (skinPackageImportReady ? "START SKIN CONVERSION" : "START CONVERSION"))
                        .font(.system(size: 14, weight: .black))
                        .tracking(1.5)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.38, green: 0.20, blue: 0.72), red],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(inputURL == nil || isConverting || isPreflightingZIP)
            .opacity(inputURL == nil ? 0.45 : 1)

            if isConverting {
                Button(action: requestConversionCancellation) {
                    Label(
                        isCancellationRequested
                            ? "CANCELLATION REQUESTED"
                            : (isPreflightingZIP ? "CANCEL PREPARATION" : "CANCEL CONVERSION"),
                        systemImage: "xmark.circle.fill"
                    )
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.red.opacity(0.82))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
                .disabled(isCancellationRequested)
            }

            if !zipPreflightSummary.isEmpty {
                Text(zipPreflightSummary)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(zipPreflightSummary.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            conversionQueuePanel
        }
        .padding(18)
        .background(.ultraThinMaterial)
        .background(LinearGradient(colors: [panel.opacity(0.82), Color(red: 0.15, green: 0.075, blue: 0.25).opacity(0.86)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }
    private func retryHistoryConversion(_ entry: REINConversionHistoryEntry) {
        guard entry.wasSkinFlow != true,
              let sourcePath = entry.sourcePath,
              FileManager.default.fileExists(atPath: sourcePath) else {
            errorMessage = "The original input file is no longer available for retry."
            return
        }

        let sourceURL = URL(fileURLWithPath: sourcePath)
        showConversionHistory = false
        inputURL = sourceURL
        skinArchiveURL = nil
        skinPackageImportReady = false
        detectedSkinID = nil
        detectedHeroID = nil
        isDetectingSkinID = false
        createZIPOutput = entry.zipOutput ?? true
        selectedTab = "More"
        selectedMoreTool = "Converter"
        queueStatus = "Retrying \(sourceURL.lastPathComponent)…"

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            convert(
                sourceURL: sourceURL,
                createZip: true,
                makePatch: false,
                make5013Patch: false,
                deferZIPExport: true
            )
        }
    }

    private var conversionQueuePanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                sectionTitle("CONVERSION QUEUE", icon: "list.number")
                Spacer()
                Text("\(queueURLs.count) WAITING")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(red)
            }

            Text("Add multiple ZIPs, validate them before conversion, then process them one at a time.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))

            HStack(spacing: 8) {
                Button {
                    showQueueImporter = true
                } label: {
                    Label(isImportingQueue ? "CHECKING..." : "ADD ZIPs", systemImage: "plus")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(red.opacity(0.24))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .disabled(isImportingQueue || isConverting || isPreflightingZIP)
                .buttonStyle(.plain)

                Button {
                    startQueuedConversions()
                } label: {
                    Label(savedQueueIsRunning ? "QUEUE RUNNING" : "START QUEUE", systemImage: "play.fill")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color(red: 0.38, green: 0.20, blue: 0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .disabled(queueURLs.isEmpty || savedQueueIsRunning || isConverting || isPreflightingZIP || isImportingQueue)
                .buttonStyle(.plain)

                Button {
                    queueURLs.removeAll()
                    savedQueueIsRunning = false
                    queueStatus = "Queue cleared."
                    persistConversionQueue()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.orange)
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .disabled(queueURLs.isEmpty || isConverting || isImportingQueue)
                .buttonStyle(.plain)
            }

            if isImportingQueue || isPreflightingZIP {
                HStack(spacing: 8) {
                    ProgressView().tint(red)
                    Text(isPreflightingZIP ? "Checking ZIP structure…" : "Importing and validating ZIP files…")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                }
            }

            if !queueURLs.isEmpty {
                VStack(spacing: 6) {
                    ForEach(Array(queueURLs.prefix(5).enumerated()), id: \.offset) { indexedURL in
                        HStack(spacing: 8) {
                            Text("\(indexedURL.offset + 1)")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundColor(red)
                                .frame(width: 18)
                            Text(indexedURL.element.lastPathComponent)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white.opacity(0.85))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Button {
                                queueURLs.removeAll { $0 == indexedURL.element }
                                persistConversionQueue()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.white.opacity(0.48))
                            }
                            .disabled(isConverting || savedQueueIsRunning)
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .background(Color.black.opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    if queueURLs.count > 5 {
                        Text("+ \(queueURLs.count - 5) more ZIP file(s)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.gray)
                    }
                }
            }

            Text(queueStatus)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(queueStatus.localizedCaseInsensitiveContains("failed") ? .orange : .white.opacity(0.62))
        }
        .padding(14)
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(red.opacity(0.24), lineWidth: 1))
    }

    private func persistConversionQueue() {
        let paths = queueURLs.map(\.path)
        if let data = try? JSONEncoder().encode(paths),
           let encoded = String(data: data, encoding: .utf8) {
            savedQueuePathsJSON = encoded
        } else {
            savedQueuePathsJSON = "[]"
        }
    }

    private func restoreConversionQueue() {
        let paths = (try? JSONDecoder().decode(
            [String].self,
            from: Data(savedQueuePathsJSON.utf8)
        )) ?? []
        queueURLs = paths
            .map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        persistConversionQueue()

        if savedQueueIsRunning && REINBackgroundConversionStore.load() == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                startNextQueuedConversion()
            }
        }
    }

    private func importQueueZIPs(_ selected: [URL]) {
        guard !selected.isEmpty else { return }
        isImportingQueue = true
        queueStatus = "Copying and validating selected ZIP files…"

        let destinationRoot = documents.appendingPathComponent("ImportedQueue", isDirectory: true)
        DispatchQueue.global(qos: .userInitiated).async {
            var imported: [URL] = []
            var failures: [String] = []

            do {
                try FileManager.default.createDirectory(
                    at: destinationRoot,
                    withIntermediateDirectories: true
                )
                for source in selected {
                    guard source.pathExtension.lowercased() == "zip" else {
                        failures.append("\(source.lastPathComponent): not a ZIP")
                        continue
                    }

                    let hasAccess = source.startAccessingSecurityScopedResource()
                    let destinationFolder = destinationRoot.appendingPathComponent(
                        UUID().uuidString,
                        isDirectory: true
                    )
                    do {
                        try FileManager.default.createDirectory(
                            at: destinationFolder,
                            withIntermediateDirectories: true
                        )
                        let destination = destinationFolder.appendingPathComponent(source.lastPathComponent)
                        try FileManager.default.copyItem(at: source, to: destination)
                        let report = try REINSkinZIPPreflight.inspect(at: destination)
                        imported.append(destination)
                        if hasAccess { source.stopAccessingSecurityScopedResource() }
                        _ = report
                    } catch {
                        if hasAccess { source.stopAccessingSecurityScopedResource() }
                        failures.append("\(source.lastPathComponent): \(error.localizedDescription)")
                    }
                }
            } catch {
                failures.append(error.localizedDescription)
            }

            DispatchQueue.main.async {
                queueURLs.append(contentsOf: imported)
                persistConversionQueue()
                isImportingQueue = false
                if failures.isEmpty {
                    queueStatus = "\(imported.count) ZIP file(s) checked and added to queue."
                } else {
                    queueStatus = "\(imported.count) added • \(failures.count) skipped: \(failures.prefix(2).joined(separator: "; "))"
                }
                zipPreflightSummary = imported.isEmpty
                    ? zipPreflightSummary
                    : "\(imported.count) queued ZIP(s) passed integrity and path checks."
                for url in imported {
                    preflightedZIPPaths.insert(url.path)
                }
            }
        }
    }

    private func startQueuedConversions() {
        guard !queueURLs.isEmpty, !isConverting, !isPreflightingZIP else { return }
        savedQueueIsRunning = true
        queueStatus = "Queue started. Conversion runs sequentially."
        startNextQueuedConversion()
    }

    private func startNextQueuedConversion() {
        guard savedQueueIsRunning, !isConverting, !isPreflightingZIP else { return }
        guard !queueURLs.isEmpty else {
            savedQueueIsRunning = false
            queueStatus = "Queue complete. All queued ZIPs have been processed."
            persistConversionQueue()
            return
        }

        let next = queueURLs.removeFirst()
        persistConversionQueue()
        guard FileManager.default.fileExists(atPath: next.path) else {
            queueStatus = "Queue item missing: \(next.lastPathComponent). Skipped."
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                startNextQueuedConversion()
            }
            return
        }

        inputURL = next
        skinArchiveURL = nil
        skinPackageImportReady = false
        detectedSkinID = nil
        detectedHeroID = nil
        isDetectingSkinID = false
        selectedTab = "More"
        selectedMoreTool = "Converter"
        createZIPOutput = true
        queueStatus = "Converting \(next.lastPathComponent)…"
        convert(
            sourceURL: next,
            createZip: true,
            makePatch: false,
            make5013Patch: false
        )
    }

    private var documentSkinScalePanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {} label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                        .frame(width: 34, height: 34)
                }
                .hidden()
                VStack(alignment: .leading, spacing: 3) {
                    Text("SSkinScale Manager")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundColor(.white)
                    Text(documentURL?.lastPathComponent ?? "Default Document.unity3d")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.68))
                        .lineLimit(1)
                }
                Spacer()
                Text("SSkinScale")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(red)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 15)
            .background(panel)
            .cornerRadius(12)

            HStack {
                VStack(spacing: 5) {
                    Text("Target")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))
                    Text("100%")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 5) {
                    Text("Preview")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))
                    Text("\(Int(skinScalePercent))%")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
            }
            HStack(alignment: .bottom, spacing: 18) {
                previewFigure(title: "Target", percent: 1.0)
                previewFigure(title: "Scaled preview", percent: CGFloat(skinScalePercent / 100.0))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)

            VStack(alignment: .leading, spacing: 8) {
                Text("SKIN ID SLOT")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(red)
                TextField("Enter Skin ID Slot (example: 098)", text: $skinIDSlot)
                    .keyboardType(.numberPad)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(13)
                    .background(Color.black.opacity(0.30))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onChange(of: skinIDSlot) { value in
                        let filtered = String(value.filter { "0123456789".contains($0) }.prefix(9))
                        if filtered != value { skinIDSlot = filtered }
                    }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("SCRIPT OFFSET")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(red)
                Picker("Script Offset", selection: $skinIDOffset) {
                    Text("No offset").tag(0)
                    Text("+1000 Script Offset").tag(1000)
                    Text("+2000 Script Offset").tag(2000)
                }
                .pickerStyle(.menu)
                .tint(red)
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
            .cornerRadius(10)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("BASE SLOT ID")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.gray)
                    Text(skinIDSlot.isEmpty ? "—" : skinIDSlot)
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("SCRIPT OFFSET")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.gray)
                    Text(skinIDOffset == 0 ? "No offset" : "+\(skinIDOffset)")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
            .cornerRadius(10)

            VStack(alignment: .leading, spacing: 4) {
                Text("SSKINSCALE iSkinID")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(red)
                Text(selectedSSkinScaleID ?? "—")
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundColor(selectedSSkinScaleID == nil ? .orange : .green)
                Text(detectedHeroID.map { "HERO ID: \($0)" } ?? "HERO ID: — (NOT VERIFIED)")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(detectedHeroID == nil ? .gray : .green)
                Text("SOURCE SKIN ID SLOT: \(skinIDSlot.isEmpty ? "—" : skinIDSlot)  •  SCRIPT iSkinID: \(selectedSSkinScaleID ?? "—")")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(selectedSSkinScaleID == nil ? .orange : .green)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.black.opacity(0.28))
            .cornerRadius(10)

            Text(detectedSkinID == nil ? "Enter the numeric Skin ID Slot manually. SSkinScale uses this field plus the selected script offset; hero IDs and catalogue IDs are not used." : "Detected package Skin ID: \(detectedSkinID!). Check it against the Skin ID Slot above. SSkinScale uses only that slot plus the selected offset.")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.68))

            VStack(spacing: 9) {
                Slider(value: $skinScalePercent, in: 10...500, step: 1)
                    .tint(red)
                    .disabled(isApplyingSkinScale)
                HStack {
                    Text("SCALE RANGE · 10–500%")
                        .foregroundColor(.white.opacity(0.58))
                    Spacer()
                    Text("TARGET · \(Int(skinScalePercent))%")
                        .foregroundColor(red)
                }
                .font(.system(size: 12, weight: .medium))
            }

            Button {
                showDocumentImporter = true
            } label: {
                Label(documentURL == nil ? "Built-in Document.unity3d (loading)" : "Replace base Document.unity3d (optional)", systemImage: "doc.badge.plus")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isApplyingSkinScale || isDetectingSkinID)

            HStack(spacing: 8) {
                Image(systemName: "checkmark.arrow.trianglehead.2.clockwise")
                    .foregroundColor(.green)
                Text(documentURL == nil
                     ? "The built-in Document.unity3d is being loaded and verified automatically."
                     : "Document.unity3d is ready. The manual Skin ID Slot and offset below will be written into BattleSystemConfig.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.72))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.white.opacity(0.06))
            .cornerRadius(10)

            Button(action: applyDocumentSkinScale) {
                HStack {
                    if isApplyingSkinScale { ProgressView().tint(.white) }
                    Text(isApplyingSkinScale ? "APPLYING & VERIFYING…" : "SAVE SSkinScale")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(red)
                .cornerRadius(15)
            }
            .buttonStyle(.plain)
            .disabled(documentURL == nil || selectedSSkinScaleID == nil || isApplyingSkinScale)
            .opacity(documentURL == nil || selectedSSkinScaleID == nil ? 0.5 : 1)

            Text(skinScaleStatus)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.65))

            if let skinScaleOutputURL {
                Text("Verified output: \(skinScaleOutputURL.lastPathComponent)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.green)
                Button { showShareSheet = true; outputURL = skinScaleOutputURL } label: {
                    Label("Share saved Document.unity3d", systemImage: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .bold))
                }
                .buttonStyle(.plain)
            }
            if let skinScalePatchURL {
                Text("3105 patch ready: \(skinScalePatchURL.lastPathComponent)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.green)
                Button { showShareSheet = true } label: {
                    Label("Share Document 3105 patch", systemImage: "shippingbox")
                        .font(.system(size: 11, weight: .black))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(panel)
        .cornerRadius(20)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func previewFigure(title: String, percent: CGFloat) -> some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.12))
                if let skinPreviewImageURL {
                    AsyncImage(url: skinPreviewImageURL) { phase in
                        if let image = phase.image {
                            image
                                .resizable()
                                .scaledToFit()
                                .frame(height: min(132, max(24, 112 * percent)))
                                .padding(.bottom, 7)
                        } else {
                            Image(systemName: "photo")
                                .resizable()
                                .scaledToFit()
                                .foregroundColor(.white.opacity(0.5))
                                .frame(height: 54)
                                .padding(.bottom, 24)
                        }
                    }
                } else {
                    Image(systemName: "figure.stand")
                        .resizable()
                        .scaledToFit()
                        .foregroundColor(.white.opacity(0.72))
                        .frame(height: min(112, max(28, 82 * percent)))
                        .padding(.bottom, 10)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 145)
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.65))
        }
    }

    private func importDocumentForSkinScale(_ selected: URL) {
        guard selected.pathExtension.lowercased() == "unity3d" else {
            errorMessage = "Pumili ng Document.unity3d file."
            return
        }
        do {
            let folder = documents.appendingPathComponent("Imported", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent("Document.unity3d")
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: selected, to: destination)
            let accumulated = documents.appendingPathComponent("Converted/SelectedSkinScale/Accumulated/Document.unity3d")
            try? FileManager.default.removeItem(at: accumulated)
            documentURL = destination
            skinScaleOutputURL = nil
            skinScaleStatus = "Document imported. The Skin ID Slot will be populated automatically from the selected package or verified archive scan."
        } catch {
            errorMessage = "Document import failed: \(error.localizedDescription)"
        }
    }

    private func applyDocumentSkinScale() {
        guard let sourceDocumentURL = documentURL,
              let mappedSkinID = selectedSSkinScaleID,
              let numericSkinID = Int(mappedSkinID) else {
            errorMessage = "Maglagay ng valid na positive Skin ID Slot at piliin ang script offset."
            return
        }

        isApplyingSkinScale = true
        skinScaleOutputURL = nil
        skinScalePatchURL = nil
        skinScaleStatus = "Updating BattleSystemConfig.xml for iSkinID \(mappedSkinID)…"

        let folder = documents.appendingPathComponent("Converted/SSkinScale", isDirectory: true)
        PythonConverter.shared.applySkinScale(
            document: sourceDocumentURL,
            outputDirectory: folder,
            skinID: numericSkinID,
            percent: Int(skinScalePercent)
        ) { result in
            isApplyingSkinScale = false
            switch result {
            case .success(let generatedDocument):
                let destination = savedSSkinScaleDocumentURL
                let parent = destination.deletingLastPathComponent()
                do {
                    try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
                    let temporary = parent.appendingPathComponent("Document.unity3d.rein-tmp")
                    try? FileManager.default.removeItem(at: temporary)
                    try FileManager.default.copyItem(at: generatedDocument, to: temporary)
                    if FileManager.default.fileExists(atPath: destination.path) {
                        _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
                    } else {
                        try FileManager.default.moveItem(at: temporary, to: destination)
                    }
                    documentURL = destination
                    savedSSkinScaleSkinID = mappedSkinID
                    savedSSkinScalePercent = Int(skinScalePercent)
                    savedSSkinScaleHeroID = detectedHeroID.map(String.init) ?? ""
                    skinScaleOutputURL = destination
                    outputURL = destination
                    skinScaleStatus = "VERIFIED & SAVED: Hero ID \(savedSSkinScaleHeroID.isEmpty ? "not present in source metadata" : savedSSkinScaleHeroID) • Skin ID Slot \(skinIDSlot) → Script iSkinID \(mappedSkinID) • Scale \(savedSSkinScalePercent)%. The next conversion of this selected skin will use this saved Document and percentage."
                    diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
                } catch {
                    try? FileManager.default.removeItem(at: parent.appendingPathComponent("Document.unity3d.rein-tmp"))
                    skinScaleStatus = "Could not save the verified Document to the game destination: \(error.localizedDescription)"
                    errorMessage = skinScaleStatus
                }
            case .failure(let error):
                skinScaleStatus = "SSkinScale save failed: \(error.localizedDescription)"
                errorMessage = error.localizedDescription
                diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
            }
        }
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

                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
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

                if let conversionStartedAt {
                    HStack(spacing: 6) {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 11))
                        Text("ELAPSED")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                        Text(conversionStartedAt, style: .timer)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                    }
                    .foregroundColor(.white.opacity(0.85))
                }
            } else if let lastConversionSeconds {
                Text("LAST CONVERSION: \(lastConversionSeconds)s")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.gray)
            }
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
    }

    private func outputPanel(_ url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("CONVERSION LOGS", icon: "checkmark.seal")

            if let url {
                Label(createZIPOutput ? "ZIP READY" : "ZIP FALLBACK — PATCH FAILED", systemImage: "checkmark.seal.fill")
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
            }



            if patchOutputURL != nil {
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
    }

    private var conversionCompletePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionTitle("CONVERSION COMPLETE", icon: "checkmark.seal.fill")
                Spacer()
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
            }
            Text("Choose what you want to export.")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Conversion result").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                    Text(conversionTotalFiles > 0 ? "\(conversionTotalFiles) FILES" : "SUMMARY UNAVAILABLE")
                        .font(.system(size: 11, weight: .black, design: .monospaced)).foregroundColor(red)
                }
                Spacer()
                Image(systemName: "doc.on.doc.fill").font(.system(size: 20)).foregroundColor(red)
            }
            .padding(13).background(Color.black.opacity(0.26)).clipShape(RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 10) {
                conversionCountCard(count: conversionMappedFiles, title: "Mapped", detail: "Verified", tint: .green)
                conversionCountCard(count: conversionUnsupportedFiles, title: "Unsupported", detail: "Skipped", tint: .orange)
            }
            Text("Unsupported companion files are preserved unchanged in the iOS assets ZIP.")
                .font(.system(size: 9, weight: .medium)).foregroundColor(.white.opacity(0.58))
            exportOption(title: "ZIP", detail: "Create and share an iOS assets ZIP from these converted files", icon: "archivebox") {
                shareConvertedZIP()
            }
            exportOption(title: ".3105 PATCH", detail: "Create a ready-to-import .3105 patch from the same converted files", icon: "shippingbox") {
                create3105PatchExport()
            }
            if isCreatingExport {
                HStack(spacing: 8) {
                    ProgressView().tint(red)
                    Text("Preparing export…").font(.system(size: 10, weight: .semibold)).foregroundColor(.white.opacity(0.75))
                }
            }
            if let exportStatusMessage {
                Text(exportStatusMessage).font(.system(size: 10, weight: .medium)).foregroundColor(.green).fixedSize(horizontal: false, vertical: true)
            }
            Button(action: resetForNewConvert) {
                Label("NEW CONVERT", systemImage: "arrow.clockwise")
                    .font(.system(size: 12, weight: .black)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(14)
                    .background(LinearGradient(colors: [red, Color(red: 0.35, green: 0.12, blue: 0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain).disabled(isCreatingExport)
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.08, green: 0.055, blue: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
    }

    private func conversionCountCard(count: Int, title: String, detail: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(count)").font(.system(size: 20, weight: .black, design: .rounded)).foregroundColor(tint).monospacedDigit()
            Text(title).font(.system(size: 11, weight: .bold)).foregroundColor(.white)
            Text(detail).font(.system(size: 9, weight: .medium)).foregroundColor(.white.opacity(0.58))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        .background(Color.black.opacity(0.22)).clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func exportOption(title: String, detail: String, icon: String, isDefault: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(red).frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(title).font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        if isDefault { Text("DEFAULT").font(.system(size: 8, weight: .black)).foregroundColor(red) }
                    }
                    Text(detail).font(.system(size: 10, weight: .medium)).foregroundColor(.white.opacity(0.62))
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundColor(.white.opacity(0.42))
            }
            .padding(13).background(Color.white.opacity(0.045))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.09), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain).disabled(isCreatingExport).opacity(isCreatingExport ? 0.55 : 1)
    }

    private func loadConversionSummary(from directory: URL) {
        let summaryURL = directory.appendingPathComponent("conversion_summary.json")
        guard let data = try? Data(contentsOf: summaryURL),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            conversionTotalFiles = 0
            conversionMappedFiles = 0
            conversionUnsupportedFiles = 0
            return
        }
        conversionTotalFiles = object["totalFiles"] as? Int ?? 0
        conversionMappedFiles = object["mappedFiles"] as? Int ?? 0
        conversionUnsupportedFiles = object["unsupportedFiles"] as? Int ?? 0
    }

    private func shareExportFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        exportShareURLs = urls
        showExportShareSheet = true
    }

    private func shareConvertedZIP() {
        guard let root = convertedRootURL,
              FileManager.default.fileExists(atPath: root.path) else {
            exportStatusMessage = "The converted workspace is missing. Run the conversion again."
            return
        }
        if let outputURL, FileManager.default.fileExists(atPath: outputURL.path) {
            shareExportFiles([outputURL])
            return
        }

        let zipURL = root.deletingLastPathComponent()
            .appendingPathComponent(root.lastPathComponent + ".zip")
        isCreatingExport = true
        exportStatusMessage = "Creating ZIP from the converted files. Unity conversion will not run again."
        PythonConverter.shared.createZIP(from: root, outputURL: zipURL) { result in
            isCreatingExport = false
            switch result {
            case .success(let createdURL):
                outputURL = createdURL
                exportStatusMessage = "ZIP created and CRC-verified from the existing converted workspace."
                shareExportFiles([createdURL])
            case .failure(let error):
                exportStatusMessage = "Could not create the ZIP: \(error.localizedDescription)"
            }
        }
    }

    private func export3105Workspace() {
        guard let root = convertedRootURL, FileManager.default.fileExists(atPath: root.path) else {
            exportStatusMessage = "The converted workspace is missing. Run the conversion again."
            return
        }
        isCreatingExport = true
        exportStatusMessage = nil
        let exportDirectory = documents.appendingPathComponent("Exports", isDirectory: true)
        let workspaceName = root.lastPathComponent.replacingOccurrences(of: "/", with: "_")
        let workspaceURL = exportDirectory.appendingPathComponent("\(workspaceName)-3105-workspace", isDirectory: true)
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
                if FileManager.default.fileExists(atPath: workspaceURL.path) { try FileManager.default.removeItem(at: workspaceURL) }
                try FileManager.default.copyItem(at: root, to: workspaceURL)
                DispatchQueue.main.async {
                    isCreatingExport = false
                    exportStatusMessage = "3105 workspace created and ready to save or share."
                    shareExportFiles([workspaceURL])
                }
            } catch {
                DispatchQueue.main.async {
                    isCreatingExport = false
                    exportStatusMessage = "Could not create the 3105 workspace: \(error.localizedDescription)"
                }
            }
        }
    }

    private func create3105PatchExport() {
        guard let root = convertedRootURL,
              FileManager.default.fileExists(atPath: root.path) else {
            exportStatusMessage = "The converted assets are missing. Run the conversion again."
            return
        }
        isCreatingExport = true
        exportStatusMessage = "Creating and verifying the .3105 patch from converted files…"
        let patchName = root.lastPathComponent
        let safeName = patchName.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "\\", with: "_")
        let patchDirectory = documents.appendingPathComponent("Patches", isDirectory: true)
        let patchURL = patchDirectory.appendingPathComponent(safeName + ".3105")
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let files = try replacementAssets(in: root)
                try FileManager.default.createDirectory(at: patchDirectory, withIntermediateDirectories: true)
                try REIN3105PatchWriter.create(
                    name: patchName, bundleID: "com.mobile.legends", targetFolder: "",
                    files: files, outputURL: patchURL, sourceRoot: root
                )
                let report = files.map { $0.path.replacingOccurrences(of: root.path + "/", with: "") }
                DispatchQueue.main.async {
                    patchOutputURL = patchURL
                    replacementReport = report
                    isCreatingExport = false
                    exportStatusMessage = "Verified .3105 patch created with \(report.count) replacement file(s)."
                    shareExportFiles([patchURL])
                }
            } catch {
                DispatchQueue.main.async {
                    isCreatingExport = false
                    exportStatusMessage = "Could not create the .3105 patch: \(error.localizedDescription)"
                }
            }
        }
    }

    private func resetForNewConvert() {
        inputURL = nil
        outputURL = nil
        patchOutputURL = nil
        convertedRootURL = nil
        conversionTotalFiles = 0
        conversionMappedFiles = 0
        conversionUnsupportedFiles = 0
        exportShareURLs = []
        exportStatusMessage = nil
        replacementReport = []
        createZIPOutput = true
        skinPackageImportReady = false
        skinArchiveURL = nil
        detectedSkinID = nil
        detectedHeroID = nil
        isDetectingSkinID = false
        errorMessage = nil
        status = "Select an Android Unity bundle or ZIP archive."
        progressValue = 0
        progressMessage = "Waiting..."
        zipPreflightSummary = ""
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
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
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

                    let importFolder = destinationDirectory.appendingPathComponent(
                        UUID().uuidString,
                        isDirectory: true
                    )
                    try FileManager.default.createDirectory(
                        at: importFolder,
                        withIntermediateDirectories: true
                    )
                    let destination = importFolder.appendingPathComponent(
                        selected.lastPathComponent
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
                REINSoundEffects.shared.play(.imported)
            }
        }
    }

    /// Enumerate replacement bundles without relying on NSArray.allObjects bridging
    /// to cast successfully to [URL] on every supported iOS runtime.
    private func replacementAssets(in root: URL) throws -> [URL] {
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
            let isUnityBundle = item.pathExtension.caseInsensitiveCompare("unity3d") == .orderedSame
            let components = item.standardizedFileURL.path
                .replacingOccurrences(of: root.standardizedFileURL.path + "/", with: "")
                .split(separator: "/")
                .map(String.init)

            // Android and iOS exports can coexist in the converted workspace.
            // The patch writers canonicalize category/Android paths to the iOS
            // target, so including both copies creates duplicate destinations.
            // Keep the iOS/unspecified source and exclude explicit Android copies.
            var hasExplicitAndroidPlatform = false
            if let categoryIndex = components.firstIndex(where: {
                ["art", "ui", "document", "audio"].contains($0.lowercased())
            }), categoryIndex + 1 < components.count {
                let platform = components[categoryIndex + 1]
                hasExplicitAndroidPlatform = platform.caseInsensitiveCompare("Android") == .orderedSame
            }

            let isAudioAsset = components.contains(where: {
                ["audio", "audio-ios", "audio-ios-bnk"].contains($0.lowercased())
            })
            guard (isUnityBundle || isAudioAsset), !hasExplicitAndroidPlatform else {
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
        if skinPackageImportReady {
            appendConversionDiagnostic("USER STARTED staged Skin Browser conversion for Skin ID Slot \(skinIDSlot)")
            skinPackageImportReady = false
        }
        convert(sourceURL: inputURL, createZip: true, makePatch: false, make5013Patch: false, deferZIPExport: true)
    }

    private func prepareBundledDocumentIfNeeded() {
        guard let bundled = Bundle.main.url(forResource: "Document", withExtension: "unity3d") else {
            documentURL = nil
            skinScaleStatus = "ERROR: Built-in Document.unity3d is missing from the app bundle."
            return
        }
        guard let values = try? bundled.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true,
              (values.fileSize ?? 0) > 30_000_000,
              let handle = try? FileHandle(forReadingFrom: bundled) else {
            documentURL = nil
            skinScaleStatus = "ERROR: Built-in Document.unity3d failed the file-size validation."
            return
        }
        defer { try? handle.close() }
        guard (try? handle.read(upToCount: 4)) == Data("MLBB".utf8) else {
            documentURL = nil
            skinScaleStatus = "ERROR: Built-in Document.unity3d failed the MLBB header check."
            return
        }
        documentURL = bundled
        skinScaleStatus = "Built-in Document.unity3d verified (\(values.fileSize ?? 0) bytes). Ready for Hero Size batch conversion."
    }

    /// Maps, recalls and emotes are generic asset archives. They must not enter
    /// the hero Skin ID / SSkinScale detection path.
    private func startGenericAssetConversion(_ sourceURL: URL, title: String) {
        guard !isConverting else { return }
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            errorMessage = "The selected asset package is no longer available. Please download it again."
            return
        }

        inputURL = sourceURL
        selectedTab = "Converter"
        createZIPOutput = true
        errorMessage = nil
        skinArchiveURL = nil
        detectedSkinID = nil
        detectedHeroID = nil
        skinIDSlot = ""
        isDetectingSkinID = false
        skinScaleStatus = "Not applicable: generic map/visual asset conversion does not use Skin ID or SSkinScale."
        status = "Starting generic asset conversion for \(title)…"

        convert(sourceURL: sourceURL, createZip: true, makePatch: false, make5013Patch: false, deferZIPExport: true)
    }

    private func startSelectedSkinConversion(
        _ sourceURL: URL,
        title: String,
        sourceSkinID: String? = nil,
        scriptOffset: Int = 1000
    ) {
        appendConversionDiagnostic("SKIN-CONVERSION requested by the user: \(sourceURL.lastPathComponent); sourceSlot=\(sourceSkinID ?? "nil")")
        // Import the selected ZIP and verify its Hero/Skin ID metadata.
        // A hero-only record identifies the hero but does not identify a
        // non-default source slot; use the exact catalog slot ID when known.
        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            errorMessage = "The selected skin package is no longer available. Please download it again."
            return
        }

        inputURL = sourceURL
        selectedTab = "Converter"
        skinIDOffset = [1000, 2000].contains(scriptOffset) ? scriptOffset : 1000
        createZIPOutput = true
        errorMessage = nil

        skinArchiveURL = sourceURL
        skinPackageImportReady = false
        detectedSkinID = nil
        detectedHeroID = nil
        let catalogSlotIDText = sourceSkinID.flatMap { raw -> String? in
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.range(of: #"^[0-9]{1,9}$"#, options: .regularExpression) != nil,
                  let number = Int(value), number > 0 else { return nil }
            return value
        }
        skinIDSlot = catalogSlotIDText ?? ""
        prepareBundledDocumentIfNeeded()
        skinScaleOutputURL = nil
        skinScalePatchURL = nil
        isDetectingSkinID = false

        func beginVerifiedConversion() {
            guard detectedSkinID != nil,
                  let mappedIDText = REINScriptSkinID.resolve(
                    sourceID: skinIDSlot,
                    offset: skinIDOffset
                  ),
                  let mappedID = Int(mappedIDText) else {
                status = "Skin ID verified pero walang valid +1000/+2000 script mapping. Walang conversion na sinimulan."
                skinScaleStatus = status
                return
            }
            appendConversionDiagnostic("SKIN-CONVERSION verified slot \(skinIDSlot) -> mapped iSkinID \(mappedID); native converter deferred until explicit user action")
            skinScaleStatus = "VERIFIED: Skin ID Slot \(skinIDSlot) → Script iSkinID \(mappedID). Package imported and ready; tap START SKIN CONVERSION to begin."
            status = "Skin package imported and verified. Tap START SKIN CONVERSION when ready."
            selectedTab = "Converter"
            skinPackageImportReady = true
        }

        func acceptDetection(_ detection: REINSkinIDDetection) {
            let catalogSlotID = catalogSlotIDText.flatMap(Int.init)
            appendConversionDiagnostic("SKIN-CONVERSION Skin ID detection: source=\(detection.detectionSource); id=\(detection.skinID); hero=\(detection.heroID.map(String.init) ?? "nil")")
            detectedHeroID = detection.heroID

            if detection.detectionSource == "hero_id_default_skin", let catalogSlotID {
                detectedSkinID = catalogSlotID
                skinIDSlot = catalogSlotIDText ?? String(catalogSlotID)
                let heroText = detection.heroID.map { String($0) } ?? "verified"
                skinScaleStatus = "Hero ID \(heroText) verified. Source Skin ID Slot \(skinIDSlot) was matched from the selected package's source slot."
                beginVerifiedConversion()
                return
            }

            if detection.detectionSource == "hero_id_default_skin", catalogSlotID == nil {
                let pairPart = title.components(separatedBy: "•").dropFirst().first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let sourceSlot = pairPart.components(separatedBy: "→").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let defaultSlots: Set<String> = ["default", "normal", "nor"]
                if sourceSlot.isEmpty || !defaultSlots.contains(sourceSlot.lowercased()) {
                    detectedSkinID = nil
                    skinScaleStatus = "Hero ID \(detection.heroID.map { String($0) } ?? "verified") was found, but the package uses source slot '\(sourceSlot)' and has no unique numeric slot ID. Cannot substitute the hero's Default ID for an Elite/Epic/etc. slot."
                    status = skinScaleStatus
                    errorMessage = skinScaleStatus
                    return
                }
            }

            if detection.detectionSource == "explicit_skin_id",
               let catalogSlotID, catalogSlotID != detection.skinID {
                detectedSkinID = nil
                skinIDSlot = catalogSlotIDText ?? String(catalogSlotID)
                skinScaleStatus = "Skin ID mismatch: ZIP metadata reports \(detection.skinID), while the selected source Skin Slot catalogue reports \(catalogSlotID). No conversion will run until the IDs match."
                status = skinScaleStatus
                errorMessage = skinScaleStatus
                return
            }

            detectedSkinID = detection.skinID
            skinIDSlot = catalogSlotIDText ?? String(detection.skinID)
            let heroText = detection.heroID.map { String($0) } ?? "not present in package metadata"
            skinScaleStatus = "Verified Hero ID: \(heroText) • Skin ID Slot: \(skinIDSlot)."
            beginVerifiedConversion()
        }

        if let skinID = REINDefaultSkinIDDetector.detect(title: title) {
            acceptDetection(REINSkinIDDetection(
                skinID: skinID,
                heroID: nil,
                detectionSource: "verified_default_catalog_title",
                verifiedMetadata: false
            ))
        } else {
            isDetectingSkinID = true
            skinScaleStatus = "Scanning the imported ZIP for its actual Hero ID and Skin ID…"
            appendConversionDiagnostic("SKIN-CONVERSION starting metadata-only Skin ID scan")
            PythonConverter.shared.detectSkinID(in: sourceURL, contextTitle: title) { result in
                isDetectingSkinID = false
                switch result {
                case .success(let detection):
                    acceptDetection(detection)
                case .failure(let error):
                    appendConversionDiagnostic("SKIN-CONVERSION Skin ID scan failed: \(error.localizedDescription)")
                    detectedSkinID = nil
                    detectedHeroID = nil
                    skinScaleStatus = "Skin/Hero ID unverified: \(error.localizedDescription). No ID will be guessed."
                    status = skinScaleStatus
                    errorMessage = skinScaleStatus
                }
            }
        }
    }

    private func requestConversionCancellation() {
        guard isConverting, !isCancellationRequested else { return }
        isCancellationRequested = true

        if isPreflightingZIP {
            progressMessage = "Cancellation requested. Stopping before Unity conversion..."
            status = progressMessage
            return
        }

        guard PythonConverter.shared.requestCancellation() else {
            isCancellationRequested = false
            errorMessage = "REIN could not reach the active conversion worker. No cancellation was sent."
            return
        }

        progressMessage = "Cancellation requested. REIN will stop at the next safe checkpoint..."
        status = progressMessage
    }

    private func stopPreflightMonitorAfterValidationFailure() {
        guard isConverting,
              let startedAt = conversionStartedAt,
              (progressMessage == "Preparing input ZIP..."
                || progressMessage.hasPrefix("ZIP verified")
                || progressMessage.hasPrefix("ZIP structure checked")) else { return }
        lastConversionSeconds = max(1, Int(Date().timeIntervalSince(startedAt).rounded(.up)))
        conversionStartedAt = nil
        isConverting = false
        progressMessage = "Stopped before conversion"
        REINConversionBackgroundWindow.shared.end()
    }

    private func convert(
        sourceURL: URL,
        createZip: Bool,
        makePatch: Bool,
        make5013Patch: Bool = false,
        selectedSkinIDOverride: Int? = nil,
        deferZIPExport: Bool = false
    ) {
        if !isConverting {
            isCancellationRequested = false
        }
        guard createZip || makePatch || make5013Patch || deferZIPExport else {
            errorMessage = "Select an export format after conversion: ZIP or .3105."
            status = errorMessage ?? "Conversion stopped before processing."
            stopPreflightMonitorAfterValidationFailure()
            return
        }

        // ZIP safety checks are performed by the Python bridge immediately as
        // conversion begins. Avoid a second metadata-only walk on the main
        // conversion path, which delayed the visible conversion start on large ZIPs.
        preflightedZIPPaths.insert(sourceURL.path)
        if sourceURL.pathExtension.lowercased() == "zip",
           !preflightedZIPPaths.contains(sourceURL.path) {
            guard !isPreflightingZIP else { return }
            if !isConverting {
                conversionStartedAt = Date()
                lastConversionSeconds = nil
                isConverting = true
                progressValue = 0
                progressMessage = "Preparing input ZIP..."
                status = "Preparing input ZIP before Unity conversion..."
            }
            isPreflightingZIP = true
            zipPreflightSummary = "Checking ZIP structure, file paths, and expanded size…"
            let swiftZIPPreflightStartedAt = Date()
            appendConversionDiagnostic("TIMING Swift ZIP metadata preflight started")
            DispatchQueue.global(qos: .utility).async {
                do {
                    let report = try REINSkinZIPPreflight.inspect(at: sourceURL)
                    let swiftZIPPreflightSeconds = Date().timeIntervalSince(swiftZIPPreflightStartedAt)
                    DispatchQueue.main.async {
                        appendConversionDiagnostic(
                            "TIMING Swift ZIP metadata preflight: "
                            + String(format: "%.3f", swiftZIPPreflightSeconds)
                            + "s; entries=\(report.fileCount); expandedBytes=\(report.expandedBytes)"
                        )
                        isPreflightingZIP = false
                        if isCancellationRequested {
                            let elapsed = conversionStartedAt.map {
                                max(1, Int(Date().timeIntervalSince($0).rounded(.up)))
                            }
                            lastConversionSeconds = elapsed
                            conversionStartedAt = nil
                            isConverting = false
                            isCancellationRequested = false
                            progressMessage = "Preparation cancelled"
                            zipPreflightSummary = "ZIP preparation cancelled. No Unity conversion was started."
                            status = "Conversion cancelled before Unity processing."
                            savedQueueIsRunning = false
                            queueStatus = "Queue stopped by user."
                            REINConversionBackgroundWindow.shared.end()
                            return
                        }
                        preflightedZIPPaths.insert(sourceURL.path)
                        let expandedMB = report.expandedBytes / 1_048_576
                        zipPreflightSummary = "ZIP structure checked • \(report.fileCount) files • \(expandedMB) MB expanded"
                        progressMessage = "ZIP structure checked. Preparing Unity conversion..."
                        status = "Input ZIP structure checked. Preparing Unity conversion..."
                        convert(
                            sourceURL: sourceURL,
                            createZip: createZip,
                            makePatch: makePatch,
                            make5013Patch: make5013Patch,
                            selectedSkinIDOverride: selectedSkinIDOverride,
                            deferZIPExport: deferZIPExport
                        )
                    }
                } catch {
                    let swiftZIPPreflightSeconds = Date().timeIntervalSince(swiftZIPPreflightStartedAt)
                    DispatchQueue.main.async {
                        appendConversionDiagnostic(
                            "TIMING Swift ZIP metadata preflight failed after "
                            + String(format: "%.3f", swiftZIPPreflightSeconds)
                            + "s: \(error.localizedDescription)"
                        )
                        isPreflightingZIP = false
                        let cancelled = isCancellationRequested
                        let elapsed = conversionStartedAt.map {
                            max(1, Int(Date().timeIntervalSince($0).rounded(.up)))
                        }
                        lastConversionSeconds = elapsed
                        conversionStartedAt = nil
                        isConverting = false
                        isCancellationRequested = false
                        REINConversionBackgroundWindow.shared.end()

                        let outcome = cancelled ? "Cancelled" : "Failed"
                        let message = cancelled
                            ? "ZIP preparation cancelled. Unity conversion was not started."
                            : "ZIP pre-check failed: \(error.localizedDescription)"
                        zipPreflightSummary = message
                        progressMessage = cancelled ? "Preparation cancelled" : "ZIP pre-check failed"
                        status = cancelled
                            ? "Conversion cancelled before Unity processing."
                            : message
                        errorMessage = cancelled
                            ? nil
                            : "ZIP validation failed. The archive was not sent to the converter. \(error.localizedDescription)"

                        REINConversionHistoryStore.append(
                            REINConversionHistoryEntry(
                                sourceName: sourceURL.lastPathComponent,
                                outcome: outcome,
                                outputPaths: [],
                                elapsedSeconds: elapsed ?? 0,
                                message: message,
                                sourcePath: sourceURL.path,
                                zipOutput: createZip,
                                make3105: makePatch,
                                make5013: make5013Patch,
                                wasSkinFlow: skinArchiveURL?.standardizedFileURL == sourceURL.standardizedFileURL
                            )
                        )
                        REINCompletionNotifier.send(
                            title: cancelled ? "REIN conversion cancelled" : "REIN ZIP check failed",
                            body: "\(sourceURL.lastPathComponent) • \(message)"
                        )
                        if cancelled {
                            savedQueueIsRunning = false
                            queueStatus = "Queue stopped by user."
                        } else if savedQueueIsRunning {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                startNextQueuedConversion()
                            }
                        }
                    }
                }
            }
            return
        }

        let isSelectedSkinFlow = skinArchiveURL?.standardizedFileURL == sourceURL.standardizedFileURL
        let savedHeroSizeEntries = (try? JSONSerialization.jsonObject(
            with: Data(savedHeroSizeEntriesJSON.utf8)
        )) as? [[String: Any]] ?? []
        let hasHeroSizeEntries = !savedHeroSizeEntries.isEmpty
        if isSelectedSkinFlow || hasHeroSizeEntries {
            prepareBundledDocumentIfNeeded()
        }
        let importedDocument = documentURL ?? Bundle.main.url(forResource: "Document", withExtension: "unity3d")
        let availableScaleDocument = importedDocument.flatMap {
            FileManager.default.fileExists(atPath: $0.path) ? $0 : nil
        }
        if hasHeroSizeEntries && availableScaleDocument == nil {
            errorMessage = "Built-in Document.unity3d is unavailable. Hero Size entries were not applied."
            status = errorMessage ?? "Conversion stopped before processing."
            stopPreflightMonitorAfterValidationFailure()
            return
        }
        if isSelectedSkinFlow {
            guard !isDetectingSkinID else {
                errorMessage = "Wait for the selected skin's Skin ID scan to finish before converting."
                status = errorMessage ?? "Conversion stopped before processing."
                stopPreflightMonitorAfterValidationFailure()
                return
            }
            guard detectedSkinID != nil,
                  (selectedSkinIDOverride ?? Int(selectedSSkinScaleID ?? "")) != nil else {
                errorMessage = "The selected skin's actual Skin ID is unverified, or its +1000/+2000 script offset is invalid. No ID will be guessed."
                status = errorMessage ?? "Conversion stopped before processing."
                stopPreflightMonitorAfterValidationFailure()
                return
            }
            guard availableScaleDocument != nil else {
                errorMessage = "Built-in Document.unity3d could not be loaded. No conversion was started."
                status = errorMessage ?? "Conversion stopped before processing."
                stopPreflightMonitorAfterValidationFailure()
                return
            }
        }

        errorMessage = nil
        REINSoundEffects.shared.play(.conversionStarted)
        REINCompletionNotifier.requestAuthorizationIfNeeded()
        let conversionStartDate = conversionStartedAt ?? Date()
        if #available(iOS 16.1, *) {
            Task { @MainActor in
                await REINLiveActivityController.start(
                    inputName: sourceURL.lastPathComponent,
                    progress: 0,
                    phase: "Starting conversion"
                )
            }
        }
        REINConversionBackgroundWindow.shared.begin()
        conversionStartedAt = conversionStartDate
        lastConversionSeconds = nil
        isConverting = true
        progressValue = 0
        progressMessage = "Starting conversion..."
        outputURL = nil
        patchOutputURL = nil
        
        replacementReport = []
        convertedRootURL = nil
        conversionTotalFiles = 0
        conversionMappedFiles = 0
        conversionUnsupportedFiles = 0
        exportStatusMessage = nil
        status = "Reading shaders and converting Unity bundles..."

        let outputDirectory = documents.appendingPathComponent(
            "Converted",
            isDirectory: true
        )
        try? FileManager.default.createDirectory(
            at: outputDirectory,
            withIntermediateDirectories: true
        )

        appendConversionDiagnostic("CONVERSION STARTED input=\(sourceURL.lastPathComponent); skinFlow=\(isSelectedSkinFlow); output=converted iOS assets ZIP")

        let backgroundJob = REINBackgroundConversionJob(
            inputPath: sourceURL.path,
            outputDirectoryPath: outputDirectory.path,
            heroHeight: 1.0,
            heroWidth: 1.0,
            heroDepth: 1.0,
            skinScaleDocumentPath: ((hasHeroSizeEntries || isSelectedSkinFlow) ? availableScaleDocument : nil)?.path,
            skinID: isSelectedSkinFlow
                ? (selectedSkinIDOverride ?? Int(selectedSSkinScaleID ?? ""))
                : nil,
            skinScalePercent: isSelectedSkinFlow ? savedSSkinScalePercent : Int(skinScalePercent),
            skinScaleEntriesJSON: savedHeroSizeEntriesJSON,
            createZIP: true,
            make3105: false,
            make5013: false
        )
        do {
            try REINBackgroundConversionStore.save(backgroundJob)
            REINBackgroundConversionScheduler.shared.schedule()
            appendConversionDiagnostic("BACKGROUND RECOVERY SAVED job=\(backgroundJob.id)")
        } catch {
            appendConversionDiagnostic("BACKGROUND RECOVERY UNAVAILABLE: \(error.localizedDescription)")
        }

        PythonConverter.shared.convert(
            input: sourceURL,
            outputDirectory: outputDirectory,
            heroHeight: 1.0,
            heroWidth: 1.0,
            heroDepth: 1.0,
            skinScaleDocument: (hasHeroSizeEntries || isSelectedSkinFlow) ? availableScaleDocument : nil,
            skinID: isSelectedSkinFlow
                ? (selectedSkinIDOverride ?? Int(selectedSSkinScaleID ?? ""))
                : nil,
            skinScalePercent: isSelectedSkinFlow ? savedSSkinScalePercent : Int(skinScalePercent),
            skinScaleEntriesJSON: savedHeroSizeEntriesJSON,
            createZIP: !deferZIPExport,
            progress: { value, message in
                progressValue = value
                if isCancellationRequested {
                    progressMessage = "Cancellation requested. Waiting for a safe checkpoint..."
                    status = progressMessage
                } else {
                    progressMessage = message
                    status = message
                }
                let elapsed = max(0, Int(Date().timeIntervalSince(conversionStartDate)))
                if #available(iOS 16.1, *) {
                    Task { @MainActor in
                        await REINLiveActivityController.update(
                            progress: value,
                            phase: message,
                            elapsedSeconds: elapsed
                        )
                    }
                }
            }
        ) { result in
            let elapsedSeconds = max(
                1,
                Int(Date().timeIntervalSince(conversionStartDate).rounded(.up))
            )
            lastConversionSeconds = elapsedSeconds
            REINConversionBackgroundWindow.shared.end()
            conversionStartedAt = nil
            appendConversionDiagnostic("CONVERSION FINISHED elapsed=\(elapsedSeconds)s")
            isConverting = false
            diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)

            var conversionWasCancelled = false
            switch result {
            case .success(let url):
                REINSoundEffects.shared.play(.completed)
                let sourceRoot = deferZIPExport ? url : url.deletingPathExtension()
                outputURL = deferZIPExport ? nil : url

                if isSelectedSkinFlow {
                    let mappedID = selectedSkinIDOverride ?? Int(selectedSSkinScaleID ?? "") ?? 0
                    skinScaleStatus = "VERIFIED: Hero ID \(detectedHeroID.map(String.init) ?? "not present") • Skin ID Slot \(skinIDSlot) → iSkinID \(mappedID) • \(savedHeroSizeEntries.count) Hero Size entr(y/ies) included in this converted output."
                }

                convertedRootURL = sourceRoot
                loadConversionSummary(from: sourceRoot.deletingLastPathComponent())
                status = "Conversion complete. Choose what you want to export."
            case .failure(let error):
                if let conversionError = error as? PythonConverter.ConverterError,
                   case .cancelled = conversionError {
                    conversionWasCancelled = true
                    status = "Conversion cancelled by user. Partial output was removed."
                    errorMessage = nil
                    savedQueueIsRunning = false
                    queueStatus = "Queue stopped by user."
                } else {
                    status = "Conversion failed."
                    errorMessage = error.localizedDescription
                }
            }

            let recordedOutputs = [outputURL ?? convertedRootURL].compactMap { $0 }
            let outcome: String
            if conversionWasCancelled {
                outcome = "Cancelled"
            } else if errorMessage == nil && !recordedOutputs.isEmpty {
                outcome = "Success"
            } else if !recordedOutputs.isEmpty {
                outcome = "Partial"
            } else {
                outcome = "Failed"
            }
            isCancellationRequested = false
            let completionMessage = errorMessage ?? status
            REINConversionHistoryStore.append(
                REINConversionHistoryEntry(
                    sourceName: sourceURL.lastPathComponent,
                    outcome: outcome,
                    outputPaths: recordedOutputs.map(\.path),
                    elapsedSeconds: elapsedSeconds,
                    message: completionMessage,
                    sourcePath: sourceURL.path,
                    zipOutput: true,
                    make3105: false,
                    make5013: false,
                    wasSkinFlow: isSelectedSkinFlow
                )
            )
            REINCompletionNotifier.send(
                title: outcome == "Success"
                    ? "REIN conversion complete"
                    : (outcome == "Cancelled" ? "REIN conversion cancelled" : "REIN conversion \(outcome.lowercased())"),
                body: "\(sourceURL.lastPathComponent) • \(completionMessage)"
            )
            if #available(iOS 16.1, *) {
                Task { @MainActor in
                    await REINLiveActivityController.end(
                        phase: outcome,
                        progress: outcome == "Success" ? 100 : progressValue,
                        elapsedSeconds: elapsedSeconds
                    )
                }
            }

            REINBackgroundConversionStore.clear()
            if savedQueueIsRunning {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    startNextQueuedConversion()
                }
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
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
                let importFolder = folder.appendingPathComponent(
                    UUID().uuidString,
                    isDirectory: true
                )
                try FileManager.default.createDirectory(
                    at: importFolder,
                    withIntermediateDirectories: true
                )
                let destination = importFolder.appendingPathComponent(
                    source.lastPathComponent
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
            heroHeight: 1.0,
            heroWidth: 1.0,
            heroDepth: 1.0,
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
                        let replacementFiles = try replacementAssets(in: sourceRoot)

                        guard !replacementFiles.isEmpty else {
                            throw REIN3105PatchWriter.WriterError.invalidInput
                        }

                        let patchName = zipURL.deletingPathExtension().lastPathComponent
                        let patchURL = outputDirectory.appendingPathComponent(patchName + ".3105")
                        guard !FileManager.default.fileExists(atPath: patchURL.path) else {
                            throw NSError(
                                domain: "REINBatchPatch",
                                code: 409,
                                userInfo: [NSLocalizedDescriptionKey:
                                    "Duplicate output name: \(patchName).3105. Rename one input ZIP so outputs remain identifiable."]
                            )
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

private struct QueueZIPDocumentPicker: UIViewControllerRepresentable {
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
