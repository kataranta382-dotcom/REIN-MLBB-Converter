import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UIKit
import ZIPFoundation

private struct REINAetherFXVaultEffect: Identifiable {
    let id: String
    let heroName: String
    let heroID: String
    let skinName: String
    let skinID: String
    let effectName: String
    let category: String
    let gameVersion: String
    let assetPaths: [String]
    let packageURL: String
    let previewURL: String
    let source: String
    let notes: String

    var hasPackageURL: Bool {
        guard let components = URLComponents(string: packageURL),
              components.scheme?.lowercased() == "https",
              components.host != nil else { return false }
        return true
    }
}

private struct REINAetherFXVaultDocument {
    let effects: [REINAetherFXVaultEffect]
    let status: String
    let reason: String
    let source: String
    let syncedAt: String

    static func parse(_ data: Data) throws -> REINAetherFXVaultDocument {
        let object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        guard let root = object as? [String: Any] else {
            throw NSError(
                domain: "REINAetherFXVault",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "The FX Vault JSON root must be an object."]
            )
        }

        func text(_ dictionary: [String: Any], _ keys: [String], fallback: String = "") -> String {
            for key in keys {
                if let value = dictionary[key], !(value is NSNull) {
                    let valueText = String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !valueText.isEmpty { return valueText }
                }
            }
            return fallback
        }

