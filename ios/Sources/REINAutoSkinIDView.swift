import SwiftUI
import UniformTypeIdentifiers

/// One-base-ZIP workflow: choose a default/base package, then select a
/// catalogued Basic/Normal-to-target skin package by hero and skin name.
struct REINAutoSkinIDView: View {
    let onConvert: (URL, String) -> Void

    @State private var baseZIP: URL?
    @State private var selectedHero = ""
    @State private var selectedEntryID = ""
    @State private var searchText = ""
    @State private var isWorking = false
    @State private var status = "Pumili ng default/base ZIP, hero at replacement skin."
    @State private var errorMessage: String?
    @State private var showImporter = false

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)

    // The selected base file is expected to contain the hero's Default/Basic
    // package. Only catalogue entries explicitly labelled Basic/Normal/Default
    // are offered; other source slots are not silently treated as Default.
    private var entries: [REINSkinCatalogData.Entry] {
        REINSkinCatalogData.entries.filter {
            guard let source = $0.fromSkin?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else { return false }
            return ["basic", "normal", "default"].contains(source)
        }
    }

    private var heroes: [String] {
        Array(Set(entries.map(\.hero))).sorted()
    }

    private var heroEntries: [REINSkinCatalogData.Entry] {
        entries.filter { $0.hero.localizedCaseInsensitiveCompare(selectedHero) == .orderedSame }
            .filter {
                searchText.isEmpty
                || $0.skin.localizedCaseInsensitiveContains(searchText)
                || $0.id.localizedCaseInsensitiveContains(searchText)
            }
            .sorted { $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending }
    }

    private var selectedEntry: REINSkinCatalogData.Entry? {
        heroEntries.first { $0.id == selectedEntryID }
            ?? entries.first { $0.id == selectedEntryID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Label("AUTO SKIN ID", systemImage: "wand.and.stars")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Text("Isang default/base ZIP lang ang ilalagay mo. Pumili ng hero at target skin; awtomatikong ida-download ang matching catalogue package at ipapalit ang Art/UI bundles.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }

            Button { showImporter = true } label: {
                HStack(spacing: 11) {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DEFAULT / BASE ZIP")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(.white)
                        Text(baseZIP?.lastPathComponent ?? "Tap para pumili ng default skin ZIP")
                            .font(.system(size: 10))
                            .foregroundColor(baseZIP == nil ? .gray : .white)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "folder.badge.plus").foregroundColor(accent)
                }
                .padding(13)
                .background(Color.black.opacity(0.30))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
                importBase(result)
            }

            pickerField("HERO") {
                Picker("Hero", selection: $selectedHero) {
                    Text("Select hero").tag("")
                    ForEach(heroes, id: \.self) { hero in Text(hero).tag(hero) }
                }
            }
            .onChange(of: selectedHero) { _ in
                selectedEntryID = ""
                searchText = ""
                status = "Pumili ng replacement skin."
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("SEARCH SKIN NAME OR CATALOG ID")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                TextField("e.g. Soul Vessel or catalog ID", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .padding(11)
                    .background(Color.black.opacity(0.30))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            pickerField("REPLACEMENT SKIN") {
                Picker("Replacement", selection: $selectedEntryID) {
                    Text(heroEntries.isEmpty ? "No default-based packages" : "Select replacement").tag("")
                    ForEach(heroEntries) { entry in
                        Text("\(entry.skin) • \(entry.id.prefix(8))").tag(entry.id)
                    }
                }
            }
            .disabled(selectedHero.isEmpty || heroEntries.isEmpty)

            if let entry = selectedEntry {
                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.hero.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                    Text("\(entry.fromSkin ?? "Default")  →  \(entry.skin)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Text("Catalog reference: \(entry.id)")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundColor(.gray)
                    Text("Package source: \(entry.source)")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundColor(accent)
                Text("Art (models/effects) at UI lang ang papalitan. Pananatiliin ang Audio at ibang files mula sa base ZIP. Ang catalog reference ay hindi ipinapalagay na official in-game numeric skin ID.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
            }

            Text(status)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(status.localizedCaseInsensitiveContains("failed") ? .orange : .gray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            Button(action: runAutomaticReplacement) {
                HStack(spacing: 8) {
                    if isWorking { ProgressView().tint(.white) }
                    Label(isWorking ? "DOWNLOADING & REPLACING…" : "REPLACE AUTOMATICALLY", systemImage: "arrow.triangle.2.circlepath")
                }
                .font(.system(size: 11, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(15)
                .background(LinearGradient(colors: [accent, Color(red: 0.58, green: 0.035, blue: 0.09)], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isWorking || baseZIP == nil || selectedEntry == nil)

            Text("\(entries.count) default-based replacement packages indexed across \(heroes.count) heroes. Unlisted or unsupported source slots are not guessed.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .alert("Automatic Skin Replacement", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onAppear {
            if selectedHero.isEmpty, let first = heroes.first { selectedHero = first }
        }
    }

    private func pickerField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 9, weight: .black)).foregroundColor(accent)
            content()
                .pickerStyle(.menu)
                .tint(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(Color.black.opacity(0.30))
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }
    }

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func importBase(_ result: Result<[URL], Error>) {
        do {
            guard let source = try result.get().first else { return }
            let access = source.startAccessingSecurityScopedResource()
            defer { if access { source.stopAccessingSecurityScopedResource() } }
            let folder = documents.appendingPathComponent("AutoSkinID/Imports", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent("\(UUID().uuidString)-\(source.lastPathComponent)")
            try FileManager.default.copyItem(at: source, to: destination)
            baseZIP = destination
            status = "Default/base ZIP loaded: \(destination.lastPathComponent)"
        } catch {
            errorMessage = "Hindi ma-import ang base ZIP: \(error.localizedDescription)"
        }
    }

    private func runAutomaticReplacement() {
        guard !isWorking, let baseZIP, let entry = selectedEntry,
              let remoteURL = URL(string: entry.url),
              remoteURL.scheme?.lowercased() == "https" else { return }
        isWorking = true
        status = "Downloading \(entry.hero) • \(entry.skin) package…"
        let imports = documents.appendingPathComponent("AutoSkinID/Downloads", isDirectory: true)
        let outputDirectory = documents.appendingPathComponent("AutoSkinID/Output", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: imports, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        } catch {
            isWorking = false
            errorMessage = error.localizedDescription
            return
        }

        URLSession.shared.downloadTask(with: remoteURL) { temporaryURL, response, error in
            guard error == nil, let temporaryURL,
                  let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                DispatchQueue.main.async {
                    isWorking = false
                    errorMessage = error?.localizedDescription ?? "Hindi ma-download ang selected skin package."
                    status = "Download failed."
                }
                return
            }
            let downloaded = imports.appendingPathComponent("\(entry.id)-\(UUID().uuidString).zip")
            do {
                try FileManager.default.moveItem(at: temporaryURL, to: downloaded)
                let output = outputDirectory.appendingPathComponent("\(entry.hero)-Default-to-\(entry.skin)-REIN.zip")
                PythonConverter.shared.replaceSkinPackages(
                    base: baseZIP,
                    replacement: downloaded,
                    outputDirectory: outputDirectory,
                    includeArt: true,
                    includeUI: true
                ) { result in
                    isWorking = false
                    switch result {
                    case .success(let mergedZIP):
                        status = "Matched package created. Starting existing iOS conversion…"
                        onConvert(mergedZIP, output.deletingPathExtension().lastPathComponent)
                    case .failure(let failure):
                        status = "Replacement failed. No output was accepted."
                        errorMessage = failure.localizedDescription
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    isWorking = false
                    errorMessage = "Hindi ma-save ang downloaded package: \(error.localizedDescription)"
                }
            }
        }.resume()
    }
}
