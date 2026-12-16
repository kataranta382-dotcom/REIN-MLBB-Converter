import SwiftUI
import UniformTypeIdentifiers

struct REINSkinLabPackageReplacementView: View {
    @State private var baseZIP: URL?
    @State private var replacementZIP: URL?
    @State private var showBasePicker = false
    @State private var showReplacementPicker = false
    @State private var includeArt = true
    @State private var includeUI = true
    @State private var isProcessing = false
    @State private var outputZIP: URL?
    @State private var report = "Select the original/base ZIP and replacement skin ZIP."
    @State private var errorMessage: String?
    @State private var showShare = false

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("AUTOMATIC PACKAGE REPLACEMENT")
                .font(.system(size: 12, weight: .black))
                .tracking(1)
                .foregroundColor(accent)
            Text("Piliin ang base ZIP at replacement ZIP. Awtomatikong itutugma ang Unity bundles gamit ang exact path o unique filename.")
                .font(.system(size: 10))
                .foregroundColor(.gray)

            fileButton(title: "BASE / ORIGINAL SKIN ZIP", file: baseZIP, icon: "archivebox") {
                showBasePicker = true
            }
            fileButton(title: "REPLACEMENT SKIN ZIP", file: replacementZIP, icon: "shippingbox") {
                showReplacementPicker = true
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("ASSET GROUPS TO REPLACE")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.gray)
                Toggle("Model + Skill Effects (Assets/Art)", isOn: $includeArt)
                    .tint(accent)
                    .font(.system(size: 11, weight: .semibold))
                Toggle("UI (Assets/UI)", isOn: $includeUI)
                    .tint(accent)
                    .font(.system(size: 11, weight: .semibold))
                Text("Audio and all other folders are excluded. Original base files outside the selected groups are preserved.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }
            .padding(12)
            .background(Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            Button {
                runReplacement()
            } label: {
                HStack {
                    if isProcessing { ProgressView().tint(.white) }
                    Text(isProcessing ? "MATCHING AND REPLACING..." : "BUILD REPLACEMENT ZIP")
                        .font(.system(size: 11, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(accent)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isProcessing || baseZIP == nil || replacementZIP == nil || (!includeArt && !includeUI))

            Text(report)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let outputZIP {
                Button {
                    showShare = true
                } label: {
                    Label("SHARE REPLACEMENT ZIP", systemImage: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                }
            }
            Text("Compatibility note: bundle-level matching does not prove that different heroes have compatible rigs, animations or serialized references. Test same-hero replacements first. Unmatched or ambiguous bundles stop the build instead of silently skipping.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(14)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .fileImporter(isPresented: $showBasePicker, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            handlePick(result, isBase: true)
        }
        .fileImporter(isPresented: $showReplacementPicker, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            handlePick(result, isBase: false)
        }
        .sheet(isPresented: $showShare) {
            if let outputZIP {
                ActivityView(activityItems: [outputZIP])
            }
        }
        .alert("Skin Lab Error", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func fileButton(title: String, file: URL?, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundColor(accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 9, weight: .black)).foregroundColor(.white)
                    Text(file?.lastPathComponent ?? "Tap to choose ZIP")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "folder").foregroundColor(.gray)
            }
            .padding(11)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func handlePick(_ result: Result<[URL], Error>, isBase: Bool) {
        do {
            guard let source = try result.get().first else { return }
            let access = source.startAccessingSecurityScopedResource()
            defer { if access { source.stopAccessingSecurityScopedResource() } }
            let folder = documents.appendingPathComponent("SkinLab/Imports", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent("\(UUID().uuidString)-\(source.lastPathComponent)")
            try FileManager.default.copyItem(at: source, to: destination)
            if isBase { baseZIP = destination } else { replacementZIP = destination }
            outputZIP = nil
            report = "ZIP imported: \(destination.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runReplacement() {
        guard let baseZIP, let replacementZIP else { return }
        isProcessing = true
        outputZIP = nil
        report = "Scanning selected Art/UI bundles and matching base paths..."
        let folder = documents.appendingPathComponent("SkinLab/Output", isDirectory: true)
        let name = baseZIP.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
        let output = folder.appendingPathComponent(name + "-REIN-SkinLab.zip")
        PythonConverter.shared.replaceSkinPackage(
            baseZIP: baseZIP,
            replacementZIP: replacementZIP,
            outputZIP: output,
            includeArt: includeArt,
            includeUI: includeUI
        ) { result in
            isProcessing = false
            switch result {
            case .success(let data):
                outputZIP = output
                let counts = data["counts"] as? [String: Int] ?? [:]
                report = "Success. Replaced \(data["replacedBundles"] as? Int ?? 0) bundle(s). Art: \(counts["art"] ?? 0), UI: \(counts["ui"] ?? 0). Audio and other files were preserved from the base ZIP."
            case .failure(let error):
                report = "Replacement stopped. No partial output was accepted."
                errorMessage = error.localizedDescription
            }
        }
    }
}
