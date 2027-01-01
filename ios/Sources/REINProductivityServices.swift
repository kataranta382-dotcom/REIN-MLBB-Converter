import Foundation
import SwiftUI
import ActivityKit
import UserNotifications

@available(iOS 16.1, *)
@MainActor
enum REINLiveActivityController {
    private static var currentActivity: Activity<REINConversionActivityAttributes>?

    static func start(inputName: String, progress: Double, phase: String) async {
        guard #available(iOS 16.1, *),
              ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let attributes = REINConversionActivityAttributes(inputName: inputName)
        let state = REINConversionActivityAttributes.ContentState(
            progress: progress,
            phase: phase,
            elapsedSeconds: 0
        )

        do {
            if let existing = currentActivity ?? Activity<REINConversionActivityAttributes>.activities.first {
                await existing.end(using: nil, dismissalPolicy: .immediate)
            }
            currentActivity = try Activity.request(
                attributes: attributes,
                contentState: state,
                pushType: nil
            )
        } catch {
            // Live Activity is optional. The in-app progress UI remains available.
        }
    }

    static func update(progress: Double, phase: String, elapsedSeconds: Int) async {
        guard #available(iOS 16.1, *),
              let activity = currentActivity ?? Activity<REINConversionActivityAttributes>.activities.first else {
            return
        }
        let state = REINConversionActivityAttributes.ContentState(
            progress: progress,
            phase: phase,
            elapsedSeconds: elapsedSeconds
        )
        await activity.update(using: state)
        currentActivity = activity
    }

    static func end(phase: String, progress: Double, elapsedSeconds: Int) async {
        guard #available(iOS 16.1, *),
              let activity = currentActivity ?? Activity<REINConversionActivityAttributes>.activities.first else {
            return
        }
        let state = REINConversionActivityAttributes.ContentState(
            progress: progress,
            phase: phase,
            elapsedSeconds: elapsedSeconds
        )
        await activity.end(using: state, dismissalPolicy: .after(Date().addingTimeInterval(8)))
        currentActivity = nil
    }
}

struct REINConversionHistoryEntry: Codable, Identifiable {
    var id: String
    var completedAt: Date
    var sourceName: String
    var outcome: String
    var outputPaths: [String]
    var elapsedSeconds: Int
    var message: String
    var sourcePath: String?
    var zipOutput: Bool?
    var make3105: Bool?
    var make5013: Bool?
    var makeWorkspace: Bool?
    var wasSkinFlow: Bool?

    init(
        sourceName: String,
        outcome: String,
        outputPaths: [String],
        elapsedSeconds: Int,
        message: String,
        sourcePath: String? = nil,
        zipOutput: Bool? = nil,
        make3105: Bool? = nil,
        make5013: Bool? = nil,
        makeWorkspace: Bool? = nil,
        wasSkinFlow: Bool? = nil
    ) {
        self.id = UUID().uuidString
        self.completedAt = Date()
        self.sourceName = sourceName
        self.outcome = outcome
        self.outputPaths = outputPaths
        self.elapsedSeconds = max(0, elapsedSeconds)
        self.message = message
        self.sourcePath = sourcePath
        self.zipOutput = zipOutput
        self.make3105 = make3105
        self.make5013 = make5013
        self.makeWorkspace = makeWorkspace
        self.wasSkinFlow = wasSkinFlow
    }
}

enum REINConversionHistoryStore {
    private static var historyURL: URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        return support
            .appendingPathComponent("REINConversion", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    static func load() -> [REINConversionHistoryEntry] {
        guard let data = try? Data(contentsOf: historyURL),
              let entries = try? JSONDecoder().decode([REINConversionHistoryEntry].self, from: data) else {
            return []
        }
        return entries.sorted { $0.completedAt > $1.completedAt }
    }

    static func append(_ entry: REINConversionHistoryEntry) {
        var entries = load()
        entries.insert(entry, at: 0)
        entries = Array(entries.prefix(100))
        do {
            try FileManager.default.createDirectory(
                at: historyURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(entries).write(to: historyURL, options: .atomic)
        } catch {
            // History is best-effort and must never interrupt conversion.
        }
    }
}

final class REINCompletionNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}

enum REINCompletionNotifier {
    private static let delegate = REINCompletionNotificationDelegate()
    private static let center = UNUserNotificationCenter.current()

    static func configure() {
        center.delegate = delegate
    }

    static func requestAuthorizationIfNeeded() {
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    static func send(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "rein-conversion-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        center.add(request)
    }
}

struct REINConversionHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    var onRetry: ((REINConversionHistoryEntry) -> Void)? = nil
    @State private var entries = REINConversionHistoryStore.load()
    @State private var shareURLs: [URL] = []
    @State private var isShowingShare = false

    private let accent = Color(red: 0.65, green: 0.43, blue: 1.0)
    private let panel = Color(red: 0.10, green: 0.095, blue: 0.13)

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    if entries.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 34))
                                .foregroundColor(accent)
                            Text("NO CONVERSION HISTORY")
                                .font(.system(size: 13, weight: .black))
                                .foregroundColor(.white)
                            Text("Completed and failed conversions will appear here.")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.65))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(28)
                    } else {
                        ForEach(entries) { entry in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Text(entry.sourceName)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                    Spacer()
                                    Text(entry.outcome.uppercased())
                                        .font(.system(size: 9, weight: .black))
                                        .foregroundColor(entry.outcome == "Success" ? .green : .orange)
                                }
                                Text(entry.completedAt.formatted(date: .abbreviated, time: .shortened) + "  •  " + "\(entry.elapsedSeconds)s")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.62))
                                Text(entry.message)
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.78))
                                if !entry.outputPaths.isEmpty {
                                    ForEach(entry.outputPaths, id: \.self) { path in
                                        HStack(spacing: 6) {
                                            Image(systemName: "doc.fill")
                                                .foregroundColor(accent)
                                            Text(URL(fileURLWithPath: path).lastPathComponent)
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(.white.opacity(0.8))
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                HStack(spacing: 8) {
                                    if !availableOutputs(for: entry).isEmpty {
                                        Button {
                                            shareURLs = availableOutputs(for: entry)
                                            isShowingShare = true
                                        } label: {
                                            Label("SHARE", systemImage: "square.and.arrow.up")
                                                .font(.system(size: 9, weight: .black))
                                                .foregroundColor(accent)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    if let retry = onRetry, canRetry(entry) {
                                        Button {
                                            retry(entry)
                                        } label: {
                                            Label("RETRY", systemImage: "arrow.clockwise")
                                                .font(.system(size: 9, weight: .black))
                                                .foregroundColor(.white)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Spacer()
                                }
                                .padding(.top, 3)
                            }
                            .padding(13)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.22), lineWidth: 1))
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(red: 0.018, green: 0.02, blue: 0.03).ignoresSafeArea())
            .navigationTitle("Conversion History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        entries = REINConversionHistoryStore.load()
                        dismiss()
                    }
                    .foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isShowingShare) {
            ActivityView(activityItems: shareURLs.map { $0 as Any })
        }
        .onAppear { entries = REINConversionHistoryStore.load() }
    }

    private func availableOutputs(for entry: REINConversionHistoryEntry) -> [URL] {
        entry.outputPaths
            .map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func canRetry(_ entry: REINConversionHistoryEntry) -> Bool {
        guard entry.wasSkinFlow != true,
              let path = entry.sourcePath else { return false }
        return FileManager.default.fileExists(atPath: path)
    }
}
