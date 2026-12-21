import Foundation
import SwiftUI
import ZIPFoundation
import UIKit

private enum REINMLBBDexAPI {
    static let baseURL = URL(string: "https://mlbbdex.com")!

    static func fetch(_ path: String) async throws -> Data {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw NSError(
                domain: "REINMLBBDexAPI",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid public catalog endpoint: \(path)"]
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("REIN-MLBB-Converter/1.0 (public catalog mirror)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(
                domain: "REINMLBBDexAPI",
                code: status,
                userInfo: [NSLocalizedDescriptionKey: "MLBB Dex returned HTTP \(status) for \(path)."]
            )
        }

        _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        return data
    }

    static func rootObject(_ data: Data) throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(
                domain: "REINMLBBDexAPI",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "The public API response is not a JSON object."]
            )
        }
        return object
    }

    static func payload(_ data: Data) throws -> Any {
        let root = try rootObject(data)
        guard let data = root["data"] else {
            throw NSError(
                domain: "REINMLBBDexAPI",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "The public API response has no data field."]
            )
        }
        return data
    }

    static func payloadArray(_ data: Data) throws -> [[String: Any]] {
        guard let rows = try payload(data) as? [[String: Any]] else {
            throw NSError(
                domain: "REINMLBBDexAPI",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Expected a data array from the public API."]
            )
        }
        return rows
    }
}

@MainActor
private final class REINMLBBPublicDataStore: ObservableObject {
    struct DatasetRow: Identifiable {
        let id: String
        let title: String
        let fileName: String
        var status: String
        var detail: String
    }

    @Published var isSyncing = false
    @Published var progress = 0.0
    @Published var status = "No public MLBB data downloaded yet."
    @Published var rows: [DatasetRow] = []
    @Published var shareURL: URL?
    @Published var showShareSheet = false

    private let folderName = "AetherFXData"

    private struct HeroFetchResult: Sendable {
        let slug: String
        let profile: Data?
        let builds: Data?
        let error: String?
    }

