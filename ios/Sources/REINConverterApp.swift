import SwiftUI
import UniformTypeIdentifiers
import UIKit

@main
struct REINConverterApp: App {
    var body: some Scene { WindowGroup { ConverterView() } }
}

private struct CatalogResponse: Decodable {
    let items: [CatalogItem]
}
private struct CatalogItem: Decodable, Identifiable {
    let repository: String
    let title: String
    let category: String
    let download_url: URL
    let preview_url: URL?
    let hero_name: String?
    let skin_name: String?
    let skin_id: Int?
    let artwork_url: URL?
    let artwork_source: String?
    let size_bytes: Int?
    var id: String { repository + "/" + title }
    var displayName: String {
        if let hero_name, let skin_name { return hero_name + " — " + skin_name }
        return title.replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: ".zip", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".unity3d", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines).capitalized
    }
}
private let catalogURL = URL(string: "https://raw.githubusercontent.com/kataranta382-dotcom/REIN-MLBB-Converter/feature/skin-scale-document/catalog/github_mlbb_catalog.json")!
private let skinIDMapURL = URL(string: "https://raw.githubusercontent.com/kataranta382-dotcom/REIN-MLBB-Converter/feature/skin-scale-document/catalog/skin_id_map.json")!

struct ConverterView: View {
    @State private var inputURL: URL?
    @State private var outputURL: URL?
    @State private var catalogItems: [CatalogItem] = []
    @State private var convertingCatalogItemID: String?
    @State private var category = "hero_skin"
    @State private var searchText = ""
    @State private var showImporter = false
    @State private var showShareSheet = false
    @State private var showDiagnostics = false
    @State private var isConverting = false
    @State private var isLoadingCatalog = false
    @State private var selectedSkinItem: CatalogItem?
    @State private var selectedSkinID: Int?
    @State private var skinIDMap: [String: Int] = [:]
    @State private var skinScalePercent: Double = 100
    @State private var diagnosticsAvailable = false
    @State private var status = "Naglo-load ng verified skin catalog…"
    @State private var errorMessage: String?

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var diagnosticsFile: URL {
        documents.appendingPathComponent("Converted", isDirectory: true)
            .appendingPathComponent("conversion_diagnostics.log")
    }
    private func normalizedSkinName(_ value: String) -> String {
        let folded = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ").lowercased()
    }

    private func resolvedSkinID(for item: CatalogItem) -> Int? {
        if let id = item.skin_id, id > 0 { return id }
        if let hero = item.hero_name, let skin = item.skin_name {
            let key = normalizedSkinName(hero) + "|" + normalizedSkinName(skin)
            if let id = skinIDMap[key] { return id }
        }
        let title = item.title.replacingOccurrences(of: ".zip", with: "", options: .caseInsensitive)
        let normalizedTitle = normalizedSkinName(title)
        let paddedTitle = " " + normalizedTitle + " "
        let matches = skinIDMap.filter {
            let candidate = " " + $0.key.replacingOccurrences(of: "|", with: " ") + " "
            return paddedTitle.contains(candidate)
        }
        return matches.count == 1 ? matches.first?.value : nil
    }

