import SwiftUI
import Supabase
import UIKit

@main
struct REINAdminApp: App {
    @AppStorage("rein.admin.supabaseURL") private var supabaseURL = ""
    @AppStorage("rein.admin.supabaseAnonKey") private var supabaseKey = ""

    var body: some Scene {
        WindowGroup {
            AdminRootView()
                .preferredColorScheme(.dark)
        }
    }
}

private enum AdminBackendConfig {
    static let projectURL = "https://lilrcrtxkiefvdbrxozl.supabase.co"
    static let publishableKey = "sb_publishable_sqAJeDZt4HVDWUM4JDXaMg_5acfYcBa"
}

@MainActor
final class AdminSession: ObservableObject {
    @Published var client: SupabaseClient?
    @Published var session: Session?
    @Published var isLoading = false
    @Published var errorMessage: String?


    func configure(url: String, key: String) {
        guard let parsedURL = URL(string: url), parsedURL.scheme == "https", !key.isEmpty else {
            errorMessage = "Enter a valid HTTPS Supabase URL and anon/publishable key."
            return
        }
        UserDefaults.standard.set(url, forKey: "rein.admin.supabaseURL")
        UserDefaults.standard.set(key, forKey: "rein.admin.supabaseAnonKey")
        client = SupabaseClient(supabaseURL: parsedURL, supabaseKey: key)
        errorMessage = nil
    }

    func restoreConfiguration() {
        // The publishable key is designed for client-side use and is bundled
        // with the app so the admin never has to paste Supabase configuration.
        let url = AdminBackendConfig.projectURL
        let key = AdminBackendConfig.publishableKey
        guard let parsedURL = URL(string: url), parsedURL.scheme == "https", !key.isEmpty else {
            errorMessage = "Built-in REIN backend configuration is invalid."
            return
        }
        UserDefaults.standard.set(url, forKey: "rein.admin.supabaseURL")
        UserDefaults.standard.set(key, forKey: "rein.admin.supabaseAnonKey")
        client = SupabaseClient(supabaseURL: parsedURL, supabaseKey: key)
        errorMessage = nil
    }

    func restoreSession() async {
        guard UserDefaults.standard.bool(forKey: "rein.admin.rememberMe"),
              let client else { return }
        do {
            session = try await client.auth.session
            errorMessage = nil
        } catch {
            session = nil
        }
    }

    func signIn(email: String, password: String) async {
        guard let client else { errorMessage = "Configure Supabase first."; return }
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await client.auth.signIn(email: email, password: password)
            session = result
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        guard let client else { return }
        do {
            try await client.auth.signOut()
            session = nil
            UserDefaults.standard.set(false, forKey: "rein.admin.rememberMe")
        }
        catch { errorMessage = error.localizedDescription }
    }
}

struct AdminRootView: View {
    @StateObject private var model = AdminSession()
    @AppStorage("rein.admin.supabaseURL") private var supabaseURL = ""
    @AppStorage("rein.admin.supabaseAnonKey") private var supabaseKey = ""

    var body: some View {
        Group {
            if model.client == nil {
                SupabaseSetupView { url, key in model.configure(url: url, key: key) }
            } else if model.session == nil {
                AdminLoginView(model: model)
            } else {
                AdminDashboardView(model: model)
            }
        }
        .tint(Color(red: 0.95, green: 0.16, blue: 0.20))
        .task {
            model.restoreConfiguration()
            await model.restoreSession()
        }
    }
}

struct SupabaseSetupView: View {
    var onSave: (String, String) -> Void
    @AppStorage("rein.admin.supabaseURL") private var savedURL = ""
    @AppStorage("rein.admin.supabaseAnonKey") private var savedKey = ""
    @State private var url = ""
    @State private var key = ""