    func syncAll() async {
        guard !isSyncing else { return }
        isSyncing = true
        progress = 0
        status = "Connecting to the public MLBB data source…"
        defer { isSyncing = false }

        do {
            let heroesData = try await REINMLBBDexAPI.fetch("/api/v1/heroes")
            progress = 0.08
            status = "Downloaded hero index. Fetching items, emblems, spells, rankings and skins…"

            let itemsData = try await REINMLBBDexAPI.fetch("/api/v1/items")
            progress = 0.16
            let emblemsData = try await REINMLBBDexAPI.fetch("/api/v1/emblems")
            progress = 0.24
            let spellsData = try await REINMLBBDexAPI.fetch("/api/v1/spells")
            progress = 0.32
            let rankingsData = try await REINMLBBDexAPI.fetch("/api/v1/rankings")
            progress = 0.40
            let skinsData = try await REINMLBBDexAPI.fetch("/api/v1/skins?limit=100")
            progress = 0.48

            let heroIndex = try REINMLBBDexAPI.payloadArray(heroesData)
            let slugs = heroIndex.compactMap { $0["slug"] as? String }
                .filter { !$0.isEmpty }
            guard !slugs.isEmpty else {
                throw NSError(
                    domain: "REINMLBBPublicData",
                    code: 10,
                    userInfo: [NSLocalizedDescriptionKey: "The hero index was valid JSON but contained no hero slugs."]
                )
            }

            status = "Downloading full profiles and ranked builds for \(slugs.count) heroes…"
            var profileRows: [[String: Any]] = []
            var buildRows: [[String: Any]] = []
            var skillRows: [[String: Any]] = []
            var completed = 0
            let batchSize = 5

            for start in stride(from: 0, to: slugs.count, by: batchSize) {
                let end = min(start + batchSize, slugs.count)
                let batch = Array(slugs[start..<end])

                await withTaskGroup(of: HeroFetchResult.self) { group in
                    for slug in batch {
                        group.addTask {
                            await Self.fetchHero(slug: slug)
                        }
                    }

                    for await result in group {
                        completed += 1

                        if let profileData = result.profile,
                           let profileRoot = try? REINMLBBDexAPI.rootObject(profileData),
                           let profile = profileRoot["data"] as? [String: Any] {
                            let normalized = Self.resolveImagePaths(profile)
                            var row = normalized
                            row["slug"] = result.slug
                            profileRows.append(row)

                            if let skills = profile["skills"] as? [[String: Any]] {
                                skillRows.append([
                                    "hero_slug": result.slug,
                                    "hero_name": profile["name"] ?? result.slug,
                                    "skills": skills
                                ])
                            }
                        }

                        if let buildsData = result.builds,
                           let buildsRoot = try? REINMLBBDexAPI.rootObject(buildsData),
                           let builds = buildsRoot["data"] {
                            buildRows.append([
                                "hero_slug": result.slug,
                                "builds": Self.resolveImagePaths(builds)
                            ])
                        }

                        let fraction = Double(completed) / Double(max(slugs.count, 1))
                        progress = 0.48 + (fraction * 0.48)
                        if let error = result.error {
                            status = "Fetched \(completed)/\(slugs.count) hero profiles. Some records need retry: \(error)"
                        } else {
                            status = "Fetched \(completed)/\(slugs.count) hero profiles and ranked builds…"
                        }
                    }
                }
            }

            let itemPayload = try REINMLBBDexAPI.payload(itemsData)
            let emblemPayload = try REINMLBBDexAPI.payload(emblemsData)
            let spellPayload = try REINMLBBDexAPI.payload(spellsData)
            let rankingPayload = try REINMLBBDexAPI.payload(rankingsData)
            let skinPayload = try REINMLBBDexAPI.payload(skinsData)
            let skillIconCount = skillRows.reduce(0) { count, hero in
                let skills = hero["skills"] as? [[String: Any]] ?? []
                return count + skills.filter { skill in
                    ["icon", "icon_url", "iconUrl", "image", "image_url"]
                        .contains(where: { skill[$0] != nil && !(skill[$0] is NSNull) })
                }.count
            }
            let roleRows = (emblemPayload as? [[String: Any]] ?? []).compactMap { emblem -> [String: Any]? in
                guard let role = emblem["role"] ?? emblem["name"] else { return nil }
                return ["role": role, "emblem": emblem, "icon": emblem["icon"] ?? emblem["image"] ?? NSNull()]
            }
            let now = ISO8601DateFormatter().string(from: Date())

            let output: [(String, Any, String, String, String)] = [
                (
                    "mlbb_build_items.json",
                    [
                        "items": itemPayload,
                        "hero_builds": buildRows,
                        "hero_build_record_count": buildRows.count
                    ],
                    "Available",
                    "\( (itemPayload as? [[String: Any]])?.count ?? 0 ) items • \(buildRows.count) hero build records",
                    "Mobile Legends Wiki data for items (CC BY-SA); MLBB Dex ranked build analysis (MIT)."
                ),
                (
                    "mlbb_emblems_2026.json",
                    ["emblems": emblemPayload, "battle_spells": spellPayload],
                    "Available",
                    "\( (emblemPayload as? [[String: Any]])?.count ?? 0 ) emblems • battle spells included",
                    "Mobile Legends Wiki data via MLBB Dex (CC BY-SA). Not an export of AetherFX's private presets."
                ),
                (
                    "mlbb_heroes_with_icons.json",
                    ["hero_index": heroIndex, "profiles": profileRows],
                    "Available",
                    "\(heroIndex.count) hero index rows • \(profileRows.count) full profiles",
                    "Mobile Legends Wiki data via MLBB Dex (CC BY-SA); artwork URLs are retained with source attribution."
                ),
                (
                    "mlbb_fx_vault.json",
                    [
                        "format": "rein.aetherfx.fx-vault",
                        "format_version": 1,
                        "status": "official_export_required",
                        "effects": [],
                        "required_fields": [
                            "hero_id",
                            "skin_id",
                            "effect_name",
                            "category",
                            "asset_paths",
                            "package_url",
                            "game_version"
                        ],
                        "reason": "No public MLBB Dex equivalent for AetherFX's own FX Vault presets was identified. Import an authorized AetherFX export to populate effects; package URLs and asset mappings are never guessed."
                    ],
                    "Requires AetherFX export",
                    "Structured FX Vault template • 0 unverified records",
                    "AetherFX-owned dataset. This is a schema/status template, not official FX Vault content."
                ),
                (
                    "mlbb_hero_best_combos.json",
                    [
                        "status": "not_exposed_by_public_source",
                        "data": [],
                        "related_counter_data_available": true,
                        "reason": "The public source exposes hero builds and counter relationships, not verified ally-team synergy or best-combo lineups. Counter data is retained in full hero profiles and must not be mislabeled as combos."
                    ],
                    "Not available from source",
                    "No verified ally-combo endpoint",
                    "No combo records invented. Public hero counter/build data remains in the profile datasets."
                ),
                (
                    "mlbb_hero_skill_icons.json",
                    [
                        "skills_by_hero": skillRows,
                        "skill_icon_records_detected": skillIconCount,
                        "status": skillIconCount > 0 ? "partial" : "skill_text_without_icon_urls",
                        "reason": "Full hero profiles provide skill metadata. Individual skill icon URLs are included only when present in the source response."
                    ],
                    skillIconCount > 0 ? "Partial" : "Skill metadata only",
                    "\(skillRows.count) hero skill groups • \(skillIconCount) icon URLs detected",
                    "Mobile Legends Wiki data via MLBB Dex (CC BY-SA). Missing skill icons are not synthesized."
                ),
                (
                    "mlbb_hero_statistics.json",
                    rankingPayload,
                    "Available",
                    "Ranked hero statistics with source measurement date",
                    "MLBB Dex ranked statistics; source and measuredAt metadata are retained."
                ),
                (
                    "mlbb_hero_wiki_assets.json",
                    ["heroes": profileRows, "latest_skins": skinPayload],
                    "Available",
                    "\(profileRows.count) hero profiles • portrait, skin and illustration fields retained",
                    "Mobile Legends Wiki data via MLBB Dex (CC BY-SA). Image rights remain with their respective owners."
                ),
                (
                    "mlbb_role_icons.json",
                    [
                        "role_emblem_icons": roleRows,
                        "status": roleRows.isEmpty ? "no_role_icons_detected" : "role_emblem_icons",
                        "reason": "The public source exposes role emblem icons. These are retained as role/emblem artwork and are not claimed to be AetherFX's private role-icon pack."
                    ],
                    roleRows.isEmpty ? "No icon URLs detected" : "Role emblem icons",
                    "\(roleRows.count) role/emblem mappings",
                    "Mobile Legends Wiki data via MLBB Dex (CC BY-SA)."
                )
            ]

            let root = try storageFolder()
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            var newRows: [DatasetRow] = []
            var writtenURLs: [URL] = []

            for (fileName, payload, state, detail, license) in output {
                let envelope: [String: Any] = [
                    "schema_version": 1,
                    "dataset": fileName,
                    "provider": "REIN public MLBB data mirror",
                    "source": "https://mlbbdex.com",
                    "license_and_attribution": license,
                    "synced_at": now,
                    "status": state,
                    "data": payload
                ]
                let url = root.appendingPathComponent(fileName)
                try writeJSON(envelope, to: url)
                writtenURLs.append(url)
                newRows.append(DatasetRow(
                    id: fileName,
                    title: fileName.replacingOccurrences(of: ".json", with: ""),
                    fileName: fileName,
                    status: state,
                    detail: detail
                ))
            }

            let manifest: [String: Any] = [
                "schema_version": 1,
                "provider": "REIN public MLBB data mirror",
                "source": "https://mlbbdex.com/en/api-doc",
                "synced_at": now,
                "attribution": "Wiki material is CC BY-SA and must retain attribution and share-alike terms. MLBB Dex build analysis is MIT-licensed. Hero, skin, item artwork and game names remain the property of their respective rights holders.",
                "aetherfx_official_vault": "Not downloaded. No public endpoint for AetherFX private FX Vault or authenticated metadata bundle was used.",
                "datasets": output.map { item in
                    [
                        "file": item.0,
                        "status": item.2,
                        "detail": item.3
                    ]
                }
            ]
            let manifestURL = root.appendingPathComponent("mlbb_public_data_manifest.json")
            try writeJSON(manifest, to: manifestURL)
            writtenURLs.append(manifestURL)

            rows = newRows
            progress = 1
            status = "Public data pack saved offline. \(profileRows.count)/\(slugs.count) hero profiles and \(buildRows.count) ranked-build records downloaded. AetherFX FX Vault and verified ally combos remain unavailable without their original source."
        } catch {
            status = "Public data sync failed: \(error.localizedDescription). Existing offline files were kept."
        }
    }

