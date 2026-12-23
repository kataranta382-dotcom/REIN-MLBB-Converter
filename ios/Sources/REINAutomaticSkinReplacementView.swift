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
    @State private var includeAudio = true
    @State private var isWorking = false
    @State private var restoreZIP: URL?
    @State private var replacementOutputZIP: URL?
    @State private var showRestoreShareSheet = false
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
                Text("Pumili ng base/target ZIP at donor skin ZIP. Ire-retarget ang Unity internal model/effect names, skill references, AssetBundle paths at dependencies papunta sa target skin slot.")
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
                detail: "Dito kukunin ang donor assets; Unity metadata at internal asset references ay ise-save at ibe-verify din.",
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
            .sheet(isPresented: $showRestoreShareSheet) {
                if let restoreZIP {
                    ActivityView(activityItems: [restoreZIP])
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
                Toggle(isOn: $includeAudio) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AUDIO • VOICE & SKILL SOUND BANKS")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                        Text("Matching .bnk files; donor payloads are copied byte-for-byte")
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
                Text("Ang checked Art/UI bundles at .bnk sound banks lang ang papalitan. Hindi babaguhin ang BNK contents; ang ibang files ay mananatili sa base ZIP. Hihinto ang operation kapag ambiguous o hindi ligtas ang mapping.")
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
                    Text(isWorking ? "SCANNING & RENAMING…" : "SCAN & RENAME MATCHING ASSETS")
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
            .disabled(baseZIP == nil || replacementZIP == nil || isWorking || (!includeArt && !includeUI && !includeAudio))
            .opacity(baseZIP == nil || replacementZIP == nil || (!includeArt && !includeUI && !includeAudio) ? 0.45 : 1)

            if let replacementOutputZIP {
                Button {
                    let output = replacementOutputZIP
                    self.replacementOutputZIP = nil
                    onConvert(output, output.deletingPathExtension().lastPathComponent)
                } label: {
                    Label("CONTINUE TO CONVERTER", systemImage: "arrow.right.circle.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(Color(red: 0.12, green: 0.42, blue: 0.24))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }

            if let restoreZIP {
                VStack(alignment: .leading, spacing: 7) {
                    Text("ORIGINAL PACKAGE BACKUP: \(restoreZIP.lastPathComponent)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.green)
                        .lineLimit(2)
                    Button {
                        showRestoreShareSheet = true
                    } label: {
                        Label("SHARE RESTORE ZIP", systemImage: "arrowshape.turn.up.backward")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Ginagawa muna ang replacement ZIP at Restore backup. Pindutin ang CONTINUE TO CONVERTER kapag handa ka na, para hindi magsabay ang mabigat na replacement scan at iOS conversion.")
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
        replacementOutputZIP = nil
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
            case .success(let report):
                let output = report.output
                var detail = "Art \(report.artBundleCount) • UI \(report.uiBundleCount) • BNK \(report.audioFileCount)"
                if let hero = report.targetHero {
                    detail += " • \(hero.capitalized)"
                }
                if report.targetIsDefault {
                    detail += " • Default target: model-only Art"
                } else if let sourceSlot = report.sourceSkinSlot, let targetSlot = report.targetSkinSlot {
                    detail += " • Slot \(sourceSlot) → \(targetSlot)"
                }
                if report.bundlePayloadInspected {
                    if report.internalRetargetedBundleCount > 0 {
                        detail += " • UnityFS inspected: \\(report.internalInspectedBundleCount); \\(report.internalRetargetedBundleCount) edited bundle(s) read-back validated"
                    } else {
                        detail += " • UnityFS internals inspected; no internal changes were required"
                    }
                } else {
                    detail += " • no UnityFS internal payload was edited"
                }
                if report.renamedPackagePathCount > 0 {
                    detail += " • \\(report.renamedPackagePathCount) additional asset path(s) retargeted"
                }
                if let alias = report.heroFamilyAlias,
                   let sourceHero = alias["from"],
                   let targetHero = alias["to"] {
                    detail += " • \\(sourceHero) → \\(targetHero)"
                }
                if report.uninspectedUnityBundleCount > 0 {
                    detail += " • \\(report.uninspectedUnityBundleCount) opaque Unity companion(s) preserved unchanged"
                }
                if report.unscannedDependencyCount > 0 {
                    detail += " • \(report.unscannedDependencyCount) dependency path(s) retained byte-for-byte"
                }
                restoreZIP = report.restoreOutput
                replacementOutputZIP = output
                status = "Replacement ZIP ready: \(output.lastPathComponent) (\(detail)). Restore backup: \(report.restoreOutput?.lastPathComponent ?? "not available"). Pindutin ang CONTINUE TO CONVERTER kapag handa ka na."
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