        func strings(_ value: Any?) -> [String] {
            if let string = value as? String {
                let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? [] : [trimmed]
            }
            if let values = value as? [String] {
                return values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
            if let values = value as? [[String: Any]] {
                return values.compactMap { row in
                    text(row, ["path", "assetPath", "asset_path", "file", "name"])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }.filter { !$0.isEmpty }
            }
            return []
        }

        func normalized(_ key: String) -> String {
            key.lowercased().filter { $0.isLetter || $0.isNumber }
        }

        func contextValue(_ row: [String: Any], keys: [String]) -> String {
            text(row, keys)
        }

        func looksLikeEffect(_ row: [String: Any]) -> Bool {
            let keys = Set(row.keys.map { normalized($0) })
            return !keys.isDisjoint(with: [
                "effectname", "fxname", "effecttype", "fxtype",
                "assetpath", "assetpaths", "resourcepath", "resourcepaths",
                "packageurl", "downloadurl", "zipurl"
            ])
        }

        var collected: [REINAetherFXVaultEffect] = []
        let effectCollections: Set<String> = [
            "effects", "fx", "visualeffects", "vfx", "presets", "fxpresets",
            "vaultitems", "effectitems", "records", "entries", "items",
            "fxassets", "vfxassets"
        ]
        let wrappers: Set<String> = [
            "data", "vault", "catalog", "payload", "result", "heroes", "skins",
            "collections", "categories"
        ]

        func append(_ row: [String: Any], inherited: [String: String]) {
            func field(_ keys: [String], fallback: String = "") -> String {
                let direct = text(row, keys)
                if !direct.isEmpty { return direct }
                for key in keys {
                    if let value = inherited[key], !value.isEmpty { return value }
                }
                return fallback
            }

            let heroName = field(["heroName", "hero_name", "hero"])
            let heroID = field(["heroId", "hero_id"])
            let skinName = field(["skinName", "skin_name", "skin"])
            let skinID = field(["skinId", "skin_id"])
            let effectName = field(["effectName", "effect_name", "fxName", "fx_name", "name", "title"], fallback: "Unnamed FX")
            let category = field(["category", "type", "effectType", "effect_type", "fxType", "fx_type"], fallback: "Effect")
            let assetPaths = strings(
                row["assetPaths"] ?? row["asset_paths"] ?? row["assetPath"] ?? row["asset_path"]
                    ?? row["assets"] ?? row["files"] ?? row["resources"]
            )
            let packageURL = field([
                "downloadUrl", "download_url", "packageUrl", "package_url",
                "zipUrl", "zip_url", "directDownloadUrl", "direct_download_url"
            ])
            let hasUsefulData = !effectName.isEmpty || !assetPaths.isEmpty || !packageURL.isEmpty
            guard hasUsefulData else { return }

            let identity = field(["id", "effectId", "effect_id", "uuid"], fallback: "\(heroID)-\(skinID)-\(effectName)-\(collected.count)")
            collected.append(REINAetherFXVaultEffect(
                id: identity + "-\(collected.count)",
                heroName: heroName.isEmpty ? "Unassigned hero" : heroName,
                heroID: heroID.isEmpty ? "—" : heroID,
                skinName: skinName.isEmpty ? "Unassigned skin" : skinName,
                skinID: skinID.isEmpty ? "—" : skinID,
                effectName: effectName,
                category: category,
                gameVersion: field(["gameVersion", "game_version", "version", "compatibleVersion", "compatible_version"], fallback: "Not specified"),
                assetPaths: assetPaths,
                packageURL: packageURL,
                previewURL: field(["previewUrl", "preview_url", "imageUrl", "image_url", "iconUrl", "icon_url"]),
                source: field(["source", "provider", "repository"]),
                notes: field(["notes", "description", "detail", "readme"])
            ))
        }

        func collect(_ node: Any, inherited: [String: String], key: String?, depth: Int) {
            guard depth <= 8 else { return }
            if let rows = node as? [Any] {
                let collection = effectCollections.contains(normalized(key ?? ""))
                for item in rows {
                    guard let row = item as? [String: Any] else { continue }
                    var next = inherited
                    let contextPairs: [(String, [String])] = [
                        ("heroName", ["heroName", "hero_name", "hero"]),
                        ("heroID", ["heroId", "hero_id"]),
                        ("skinName", ["skinName", "skin_name", "skin"]),
                        ("skinID", ["skinId", "skin_id"])
                    ]
                    for (destination, aliases) in contextPairs {
                        let value = contextValue(row, keys: aliases)
                        if !value.isEmpty { next[destination] = value }
                    }
                    if collection || (normalized(key ?? "") == "data" && looksLikeEffect(row)) {
                        append(row, inherited: next)
                    } else {
                        collect(row, inherited: next, key: nil, depth: depth + 1)
                    }
                }
                return
            }

            guard let dictionary = node as? [String: Any] else { return }
            var next = inherited
            let contextPairs: [(String, [String])] = [
                ("heroName", ["heroName", "hero_name", "hero"]),
                ("heroID", ["heroId", "hero_id"]),
                ("skinName", ["skinName", "skin_name", "skin"]),
                ("skinID", ["skinId", "skin_id"])
            ]
            for (destination, aliases) in contextPairs {
                let value = contextValue(dictionary, keys: aliases)
                if !value.isEmpty { next[destination] = value }
            }

            for (childKey, child) in dictionary {
                let normalizedKey = normalized(childKey)
                if effectCollections.contains(normalizedKey) || wrappers.contains(normalizedKey) {
                    collect(child, inherited: next, key: childKey, depth: depth + 1)
                }
            }
        }

        collect(root, inherited: [:], key: nil, depth: 0)

        let dataObject = root["data"] as? [String: Any]
        let vaultObject = root["vault"] as? [String: Any]
        let status = text(root, ["status"], fallback: text(dataObject ?? vaultObject ?? [:], ["status"], fallback: collected.isEmpty ? "empty" : "available"))
        let reason = text(root, ["reason", "message"], fallback: text(dataObject ?? vaultObject ?? [:], ["reason", "message"]))
        return REINAetherFXVaultDocument(
            effects: collected,
            status: status,
            reason: reason,
            source: text(root, ["source", "provider"], fallback: text(dataObject ?? [:], ["source", "provider"])),
            syncedAt: text(root, ["synced_at", "syncedAt", "updated_at", "updatedAt"])
        )
    }
}