    func exportOfflinePack() {
        do {
            let root = try storageFolder()
            let files = try FileManager.default.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: nil
            ).filter { $0.pathExtension.lowercased() == "json" }

            guard !files.isEmpty else {
                throw NSError(
                    domain: "REINMLBBPublicData",
                    code: 20,
                    userInfo: [NSLocalizedDescriptionKey: "No downloaded JSON files are available to export."]
                )
            }

            let exportRoot = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let zipURL = exportRoot.appendingPathComponent("REIN-MLBB-Public-Data-Pack.zip")
            if FileManager.default.fileExists(atPath: zipURL.path) {
                try FileManager.default.removeItem(at: zipURL)
            }
            guard let archive = Archive(url: zipURL, accessMode: .create) else {
                throw NSError(
                    domain: "REINMLBBPublicData",
                    code: 21,
                    userInfo: [NSLocalizedDescriptionKey: "Could not create the offline JSON archive."]
                )
            }
            for file in files {
                try archive.addEntry(
                    with: file.lastPathComponent,
                    fileURL: file,
                    compressionMethod: .deflate
                )
            }
            shareURL = zipURL
            showShareSheet = true
        } catch {
            status = "Could not export offline pack: \(error.localizedDescription)"
        }
    }

    private func storageFolder() throws -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent(folderName, isDirectory: true)
    }

    private func writeJSON(_ object: Any, to url: URL) throws {
        guard JSONSerialization.isValidJSONObject(object) else {
            throw NSError(
                domain: "REINMLBBPublicData",
                code: 22,
                userInfo: [NSLocalizedDescriptionKey: "A generated dataset was not a valid JSON object."]
            )
        }
        let data = try JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted, .sortedKeys]
        )
        try data.write(to: url, options: .atomic)
    }

    private static func fetchHero(slug: String) async -> HeroFetchResult {
        async let profileRequest: Data? = try? await REINMLBBDexAPI.fetch("/api/v1/heroes/\(slug)")
        async let buildsRequest: Data? = try? await REINMLBBDexAPI.fetch("/api/v1/heroes/\(slug)/builds")
        let profile = await profileRequest
        let builds = await buildsRequest
        let errors = [
            profile == nil ? "profile \(slug)" : nil,
            builds == nil ? "builds \(slug)" : nil
        ].compactMap { $0 }
        return HeroFetchResult(
            slug: slug,
            profile: profile,
            builds: builds,
            error: errors.isEmpty ? nil : errors.joined(separator: ", ")
        )
    }

    private static func resolveImagePaths(_ value: Any) -> Any {
        if let string = value as? String,
           string.hasPrefix("/") {
            return URL(string: string, relativeTo: REINMLBBDexAPI.baseURL)?.absoluteURL.absoluteString ?? string
        }
        if let array = value as? [Any] {
            return array.map(resolveImagePaths)
        }
        if let dictionary = value as? [String: Any] {
            return dictionary.mapValues(resolveImagePaths)
        }
        return value
    }
}

private struct REINMLBBDataActivitySheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Downloads public MLBB reference data and keeps AetherFX-only datasets explicitly separate.
struct REINMLBBPublicDataDownloaderView: View {
    @StateObject private var store = REINMLBBPublicDataStore()
    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("PUBLIC MLBB DATA DOWNLOADER", systemImage: "icloud.and.arrow.down")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                if store.isSyncing {
                    ProgressView().tint(accent)
                }
            }

            Text("Downloads heroes, full profiles, ranked builds, items, emblems, statistics and wiki artwork from the public MLBBDex JSON API. This is a credited community-data mirror, not an AetherFX Cloud Vault export.")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                Task { await store.syncAll() }
            } label: {
                HStack {
                    Image(systemName: "arrow.down.circle.fill")
                    Text(store.isSyncing ? "SYNCING PUBLIC DATA…" : "DOWNLOAD / UPDATE ALL PUBLIC DATA")
                }
                .font(.system(size: 9, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(11)
                .background(accent.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            .disabled(store.isSyncing)

            if store.isSyncing {
                ProgressView(value: store.progress).tint(accent)
            }

            Text(store.status)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(store.status.localizedCaseInsensitiveContains("failed") ? .orange : .gray)
                .fixedSize(horizontal: false, vertical: true)

            if !store.rows.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(store.rows) { row in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(row.fileName)
                                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text(row.status.uppercased())
                                    .font(.system(size: 6, weight: .black))
                                    .foregroundColor(row.status == "Available" ? .green : .orange)
                            }
                            Text(row.detail)
                                .font(.system(size: 7))
                                .foregroundColor(.gray)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                        if row.id != store.rows.last?.id {
                            Divider().overlay(Color.white.opacity(0.06))
                        }
                    }
                }
                .padding(9)
                .background(Color.black.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 9))

                Button {
                    store.exportOfflinePack()
                } label: {
                    Label("EXPORT OFFLINE JSON PACK", systemImage: "square.and.arrow.up")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
            }

            Text("Source: mlbbdex.com • Wiki-derived text/data requires CC BY-SA attribution and share-alike. The FX Vault and ally-team best-combo files are marked unavailable rather than filled with guessed records.")
                .font(.system(size: 7, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .background(Color.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .sheet(isPresented: $store.showShareSheet) {
            if let url = store.shareURL {
                REINMLBBDataActivitySheet(activityItems: [url])
                    .preferredColorScheme(.dark)
            }
        }
    }
}