    private var visibleItems: [CatalogItem] {
        catalogItems.filter { item in
            guard item.category == category else { return false }
            guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return true }
            let query = searchText.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            return item.displayName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).contains(query)
                || item.repository.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).contains(query)
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(spacing: 6) {
                        Image(systemName: "arrow.left.arrow.right.square")
                            .font(.system(size: 38, weight: .medium)).foregroundColor(.blue)
                        Text("REIN MLBB Converter").font(.title2.bold())
                        Text("Android Unity assets → iOS").foregroundColor(.secondary)
                    }.frame(maxWidth: .infinity).padding(.top, 10)

                    Group {
                        Button { showImporter = true } label: {
                            Label(inputURL?.lastPathComponent ?? "Pumili ng sariling .unity3d / ZIP", systemImage: "doc.badge.plus")
                                .frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                        Button(action: convertSelected) {
                            HStack {
                                if isConverting { ProgressView().tint(.white) }
                                Text(isConverting ? "Nagko-convert…" : "I-CONVERT SA iOS")
                            }.frame(maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent)
                            .disabled(inputURL == nil || isConverting)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Divider()
                        Text("SKIN SIZE — NutCracker SSkinScale").font(.headline)
                        Text("Pumili ng Document.unity3d. Binabago nito ang SSkinScale entry sa BattleSystemConfig para sa eksaktong Skin ID; hindi ito bone/mesh scaler.")
                            .font(.caption).foregroundColor(.secondary)
                        if let selectedSkinItem {
                            Text(selectedSkinItem.displayName).font(.subheadline.bold())
                            if let skinID = selectedSkinID {
                                Text("Automatic Skin ID: \(skinID)")
                                    .font(.caption).foregroundColor(.secondary)
                            } else {
                                Text("Walang verified Skin ID para sa item na ito; hindi muna puwedeng i-apply ang scale.")
                                    .font(.caption).foregroundColor(.orange)
                            }
                        } else {
                            Text("Pumili muna ng skin sa Skin Browser gamit ang “GAMITIN SA SKIN SCALE”.")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        HStack {
                            Text("Scale")
                            Spacer()
                            Text("\(Int(skinScalePercent))%").font(.headline).monospacedDigit()
                        }
                        Slider(value: $skinScalePercent, in: 10...500, step: 1)
                        Button(action: applySkinScale) {
                            Label(isConverting ? "Ina-apply…" : "APPLY SKIN SCALE SA DOCUMENT", systemImage: "scalemass")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isConverting || inputURL?.pathExtension.lowercased() != "unity3d" || selectedSkinID == nil)
                    }
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    Text(status).font(.footnote).foregroundColor(.secondary)
                    if diagnosticsAvailable {
                        Button { showDiagnostics = true } label: {
                            Label("I-share ang diagnostic log", systemImage: "doc.text.magnifyingglass")
                        }.sheet(isPresented: $showDiagnostics) {
                            ActivityView(activityItems: [diagnosticsFile])
                        }
                    }
                    if let outputURL {
                        Button { showShareSheet = true } label: {
                            Label("I-save / I-share ang output file", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent)
                            .sheet(isPresented: $showShareSheet) {
                                ActivityView(activityItems: [outputURL])
                            }
                    }

                    Divider()
                    HStack {
                        Text("Verified asset catalog").font(.headline)
                        Spacer()
                        Button { loadCatalog() } label: {
                            Image(systemName: "arrow.clockwise")
                        }.disabled(isLoadingCatalog || isConverting)
                    }
                    Picker("Category", selection: $category) {
                        Text("Hero Skins").tag("hero_skin")
                        Text("Recalls").tag("recall")
                        Text("Trails").tag("trail")
                        Text("Maps").tag("map")
                        Text("Radiant Kits").tag("radiant_kit")
                        Text("Other").tag("unclassified")
                    }.pickerStyle(.menu)

                    TextField("Hanapin ang hero o skin name…", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                    Text("\(visibleItems.count) item(s) sa category na ito")
                        .font(.caption).foregroundColor(.secondary)

                    if isLoadingCatalog {
                        ProgressView("Kinukuha ang catalog…").frame(maxWidth: .infinity)
                    } else if visibleItems.isEmpty {
                        Text("Walang item na tumugma sa search sa category na ito.")
                            .font(.footnote).foregroundColor(.secondary)
                            .padding(.vertical, 12)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(visibleItems) { item in
                                CatalogCard(item: item, skinID: resolvedSkinID(for: item), disabled: isConverting, onSelectForScale: {
                                    selectedSkinItem = item
                                    selectedSkinID = resolvedSkinID(for: item)
                                }) {
                                    downloadAndConvert(item)
                                }
                            }
                        }
                    }
                    Text("Ang verified hero at skin names at splash art ay ipinapakita lamang kapag eksaktong tumugma ang pangalan sa source. Kung walang match, archive filename at neutral placeholder ang makikita.")
                        .font(.caption2).foregroundColor(.secondary)
                }.padding(16)
            }
            .navigationTitle("REIN Converter")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Hindi natuloy", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
        .onOpenURL { importFile($0) }
        .onAppear {
            diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
            loadCatalog()
            loadSkinIDMap()
            if let log = try? String(contentsOf: diagnosticsFile, encoding: .utf8),
               log.contains("=== CONVERSION STARTED ==="),
               !log.contains("=== RESULT: SUCCESS ==="),
               !log.contains("=== RESULT: ERROR ===") {
                status = "Biglang natigil ang huling conversion. Tingnan ang diagnostic log."
            }
        }
        .sheet(isPresented: $showImporter) {
            AssetDocumentPicker { importFile($0) }
        }
    }

    private func loadSkinIDMap() {
        URLSession.shared.dataTask(with: skinIDMapURL) { data, response, error in
            guard error == nil, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data, let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawItems = payload["items"] as? [String: Any] else { return }
            let parsed = rawItems.reduce(into: [String: Int]()) { result, entry in
                if let value = entry.value as? NSNumber { result[entry.key] = value.intValue }
            }
            DispatchQueue.main.async { skinIDMap = parsed }
        }.resume()
    }

    private func loadCatalog() {
        guard !isLoadingCatalog else { return }
        isLoadingCatalog = true
        var request = URLRequest(url: catalogURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                isLoadingCatalog = false
                guard error == nil, let http = response as? HTTPURLResponse,
                      http.statusCode == 200, let data,
                      let decoded = try? JSONDecoder().decode(CatalogResponse.self, from: data) else {
                    status = "Hindi ma-load ang catalog. Subukan ang refresh."
                    return
                }
                catalogItems = decoded.items
                status = "Catalog ready: \(catalogItems.count) archive entries. Search by hero / skin name."
            }
        }.resume()
    }

    private func importFile(_ selected: URL) {
        let ext = selected.pathExtension.lowercased()
        guard ext == "unity3d" || ext == "zip" else {
            errorMessage = "Hindi suportado. Pumili ng .unity3d o .zip file."
            return
        }
        let destinationDirectory = documents.appendingPathComponent("Imported", isDirectory: true)
        status = "Ini-import ang \(selected.lastPathComponent)…"
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = selected.startAccessingSecurityScopedResource()
            defer { if scoped { selected.stopAccessingSecurityScopedResource() } }
            var coordinationError: NSError?
            var copyError: Error?
            var importedURL: URL?
            NSFileCoordinator().coordinate(readingItemAt: selected, options: [], error: &coordinationError) { readableURL in
                do {
                    try FileManager.default.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
                    let destination = destinationDirectory.appendingPathComponent(UUID().uuidString + "_" + selected.lastPathComponent)
                    try FileManager.default.copyItem(at: readableURL, to: destination)
                    importedURL = destination
                } catch { copyError = error }
            }
            DispatchQueue.main.async {
                if let failure = coordinationError ?? copyError {
                    errorMessage = "Hindi mabasa ang file: \(failure.localizedDescription)"
                    status = "Import failed."
                } else if let importedURL {
                    inputURL = importedURL
                    outputURL = nil
                    status = "Handa nang i-convert: \(selected.lastPathComponent)"
                } else {
                    errorMessage = "Walang file na na-import."
                }
            }
        }
    }

    private func downloadAndConvert(_ item: CatalogItem) {
        guard !isConverting else { return }
        convertingCatalogItemID = item.id
        isConverting = true
        outputURL = nil
        status = "Dinada-download ang \(item.title)…"
        URLSession.shared.downloadTask(with: item.download_url) { temporaryURL, response, error in
            guard error == nil, let temporaryURL,
                  let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                if let temporaryURL {
                    try? FileManager.default.removeItem(at: temporaryURL)
                }
                DispatchQueue.main.async {
                    isConverting = false
                    convertingCatalogItemID = nil
                    status = "Inalis sa catalog ang item dahil pumalya ang download."
                    errorMessage = error?.localizedDescription ?? "Hindi ma-download ang archive mula sa GitHub."
                }
                return
            }
            do {
                let folder = documents.appendingPathComponent("Imported", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safeName = item.title.replacingOccurrences(of: "/", with: "_")
                let destination = folder.appendingPathComponent(UUID().uuidString + "_" + safeName)
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                let attributes = try FileManager.default.attributesOfItem(atPath: destination.path)
                let actualSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
                guard actualSize > 0 else {
                    throw NSError(domain: "REINDownload", code: 1, userInfo: [NSLocalizedDescriptionKey: "Empty ZIP archive."])
                }
                // The catalog records the exact GitHub blob size. Reject incomplete or
                // unexpectedly changed downloads before passing them to UnityPy.
                if let expectedSize = item.size_bytes, expectedSize > 0, actualSize != expectedSize {
                    try? FileManager.default.removeItem(at: destination)
                    throw NSError(domain: "REINDownload", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "Hindi kumpleto ang download. Expected \\(expectedSize) bytes pero \\(actualSize) bytes lang ang nakuha. Subukang i-download ulit."
                    ])
                }
                DispatchQueue.main.async {
                    inputURL = destination
                    status = "Na-download. Sinisimulan ang conversion…"
                    runConversion(destination)
                }
            } catch {
                DispatchQueue.main.async {
                    isConverting = false
                    convertingCatalogItemID = nil
                    status = "Inalis sa catalog ang item dahil pumalya ang download."
                    errorMessage = error.localizedDescription
                }
            }
        }.resume()
    }

    private func applySkinScale() {
        guard let inputURL else { return }
        guard inputURL.pathExtension.lowercased() == "unity3d",
              let skinID = selectedSkinID, skinID > 0 else {
            errorMessage = "Pumili ng Document.unity3d at isang Skin Browser item na may verified Skin ID."
            return
        }
        isConverting = true
        outputURL = nil
        let outputDirectory = documents.appendingPathComponent("Converted", isDirectory: true)
        status = "Ina-apply ang \(Int(skinScalePercent))% skin scale sa Skin ID \(skinID)…"
        PythonConverter.shared.applySkinScale(
            input: inputURL,
            outputDirectory: outputDirectory,
            skinID: skinID,
            percent: Int(skinScalePercent)
        ) { result in
            DispatchQueue.main.async {
                isConverting = false
                diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
                switch result {
                case .success(let url):
                    outputURL = url
                    status = "Na-save at na-verify ang Document SSkinScale entry. Hindi pa ito in-game tested."
                case .failure(let error):
                    status = "Hindi na-apply ang skin scale."
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func convertSelected() {
        guard let inputURL else { return }
        convertingCatalogItemID = nil
        isConverting = true
        outputURL = nil
        runConversion(inputURL)
    }

    private func runConversion(_ source: URL) {
        let outputDirectory = documents.appendingPathComponent("Converted", isDirectory: true)
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let existingOutputFiles = (try? FileManager.default.contentsOfDirectory(
            at: outputDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        let started = "=== CONVERSION STARTED ===\n\(Date().formatted())\nInput: \(source.lastPathComponent)\n"
        try? started.write(to: diagnosticsFile, atomically: true, encoding: .utf8)
        PythonConverter.shared.convert(input: source, outputDirectory: outputDirectory) { result in
            DispatchQueue.main.async {
                isConverting = false
                diagnosticsAvailable = FileManager.default.fileExists(atPath: diagnosticsFile.path)
                switch result {
                case .success(let url):
                    outputURL = url
                    convertingCatalogItemID = nil
                    status = "Conversion at validation ay matagumpay. Handa ang ZIP."
                case .failure(let error):
                    // Delete only the archive downloaded from the catalog.
                    // Never delete a file the user selected and imported manually.
                    // Keep the downloaded/imported source and catalog entry.
                    // Remove only files newly created by this failed conversion attempt.
                    let fileManager = FileManager.default
                    let currentFiles = (try? fileManager.contentsOfDirectory(
                        at: outputDirectory,
                        includingPropertiesForKeys: nil,
                        options: [.skipsHiddenFiles]
                    )) ?? []
                    let previousPaths = Set(existingOutputFiles.map { $0.standardizedFileURL.path })
                    for file in currentFiles where !previousPaths.contains(file.standardizedFileURL.path) {
                        try? fileManager.removeItem(at: file)
                    }
                    convertingCatalogItemID = nil
                    status = "Conversion failed. Inalis ang partial/error output files; nanatili ang source file at catalog item."
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}

private struct CatalogCard: View {
    let item: CatalogItem
    let skinID: Int?
    let disabled: Bool
    let onSelectForScale: () -> Void
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let imageURL = item.artwork_url ?? item.preview_url {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().frame(maxWidth: .infinity).frame(maxHeight: 210)
                    case .empty, .failure:
                        previewPlaceholder
                    @unknown default:
                        previewPlaceholder
                    }
                }
            } else {
                previewPlaceholder
            }
            Text(item.displayName).font(.subheadline.bold()).lineLimit(2)
            Text(item.category.replacingOccurrences(of: "_", with: " ").capitalized)
                .font(.caption).foregroundColor(.secondary)
            Text(item.repository).font(.caption2).foregroundColor(.secondary).lineLimit(1)
            if item.category == "hero_skin" {
                if let skinID {
                    Text("Skin ID: \(skinID)").font(.caption2).foregroundColor(.secondary)
                }
                Button(action: onSelectForScale) {
                    Label("GAMITIN SA SKIN SCALE", systemImage: "ruler")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(disabled || skinID == nil)
            }
            Link(destination: item.download_url) {
                Label("DOWNLOAD SKIN", systemImage: "arrow.down.to.line")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button(action: action) {
                Label("Download & Convert", systemImage: "arrow.down.to.line.compact")
                    .frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).disabled(disabled)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var previewPlaceholder: some View {
        VStack(spacing: 6) {
            Image(systemName: "photo").font(.system(size: 30))
            Text("Walang verified preview").font(.caption2)
        }
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity)
        .frame(height: 120)
        .background(Color(.tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct AssetDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let unityBundle = UTType(filenameExtension: "unity3d") ?? .data
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.zip, unityBundle], asCopy: true)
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
