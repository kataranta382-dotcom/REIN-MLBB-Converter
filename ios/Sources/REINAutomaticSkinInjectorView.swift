import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Safe first milestone: scan a user-selected package, run the existing REIN
/// Android-to-iOS converter, and export only to a folder granted by iOS.
/// GameTable rewriting and MLBB private-container deployment are intentionally
/// blocked until their real formats and access permissions are verified.
struct REINAutomaticSkinInjectorView: View {
    @State private var showZIPPicker = false
    @State private var showFolderPicker = false
    @State private var showShare = false
    @State private var source: URL?
    @State private var output: URL?
    @State private var destination: URL?
    @State private var skinID: Int?
    @State private var heroID: Int?
    @State private var scanSource = ""
    @State private var busy = false
    @State private var progress = 0.0
    @State private var status = "Pumili ng skin ZIP para magsimula."
    @State private var deployStatus = "Walang napiling destination folder."
    @State private var error: String?

    private let red = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)
    private var docs: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AUTOMATIC SKIN INJECTOR")
                .font(.system(size: 20, weight: .black)).foregroundColor(red)
            Text("SCAN  →  PATCH  →  TABLES  →  DEPLOY")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(.white.opacity(0.7))

            stage("01", "SCAN", "Detect package metadata, Skin ID and Hero ID.", done: skinID != nil, blocked: false)
            Button { showZIPPicker = true } label: {
                Label(source?.lastPathComponent ?? "SELECT SKIN ZIP", systemImage: "archivebox")
                    .font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(13).background(Color.black.opacity(0.3)).clipShape(RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).disabled(busy)

            actionButton("SCAN PACKAGE", disabled: source == nil || busy) { scan() }
            if let skinID {
                Text("SKIN ID: \(skinID)   •   HERO ID: \(heroID.map { String($0) } ?? "UNRESOLVED")\nSOURCE: \(scanSource)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.green).padding(10).background(Color.green.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            stage("02", "PATCH", "Run the actual REIN Unity Android-to-iOS conversion engine.", done: output != nil, blocked: false)
            actionButton(busy ? "CONVERTING… \(Int(progress))%" : "CONVERT TO iOS", disabled: source == nil || busy) { convert() }
            if busy { ProgressView(value: progress, total: 100).tint(red) }
            Text(status).font(.system(size: 10)).foregroundColor(.white.opacity(0.7))
            if let output {
                Text("OUTPUT: \(output.lastPathComponent)").font(.system(size: 10, weight: .bold)).foregroundColor(.green)
                Button { showShare = true } label: {
                    Label("EXPORT CONVERTED ZIP", systemImage: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .black)).frame(maxWidth: .infinity).padding(12)
                        .background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 9))
                }.buttonStyle(.plain)
            }

            stage("03", "TABLES", "GameTable parsing and semantic Hero / HeroSkin row updates are not implemented yet. This stage is BLOCKED; no guessed byte replacement is used.", done: false, blocked: true)
            stage("04", "DEPLOY", "Copy only to a folder explicitly selected and authorized by iOS. MLBB private-container access is not assumed.", done: false, blocked: false)
            Button { showFolderPicker = true } label: {
                Label(destination?.lastPathComponent ?? "CHOOSE ACCESSIBLE DESTINATION", systemImage: "folder")
                    .font(.system(size: 10, weight: .bold)).frame(maxWidth: .infinity).padding(12)
                    .background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 9))
            }.buttonStyle(.plain)
            actionButton("COPY OUTPUT TO SELECTED FOLDER", disabled: output == nil || destination == nil || busy) { deploy() }
            Text(deployStatus).font(.system(size: 9)).foregroundColor(.white.opacity(0.62))
            Text("RESTORE ORIGINAL / LAUNCH MLBB: disabled until authorized game-folder access and the installed app URL scheme are verified.")
                .font(.system(size: 9)).foregroundColor(.orange).padding(10)
                .background(Color.orange.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .padding(16).background(panel).clipShape(RoundedRectangle(cornerRadius: 18))
        .fileImporter(isPresented: $showZIPPicker, allowedContentTypes: [.zip], allowsMultipleSelection: false, onCompletion: importZIP)
        .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder], allowsMultipleSelection: false, onCompletion: selectFolder)
        .sheet(isPresented: $showShare) { if let output { InjectorShareSheet(items: [output]) } }
        .alert("Skin Injector", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func stage(_ n: String, _ title: String, _ detail: String, done: Bool, blocked: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(.system(size: 12, weight: .black, design: .monospaced))
                .foregroundColor(blocked ? .orange : red).frame(width: 30, height: 30)
                .background((blocked ? Color.orange : red).opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title).font(.system(size: 11, weight: .black)).foregroundColor(.white)
                    Spacer()
                    Text(blocked ? "BLOCKED" : (done ? "DONE" : "WAITING"))
                        .font(.system(size: 8, weight: .black)).foregroundColor(blocked ? .orange : (done ? .green : .gray))
                }
                Text(detail).font(.system(size: 9)).foregroundColor(.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }.padding(10).background(Color.black.opacity(0.2)).clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func actionButton(_ title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 10, weight: .black)).foregroundColor(.white)
                .frame(maxWidth: .infinity).padding(13).background(red.opacity(disabled ? 0.35 : 1))
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain).disabled(disabled)
    }

    private func importZIP(_ result: Result<[URL], Error>) {
        do {
            guard let picked = try result.get().first else { throw CocoaError(.fileReadNoSuchFile) }
            let access = picked.startAccessingSecurityScopedResource()
            defer { if access { picked.stopAccessingSecurityScopedResource() } }
            let dir = docs.appendingPathComponent("Injector/Inputs", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let local = dir.appendingPathComponent(picked.lastPathComponent)
            try? FileManager.default.removeItem(at: local)
            try FileManager.default.copyItem(at: picked, to: local)
            source = local; output = nil; skinID = nil; heroID = nil; scanSource = ""
            status = "ZIP imported. Run SCAN before conversion."
        } catch { error = "ZIP import failed: \(error.localizedDescription)" }
    }

    private func selectFolder(_ result: Result<[URL], Error>) {
        do { destination = try result.get().first; deployStatus = "Selected folder: \(destination?.lastPathComponent ?? "")" }
        catch { error = "Folder selection failed: \(error.localizedDescription)" }
    }

    private func scan() {
        guard let source else { return }
        busy = true; status = "Scanning real package metadata…"
        PythonConverter.shared.detectSkinID(in: source, contextTitle: source.deletingPathExtension().lastPathComponent) { result in
            busy = false
            switch result {
            case .success(let value):
                skinID = value.skinID; heroID = value.heroID; scanSource = value.detectionSource
                status = value.verifiedMetadata ? "SCAN COMPLETE: metadata verified." : "SCAN COMPLETE: candidate ID found; metadata not fully verified."
            case .failure(let failure):
                skinID = nil; heroID = nil; status = "SCAN INCOMPLETE: \(failure.localizedDescription)"
            }
        }
    }

    private func convert() {
        guard let source else { return }
        busy = true; progress = 0; output = nil; status = "Starting REIN's actual Unity conversion…"
        let outDir = docs.appendingPathComponent("Injector/Converted", isDirectory: true)
        PythonConverter.shared.convert(input: source, outputDirectory: outDir, progress: { value, message in
            progress = value; status = message
        }, completion: { result in
            busy = false
            switch result {
            case .success(let url):
                output = url; progress = 100
                status = "PATCH COMPLETE: conversion output created. GameTable stage remains blocked."
            case .failure(let failure):
                status = "PATCH FAILED: \(failure.localizedDescription)"; error = failure.localizedDescription
            }
        })
    }

    private func deploy() {
        guard let output, let destination else { return }
        let access = destination.startAccessingSecurityScopedResource()
        defer { if access { destination.stopAccessingSecurityScopedResource() } }
        do {
            let base = output.deletingPathExtension().lastPathComponent
            let ext = output.pathExtension
            var target = destination.appendingPathComponent(output.lastPathComponent)
            var suffix = 2
            while FileManager.default.fileExists(atPath: target.path) {
                target = destination.appendingPathComponent("\(base)_\(suffix).\(ext)"); suffix += 1
            }
            try FileManager.default.copyItem(at: output, to: target)
            deployStatus = "Exported: \(target.lastPathComponent). Selected-folder access only; not MLBB private-container deployment."
        } catch {
            deployStatus = "Export failed: \(error.localizedDescription)"; self.error = deployStatus
        }
    }
}

private struct InjectorShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