    var body: some View {
        ZStack {
            AdminBackground()
            VStack(alignment: .leading, spacing: 18) {
                BrandHeader()
                Text("Connect your Supabase project").font(.title2.bold())
                Text("Use your project URL and publishable/anon key. Never enter the service-role key here.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextField("https://your-project.supabase.co", text: $url)
                    .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                    .adminField()
                SecureField("Publishable / anon key", text: $key).adminField()
                Button("Connect Supabase") {
                    onSave(url.trimmingCharacters(in: .whitespacesAndNewlines), key.trimmingCharacters(in: .whitespacesAndNewlines))
                }.buttonStyle(AdminPrimaryButton())
                Text("The app uses Supabase Auth and protected Edge Functions for all admin actions.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(24)
        }
        .onAppear { url = savedURL; key = savedKey }
    }
}

struct AdminLoginView: View {
    @ObservedObject var model: AdminSession
    @State private var email = ""
    @State private var password = ""
    @AppStorage("rein.admin.rememberMe") private var rememberMe = true

    var body: some View {
        ZStack {
            AdminBackground()
            VStack(alignment: .leading, spacing: 18) {
                BrandHeader()
                Text("Admin sign in").font(.title2.bold())
                TextField("Admin email", text: $email)
                    .textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled().adminField()
                SecureField("Password", text: $password).adminField()
                Toggle("Remember Me / Save Login", isOn: $rememberMe)
                    .tint(.red)
                    .font(.subheadline)
                if let error = model.errorMessage { Text(error).font(.footnote).foregroundStyle(.red) }
                Button { Task { await model.signIn(email: email, password: password) } } label: {
                    HStack { if model.isLoading { ProgressView().tint(.white) }; Text("Sign In") }
                }.buttonStyle(AdminPrimaryButton()).disabled(model.isLoading || email.isEmpty || password.isEmpty)
            }.padding(24)
        }
    }
}

struct AdminDashboardView: View {
    @ObservedObject var model: AdminSession
    @State private var selectedTab = 0
    @State private var stats: DashboardStats?
    @State private var isLoading = false

    var body: some View {
        NavigationStack {
            ZStack {
                AdminBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        BrandHeader()
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Control Center").font(.title.bold())
                                Text("REIN ADMINISTRATION").font(.caption.weight(.semibold)).tracking(1.5).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { Task { await model.signOut() } } label: {
                                Image(systemName: "rectangle.portrait.and.arrow.right").font(.title3)
                            }.buttonStyle(.bordered)
                        }
                        if let stats {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                MetricCard(title: "Active Licenses", value: stats.activeLicenses, icon: "key.fill")
                                MetricCard(title: "Expired", value: stats.expiredLicenses, icon: "clock")
                                MetricCard(title: "Devices", value: stats.registeredDevices, icon: "iphone")
                                MetricCard(title: "App Version", value: stats.latestVersion, icon: "arrow.up.circle")
                            }
                        } else {
                            Button("Load Dashboard") { Task { await loadDashboard() } }
                                .buttonStyle(AdminPrimaryButton())
                        }
                        Picker("Section", selection: $selectedTab) {
                            Text("Licenses").tag(0)
                            Text("App Updates").tag(1)
                        }.pickerStyle(.segmented)
                        if selectedTab == 0 { LicenseManagerPanel(client: model.client) }
                        else { UpdateManagerPanel(client: model.client) }
                        if let error = model.errorMessage {
                            Text(error).font(.footnote).foregroundStyle(.red)
                        }
                    }.padding(18)
                }
            }
            .navigationBarHidden(true)
            .task { await loadDashboard() }
            .refreshable { await loadDashboard() }
        }
    }

    private func loadDashboard() async {
        guard let client = model.client else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let response: DashboardStats = try await client.functions.invoke("admin-dashboard")
            stats = response
        } catch { model.errorMessage = "Dashboard: \(error.localizedDescription)" }
    }
}

struct LicenseManagerPanel: View {
    let client: SupabaseClient?
    @State private var licenses: [LicenseRow] = []
    @State private var newLabel = ""
    @State private var expiryDays = "30"
    @State private var status = "Ready"
    @State private var newLicenseKey: String?
    @State private var searchText = ""
    @State private var licenseToDelete: LicenseRow?
    @State private var showDeleteConfirmation = false

