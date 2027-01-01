import SwiftUI
import Supabase
import UIKit
import AVFoundation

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
    @State private var showPassword = false
    @AppStorage("rein.admin.rememberMe") private var rememberMe = true

    var body: some View {
        ZStack {
            AdminBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandHeader().padding(.top, 28)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SECURE ACCESS").font(.caption.weight(.bold)).tracking(2.2).foregroundStyle(AdminPalette.crimson)
                        Text("Welcome back.").font(.system(size: 32, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Text("Sign in to manage REIN licenses and releases.").font(.subheadline).foregroundStyle(AdminPalette.muted)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("ADMIN EMAIL").font(.caption2.weight(.bold)).tracking(1.3).foregroundStyle(AdminPalette.muted)
                            HStack(spacing: 10) {
                                Image(systemName: "envelope").foregroundStyle(AdminPalette.crimson)
                                TextField("admin@example.com", text: $email)
                                    .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                                    .autocorrectionDisabled().textContentType(.username).foregroundStyle(.white)
                            }.adminField()
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("PASSWORD").font(.caption2.weight(.bold)).tracking(1.3).foregroundStyle(AdminPalette.muted)
                            HStack(spacing: 10) {
                                Image(systemName: "lock").foregroundStyle(AdminPalette.crimson)
                                Group {
                                    if showPassword {
                                        TextField("Enter your password", text: $password).textContentType(.password)
                                    } else {
                                        SecureField("Enter your password", text: $password).textContentType(.password)
                                    }
                                }
                                .textInputAutocapitalization(.never).autocorrectionDisabled().foregroundStyle(.white)
                                Button {
                                    AdminSounds.play(.click)
                                    showPassword.toggle()
                                } label: {
                                    Image(systemName: showPassword ? "eye.slash" : "eye").foregroundStyle(AdminPalette.muted)
                                }.buttonStyle(.plain)
                            }.adminField()
                        }
                        Toggle(isOn: $rememberMe) {
                            Text("Remember this device").font(.subheadline).foregroundStyle(AdminPalette.muted)
                        }.tint(AdminPalette.crimson)

                        if let error = model.errorMessage {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote).foregroundStyle(Color(red: 1, green: 0.42, blue: 0.46))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button {
                            AdminSounds.play(.click)
                            Task {
                                await model.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
                                AdminSounds.play(model.session == nil ? .failure : .success)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                if model.isLoading { ProgressView().tint(.white) }
                                Text(model.isLoading ? "AUTHENTICATING..." : "SIGN IN").tracking(1.2)
                                Spacer()
                                Image(systemName: "arrow.right")
                            }
                        }
                        .buttonStyle(AdminPrimaryButton())
                        .disabled(model.isLoading || email.isEmpty || password.isEmpty)
                        .opacity(model.isLoading || email.isEmpty || password.isEmpty ? 0.62 : 1)
                    }
                    .padding(20)
                    .glassPanel()

                    HStack(spacing: 7) {
                        Image(systemName: "shield.lefthalf.filled")
                        Text("Protected by Supabase Authentication")
                    }
                    .font(.caption2).foregroundStyle(AdminPalette.muted)
                    .frame(maxWidth: .infinity).padding(.bottom, 28)
                }
                .frame(maxWidth: 520).padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
            }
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
                        HStack {
                            BrandHeader()
                            Spacer()
                            Button {
                                AdminSounds.play(.click)
                                Task { await model.signOut() }
                            } label: {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                    .font(.headline).foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.1), lineWidth: 1))
                            }.buttonStyle(.plain)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("COMMAND CENTER").font(.caption.weight(.bold)).tracking(2).foregroundStyle(AdminPalette.crimson)
                            Text("License overview").font(.system(size: 29, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            Text("Monitor keys, devices and app releases.").font(.subheadline).foregroundStyle(AdminPalette.muted)
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Label("LIVE OVERVIEW", systemImage: "chart.bar.xaxis")
                                    .font(.caption.weight(.bold)).tracking(1.1).foregroundStyle(AdminPalette.muted)
                                Spacer()
                                Button {
                                    AdminSounds.play(.click)
                                    Task { await loadDashboard() }
                                } label: {
                                    Label("Refresh", systemImage: "arrow.clockwise")
                                        .font(.caption.weight(.semibold)).foregroundStyle(.white)
                                }.buttonStyle(.plain)
                            }

                            if let stats {
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                    MetricCard(title: "Total Keys", value: stats.totalLicenses ?? (stats.activeLicenses + stats.expiredLicenses), icon: "key.fill", accent: AdminPalette.violet)
                                    MetricCard(title: "Active", value: stats.activeLicenses, icon: "checkmark.shield.fill", accent: AdminPalette.crimson)
                                    MetricCard(title: "Expired", value: stats.expiredLicenses, icon: "clock.fill", accent: Color.orange)
                                    MetricCard(title: "Lifetime", value: stats.lifetimeLicenses ?? 0, icon: "infinity", accent: Color.cyan)
                                    MetricCard(title: "Devices", value: stats.registeredDevices, icon: "iphone", accent: AdminPalette.violet)
                                    MetricCard(title: "App Version", value: stats.latestVersion, icon: "arrow.up.circle.fill", accent: AdminPalette.crimson)
                                }
                            } else if isLoading {
                                HStack(spacing: 10) {
                                    ProgressView().tint(AdminPalette.crimson)
                                    Text("Loading live dashboard...").font(.subheadline).foregroundStyle(AdminPalette.muted)
                                }.frame(maxWidth: .infinity, minHeight: 100)
                            } else {
                                Button("Load Dashboard") {
                                    AdminSounds.play(.click)
                                    Task { await loadDashboard() }
                                }.buttonStyle(AdminPrimaryButton())
                            }
                        }
                        .padding(16).glassPanel()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("MANAGEMENT").font(.caption.weight(.bold)).tracking(1.5).foregroundStyle(AdminPalette.muted)
                            Picker("Section", selection: $selectedTab) {
                                Text("Licenses").tag(0)
                                Text("App Updates").tag(1)
                                Text("Settings").tag(2)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: selectedTab) { _ in AdminSounds.play(.click) }

                            Group {
                                if selectedTab == 0 {
                                    LicenseManagerPanel(client: model.client)
                                } else if selectedTab == 1 {
                                    UpdateManagerPanel(client: model.client)
                                } else {
                                    AdminSettingsPanel(model: model)
                                }
                            }.transition(.opacity)
                        }

                        if let error = model.errorMessage {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote).foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 34)
                    .frame(maxWidth: 760).frame(maxWidth: .infinity)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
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
            model.errorMessage = nil
        } catch {
            model.errorMessage = "Dashboard: \(error.localizedDescription)"
        }
    }
}

