import SwiftUI
import UniformTypeIdentifiers

private struct REINSkinScaleEntry: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var percent: Int
}

struct REINSkinScaleManagerView: View {
    @AppStorage("reinSSkinScaleEntries.v1") private var storedEntries = "[]"
    @State private var documentURL: URL?
    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var selectedHeroSlug = ""
    @State private var skins: [REINLiveSkinCatalog.Skin] = []
    @State private var selectedSkinID = ""
    @State private var scriptOffset = 1000
    @State private var scalePercent = 100.0
    @State private var isLoadingHeroes = false
    @State private var isLoadingSkins = false
    @State private var isSaving = false
    @State private var status = "Pumili ng Document.unity3d at hero. Awtomatikong kukunin ang verified Skin ID."
    @State private var outputURL: URL?
    @State private var showShareSheet = false

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)

    private var entries: [REINSkinScaleEntry] {
        guard let data = storedEntries.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([REINSkinScaleEntry].self, from: data) else {
            return []
        }
        return decoded
    }

    private var selectedHero: REINLiveSkinCatalog.Hero? {
        heroes.first { $0.slug == selectedHeroSlug }
    }

    private var selectedSkin: REINLiveSkinCatalog.Skin? {
        skins.first { $0.sourceSkinID == selectedSkinID }
    }

    private var selectedScriptSkinID: String? {
        guard let rawID = selectedSkin?.sourceSkinID,
              let numericID = Int(rawID), numericID > 0 else { return nil }
        return String(numericID + scriptOffset)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Label("SSKINSCALE MANAGER", systemImage: "list.number")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(accent)
                Text("Pumili ng hero at skin mula sa catalogue. Walang manual Hero ID o Skin ID field.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
            }

            HStack(spacing: 10) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("BUNDLED DOCUMENT.UNITY3D")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text(documentURL?.lastPathComponent ?? "Loading built-in game document…")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: documentURL == nil ? "clock" : "checkmark.seal.fill")
                    .foregroundColor(documentURL == nil ? .orange : .green)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 11))

            VStack(alignment: .leading, spacing: 10) {
                Text("SELECT HERO")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)

                if isLoadingHeroes {
                    HStack {
                        ProgressView().tint(accent)
                        Text("Loading hero list…")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    Picker("Hero", selection: $selectedHeroSlug) {
                        Text("Pumili ng Hero").tag("")
                        ForEach(heroes) { hero in
                            Text(hero.name).tag(hero.slug)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)
                    .disabled(heroes.isEmpty || isSaving)
                }

                Text("SELECT SKIN")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)

                if isLoadingSkins {
                    HStack {
                        ProgressView().tint(accent)
                        Text("Loading verified Skin IDs…")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    Picker("Skin", selection: $selectedSkinID) {
                        Text("Pumili ng skin").tag("")
                        ForEach(skins.filter { $0.sourceSkinID != nil }) { skin in
                            Text(skin.name)
                                .tag(skin.sourceSkinID ?? "")
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)
                    .disabled(skins.filter { $0.sourceSkinID != nil }.isEmpty || isSaving)
                }

                Text("SCRIPT OFFSET")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Picker("Script Offset", selection: $scriptOffset) {
                    Text("+1000 Script Offset").tag(1000)
                    Text("+2000 Script Offset").tag(2000)
                }
                .pickerStyle(.segmented)
                .tint(accent)
                .disabled(isSaving)

                if let hero = selectedHero, let skin = selectedSkin, let scriptID = selectedScriptSkinID {
                    Text("\(hero.name) • \(skin.name) • Script Skin ID: \(scriptID)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                        .textSelection(.enabled)
                } else if !isLoadingSkins && !selectedHeroSlug.isEmpty {
                    Text("Walang verified numeric Skin ID para sa napiling hero/skin. Hindi ito idaragdag sa XML.")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }

                HStack {
                    Text("SCALE")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white.opacity(0.7))
                    Spacer()
                    Text("\(Int(scalePercent))%")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                Slider(value: $scalePercent, in: 10...500, step: 1)
                    .tint(accent)
                    .disabled(isSaving)

                Button(action: addOrUpdateEntry) {
                    Label("ADD / UPDATE SA LISTAHAN", systemImage: "plus.circle.fill")
                        .font(.system(size: 11, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(accent)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(selectedSkin == nil || isSaving)
            }
            .padding(14)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("SCALE ENTRIES")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(accent)
                    Spacer()
                    Text("\(entries.count) ITEMS")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white.opacity(0.55))
                }

                if entries.isEmpty {
                    Text("Pumili ng hero, skin, at scale percentage sa itaas.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                } else {
                    ForEach(entries) { entry in
                        HStack(spacing: 9) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.name)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                Text("iSkinID: \(entry.id)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.55))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer(minLength: 3)
                            Text("\(entry.percent)%")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                            Button {
                                saveEntries(entries.filter { $0.id != entry.id })
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.red)
                                    .padding(7)
                            }
                            .buttonStyle(.plain)
                            .disabled(isSaving)
                        }
                        .padding(11)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
            }

            Button(action: saveToBattleSystemConfig) {
                HStack {
                    if isSaving { ProgressView().tint(.white) }
                    Text(isSaving ? "APPLYING & VERIFYING…" : "SAVE TO BATTLESYSTEMCONFIG")
                }
                .font(.system(size: 13, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color(red: 0.72, green: 0.08, blue: 0.13))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(documentURL == nil || entries.isEmpty || isSaving)
            .opacity(documentURL == nil || entries.isEmpty ? 0.48 : 1)

            Text(status)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.68))
                .frame(maxWidth: .infinity, alignment: .leading)

            if let outputURL {
                VStack(alignment: .leading, spacing: 7) {
                    Label("VERIFIED DOCUMENT OUTPUT", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.green)
                    Text(outputURL.lastPathComponent)
                        .font(.system(size: 10))
                        .foregroundColor(.white)
                        .textSelection(.enabled)
                    Button { showShareSheet = true } label: {
                        Label("EXPORT DOCUMENT", systemImage: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(11)
                            .background(Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .onAppear { loadBundledDocumentIfNeeded(); loadHeroesIfNeeded() }
        .onChange(of: selectedHeroSlug) { _ in loadSelectedHeroSkins() }
        .sheet(isPresented: $showShareSheet) {
            if let outputURL {
                ActivityView(activityItems: [outputURL])
            }
        }
    }

    private func loadBundledDocumentIfNeeded() {
        guard documentURL == nil else { return }
        guard let bundledURL = Bundle.main.url(forResource: "Document", withExtension: "unity3d") else {
            status = "Bundled Document.unity3d not found. Rebuild required."
            return
        }
        do {
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("SSkinScaleManager", isDirectory: true)
            try FileManager.default.createDirectory(
                at: folder,
                withIntermediateDirectories: true,
                attributes: nil
            )
            let convertedFolder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Converted/SSkinScaleManager", isDirectory: true)
            let previousOutput = convertedFolder.appendingPathComponent("Document_SkinScale_Updated.unity3d")
            if FileManager.default.fileExists(atPath: previousOutput.path) {
                let handle = try FileHandle(forReadingFrom: previousOutput)
                let header = try handle.read(upToCount: 4) ?? Data()
                try handle.close()
                let savedSize = (try previousOutput.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0
                if header == Data("MLBB".utf8), savedSize > 0 {
                    documentURL = previousOutput
                    outputURL = previousOutput
                    status = "Previous verified BattleSystemConfig output restored (\(savedSize) bytes)."
                    return
                }
            }

            let destination = folder.appendingPathComponent("Document.unity3d")
            if !FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.copyItem(at: bundledURL, to: destination)
            }
            let bundledSize = (try bundledURL.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0
            let workingSize = (try destination.resourceValues(forKeys: [.fileSizeKey])).fileSize ?? 0
            guard bundledSize > 0, workingSize == bundledSize else {
                throw NSError(
                    domain: "REIN.SSkinScale.Bundle",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Hindi tugma ang laki ng bundled at working Document.unity3d."]
                )
            }
            documentURL = destination
            status = "Built-in Document.unity3d loaded and verified (\(workingSize) bytes)."
        } catch {
            status = "Hindi ma-load ang built-in Document.unity3d: \(error.localizedDescription)"
        }
    }

    private func loadHeroesIfNeeded() {
        guard heroes.isEmpty, !isLoadingHeroes else { return }
        isLoadingHeroes = true
        Task {
            do {
                let loaded = try await REINLiveSkinCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    isLoadingHeroes = false
                    status = "Loaded \(heroes.count) heroes. Pumili ng hero para kunin ang verified game Skin IDs."
                }
            } catch {
                await MainActor.run {
                    isLoadingHeroes = false
                    status = "Hindi ma-load ang hero catalogue: \(error.localizedDescription)"
                }
            }
        }
    }

    private func loadSelectedHeroSkins() {
        guard let hero = selectedHero else {
            skins = []
            selectedSkinID = ""
            return
        }
        isLoadingSkins = true
        skins = []
        selectedSkinID = ""
        Task {
            do {
                let loaded = try await REINLiveSkinCatalog.fetchSkinDetails(for: hero)
                await MainActor.run {
                    skins = loaded
                    if let firstVerified = loaded.first(where: { $0.sourceSkinID != nil }) {
                        selectedSkinID = firstVerified.sourceSkinID ?? ""
                        status = "Loaded \(hero.name). Auto-selected verified Skin ID \(selectedSkinID)."
                    } else {
                        status = "Walang numeric game Skin ID na ibinigay para kay \(hero.name)."
                    }
                    isLoadingSkins = false
                }
            } catch {
                await MainActor.run {
                    isLoadingSkins = false
                    status = "Hindi makuha ang skins ni \(hero.name): \(error.localizedDescription)"
                }
            }
        }
    }

    private func importDocument(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            status = "Document import failed: \(error.localizedDescription)"
        case .success(let urls):
            guard let selected = urls.first,
                  selected.isFileURL,
                  selected.pathExtension.lowercased() == "unity3d" else {
                status = "Pumili ng Document.unity3d file mula sa Files."
                return
            }

            let hasAccess = selected.startAccessingSecurityScopedResource()
            defer {
                if hasAccess { selected.stopAccessingSecurityScopedResource() }
            }

            do {
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("ImportedSSkinScale", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder,
                    withIntermediateDirectories: true,
                    attributes: nil
                )
                let destination = folder.appendingPathComponent("Document-\(UUID().uuidString).unity3d")
                var coordinationError: NSError?
                var copyError: Error?

                let coordinator = NSFileCoordinator(filePresenter: nil)
                coordinator.coordinate(
                    readingItemAt: selected,
                    options: .withoutChanges,
                    error: &coordinationError
                ) { coordinatedURL in
                    do {
                        try FileManager.default.copyItem(at: coordinatedURL, to: destination)
                    } catch {
                        copyError = error
                    }
                }

                if let coordinationError { throw coordinationError }
                if let copyError { throw copyError }
                let fileSize = (try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                guard FileManager.default.fileExists(atPath: destination.path), fileSize > 0 else {
                    throw NSError(
                        domain: "REIN.SSkinScale.Import",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Nakopya ang file pero walang laman ang destination."]
                    )
                }

                documentURL = destination
                outputURL = nil
                status = "Document imported: \(selected.lastPathComponent) (\(fileSize) bytes)."
            } catch {
                status = "Document copy failed: \(error.localizedDescription)"
            }
        }
    }

    private func addOrUpdateEntry() {
        guard let hero = selectedHero, let skin = selectedSkin,
              let rawID = skin.sourceSkinID,
              !rawID.isEmpty, rawID.allSatisfy(\.isNumber),
              let numericID = Int(rawID), numericID > 0 else {
            status = "Walang valid numeric Skin ID ang napiling skin. Walang idadagdag."
            return
        }
        let key = String(numericID + scriptOffset)
        var updated = entries
        let label = "\(hero.name) • \(skin.name)"
        let entry = REINSkinScaleEntry(id: key, name: label, percent: Int(scalePercent))
        if let index = updated.firstIndex(where: { $0.id == key }) {
            updated[index] = entry
            status = "Na-update ang existing Script Skin ID \(key). Walang duplicate."
        } else {
            updated.append(entry)
            status = "Naidagdag: \(label), Script Skin ID \(key)."
        }
        saveEntries(updated)
        outputURL = nil
    }

    private func saveEntries(_ values: [REINSkinScaleEntry]) {
        guard let data = try? JSONEncoder().encode(values),
              let json = String(data: data, encoding: .utf8) else { return }
        storedEntries = json
    }

    private func saveToBattleSystemConfig() {
        guard let source = documentURL else {
            status = "Built-in Document.unity3d is not loaded."
            return
        }
        let selectedEntries = entries
        guard !selectedEntries.isEmpty else {
            status = "Pumili muna ng hero at skin, pagkatapos idagdag sa listahan."
            return
        }

        var seenIDs = Set<String>()
        var request: [[String: Any]] = []
        for entry in selectedEntries {
            guard !entry.id.isEmpty, entry.id.allSatisfy(\.isNumber), entry.id.contains(where: { $0 != "0" }), (10...500).contains(entry.percent) else {
                status = "Invalid Skin ID o scale percentage sa listahan. Walang binagong Document."
                return
            }
            guard seenIDs.insert(entry.id).inserted else {
                status = "May duplicate Skin ID sa Save list (\(entry.id)). Iisang entry lang ang kailangan."
                return
            }
            request.append([
                "skinID": entry.id,
                "percent": entry.percent,
                "name": entry.name
            ])
        }

        guard JSONSerialization.isValidJSONObject(request),
              let requestData = try? JSONSerialization.data(withJSONObject: request),
              let entriesJSON = String(data: requestData, encoding: .utf8) else {
            status = "Hindi maihanda ang SSkinScale batch request."
            return
        }

        isSaving = true
        outputURL = nil
        status = "Ina-apply ang \(request.count) Skin ID(s) sa isang XML update at isang streaming repack…"
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Converted/SSkinScaleManager", isDirectory: true)

        PythonConverter.shared.applySkinScaleBatch(
            document: source,
            outputDirectory: folder,
            entriesJSON: entriesJSON
        ) { result in
            isSaving = false
            switch result {
            case .success(let (updatedDocument, report)):
                documentURL = updatedDocument
                outputURL = updatedDocument
                let appliedCount = report["entryCount"] as? Int ?? request.count
                let duplicateIDs = report["deduplicatedExistingIds"] as? [String] ?? []
                if duplicateIDs.isEmpty {
                    status = "VERIFIED: \(appliedCount) Skin ID(s) saved. Isang repack lang; untouched assets checked and preserved."
                } else {
                    status = "VERIFIED: \(appliedCount) Skin ID(s) saved. Inayos ang identical duplicate ID(s): \(duplicateIDs.joined(separator: ", ")). Iisang repack lang."
                }
            case .failure(let error):
                status = "Hindi natapos ang SSkinScale batch: \(error.localizedDescription). Hindi papalitan ang original Document."
            }
        }
    }

}