    private var filteredLicenses: [LicenseRow] {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return licenses }
        let query = searchText.lowercased()
        return licenses.filter {
            $0.label.lowercased().contains(query) ||
            $0.maskedKey.lowercased().contains(query) ||
            $0.status.lowercased().contains(query) ||
            ($0.deviceName ?? "").lowercased().contains(query) ||
            ($0.deviceID ?? "").lowercased().contains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("License Manager").font(.headline)
            HStack {
                TextField("Customer / license label", text: $newLabel).adminField()
                TextField("Days", text: $expiryDays).keyboardType(.numberPad).frame(width: 62).adminField()
            }
            Button("Generate License Key") { Task { await createLicense() } }
                .buttonStyle(AdminPrimaryButton())
            if let newLicenseKey {
                VStack(alignment: .leading, spacing: 10) {
                    Text("NEW LICENSE KEY").font(.caption.bold()).foregroundStyle(.secondary)
                    Text(newLicenseKey)
                        .font(.system(.body, design: .monospaced).weight(.semibold))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
                    Button {
                        UIPasteboard.general.string = newLicenseKey
                        status = "License key copied. Paste it where needed."
                    } label: {
                        Label("Copy License Key", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(12)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }
            Text(status).font(.caption).foregroundStyle(.secondary)
            TextField("Search label, key, status or device", text: $searchText)
                .textInputAutocapitalization(.never)
                .adminField()
            Text("\(filteredLicenses.count) license(s)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(filteredLicenses) { item in
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.label).font(.subheadline.weight(.semibold))
                            Text("\(item.maskedKey)  •  \(item.status)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            Button("Reset Device") { Task { await resetDevice(item.id) } }.font(.caption)
                            Button("Revoke") { Task { await revoke(item.id) } }.font(.caption).foregroundStyle(.red)
                            Button("Delete") {
                                licenseToDelete = item
                                showDeleteConfirmation = true
                            }.font(.caption).foregroundStyle(.red)
                        }
                    }
                    Divider().overlay(.white.opacity(0.12))
                    Group {
                        deviceInfoRow("Device ID", value: item.deviceID ?? "Not activated")
                        deviceInfoRow("Device name", value: item.deviceName ?? "—")
                        deviceInfoRow("Device model", value: item.deviceModel ?? "—")
                        deviceInfoRow("iOS version", value: item.iosVersion ?? "—")
                        deviceInfoRow("App version", value: item.appVersion ?? "—")
                        deviceInfoRow("Created", value: item.createdAt ?? "—")
                        deviceInfoRow("Expires", value: item.expiresAt ?? "No expiry")
                        deviceInfoRow("Activated", value: item.deviceActivatedAt ?? "—")
                        deviceInfoRow("Last updated", value: item.updatedAt ?? "—")
                    }
                    if let deviceID = item.deviceID, !deviceID.isEmpty {
                        Button {
                            UIPasteboard.general.string = deviceID
                            status = "Device ID copied."
                        } label: {
                            Label("Copy Device ID", systemImage: "doc.on.doc")
                                .font(.caption.weight(.semibold))
                        }.buttonStyle(.bordered)
                    }
                }
                .padding(12)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
            }
            Button("Refresh Licenses") { Task { await loadLicenses() } }.buttonStyle(.bordered)
        }
        .task { await loadLicenses() }
        .alert("Delete license permanently?", isPresented: $showDeleteConfirmation, presenting: licenseToDelete) { item in
            Button("Delete License", role: .destructive) {
                Task { await deleteLicense(item.id) }
            }
            Button("Cancel", role: .cancel) { licenseToDelete = nil }
        } message: { item in
            Text("This permanently removes the license for \(item.label). This cannot be undone.")
        }
    }

    @ViewBuilder
    private func deviceInfoRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
        }.font(.caption)
    }

    private func loadLicenses() async {
        guard let client else { return }
        do {
            let response: [LicenseRow] = try await client.functions.invoke("admin-list-licenses")
            licenses = response
        } catch { status = String(reflecting: error) }
    }
    private func createLicense() async {
        guard let client else { return }
        do {
            let body = CreateLicenseRequest(label: newLabel, expiresInDays: Int(expiryDays) ?? 30)
            let result: CreatedLicense = try await client.functions.invoke("admin-create-license", options: FunctionInvokeOptions(body: body))
            newLicenseKey = result.licenseKey
            UIPasteboard.general.string = result.licenseKey
            status = "License created and copied to clipboard."
            newLabel = ""
            await loadLicenses()
        } catch { status = "Create failed: \(error.localizedDescription)" }
    }
    private func resetDevice(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-reset-device", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "Device binding reset."
            await loadLicenses()
        } catch { status = error.localizedDescription }
    }
    private func revoke(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-revoke-license", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "License revoked."
            await loadLicenses()
        } catch { status = error.localizedDescription }
    }
    private func deleteLicense(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-delete-license", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "License permanently deleted."
            licenseToDelete = nil
            await loadLicenses()
        } catch { status = "Delete failed: \(error.localizedDescription)" }
    }
}