enum LicenseDuration: String, CaseIterable, Identifiable {
    case oneDay = "1_day"
    case threeDays = "3_days"
    case sevenDays = "7_days"
    case thirtyDays = "30_days"
    case lifetime = "lifetime"
    case customHours = "custom_hours"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .oneDay: return "1 Day"
        case .threeDays: return "3 Days"
        case .sevenDays: return "7 Days"
        case .thirtyDays: return "30 Days"
        case .lifetime: return "Lifetime"
        case .customHours: return "Custom Hours"
        }
    }
}

struct LicenseManagerPanel: View {
    let client: SupabaseClient?
    @State private var licenses: [LicenseRow] = []
    @State private var newLabel = ""
    @State private var duration: LicenseDuration = .thirtyDays
    @State private var customHours = "24"
    @State private var status = "Ready to create a license."
    @State private var newLicenseKey: String?
    @State private var searchText = ""
    @State private var licenseToDelete: LicenseRow?
    @State private var showDeleteConfirmation = false
    @State private var isCreating = false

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

    private var parsedCustomHours: Int? { Int(customHours.trimmingCharacters(in: .whitespacesAndNewlines)) }
    private var durationIsValid: Bool {
        duration != .customHours || (parsedCustomHours.map { (1...87600).contains($0) } ?? false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Generate License").font(.headline).foregroundStyle(.white)
                        Text("Create a secure key for a customer.").font(.caption).foregroundStyle(AdminPalette.muted)
                    }
                    Spacer()
                    Image(systemName: "key.horizontal.fill").font(.title2).foregroundStyle(AdminPalette.crimson)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("CUSTOMER LABEL").font(.caption2.weight(.bold)).tracking(1.1).foregroundStyle(AdminPalette.muted)
                    TextField("Customer name or note", text: $newLabel).adminField()
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("LICENSE DURATION").font(.caption2.weight(.bold)).tracking(1.1).foregroundStyle(AdminPalette.muted)
                    Picker("Duration", selection: $duration) {
                        ForEach(LicenseDuration.allCases) { item in Text(item.title).tag(item) }
                    }
                    .pickerStyle(.menu).tint(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.1), lineWidth: 1))

                    if duration == .lifetime {
                        Label("This key will not expire.", systemImage: "infinity")
                            .font(.caption).foregroundStyle(Color.cyan)
                    } else if duration == .customHours {
                        TextField("Hours (1–87,600)", text: $customHours).keyboardType(.numberPad).adminField()
                        if !durationIsValid {
                            Text("Enter a whole number from 1 to 87,600 hours.").font(.caption2).foregroundStyle(.red)
                        }
                    }
                }

                Button {
                    AdminSounds.play(.click)
                    Task { await createLicense() }
                } label: {
                    HStack {
                        if isCreating { ProgressView().tint(.white) }
                        Text(isCreating ? "GENERATING..." : "GENERATE LICENSE KEY")
                        Spacer()
                        Image(systemName: "plus")
                    }
                }
                .buttonStyle(AdminPrimaryButton())
                .disabled(isCreating || !durationIsValid)
                .opacity(isCreating || !durationIsValid ? 0.6 : 1)

                if let newLicenseKey {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("NEW LICENSE KEY").font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(AdminPalette.muted)
                        Text(newLicenseKey)
                            .font(.system(.body, design: .monospaced).weight(.semibold))
                            .foregroundStyle(.white).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(13).background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 11))
                        Button {
                            UIPasteboard.general.string = newLicenseKey
                            status = "License key copied to clipboard."
                            AdminSounds.play(.copy)
                        } label: {
                            Label("Copy License Key", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(AdminPalette.crimson)
                    }
                    .padding(13)
                    .background(AdminPalette.crimson.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(AdminPalette.crimson.opacity(0.25), lineWidth: 1))
                }

                Text(status)
                    .font(.caption)
                    .foregroundStyle(status.lowercased().contains("failed") ? Color.red : (status.lowercased().contains("created") || status.lowercased().contains("copied") ? Color.green : AdminPalette.muted))
                    .textSelection(.enabled)
            }
            .padding(17).glassPanel()

            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("License Directory").font(.headline).foregroundStyle(.white)
                        Text("\(filteredLicenses.count) key(s) shown").font(.caption).foregroundStyle(AdminPalette.muted)
                    }
                    Spacer()
                    Button {
                        AdminSounds.play(.click)
                        Task { await loadLicenses() }
                    } label: {
                        Image(systemName: "arrow.clockwise").foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 11))
                    }.buttonStyle(.plain)
                }

                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass").foregroundStyle(AdminPalette.muted)
                    TextField("Search label, key, status or device", text: $searchText)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().foregroundStyle(.white)
                }.adminField()

                if licenses.isEmpty {
                    Text("No licenses returned yet. Pull to refresh or check your admin permissions.")
                        .font(.caption).foregroundStyle(AdminPalette.muted).padding(.vertical, 10)
                }

                ForEach(filteredLicenses) { item in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.label.isEmpty ? "Unassigned" : item.label).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                                Text(item.maskedKey).font(.system(.caption, design: .monospaced)).foregroundStyle(AdminPalette.muted).textSelection(.enabled)
                            }
                            Spacer()
                            Text(item.status.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .rounded)).tracking(0.8)
                                .foregroundStyle(item.status == "active" ? Color.green : (item.status == "expired" ? Color.orange : Color.red))
                                .padding(.horizontal, 8).padding(.vertical, 5)
                                .background(.white.opacity(0.06), in: Capsule())
                        }
                        Divider().overlay(.white.opacity(0.12))
                        deviceInfoRow("Device", value: item.deviceName ?? "Not activated")
                        deviceInfoRow("Model", value: item.deviceModel ?? "—")
                        deviceInfoRow("Expires", value: item.expiresAt ?? "Lifetime / No expiry")
                        deviceInfoRow("Created", value: item.createdAt ?? "—")
                        deviceInfoRow("Last updated", value: item.updatedAt ?? "—")
                        HStack(spacing: 8) {
                            Button {
                                AdminSounds.play(.click)
                                Task { await resetDevice(item.id) }
                            } label: { Label("Reset", systemImage: "arrow.counterclockwise") }
                            .buttonStyle(.bordered).tint(AdminPalette.violet)
                            Button {
                                AdminSounds.play(.revoke)
                                Task { await revoke(item.id) }
                            } label: { Label("Revoke", systemImage: "slash.circle") }
                            .buttonStyle(.bordered).tint(.red)
                            Spacer()
                            Button {
                                licenseToDelete = item
                                showDeleteConfirmation = true
                                AdminSounds.play(.click)
                            } label: {
                                Image(systemName: "trash").foregroundStyle(.red)
                                    .frame(width: 36, height: 34)
                                    .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(13).glassPanel(cornerRadius: 15)
                }
            }
            .padding(16).glassPanel()
        }
        .task { await loadLicenses() }
        .alert("Delete license permanently?", isPresented: $showDeleteConfirmation, presenting: licenseToDelete) { item in
            Button("Delete License", role: .destructive) {
                AdminSounds.play(.revoke)
                Task { await deleteLicense(item.id) }
            }
            Button("Cancel", role: .cancel) { licenseToDelete = nil }
        } message: { item in
            Text("This permanently removes the license for \(item.label). This cannot be undone.")
        }
    }

    @ViewBuilder
    private func deviceInfoRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title).foregroundStyle(AdminPalette.muted)
            Spacer(minLength: 8)
            Text(value).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.trailing).textSelection(.enabled)
        }.font(.caption)
    }

    private func loadLicenses() async {
        guard let client else { return }
        do {
            let response: [LicenseRow] = try await client.functions.invoke("admin-list-licenses")
            licenses = response
            status = "License list refreshed."
        } catch {
            status = "Load failed: \(error.localizedDescription)"
            AdminSounds.play(.failure)
        }
    }

    private func createLicense() async {
        guard let client else { return }
        guard durationIsValid else { status = "Enter a valid custom hour duration."; return }
        isCreating = true
        defer { isCreating = false }
        do {
            let body = CreateLicenseRequest(
                label: newLabel,
                duration: duration.rawValue,
                expiresInHours: duration == .customHours ? parsedCustomHours : nil
            )
            let result: CreatedLicense = try await client.functions.invoke("admin-create-license", options: FunctionInvokeOptions(body: body))
            newLicenseKey = result.licenseKey
            UIPasteboard.general.string = result.licenseKey
            status = "\(duration.title) license created and copied."
            newLabel = ""
            AdminSounds.play(.generated)
            await loadLicenses()
        } catch {
            status = "Create failed: \(error.localizedDescription)"
            AdminSounds.play(.failure)
        }
    }

    private func resetDevice(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-reset-device", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "Device binding reset."
            AdminSounds.play(.notice)
            await loadLicenses()
        } catch {
            status = "Reset failed: \(error.localizedDescription)"
            AdminSounds.play(.failure)
        }
    }

    private func revoke(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-revoke-license", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "License revoked."
            AdminSounds.play(.revoke)
            await loadLicenses()
        } catch {
            status = "Revoke failed: \(error.localizedDescription)"
            AdminSounds.play(.failure)
        }
    }

    private func deleteLicense(_ id: String) async {
        guard let client else { return }
        do {
            let _: ActionSuccess = try await client.functions.invoke("admin-delete-license", options: FunctionInvokeOptions(body: LicenseActionRequest(licenseID: id)))
            status = "License permanently deleted."
            licenseToDelete = nil
            AdminSounds.play(.revoke)
            await loadLicenses()
        } catch {
            status = "Delete failed: \(error.localizedDescription)"
            AdminSounds.play(.failure)
        }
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
    let totalLicenses: Int?
    let lifetimeLicenses: Int?
    enum CodingKeys: String, CodingKey {
        case activeLicenses = "active_licenses"
        case expiredLicenses = "expired_licenses"
        case registeredDevices = "registered_devices"
        case latestVersion = "latest_version"
        case totalLicenses = "total_licenses"
        case lifetimeLicenses = "lifetime_licenses"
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
struct CreateLicenseRequest: Encodable {
    let label: String
    let duration: String
    let expiresInHours: Int?
    enum CodingKeys: String, CodingKey {
        case label, duration
        case expiresInHours = "expires_in_hours"
    }
}
struct CreatedLicense: Decodable { let licenseKey: String; enum CodingKeys: String, CodingKey { case licenseKey = "license_key" } }
struct LicenseActionRequest: Encodable { let licenseID: String; enum CodingKeys: String, CodingKey { case licenseID = "license_id" } }
struct PublishUpdateRequest: Encodable {
    let version: String; let build: Int; let downloadURL: String; let releaseNotes: String
    enum CodingKeys: String, CodingKey { case version, build; case downloadURL = "download_url"; case releaseNotes = "release_notes" }
}

private enum AdminPalette {
    static let crimson = Color(red: 0.96, green: 0.16, blue: 0.24)
    static let violet = Color(red: 0.55, green: 0.39, blue: 0.98)
    static let muted = Color.white.opacity(0.58)
    static let ink = Color(red: 0.025, green: 0.025, blue: 0.045)
}

struct AdminSettingsPanel: View {
    @ObservedObject var model: AdminSession
    @AppStorage("rein.admin.soundEffects") private var soundsEnabled = true
    @AppStorage("rein.admin.soundVolume") private var soundVolume = 0.72

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Experience").font(.headline).foregroundStyle(.white)
                Text("Control interface feedback and sound effects.").font(.caption).foregroundStyle(AdminPalette.muted)
            }
            Toggle(isOn: $soundsEnabled) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("All sound effects").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Text("Tap, login, generate, copy, revoke and alerts.").font(.caption2).foregroundStyle(AdminPalette.muted)
                }
            }.tint(AdminPalette.crimson)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Sound volume").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Spacer()
                    Text("\(Int(soundVolume * 100))%").font(.caption.monospacedDigit()).foregroundStyle(AdminPalette.muted)
                }
                Slider(value: $soundVolume, in: 0...1).tint(AdminPalette.crimson).disabled(!soundsEnabled)
                Button { AdminSounds.play(.success) } label: {
                    Label("Test sound", systemImage: "speaker.wave.2.fill").font(.caption.weight(.semibold))
                }.buttonStyle(.bordered).tint(AdminPalette.violet).disabled(!soundsEnabled)
            }

            Divider().overlay(.white.opacity(0.12))
            VStack(alignment: .leading, spacing: 6) {
                Label("Account security", systemImage: "lock.shield.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Text("Sign-in is handled by Supabase Auth. Administrative actions are checked by the protected REIN Admin Edge Functions.")
                    .font(.caption).foregroundStyle(AdminPalette.muted).fixedSize(horizontal: false, vertical: true)
            }
            Button {
                AdminSounds.play(.click)
                Task { await model.signOut() }
            } label: {
                Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right").frame(maxWidth: .infinity)
            }.buttonStyle(.bordered).tint(.red)
        }
        .padding(17).glassPanel()
    }
}

struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15)
                    .fill(LinearGradient(colors: [AdminPalette.crimson, Color(red: 0.48, green: 0.04, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 48, height: 48)
                    .shadow(color: AdminPalette.crimson.opacity(0.38), radius: 14, y: 5)
                Image(systemName: "shield.lefthalf.filled").font(.system(size: 23, weight: .bold)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("REIN").font(.system(size: 21, weight: .black, design: .rounded)).tracking(2.4).foregroundStyle(.white)
                Text("ADMIN CONSOLE").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(2.1).foregroundStyle(AdminPalette.crimson)
            }
        }
    }
}

struct AdminBackground: View {
    @State private var drift = false
    var body: some View {
        ZStack {
            AdminPalette.ink
            LinearGradient(
                colors: [Color(red: 0.055, green: 0.045, blue: 0.075), Color(red: 0.035, green: 0.025, blue: 0.045), Color(red: 0.06, green: 0.025, blue: 0.045)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(RadialGradient(colors: [AdminPalette.crimson.opacity(0.28), .clear], center: .center, startRadius: 2, endRadius: 220))
                .frame(width: 440, height: 440).blur(radius: 30)
                .offset(x: drift ? 155 : -145, y: drift ? -230 : -100)
            Circle()
                .fill(RadialGradient(colors: [AdminPalette.violet.opacity(0.2), .clear], center: .center, startRadius: 2, endRadius: 230))
                .frame(width: 460, height: 460).blur(radius: 35)
                .offset(x: drift ? -160 : 130, y: drift ? 310 : 180)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    let accent: Color

    init(title: String, value: Int, icon: String, accent: Color) {
        self.title = title; self.value = String(value); self.icon = icon; self.accent = accent
    }
    init(title: String, value: String, icon: String, accent: Color) {
        self.title = title; self.value = value; self.icon = icon; self.accent = accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundStyle(accent)
                    .frame(width: 32, height: 32).background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
                Spacer()
                Circle().fill(accent.opacity(0.8)).frame(width: 5, height: 5)
            }
            Text(value).font(.system(size: 25, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.65)
            Text(title).font(.caption).foregroundStyle(AdminPalette.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .padding(13).glassPanel(cornerRadius: 15)
    }
}

struct AdminPrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(.white).frame(maxWidth: .infinity)
            .padding(.vertical, 15).padding(.horizontal, 16)
            .background(
                LinearGradient(colors: [AdminPalette.crimson, Color(red: 0.65, green: 0.035, blue: 0.15)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 13)
            )
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(.white.opacity(0.18), lineWidth: 1))
            .shadow(color: AdminPalette.crimson.opacity(configuration.isPressed ? 0.12 : 0.28), radius: configuration.isPressed ? 5 : 14, y: 5)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private extension View {
    func glassPanel(cornerRadius: CGFloat = 20) -> some View {
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(LinearGradient(colors: [.white.opacity(0.19), AdminPalette.crimson.opacity(0.16), .white.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: AdminPalette.crimson.opacity(0.09), radius: 18, y: 9)
    }

    func adminField() -> some View {
        self.padding(13)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.11), lineWidth: 1))
            .tint(AdminPalette.crimson)
    }
}

@MainActor
private enum AdminSounds {
    enum Cue { case click, success, failure, generated, copy, revoke, notice }
    private static var player: AVAudioPlayer?

    static func play(_ cue: Cue) {
        let defaults = UserDefaults.standard
        let enabled = defaults.object(forKey: "rein.admin.soundEffects") as? Bool ?? true
        guard enabled else { return }
        let volume = defaults.object(forKey: "rein.admin.soundVolume") == nil ? 0.72 : defaults.double(forKey: "rein.admin.soundVolume")
        guard volume > 0 else { return }

        let notes: [(Double, Double)]
        switch cue {
        case .click: notes = [(740, 0.035)]
        case .success: notes = [(560, 0.075), (760, 0.075), (980, 0.12)]
        case .failure: notes = [(360, 0.09), (250, 0.14)]
        case .generated: notes = [(620, 0.06), (790, 0.07), (1040, 0.13)]
        case .copy: notes = [(880, 0.055), (1120, 0.07)]
        case .revoke: notes = [(500, 0.07), (360, 0.09), (260, 0.12)]
        case .notice: notes = [(680, 0.06), (860, 0.08)]
        }

        do {
            player?.stop()
            player = try AVAudioPlayer(data: makeWave(notes))
            player?.volume = Float(min(1, max(0, volume)))
            player?.prepareToPlay()
            player?.play()
        } catch {
            // Audio is optional; the admin action must never fail because sound could not play.
        }
    }

    private static func makeWave(_ notes: [(Double, Double)]) -> Data {
        let sampleRate = 22050.0
        var pcm = Data()
        for (frequency, duration) in notes {
            let count = max(1, Int(sampleRate * duration))
            for index in 0..<count {
                let attack = min(1.0, Double(index) / 280.0)
                let release = min(1.0, Double(count - index) / 520.0)
                let envelope = min(attack, release)
                let value = sin(2.0 * Double.pi * frequency * Double(index) / sampleRate) * 0.22 * envelope
                let signed = Int16(max(-1.0, min(1.0, value)) * 32767.0)
                let bits = UInt16(bitPattern: signed)
                pcm.append(UInt8(bits & 0x00ff))
                pcm.append(UInt8((bits >> 8) & 0x00ff))
            }
            pcm.append(contentsOf: [UInt8](repeating: 0, count: 900))
        }

        var wave = Data()
        wave.append(contentsOf: Array("RIFF".utf8))
        appendUInt32(UInt32(36 + pcm.count), to: &wave)
        wave.append(contentsOf: Array("WAVEfmt ".utf8))
        appendUInt32(16, to: &wave)
        appendUInt16(1, to: &wave)
        appendUInt16(1, to: &wave)
        appendUInt32(UInt32(sampleRate), to: &wave)
        appendUInt32(UInt32(sampleRate) * 2, to: &wave)
        appendUInt16(2, to: &wave)
        appendUInt16(16, to: &wave)
        wave.append(contentsOf: Array("data".utf8))
        appendUInt32(UInt32(pcm.count), to: &wave)
        wave.append(pcm)
        return wave
    }

    private static func appendUInt16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0x00ff))
        data.append(UInt8((value >> 8) & 0x00ff))
    }
    private static func appendUInt32(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0x000000ff))
        data.append(UInt8((value >> 8) & 0x000000ff))
        data.append(UInt8((value >> 16) & 0x000000ff))
        data.append(UInt8((value >> 24) & 0x000000ff))
    }
}