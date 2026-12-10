import SwiftUI
import UniformTypeIdentifiers

private struct REINSkinScaleEntry: Codable, Identifiable, Equatable {
    /// The numeric value written to BattleSystemConfig.xml as iSkinID.
    var id: String
    var name: String
    var percent: Int
}

struct REINSkinScaleManagerView: View {
    @AppStorage("reinSSkinScaleEntries.v1") private var storedEntries = "[]"
    @State private var documentURL: URL?
    @State private var entryID = ""
    @State private var entryName = ""
    @State private var scalePercent = 100.0
    @State private var showDocumentPicker = false
    @State private var isSaving = false
    @State private var status = "Mag-import ng Document.unity3d, pagkatapos magdagdag ng Hero ID o Skin ID."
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Label("SSKINSCALE MANAGER", systemImage: "list.number")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(accent)
                Text("Standalone na listahan. Hindi kailangan buksan ang Skin Browser at walang automatic navigation.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
            }

            Button { showDocumentPicker = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DOCUMENT.UNITY3D")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(.white)
                        Text(documentURL?.lastPathComponent ?? "Pumili ng Document.unity3d")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "folder").foregroundColor(accent)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .fileImporter(
                isPresented: $showDocumentPicker,
                // .unity3d is not a registered iOS UTI on many devices.
                // Accept generic files, then validate the extension after selection.
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                importDocument(result)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("ADD / EDIT SCALE ENTRY")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)

                TextField("Hero ID / Skin ID (hal. 1071)", text: $entryID)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)

                TextField("Pangalan ng Hero / Skin (hal. Nana)", text: $entryName)
                    .textFieldStyle(.roundedBorder)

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
                .disabled(isSaving)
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
                    Text("Wala pang entry. Ilagay ang ID, pangalan, at percentage sa itaas.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                } else {
                    ForEach(entries) { entry in
                        HStack(spacing: 9) {
                            Button {
                                entryID = entry.id
                                entryName = entry.name
                                scalePercent = Double(entry.percent)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(entry.name)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("ID: \(entry.id)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.white.opacity(0.55))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Spacer(minLength: 3)
                            Text("\(entry.percent)%")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                            Button {
                                saveEntries(entries.filter { $0.id != entry.id })
                                if entryID == entry.id {
                                    entryID = ""
                                    entryName = ""
                                    scalePercent = 100
                                }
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
        .sheet(isPresented: $showShareSheet) {
            if let outputURL {
                ActivityView(activityItems: [outputURL])
            }
        }
    }

    private func importDocument(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            status = "Document import failed: \\(error.localizedDescription)"
        case .success(let urls):
            guard let selected = urls.first,
                  selected.isFileURL,
                  selected.pathExtension.lowercased() == "unity3d" else {
                status = "Pumili ng .unity3d file mula sa Files."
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
                let destination = folder.appendingPathComponent("Document-\\(UUID().uuidString).unity3d")
                var coordinationError: NSError?
                var copyError: Error?

                let coordinator = NSFileCoordinator(filePresenter: nil)
                coordinator.coordinate(
                    readingItemAt: selected,
                    options: .withoutChanges,
                    error: &coordinationError
                ) { coordinatedURL in
                    do {
                        if FileManager.default.fileExists(atPath: destination.path) {
                            try FileManager.default.removeItem(at: destination)
                        }
                        try FileManager.default.copyItem(at: coordinatedURL, to: destination)
                    } catch {
                        copyError = error
                    }
                }

                if let coordinationError { throw coordinationError }
                if let copyError { throw copyError }
                guard FileManager.default.fileExists(atPath: destination.path),
                      (try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 > 0 else {
                    throw NSError(
                        domain: "REIN.SSkinScale.Import",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Nakopya ang file pero walang laman ang destination."]
                    )
                }

                documentURL = destination
                outputURL = nil
                status = "Document imported successfully: \\(selected.lastPathComponent)"
            } catch {
                status = "Document copy failed: \\(error.localizedDescription)"
            }
        }
    }

    private func addOrUpdateEntry() {
        let normalizedID = entryID.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedName = entryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let numericID = Int(normalizedID), numericID > 0 else {
            status = "Invalid ID. Positive number ang kailangan."
            return
        }
        guard !normalizedName.isEmpty else {
            status = "Ilagay ang pangalan ng Hero o Skin."
            return
        }
        let key = String(numericID)
        var updated = entries
        let entry = REINSkinScaleEntry(id: key, name: normalizedName, percent: Int(scalePercent))
        if let index = updated.firstIndex(where: { $0.id == key }) {
            updated[index] = entry
            status = "Na-update ang existing ID \(key). Walang duplicate na idaragdag."
        } else {
            updated.append(entry)
            status = "Naidagdag si \(normalizedName) sa scale list."
        }
        saveEntries(updated)
        entryID = ""
        entryName = ""
        scalePercent = 100
        outputURL = nil
    }

    private func saveEntries(_ values: [REINSkinScaleEntry]) {
        guard let data = try? JSONEncoder().encode(values),
              let json = String(data: data, encoding: .utf8) else { return }
        storedEntries = json
    }

    private func saveToBattleSystemConfig() {
        guard let source = documentURL else {
            status = "Mag-import muna ng Document.unity3d."
            return
        }
        let selectedEntries = entries
        guard !selectedEntries.isEmpty else {
            status = "Magdagdag muna ng kahit isang ID."
            return
        }
        isSaving = true
        outputURL = nil
        status = "Ina-apply ang entries nang sunod-sunod. Pinananatili ang ibang SSkinScale at STransformationScale entries."
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Converted/SSkinScaleManager", isDirectory: true)
        applyEntry(at: 0, entries: selectedEntries, currentDocument: source, outputDirectory: folder)
    }

    private func applyEntry(
        at index: Int,
        entries: [REINSkinScaleEntry],
        currentDocument: URL,
        outputDirectory: URL
    ) {
        guard index < entries.count else {
            isSaving = false
            documentURL = currentDocument
            outputURL = currentDocument
            status = "VERIFIED: \(entries.count) ID(s) naidagdag o na-update sa BattleSystemConfig.xml. Walang duplicate ID."
            return
        }
        let entry = entries[index]
        PythonConverter.shared.applySkinScale(
            document: currentDocument,
            outputDirectory: outputDirectory,
            skinID: Int(entry.id) ?? 0,
            percent: entry.percent
        ) { result in
            switch result {
            case .success(let nextDocument):
                applyEntry(
                    at: index + 1,
                    entries: entries,
                    currentDocument: nextDocument,
                    outputDirectory: outputDirectory
                )
            case .failure(let error):
                isSaving = false
                status = "Hindi natapos sa \(entry.name) (ID \(entry.id)): \(error.localizedDescription). Hindi papalitan ang original Document."
            }
        }
    }
}