struct UpdateManagerPanel: View {
    let client: SupabaseClient?
    @State private var version = ""
    @State private var build = ""
    @State private var downloadURL = ""
    @State private var notes = ""
    @State private var status = "Enter the release details to publish an update."
    @State private var isPublishing = false

    private var cleanVersion: String {
        version.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var cleanBuild: String {
        build.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var buildNumber: Int? {
        guard let value = Int(cleanBuild), value > 0, value <= 2_147_483_647 else { return nil }
        return value
    }

    private var versionIsValid: Bool {
        let parts = cleanVersion.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 3 && parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
    }

    private var cleanDownloadURL: String {
        downloadURL.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var downloadURLIsValid: Bool {
        guard let url = URL(string: cleanDownloadURL),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else { return false }
        return true
    }

    private var formIsValid: Bool {
        versionIsValid && buildNumber != nil && downloadURLIsValid
    }

    private var statusColor: Color {
        if status.hasPrefix("Published") { return .green }
        if status.hasPrefix("Publish failed") { return .red }
        return .secondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("App Update Manager").font(.headline)

            VStack(alignment: .leading, spacing: 5) {
                TextField("Version (e.g. 1.2.0)", text: $version)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .adminField()
                if !cleanVersion.isEmpty && !versionIsValid {
                    validationMessage("Use three numeric parts, such as 1.2.0.")
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                TextField("Build number", text: $build)
                    .keyboardType(.numberPad)
                    .adminField()
                if !cleanBuild.isEmpty && buildNumber == nil {
                    validationMessage("Build must be a whole number from 1 to 2147483647.")
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                TextField("Direct HTTPS link to the signed IPA", text: $downloadURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .adminField()
                if cleanDownloadURL.isEmpty {
                    validationMessage("Required: paste the public direct download link for the signed .ipa file.")
                } else if !downloadURLIsValid {
                    validationMessage("The IPA link must be a valid HTTPS URL.")
                }
            }

            Text("Minimum required version is automatically set to this release version for every user and device.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Use a permanent, publicly downloadable link to the signed IPA. A temporary Actions artifact URL may expire or require a GitHub login.")
                .font(.caption2)
                .foregroundStyle(.secondary)

            TextEditor(text: $notes)
                .frame(minHeight: 90)
                .padding(8)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 11))

            Button {
                Task { await publish() }
            } label: {
                HStack(spacing: 8) {
                    if isPublishing { ProgressView().tint(.white) }
                    Text(isPublishing ? "Publishing..." : "Publish Update")
                }
            }
            .buttonStyle(AdminPrimaryButton())
            .disabled(isPublishing || !formIsValid)
            .opacity(isPublishing || !formIsValid ? 0.55 : 1)

            Text(status)
                .font(.caption)
                .foregroundStyle(statusColor)
                .textSelection(.enabled)
        }
    }

    @ViewBuilder
    private func validationMessage(_ message: String) -> some View {
        Text(message)
            .font(.caption2)
            .foregroundStyle(.red)
    }

    private func publish() async {
        guard let client else {
            status = "Publish failed: Admin session is unavailable. Sign in again."
            return
        }
        guard formIsValid, let buildNumber else {
            status = "Publish failed: correct the highlighted version, build, and IPA URL fields."
            return
        }

        isPublishing = true
        status = "Publishing release..."
        defer { isPublishing = false }

        do {
            let session = try await client.auth.session
            guard let endpoint = URL(string: "\(AdminBackendConfig.projectURL)/functions/v1/admin-publish-update") else {
                status = "Publish failed: invalid update service URL."
                return
            }

            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.timeoutInterval = 30
            request.setValue(AdminBackendConfig.publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(
                PublishUpdateRequest(
                    version: cleanVersion,
                    build: buildNumber,
                    downloadURL: cleanDownloadURL,
                    releaseNotes: String(notes.prefix(5000))
                )
            )

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                status = "Publish failed: update service returned an invalid response."
                return
            }

            guard (200...299).contains(http.statusCode) else {
                let detail = Self.serverErrorMessage(from: data)
                status = "Publish failed (HTTP \(http.statusCode)): \(detail)"
                return
            }

            let result = try JSONDecoder().decode(PublishSuccess.self, from: data)
            guard result.success else {
                status = "Publish failed: the server did not confirm the release."
                return
            }
            status = "Published v\(cleanVersion) (build \(buildNumber)). Minimum required version is now v\(cleanVersion) for all users."
        } catch {
            status = "Publish failed: \(error.localizedDescription)"
        }
    }

    private static func serverErrorMessage(from data: Data) -> String {
        if let payload = try? JSONDecoder().decode(PublishErrorResponse.self, from: data),
           let message = payload.error, !message.isEmpty {
            return message
        }
        let raw = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? "The server rejected the request without an error message." : String(raw.prefix(300))
    }
}

private struct PublishErrorResponse: Decodable {
    let error: String?
}

struct ActionSuccess: Decodable { let success: Bool }
struct PublishSuccess: Decodable { let success: Bool; let releaseID: String; enum CodingKeys: String, CodingKey { case success; case releaseID = "release_id" } }

struct DashboardStats: Decodable {
    let activeLicenses: Int
    let expiredLicenses: Int
    let registeredDevices: Int
    let latestVersion: String
    enum CodingKeys: String, CodingKey {
        case activeLicenses = "active_licenses"
        case expiredLicenses = "expired_licenses"
        case registeredDevices = "registered_devices"
        case latestVersion = "latest_version"
    }
}
struct LicenseRow: Decodable, Identifiable {
    let id: String
    let label: String
    let maskedKey: String
    let status: String
    let deviceID: String?
    let deviceModel: String?
    let deviceName: String?
    let iosVersion: String?
    let appVersion: String?
    let deviceActivatedAt: String?
    let updatedAt: String?
    let expiresAt: String?
    let createdAt: String?
    enum CodingKeys: String, CodingKey {
        case id, label, status
        case maskedKey = "masked_key"
        case deviceID = "device_id"
        case deviceModel = "device_model"
        case deviceName = "device_name"
        case iosVersion = "ios_version"
        case appVersion = "app_version"
        case deviceActivatedAt = "device_activated_at"
        case updatedAt = "updated_at"
        case expiresAt = "expires_at"
        case createdAt = "created_at"
    }
}
struct CreateLicenseRequest: Encodable { let label: String; let expiresInDays: Int; enum CodingKeys: String, CodingKey { case label; case expiresInDays = "expires_in_days" } }
struct CreatedLicense: Decodable { let licenseKey: String; enum CodingKeys: String, CodingKey { case licenseKey = "license_key" } }
struct LicenseActionRequest: Encodable { let licenseID: String; enum CodingKeys: String, CodingKey { case licenseID = "license_id" } }
struct PublishUpdateRequest: Encodable {
    let version: String; let build: Int; let downloadURL: String; let releaseNotes: String
    enum CodingKeys: String, CodingKey { case version, build; case downloadURL = "download_url"; case releaseNotes = "release_notes" }
}

struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 10) {
            ZStack { RoundedRectangle(cornerRadius: 12).fill(Color.red).frame(width: 42, height: 42); Image(systemName: "shield.lefthalf.filled").font(.title2.bold()).foregroundStyle(.white) }
            VStack(alignment: .leading, spacing: 1) {
                Text("REIN").font(.title3.bold()).tracking(2)
                Text("ADMIN").font(.caption2.weight(.bold)).tracking(2.5).foregroundStyle(.red)
            }
        }
    }
}
struct AdminBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.055, green: 0.06, blue: 0.075), Color(red: 0.10, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
    }
}
struct MetricCard: View {
    let title: String; let value: String; let icon: String
    init(title: String, value: Int, icon: String) { self.title = title; self.value = String(value); self.icon = icon }
    init(title: String, value: String, icon: String) { self.title = title; self.value = value; self.icon = icon }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).foregroundStyle(.red)
            Text(value).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 15))
    }
}
struct AdminPrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Color(red: 0.82, green: 0.08, blue: 0.13).opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 12))
    }
}
extension View {
    func adminField() -> some View {
        self.padding(13).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.08), lineWidth: 1))
    }
}