private struct REINAetherFXVaultShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct REINAetherFXVaultView: View {
    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)

    @State private var effects: [REINAetherFXVaultEffect] = []
    @State private var status = "No FX Vault JSON has been imported."
    @State private var reason = "The public MLBB data source does not expose AetherFX private FX presets."
    @State private var isImporting = false
    @State private var downloadingID: String?
    @State private var importedSource = ""
    @State private var shareURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("AETHERFX FX VAULT", systemImage: "sparkles")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(effects.count) FX")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
            }

            Text(status)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(effects.isEmpty ? .orange : .green)
                .fixedSize(horizontal: false, vertical: true)

            if !reason.isEmpty {
                Text(reason)
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !importedSource.isEmpty {
                Text(importedSource)
                    .font(.system(size: 7, design: .monospaced))
                    .foregroundColor(.gray)
                    .textSelection(.enabled)
            }

            Button {
                isImporting = true
            } label: {
                Label("IMPORT OFFICIAL FX VAULT JSON", systemImage: "square.and.arrow.down")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(11)
                    .background(accent.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)

            if effects.isEmpty {
                Text("Walang FX package records sa kasalukuyang file. Kapag may authorized AetherFX export ka, dito lalabas ang hero, skin, FX type, asset paths at explicit download source.")
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(effects) { effect in
                    effectCard(effect)
                }
            }

            Text("Download-only ang seksiyong ito. Hindi nito ina-apply ang FX sa game files; kailangan pa rin ng verified REIN binary adapter at compatible game-version test.")
                .font(.system(size: 7, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.22), lineWidth: 1))
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false,
            onCompletion: importVaultJSON
        )
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                REINAetherFXVaultShareSheet(items: [shareURL])
                    .preferredColorScheme(.dark)
            }
        }
        .onAppear(perform: loadSavedVault)
    }

    @ViewBuilder
    private func effectCard(_ effect: REINAetherFXVaultEffect) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(effect.effectName)
                .font(.system(size: 10, weight: .black))
                .foregroundColor(.white)
            Text("\(effect.heroName) • \(effect.skinName)")
                .font(.system(size: 8, weight: .semibold))
                .foregroundColor(accent)
            row("FX category", effect.category)
            row("Hero / Skin ID", "\(effect.heroID) / \(effect.skinID)")
            row("Game version", effect.gameVersion)
            if !effect.source.isEmpty { row("Source", effect.source) }
            if !effect.assetPaths.isEmpty {
                Text("ASSET PATHS")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(.gray)
                ForEach(effect.assetPaths, id: \.self) { path in
                    Text(path)
                        .font(.system(size: 7, design: .monospaced))
                        .foregroundColor(.white.opacity(0.78))
                        .textSelection(.enabled)
                }
            }
            if !effect.notes.isEmpty {
                Text(effect.notes)
                    .font(.system(size: 7))
                    .foregroundColor(.gray)
            }
            if effect.hasPackageURL {
                Button {
                    download(effect)
                } label: {
                    Label(
                        downloadingID == effect.id ? "DOWNLOADING…" : "DOWNLOAD FX PACKAGE",
                        systemImage: "arrow.down.circle.fill"
                    )
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(9)
                    .background(accent.opacity(0.26))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(downloadingID != nil)
            } else {
                Text("Walang verified direct HTTPS package URL sa record na ito.")
                    .font(.system(size: 7, weight: .medium))
                    .foregroundColor(.orange)
            }
        }
        .padding(10)
        .background(Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .foregroundColor(.gray)
            Spacer(minLength: 4)
            Text(value)
                .foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .font(.system(size: 7))
    }

    private func vaultURL() -> URL? {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents
            .appendingPathComponent("AetherFXData", isDirectory: true)
            .appendingPathComponent("mlbb_fx_vault.json")
    }

    private func loadSavedVault() {
        guard let url = vaultURL(), FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let document = try REINAetherFXVaultDocument.parse(Data(contentsOf: url))
            apply(document, source: url.lastPathComponent)
        } catch {
            status = "Hindi mabasa ang saved FX Vault JSON: \(error.localizedDescription)"
        }
    }

    private func importVaultJSON(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            status = "Import failed: \(error.localizedDescription)"
        case .success(let urls):
            guard let selectedURL = urls.first else { return }
            let accessed = selectedURL.startAccessingSecurityScopedResource()
            defer {
                if accessed { selectedURL.stopAccessingSecurityScopedResource() }
            }
            do {
                let payload = try Data(contentsOf: selectedURL)
                let parsed = try REINAetherFXVaultDocument.parse(payload)
                guard !parsed.effects.isEmpty else {
                    throw NSError(
                        domain: "REINAetherFXVault",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "Walang FX effect records ang JSON. Hindi ito valid na FX Vault export."]
                    )
                }
                guard let destination = vaultURL() else {
                    throw NSError(
                        domain: "REINAetherFXVault",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "Could not resolve the FX Vault storage location."]
                    )
                }
                try FileManager.default.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try payload.write(to: destination, options: .atomic)
                apply(parsed, source: selectedURL.lastPathComponent)
            } catch {
                status = "FX Vault import failed: \(error.localizedDescription)"
            }
        }
    }

    private func apply(_ document: REINAetherFXVaultDocument, source: String) {
        effects = document.effects
        status = document.effects.isEmpty
            ? "FX data unavailable: \(document.status)"
            : "Loaded \(document.effects.count) FX records."
        reason = document.reason.isEmpty
            ? (document.effects.isEmpty ? "Import an authorized AetherFX FX Vault JSON export to populate this list." : "Records are metadata only until package sources and game compatibility are verified.")
            : document.reason
        importedSource = document.source.isEmpty ? source : "\(document.source) • \(source)"
    }

    private func download(_ effect: REINAetherFXVaultEffect) {
        guard downloadingID == nil,
              let components = URLComponents(string: effect.packageURL),
              components.scheme?.lowercased() == "https",
              let source = components.url else {
            status = "Walang valid HTTPS package URL para sa FX record na ito."
            return
        }

        downloadingID = effect.id
        status = "Downloading \(effect.effectName)…"
        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: source)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    let code = (response as? HTTPURLResponse)?.statusCode ?? -1
                    throw NSError(
                        domain: "REINAetherFXVaultDownload",
                        code: code,
                        userInfo: [NSLocalizedDescriptionKey: "FX package source returned HTTP \(code)."]
                    )
                }
                let size = (try FileManager.default.attributesOfItem(atPath: temporaryURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 0, size <= 1_073_741_824 else {
                    throw NSError(
                        domain: "REINAetherFXVaultDownload",
                        code: 4,
                        userInfo: [NSLocalizedDescriptionKey: "The FX file is empty or exceeds the 1 GB download limit."]
                    )
                }

                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("AetherFXDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let sourceName = source.lastPathComponent.isEmpty ? "fx_asset.bin" : source.lastPathComponent
                let safeName = sourceName.replacingOccurrences(
                    of: #"[^A-Za-z0-9._-]"#,
                    with: "_",
                    options: .regularExpression
                )
                if source.pathExtension.lowercased() == "zip",
                   Archive(url: temporaryURL, accessMode: .read) == nil {
                    throw NSError(
                        domain: "REINAetherFXVaultDownload",
                        code: 5,
                        userInfo: [NSLocalizedDescriptionKey: "The downloaded .zip file is not a readable ZIP archive."]
                    )
                }
                let destination = root.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(safeName)")
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                downloadingID = nil
                status = "Saved \(destination.lastPathComponent) to Documents/AetherFXDownloads. Not applied to game files."
                shareURL = destination
                showShareSheet = true
            } catch {
                downloadingID = nil
                status = "FX download failed: \(error.localizedDescription)"
            }
        }
    }
}
