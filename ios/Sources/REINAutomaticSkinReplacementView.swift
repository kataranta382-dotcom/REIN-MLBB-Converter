import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Dedicated two-package skin replacement workflow.
/// The base ZIP keeps its directory structure; selected Art/UI Unity bundles
/// from the replacement ZIP are overlaid by the Python bridge.
struct REINAutomaticSkinReplacementView: View {
    let onConvert: (URL, String) -> Void

    @State private var baseZIP: URL?
    @State private var replacementZIP: URL?
    @State private var showBasePicker = false
    @State private var showReplacementPicker = false
    @State private var includeArt = true
    @State private var includeUI = true
    private let includeAudio = true
    @State private var isWorking = false
    @State private var status = "Pumili ng base skin ZIP at replacement skin ZIP."
    @State private var errorMessage: String?

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("AUTO SKIN REPLACEMENT", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Text("Pumili ng dalawang kumpletong skin ZIP. I-scan ang lahat ng .unity3d bundle sa Art at UI, at isama ang matching Audio BNK files nang unchanged; hindi kailangang ibigay ang buong game files.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            packagePicker(
                title: "BASE / TARGET PACKAGE",
                detail: "Ito ang package na pananatilihin ang folder structure at non-skin files.",
                file: baseZIP,
                icon: "archivebox",
                action: { showBasePicker = true }
            )
            .sheet(isPresented: $showBasePicker) {
                SkinZIPDocumentPicker { url in
                    baseZIP = url
                    status = "Base package selected: \(url.lastPathComponent)"
                }
            }

            packagePicker(
                title: "REPLACEMENT SKIN PACKAGE",
                detail: "Dito kukunin ang matching Art/UI Unity bundles at effects.",
                file: replacementZIP,
                icon: "person.crop.square",
                action: { showReplacementPicker = true }
            )
            .sheet(isPresented: $showReplacementPicker) {
                SkinZIPDocumentPicker { url in
                    replacementZIP = url
                    status = "Replacement package selected: \(url.lastPathComponent)"
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("REPLACEMENT CONTENT")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Toggle(isOn: $includeArt) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("ART • MODELS & SKILL EFFECTS")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                        Text("All mapped .unity3d bundles under Art")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                }
                .tint(accent)
                Toggle(isOn: $includeUI) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("UI • PORTRAITS & ICONS")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                        Text("All mapped .unity3d bundles under UI")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                }
                .tint(accent)
            }
            .padding(13)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .foregroundColor(accent)
                Text("Isasama ang matching Audio BNK files nang unchanged. Hindi gagalawin ang ibang files sa base ZIP. Kapag walang unique bundle match o may ambiguous mapping, ihihinto ang operation sa halip na manghula.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }

            Text(status)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(status.lowercased().contains("failed") || status.lowercased().contains("error") ? .red : .gray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Button(action: runReplacement) {
                HStack(spacing: 9) {
                    if isWorking {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "wand.and.stars")
                    }
                    Text(isWorking ? "SCANNING & REPLACING…" : "SCAN ALL BUNDLES & REPLACE")
                        .font(.system(size: 12, weight: .black))
                        .tracking(0.4)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(LinearGradient(colors: [accent, Color(red: 0.58, green: 0.035, blue: 0.09)], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(baseZIP == nil || replacementZIP == nil || isWorking || (!includeArt && !includeUI))
            .opacity(baseZIP == nil || replacementZIP == nil || (!includeArt && !includeUI) ? 0.45 : 1)

            Text("Pagkatapos ng successful ZIP replacement, ipapasa ang result sa kasalukuyang REIN iOS conversion flow.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .alert("Skin Replacement Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func packagePicker(title: String, detail: String, file: URL?, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(accent)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                    Text(file?.lastPathComponent ?? detail)
                        .font(.system(size: 10))
                        .foregroundColor(file == nil ? .gray : .white)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "folder.badge.plus")
                    .foregroundColor(accent)
            }
            .padding(13)
            .background(Color.black.opacity(0.30))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
    }

    private func runReplacement() {
        guard let baseZIP, let replacementZIP else { return }
        isWorking = true
        status = "Ini-scan ang Art/UI .unity3d bundles at hinahanap ang unique matches…"
        let outputDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("REIN Skin Replacement", isDirectory: true)

        PythonConverter.shared.replaceSkinPackages(
            base: baseZIP,
            replacement: replacementZIP,
            outputDirectory: outputDirectory,
            includeArt: includeArt,
            includeUI: includeUI,
            includeAudio: includeAudio
        ) { result in
            isWorking = false
            switch result {
            case .success(let output):
                status = "Replacement ZIP created: \(output.lastPathComponent). Starting iOS conversion…"
                onConvert(output, output.deletingPathExtension().lastPathComponent)
            case .failure(let error):
                status = "Replacement failed: \(error.localizedDescription)"
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct SkinZIPDocumentPicker: UIViewControllerRepresentable {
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
