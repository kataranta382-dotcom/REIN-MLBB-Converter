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
    var body: some Scene {
        WindowGroup {
            LicenseGate { ConverterView() }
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
    @State private var direct5013Patch = false
    @State private var patchOutputURL: URL?
    @State private var patch5013OutputURL: URL?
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
    @State private var selectedTab = "Converter"
    @State private var heroHeight = 1.0
    @State private var heroWidth = 1.0
    @State private var heroDepth = 1.0
    @AppStorage("reinConfirmedHeroHeight") private var confirmedHeroHeight = 1.0
    @AppStorage("reinConfirmedHeroWidth") private var confirmedHeroWidth = 1.0
    @AppStorage("reinConfirmedHeroDepth") private var confirmedHeroDepth = 1.0
    @State private var heroScaleConfirmed = false
    @State private var isDetectingHeroSize = false
    @State private var detectedHeroSizePercent: Double? = nil
    @State private var detectedHeroSizeDimensions = ""
    @State private var detectedHeroSizeAxisPercentages = ""
    @State private var detectedHeroSizeMessage = "Import a skin ZIP to measure its original 3D model size."
    @State private var documentURL: URL?
    @State private var skinArchiveURL: URL?
    @State private var skinPreviewImageURL: URL?
    @State private var detectedSkinID: Int?
    @State private var skinScalePercent = 100.0
    @State private var skinSizeMode = "Use replacement skin size"
    @State private var showDocumentImporter = false
    @State private var showSkinArchiveImporter = false
    @State private var isDetectingSkinID = false
    @State private var isApplyingSkinScale = false
    @State private var skinScaleOutputURL: URL?
    @State private var skinScalePatchURL: URL?
    @State private var skinScaleStatus = "Import Document.unity3d and a skin ZIP to auto-detect its Skin ID."

    @AppStorage("reinLicenseExpiresAt") private var licenseExpiresAt = ""


    private let red = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)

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
                        colors: [Color(red: 0.24, green: 0.025, blue: 0.045).opacity(0.72), .clear, Color.black.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                    licenseCountdownCard
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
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
            .sheet(isPresented: $showDocumentImporter) {
                AssetDocumentPicker { importDocumentForSkinScale($0) }
            }
            .sheet(isPresented: $showSkinArchiveImporter) {
                AssetDocumentPicker { importSkinArchiveForScale($0) }
            }
            .sheet(isPresented: $showShareSheet) {
                ActivityView(activityItems:
                    ((createZIPOutput ? outputURL.map { [$0 as Any] } : nil) ?? [])
                    + (patchOutputURL.map { [$0 as Any] } ?? [])
                    + (patch5013OutputURL.map { [$0 as Any] } ?? [])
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
            .onOpenURL { url in
                importFile(url)
            }
            .onAppear {
                diagnosticsAvailable = FileManager.default.fileExists(
                    atPath: diagnosticsFile.path
                )
                heroHeight = confirmedHeroHeight
                heroWidth = confirmedHeroWidth
                heroDepth = confirmedHeroDepth
            }
        }
        .navigationViewStyle(.stack)
    }

    private let appTabs = ["Converter", "Skin Browser", "Skin Slots", "AUTO SKIN ID", "Skin Lab", "SSkinScale", "Batch Patch", "Tools"]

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
        case "Skin Browser":
            REINHeroBrowserView { packageURL, title in
                startAutomaticConversion(packageURL, title: title)
            }
        case "Skin Slots":
            REINSkinToSkinView { replacementURL, title in
                startAutomaticConversion(replacementURL, title: title)
            }
        case "AUTO SKIN ID":
            REINAutoSkinIDView { replacementURL, title in
                startAutomaticConversion(replacementURL, title: title)
            }
        case "Skin Lab":
            REINSkinLabView { replacementURL, title in
                startAutomaticConversion(replacementURL, title: title)
            }
        case "SSkinScale":
            documentSkinScalePanel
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
                if (createZIPOutput && outputURL != nil) || patchOutputURL != nil || patch5013OutputURL != nil { outputPanel(outputURL) }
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
                outputToggle(title: "CREATE 5013", detail: "Create a schema-v4 patch package for the 5013 app", isOn: $direct5013Patch)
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
                        colors: [red, Color(red: 0.58, green: 0.035, blue: 0.09)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(13)
            }
            .buttonStyle(.plain)
            .disabled(inputURL == nil || isConverting || (!createZIPOutput && !direct3105Patch && !direct5013Patch))
            .opacity(inputURL == nil || (!createZIPOutput && !direct3105Patch && !direct5013Patch) ? 0.45 : 1)
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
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
                    Text("Skin size")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundColor(.white)
                    Text(skinArchiveURL?.deletingPathExtension().lastPathComponent ?? "Selected replacement skin")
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
            .background(Color(red: 0.22, green: 0.105, blue: 0.035))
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

            Text("Choose how the replacement skin size should be applied.")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.68))

            sizeModeRow("Keep target size", detail: "Preserve the target skin's 100% scale")
            sizeModeRow("Use replacement skin size", detail: "Use the replacement skin's detected scale")
            sizeModeRow("Custom size", detail: "Set a manual scale percentage")

            VStack(spacing: 9) {
                Slider(value: $skinScalePercent, in: 10...500, step: 1)
                    .tint(Color(red: 1.0, green: 0.56, blue: 0.02))
                    .disabled(skinSizeMode != "Custom size" || isApplyingSkinScale)
                HStack {
                    Text("Source · \(skinSizeMode == "Keep target size" ? "100" : "—")%")
                        .foregroundColor(Color(red: 0.28, green: 0.78, blue: 0.72))
                    Spacer()
                    Text("Target · \(Int(skinScalePercent))%")
                        .foregroundColor(Color(red: 0.98, green: 0.78, blue: 0.30))
                }
                .font(.system(size: 12, weight: .medium))
            }

            Button {
                showDocumentImporter = true
            } label: {
                Label(documentURL?.lastPathComponent ?? "Import Document.unity3d", systemImage: "doc.badge.plus")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isApplyingSkinScale || isDetectingSkinID)

            Button {
                showSkinArchiveImporter = true
            } label: {
                Label(skinArchiveURL?.lastPathComponent ?? "Select replacement skin ZIP", systemImage: "archivebox")
                    .font(.system(size: 12, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(isApplyingSkinScale || isDetectingSkinID)

            if isDetectingSkinID {
                ProgressView("Detecting explicit Skin ID…").tint(red)
            } else if let detectedSkinID {
                Text("AUTO-DETECTED SKIN ID: \(detectedSkinID)")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.green)
            }

            Button(action: applyDocumentSkinScale) {
                HStack {
                    if isApplyingSkinScale { ProgressView().tint(.white) }
                    Text(isApplyingSkinScale ? "APPLYING & VERIFYING…" : "SAVE SIZE")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(Color(red: 1.0, green: 0.55, blue: 0.0))
                .cornerRadius(15)
            }
            .buttonStyle(.plain)
            .disabled(documentURL == nil || detectedSkinID == nil || isApplyingSkinScale || isDetectingSkinID)
            .opacity(documentURL == nil || detectedSkinID == nil ? 0.5 : 1)

            Text(skinScaleStatus)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.65))

            if let skinScaleOutputURL {
                Text("Verified output: \(skinScaleOutputURL.lastPathComponent)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.green)
                Button { showShareSheet = true; outputURL = skinScaleOutputURL } label: {
                    Label("Share scaled Document", systemImage: "square.and.arrow.up")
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
        .background(Color(red: 0.16, green: 0.105, blue: 0.085))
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

    private func sizeModeRow(_ title: String, detail: String) -> some View {
        Button {
            skinSizeMode = title
            switch title {
            case "Keep target size":
                skinScalePercent = 100
            case "Use replacement skin size":
                skinScalePercent = 100
            default:
                break
            }
        } label: {
            HStack(spacing: 11) {
                Image(systemName: skinSizeMode == title ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(skinSizeMode == title ? Color(red: 1.0, green: 0.56, blue: 0.02) : .white.opacity(0.8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                    Text(detail)
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.58))
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
            documentURL = destination
            skinScaleOutputURL = nil
            skinScaleStatus = "Document imported. Select the matching skin ZIP."
        } catch {
            errorMessage = "Document import failed: \(error.localizedDescription)"
        }
    }

    private func importSkinArchiveForScale(_ selected: URL) {
        guard selected.pathExtension.lowercased() == "zip" else {
            errorMessage = "Pumili ng skin ZIP archive."
            return
        }

        // File-provider URLs must be copied while their access grant is active.
        // Keep file I/O off the SwiftUI main thread so large ZIPs cannot stall
        // or destabilize the picker dismissal transition.
        isDetectingSkinID = true
        detectedSkinID = nil
        skinScaleStatus = "Importing skin ZIP…"

        let folder = documents.appendingPathComponent(
            "ImportedSkinArchives", isDirectory: true
        )
        let destination = folder.appendingPathComponent(
            UUID().uuidString + "-" + selected.lastPathComponent
        )

        DispatchQueue.global(qos: .userInitiated).async {
            let didStartAccess = selected.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    selected.stopAccessingSecurityScopedResource()
                }
            }

            do {
                try FileManager.default.createDirectory(
                    at: folder, withIntermediateDirectories: true
                )
                try FileManager.default.copyItem(at: selected, to: destination)

                DispatchQueue.main.async {
                    skinArchiveURL = destination
                    skinScaleStatus = "Scanning skin archive metadata…"
                    PythonConverter.shared.detectSkinID(in: destination) { result in
                        isDetectingSkinID = false
                        switch result {
                        case .success(let skinID):
                            detectedSkinID = skinID
                            skinScaleStatus = "One explicit Skin ID was detected. Ready to patch Document."
                        case .failure(let error):
                            detectedSkinID = nil
                            skinScaleStatus = error.localizedDescription
                        }
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    isDetectingSkinID = false
                    skinArchiveURL = nil
                    detectedSkinID = nil
                    errorMessage = "Skin archive import failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func applyDocumentSkinScale() {
        guard let documentURL, let detectedSkinID else { return }
        isApplyingSkinScale = true
        skinScaleOutputURL = nil
        skinScalePatchURL = nil
        skinScaleStatus = "Patching BattleSystemConfig.xml and rebuilding MLBB Document…"
        let folder = documents.appendingPathComponent("Converted/DocumentSkinScale", isDirectory: true)
        PythonConverter.shared.applySkinScale(
            document: documentURL,
            outputDirectory: folder,
            skinID: detectedSkinID,
            percent: Int(skinScalePercent)
        ) { result in
            isApplyingSkinScale = false
            switch result {
            case .success(let output):
                do {
                    let target = documents
                        .appendingPathComponent("dragon2017", isDirectory: true)
                        .appendingPathComponent("assets", isDirectory: true)
                        .appendingPathComponent("Document", isDirectory: true)
                        .appendingPathComponent("ios", isDirectory: true)
                    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
                    let finalDocument = target.appendingPathComponent("Document.unity3d")
                    let backup = target.appendingPathComponent("Document.original.unity3d")
                    if FileManager.default.fileExists(atPath: finalDocument.path) {
                        if !FileManager.default.fileExists(atPath: backup.path) {
                            try FileManager.default.copyItem(at: finalDocument, to: backup)
                        }
                        try FileManager.default.removeItem(at: finalDocument)
                    } else if !FileManager.default.fileExists(atPath: backup.path) {
                        try FileManager.default.copyItem(at: documentURL, to: backup)
                    }
                    try FileManager.default.copyItem(at: output, to: finalDocument)
                    skinScaleOutputURL = finalDocument
                    outputURL = finalDocument
                    let patchFolder = documents.appendingPathComponent("Patches", isDirectory: true)
                    try FileManager.default.createDirectory(at: patchFolder, withIntermediateDirectories: true)
                    let patchName = "Document-SkinScale-\(detectedSkinID)-\(Int(skinScalePercent))pct"
                    let patchURL = patchFolder.appendingPathComponent(patchName + ".3105")
                    try REIN3105PatchWriter.create(
                        name: patchName,
                        bundleID: "com.mobile.legends",
                        targetFolder: "",
                        files: [finalDocument],
                        outputURL: patchURL,
                        sourceRoot: documents.deletingLastPathComponent()
                    )
                    skinScalePatchURL = patchURL
                    skinScaleStatus = "Verified, staged with original backup, and packaged as a 3105 patch at dragon2017/assets/Document/ios/Document.unity3d."
                    diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
                } catch {
                    skinScaleStatus = "Scale verified, but staging failed: \(error.localizedDescription)"
                    errorMessage = error.localizedDescription
                }
            case .failure(let error):
                skinScaleStatus = "Scaler failed: \(error.localizedDescription)"
                errorMessage = error.localizedDescription
            }
        }
    }

    private var heroScalePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("HERO SIZE", icon: "arrow.up.left.and.arrow.down.right")
            heroSizeDetectionCard
            heroScaleValueRow
            heroScaleSlider
            heroScalePresetRow
            heroScaleActionRow
            heroScaleDescription
        }
        .padding(18)
        .background(LinearGradient(
            colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        ))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
    }

    private var heroSizeDetectionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("DETECTED ORIGINAL SIZE")
                    .font(.system(size: 9, weight: .black))
                    .tracking(1)
                    .foregroundColor(.gray)
                Spacer()
                if isDetectingHeroSize {
                    ProgressView().tint(red).scaleEffect(0.8)
                } else {
                    Text(detectedHeroSizePercent.map { "\(Int($0.rounded()))%" } ?? (detectedHeroSizeDimensions.isEmpty ? "WAITING" : "NO BASELINE"))
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(red)
                }
            }
            if !detectedHeroSizeDimensions.isEmpty {
                Text(detectedHeroSizeDimensions)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
            }
            if !detectedHeroSizeAxisPercentages.isEmpty {
                Text(detectedHeroSizeAxisPercentages)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(red)
            }
            Text(detectedHeroSizeMessage)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.30))
        .cornerRadius(10)
    }

    private var heroScaleValueRow: some View {
        HStack(spacing: 8) {
            scaleValueBadge("X", title: "WIDTH", value: heroWidth)
            scaleValueBadge("Y", title: "HEIGHT", value: heroHeight)
            scaleValueBadge("Z", title: "DEPTH", value: heroDepth)
        }
    }

    private func scaleValueBadge(_ axis: String, title: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(axis) · \(title)")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.gray)
            Text("\(Int((value * 100).rounded()))%")
                .font(.system(size: 15, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(red)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.black.opacity(0.28))
        .cornerRadius(9)
    }

    private var heroScaleSlider: some View {
        VStack(alignment: .leading, spacing: 12) {
            scaleSliderRow("X", title: "WIDTH / TABA", value: $heroWidth)
            scaleSliderRow("Y", title: "HEIGHT / TAAS", value: $heroHeight)
            scaleSliderRow("Z", title: "DEPTH / LALIM", value: $heroDepth)
        }
    }

    private func scaleSliderRow(_ axis: String, title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("\(axis)  \(title)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(red)
            }
            Slider(value: Binding(
                get: { value.wrappedValue },
                set: { newValue in
                    value.wrappedValue = newValue
                    heroScaleConfirmed = false
                }
            ), in: 0.10...5.00, step: 0.01)
            .tint(red)
            .disabled(isConverting)
            HStack {
                Text("10%").foregroundColor(.gray)
                Spacer()
                Text("500%").foregroundColor(.gray)
            }
            .font(.system(size: 9, weight: .medium))
        }
    }

    private var heroScalePresetRow: some View {
        let presets: [Double] = [0.50, 0.75, 1.00, 1.25, 1.50, 2.00, 3.00, 5.00]
        return HStack(spacing: 6) {
            ForEach(presets, id: \.self) { value in
                Button("\(Int(value * 100))%") {
                    heroHeight = value
                    heroWidth = value
                    heroDepth = value
                    heroScaleConfirmed = false
                }
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
                .background(Capsule().fill(
                    abs(heroHeight - value) < 0.001 &&
                    abs(heroWidth - value) < 0.001 &&
                    abs(heroDepth - value) < 0.001 ? red : Color.white.opacity(0.10)
                ))
                .buttonStyle(.plain)
                .disabled(isConverting)
            }
        }
    }

    private var heroScaleActionRow: some View {
        HStack(spacing: 10) {
            Button {
                confirmedHeroHeight = heroHeight
                confirmedHeroWidth = heroWidth
                confirmedHeroDepth = heroDepth
                heroScaleConfirmed = true
            } label: {
                Label(
                    heroScaleConfirmed ? "SAVED" : "LOOKS RIGHT",
                    systemImage: heroScaleConfirmed ? "checkmark.circle.fill" : "checkmark"
                )
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Capsule().fill(red))
            }
            .buttonStyle(.plain)
            .disabled(isConverting)
            Spacer()
            Button {
                heroHeight = 1.0
                heroWidth = 1.0
                heroDepth = 1.0
                heroScaleConfirmed = false
            } label: {
                Text("RESET 100%")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.gray)
            }
            .buttonStyle(.plain)
            .disabled(isConverting)
        }
    }

    private var heroScaleDescription: some View {
        Text("Independent X/Y/Z scaling. Each axis is applied at the detected hero model root so the complete renderer-linked body, mesh and rig hierarchy inherits the scale during movement and skills. Ground contact correction follows Y/height.")
            .font(.system(size: 10))
            .foregroundColor(.gray)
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
            }
        }
        .padding(18)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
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
            }

            if let patch5013OutputURL {
                Label("5013 PATCH READY • SCHEMA V4 VERIFIED", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
                Text(patch5013OutputURL.lastPathComponent)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .lineLimit(2)
            }

            if patchOutputURL != nil || patch5013OutputURL != nil {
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
        .shadow(color: Color(red: 0.62, green: 0.06, blue: 0.12).opacity(0.10), radius: 16, y: 7)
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
                patch5013OutputURL = nil
                status = "Ready: \(selected.lastPathComponent)"
                detectHeroSize(for: importedURL)
            }
        }
    }

    private func detectHeroSize(for url: URL) {
        isDetectingHeroSize = true
        detectedHeroSizePercent = nil
        detectedHeroSizeDimensions = ""
        detectedHeroSizeAxisPercentages = ""
        detectedHeroSizeMessage = "Scanning renderer-linked model bounds and hierarchy transforms..."

        PythonConverter.shared.analyzeHeroSize(input: url) { result in
            self.isDetectingHeroSize = false
            switch result {
            case .success(let report):
                let dimensions = report["dimensions_xyz"] as? [Double] ?? []
                if dimensions.count == 3 {
                    self.detectedHeroSizeDimensions = String(
                        format: "X %.3f  ·  Y %.3f  ·  Z %.3f Unity units",
                        dimensions[0], dimensions[1], dimensions[2]
                    )
                }
                self.detectedHeroSizePercent = report["detected_percent"] as? Double
                let axisPercentages = report["detected_percent_xyz"] as? [Double] ?? []
                if axisPercentages.count == 3 {
                    self.detectedHeroSizeAxisPercentages = String(
                        format: "Detected X %.1f%%  ·  Y %.1f%%  ·  Z %.1f%%",
                        axisPercentages[0], axisPercentages[1], axisPercentages[2]
                    )
                }
                let bundle = report["bundle"] as? String ?? "hero model bundle"
                let message = report["message"] as? String ?? "Model dimensions measured."
                let reference = report["reference_label"] as? String
                if let reference {
                    self.detectedHeroSizeMessage = "\(message) Source: \(reference) · \(bundle)"
                } else {
                    self.detectedHeroSizeMessage = "\(message) Bundle: \(bundle)"
                }
            case .failure(let error):
                self.detectedHeroSizeMessage = "Size detection unavailable: \(error.localizedDescription)"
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
            let isAudioAsset = item.pathComponents.contains(where: {
                $0.caseInsensitiveCompare("Audio") == .orderedSame
            })
            guard isUnityBundle || isAudioAsset else {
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
        convert(sourceURL: inputURL, createZip: createZIPOutput, makePatch: direct3105Patch, make5013Patch: direct5013Patch)
    }

    private func startAutomaticConversion(_ sourceURL: URL, title: String) {
        inputURL = sourceURL
        selectedTab = "Converter"
        createZIPOutput = true
        direct3105Patch = true
        direct5013Patch = false
        errorMessage = nil

        // Skin Browser and Skin Slots both arrive here with the downloaded
        // package. Attempt explicit metadata detection automatically; never
        // infer a numeric ID from the filename or catalog UUID.
        detectedSkinID = nil
        isDetectingSkinID = true
        skinArchiveURL = sourceURL
        skinScaleStatus = "Automatically detecting Skin ID from downloaded package…"
        PythonConverter.shared.detectSkinID(in: sourceURL) { result in
            isDetectingSkinID = false
            switch result {
            case .success(let skinID):
                detectedSkinID = skinID
                skinScaleStatus = "Verified Skin ID \(skinID) detected from package metadata."
            case .failure(let error):
                detectedSkinID = nil
                skinScaleStatus = "Skin ID not verified: \(error.localizedDescription)"
            }
        }

        convert(sourceURL: sourceURL, createZip: true, makePatch: true)
    }

    private func convert(
        sourceURL: URL,
        createZip: Bool,
        makePatch: Bool,
        make5013Patch: Bool = false
    ) {
        guard createZip || makePatch || make5013Patch else {
            errorMessage = "Select at least one output: ZIP, 3105, or 5013."
            return
        }

        isConverting = true
        progressValue = 0
        progressMessage = "Starting conversion..."
        outputURL = nil
        patchOutputURL = nil
        patch5013OutputURL = nil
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
        try? started.write(to: diagnosticsFile, atomically: true, encoding: .utf8)

        PythonConverter.shared.convert(
            input: sourceURL,
            outputDirectory: outputDirectory,
            heroHeight: heroHeight,
            heroWidth: heroWidth,
            heroDepth: heroDepth,
            progress: { value, message in
                progressValue = value
                progressMessage = message
                status = message
            }
        ) { result in
            isConverting = false
            diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)

            switch result {
            case .success(let url):
                let sourceRoot = url.deletingPathExtension()
                outputURL = createZip ? url : nil

                if makePatch || make5013Patch {
                    var createdPatchURLs: [URL] = []
                    do {
                        let replacementFiles = try replacementAssets(in: sourceRoot)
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

                        if makePatch {
                            let patchURL = patchDirectory.appendingPathComponent(safeName + ".3105")
                            if FileManager.default.fileExists(atPath: patchURL.path) {
                                try FileManager.default.removeItem(at: patchURL)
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
                            createdPatchURLs.append(patchURL)
                        }

                        if make5013Patch {
                            let patchURL = patchDirectory.appendingPathComponent(safeName + ".5013")
                            if FileManager.default.fileExists(atPath: patchURL.path) {
                                try FileManager.default.removeItem(at: patchURL)
                            }
                            try REIN5013PatchWriter.create(
                                name: patchName,
                                bundleID: "com.mobile.legends",
                                files: replacementFiles,
                                outputURL: patchURL,
                                sourceRoot: sourceRoot
                            )
                            let checked = try REIN5013PatchWriter.inspect(patchURL)
                            guard checked.rules == replacementFiles.count else {
                                throw REIN5013PatchWriter.WriterError.invalidPackage
                            }
                            patch5013OutputURL = patchURL
                            createdPatchURLs.append(patchURL)
                        }

                        if !createZip {
                            try FileManager.default.removeItem(at: url)
                            try FileManager.default.removeItem(at: sourceRoot)
                        }

                        let outputs = [
                            createZip ? "ZIP" : nil,
                            makePatch ? ".3105" : nil,
                            make5013Patch ? ".5013" : nil
                        ].compactMap { $0 }.joined(separator: " and ")
                        status = "Conversion complete. \(outputs) output is ready."
                    } catch {
                        for createdURL in createdPatchURLs {
                            try? FileManager.default.removeItem(at: createdURL)
                        }
                        patchOutputURL = nil
                        patch5013OutputURL = nil
                        if !createZip {
                            try? FileManager.default.removeItem(at: url)
                            try? FileManager.default.removeItem(at: sourceRoot)
                        }
                        outputURL = createZip ? url : nil
                        replacementReport = []
                        status = createZip
                            ? "ZIP is ready, but patch creation failed."
                            : "Conversion completed, but patch creation failed."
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
            heroHeight: heroHeight,
            heroWidth: heroWidth,
            heroDepth: heroDepth,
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
