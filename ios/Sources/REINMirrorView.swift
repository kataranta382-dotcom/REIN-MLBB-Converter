import SwiftUI
import UIKit

struct REINMirrorView: View {
    @StateObject private var store = REINMirrorStore()
    @AppStorage("reinMirrorManifestURL") private var manifestURL = ""
    @State private var searchText = ""
    @State private var showMirrorAllConfirmation = false

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var filteredEntries: [REINMirrorEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.entries }
        return store.entries.filter {
            [$0.hero ?? "", $0.skin ?? "", $0.category ?? "", $0.source ?? "", $0.filename ?? ""]
                .joined(separator: " ")
                .localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("REIN FULL MIRROR")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(accent)
                Text("Sariling kopya ng catalog, ZIP packages at artwork. Walang automatic import sa MLBB o sa converter.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.66))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("MIRROR MANIFEST URL")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
                TextField("https://your-mirror.example/manifest.json", text: $manifestURL)
                    .font(.system(size: 11, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(11)
                    .background(Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.12), lineWidth: 1))

                Button {
                    Task { await store.sync(manifestURL: manifestURL) }
                } label: {
                    HStack {
                        if store.isBusy { ProgressView().tint(.white) }
                        Text(store.isBusy ? "PLEASE WAIT…" : "SYNC CATALOG")
                        Spacer()
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(.white)
                    .padding(12)
                    .background(accent.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy || manifestURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 13))

            HStack(spacing: 7) {
                metric("\(store.entries.count)", "CATALOG")
                metric("\(store.mirrorableCount)", "MIRRORABLE")
                metric("\(store.cachedCount)", "LOCAL ZIPs")
                metric("\(store.metadataOnlyCount)", "METADATA")
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(store.status)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(store.status.localizedCaseInsensitiveContains("failed") ? .orange : .white.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                if !store.progressText.isEmpty {
                    Text(store.progressText)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let lastSyncedAt = store.lastSyncedAt, !lastSyncedAt.isEmpty {
                    Text("Manifest updated: \(lastSyncedAt)")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundColor(.white.opacity(0.48))
                }
            }

            Button {
                showMirrorAllConfirmation = true
            } label: {
                Label("MIRROR ALL VERIFIED PACKAGES + ARTWORK", systemImage: "icloud.and.arrow.down.fill")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(store.isBusy || store.mirrorableCount == 0)
            .confirmationDialog(
                "Mirror all verified files?",
                isPresented: $showMirrorAllConfirmation,
                titleVisibility: .visible
            ) {
                Button("Start full mirror", role: .destructive) {
                    Task { await store.mirrorAll() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Ida-download ang \(store.mirrorableCount) mirrorable entries. ZIP packages require explicit HTTPS URLs and SHA-256 checksums. Maaari itong gumamit ng malaking data at storage.")
            }

            TextField("Search hero, skin, source…", text: $searchText)
                .font(.system(size: 11))
                .padding(11)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 9))

            if store.entries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "externaldrive.badge.questionmark")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("Wala pang mirror catalog")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Text("Ilagay ang HTTPS manifest URL ng sarili mong mirror server para magsimula.")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.58))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                ForEach(filteredEntries) { entry in
                    entryCard(entry)
                }
            }

            Text("Local cache: Documents/REINMirror/ • ZIPs are checksum-verified before being saved. Metadata-only entries are not presented as downloadable files.")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.white.opacity(0.42))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 7, weight: .black, design: .monospaced))
                .foregroundColor(.white.opacity(0.52))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func entryCard(_ entry: REINMirrorEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.displayName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(entry.displayHero)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(accent)
                    Text("\(entry.category ?? "Uncategorized") • \(entry.source ?? "Unknown source")")
                        .font(.system(size: 8))
                        .foregroundColor(.white.opacity(0.52))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if store.isCached(entry) {
                    Text("MIRRORED")
                        .font(.system(size: 7, weight: .black, design: .monospaced))
                        .foregroundColor(.green)
                } else if entry.hasVerifiedPackage {
                    Text("ZIP VERIFIED")
                        .font(.system(size: 7, weight: .black, design: .monospaced))
                        .foregroundColor(.cyan)
                } else if entry.safePreviewURL != nil {
                    Text("ARTWORK AVAILABLE")
                        .font(.system(size: 7, weight: .black, design: .monospaced))
                        .foregroundColor(.cyan)
                } else {
                    Text("METADATA")
                        .font(.system(size: 7, weight: .black, design: .monospaced))
                        .foregroundColor(.orange)
                }
            }

            if let localArtworkURL = store.localArtworkURL(for: entry),
               let image = UIImage(contentsOfFile: localArtworkURL.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 150)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if let filename = entry.filename, !filename.isEmpty {
                Text(filename)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(2)
            }
            if let size = entry.sizeBytes, size > 0 {
                Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.45))
            }

            Button {
                Task { await store.mirror(entry) }
            } label: {
                HStack {
                    Text(
                        store.isFullyMirrored(entry)
                            ? "ALREADY MIRRORED"
                            : (entry.hasVerifiedPackage && !store.isCached(entry)
                                ? (entry.safePreviewURL == nil ? "MIRROR ZIP" : "MIRROR ZIP + ARTWORK")
                                : "MIRROR ARTWORK")
                    )
                    Spacer()
                    Image(systemName: store.isFullyMirrored(entry) ? "checkmark.circle.fill" : "arrow.down.circle")
                }
                .font(.system(size: 8, weight: .black))
                .foregroundColor(.white)
                .padding(9)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(store.isBusy || !entry.isMirrorable || store.isFullyMirrored(entry))
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}
