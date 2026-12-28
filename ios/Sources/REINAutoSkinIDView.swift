import SwiftUI
import UniformTypeIdentifiers

/// Single-base-ZIP workflow. The selected ZIP filename is matched against
/// known hero names so the user can see/select the detected hero immediately.
struct REINAutoSkinIDView: View {
    let onConvert: (URL, String) -> Void

    @State private var baseZIP: URL?
    @State private var detectedHero = ""
    @State private var selectedHero = ""
    @State private var selectedEntryID = ""
    @State private var searchText = ""
    @State private var isWorking = false
    @State private var status = "Pumili ng default/base ZIP para ma-detect ang hero name."
    @State private var errorMessage: String?
    @State private var showImporter = false

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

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
        entries.first { $0.id == selectedEntryID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Label("AUTO SKIN ID", systemImage: "wand.and.stars")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Text("Pumili ng isang Default/Base ZIP. Babasahin ang pangalan ng file para awtomatikong matukoy ang hero; maaari mo pa ring baguhin kung hindi tugma.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }

            Button { showImporter = true } label: {
                HStack(spacing: 11) {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("PUMILI NG DEFAULT / BASE ZIP")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(.white)
                        Text(baseZIP?.lastPathComponent ?? "Tap dito para buksan ang Files")
                            .font(.system(size: 10))
                            .foregroundColor(baseZIP == nil ? .gray : .white)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "folder").foregroundColor(accent)
                }
                .contentShape(Rectangle())
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.30))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isWorking)

            VStack(alignment: .leading, spacing: 5) {
                Text("DETECTED HERO")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                HStack {
                    Image(systemName: detectedHero.isEmpty ? "questionmark.circle" : "checkmark.seal.fill")
                        .foregroundColor(detectedHero.isEmpty ? .gray : accent)
                    Text(detectedHero.isEmpty ? "Hindi pa matukoy — pumili ng hero sa listahan." : detectedHero)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    if !detectedHero.isEmpty {
                        Text("FILENAME MATCH")
                            .font(.system(size: 7, weight: .black))
                            .foregroundColor(accent)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            pickerField("HERO (EDIT IF NEEDED)") {
                Picker("Hero", selection: $selectedHero) {
                    Text("Select hero").tag("")
                    ForEach(heroes, id: \.self) { hero in Text(hero).tag(hero) }
                }
            }
            .onChange(of: selectedHero) { newValue in
                selectedEntryID = ""
                if !newValue.isEmpty {
                    detectedHero = newValue
                    status = "Hero: \(newValue). Pumili ng replacement skin."
                }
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundColor(accent)
                Text("Filename-based hero detection lang ito; kung generic ang ZIP filename, piliin ang tamang hero manually. Ang catalog reference ay impormasyon lang at hindi ginagamit bilang Script Skin ID hangga’t walang verified numeric ID.")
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
                .background(LinearGradient(colors: [accent, Color(red: 0.30, green: 0.12, blue: 0.52)], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isWorking || baseZIP == nil || selectedEntry == nil)

            Text("\(entries.count) default-based replacement packages indexed across \(heroes.count) heroes.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        // Attach the importer to the containing view rather than the Button;
        // this avoids the button-level fileImporter presentation hit-area issue.
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [UTType(filenameExtension: "zip") ?? .archive],
            allowsMultipleSelection: false
        ) { result in
            importBase(result)
        }
        .alert("AUTO SKIN ID", isPresented: Binding(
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

    private func normalized(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private func detectHero(from filename: String) -> String? {
        let key = normalized(filename)
        guard !key.isEmpty else { return nil }
        // Prefer the longest matching hero name to avoid short-name collisions.
        return heroes
            .filter { key.contains(normalized($0)) && !normalized($0).isEmpty }
            .sorted { normalized($0).count > normalized($1).count }
            .first
    }

    private func importBase(_ result: Result<[URL], Error>) {
        do {
            guard let source = try result.get().first else { return }
            let hasAccess = source.startAccessingSecurityScopedResource()
            defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }
            guard source.pathExtension.lowercased() == "zip" else {
                throw NSError(domain: "REINAutoSkinID", code: 1, userInfo: [NSLocalizedDescriptionKey: "ZIP file lang ang puwedeng piliin."])
            }
            let folder = documents.appendingPathComponent("AutoSkinID/Imports", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent("\(UUID().uuidString)-\(source.lastPathComponent)")
            try FileManager.default.copyItem(at: source, to: destination)
            baseZIP = destination
            if let match = detectHero(from: source.deletingPathExtension().lastPathComponent) {
                detectedHero = match
                selectedHero = match
                status = "Na-detect ang hero na \(match) mula sa ZIP filename."
            } else {
                detectedHero = ""
                status = "Na-import ang ZIP. Hindi makita ang hero sa filename; piliin ito sa HERO list."
            }
        } catch {
            errorMessage = "Hindi ma-import ang base ZIP: \(error.localizedDescription)"
        }
    }

    private func runAutomaticReplacement() {
        guard !isWorking, let baseZIP, let entry = selectedEntry,
              entry.hero.localizedCaseInsensitiveCompare(selectedHero) == .orderedSame,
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

        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: remoteURL)
        } catch {
            isWorking = false
            errorMessage = "Download blocked: \(error.localizedDescription)"
            return
        }
        URLSession.shared.downloadTask(with: downloadRequest) { temporaryURL, response, error in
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
                PythonConverter.shared.replaceSkinPackages(
                    base: baseZIP,
                    replacement: downloaded,
                    outputDirectory: outputDirectory,
                    includeArt: true,
                    includeUI: true,
                    includeAudio: false
                ) { result in
                    isWorking = false
                    switch result {
                    case .success(let report):
                        status = "Replacement ZIP created. Starting existing iOS conversion…"
                        onConvert(report.output, "\(entry.hero)-Default-to-\(entry.skin)-REIN")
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
