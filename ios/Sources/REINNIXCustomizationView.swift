import SwiftUI
import Foundation

private struct NIXCustomizationEntry: Identifiable {
    let id: String
    let title: String
    let detail: String
    let status: String
    let bundledPath: String?
    var downloadURL: String? = nil
    var imageURL: String? = nil
}

struct REINNIXCustomizationView: View {
    @State private var selectedCategory = "Battle Emotes"
    @State private var searchText = ""
    @State private var entries: [String: [NIXCustomizationEntry]] = [:]
    @State private var counts: [String: Int] = [:]
    @State private var statusMessage: String?
    @State private var loadError: String?

    // Show real catalog artwork when an item provides a verified image URL.
    private let categories = [
        "Battle Emotes", "Recall", "Respawn", "Elimination", "Notification",
        "Trail", "Flying Vehicles", "Graffiti", "Radiant Kits", "Sacred Statues"
    ]
    private let red = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var visibleEntries: [NIXCustomizationEntry] {
        let rows = entries[selectedCategory] ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return rows }
        return rows.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.detail.localizedCaseInsensitiveContains(query) ||
            $0.status.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PREPARATIONS")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
            Text("Browse visual previews for available preparation assets.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                            searchText = ""
                        } label: {
                            Text(category.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedCategory == category ? .white : .white.opacity(0.68))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(selectedCategory == category ? red : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search this category", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(11)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if let loadError {
                messageCard(loadError, warning: true)
            } else {
                HStack {
                    Text(selectedCategory.uppercased())
                        .font(.system(size: 11, weight: .black))
                        .tracking(0.7)
                        .foregroundColor(red)
                    Spacer()
                    Text("\(visibleEntries.count) / \(counts[selectedCategory] ?? entries[selectedCategory]?.count ?? 0)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.58))
                }
                if visibleEntries.isEmpty {
                    messageCard("No records found in this category.", warning: false)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleEntries) { entry in
                            entryCard(entry)
                        }
                    }
                }
            }
            if let statusMessage {
                messageCard(statusMessage, warning: false)
            }
        }
        .onAppear(perform: loadResources)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NIX CUSTOMIZATION & PREPARATION")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
            Text("Original bundled catalogs, local ZIP templates, restoration packages and resource manifests.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                summaryCount("RADIANT RECORDS", counts["Radiant Kits"] ?? 0)
                summaryCount("GRAFFITI RECORDS", counts["Graffiti"] ?? 0)
                summaryCount("VEHICLE TARGETS", counts["Flying Vehicles"] ?? 0)
                summaryCount("PREPARATION", counts["Preparation"] ?? 0)
                summaryCount("BACKGROUND PACKS", counts["Backgrounds"] ?? 0)
                summaryCount("LOBBY SOUNDS", counts["Background Sounds"] ?? 0)
                summaryCount("BUNDLED ZIP FILES", counts["ZIP Archives"] ?? 0)
                summaryCount("ALL BUNDLED FILES", counts["Bundled Files"] ?? 0)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func summaryCount(_ title: String, _ count: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(count.formatted())
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Text(title)
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func entryCard(_ entry: NIXCustomizationEntry) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Group {
                if let raw = entry.imageURL, let url = URL(string: raw), url.scheme == "https" {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            ZStack {
                                Color.white.opacity(0.07)
                                Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                            }
                        }
                    }
                } else {
                    ZStack {
                        Color.white.opacity(0.07)
                        Image(systemName: "photo").foregroundColor(.white.opacity(0.35))
                    }
                }
            }
            .frame(width: 76, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !entry.detail.isEmpty {
                    Text(entry.detail)
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.58))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(entry.status)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(entry.bundledPath == nil && entry.downloadURL == nil ? .orange : .green)
            }
            Spacer(minLength: 3)
            if entry.bundledPath != nil {
                Button {
                    saveBundledAsset(entry)
                } label: {
                    Text("SAVE")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(red)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else if entry.downloadURL != nil {
                Button {
                    downloadExternal(entry)
                } label: {
                    Text("DOWNLOAD")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(red)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func messageCard(_ message: String, warning: Bool) -> some View {
        Text(message)
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(warning ? .orange : .white.opacity(0.68))
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func resourceURL(_ relativePath: String) -> URL? {
        let base = Bundle.main.resourceURL
        let candidates = [
            base?.appendingPathComponent("NIXVault/NIXVaultData/\(relativePath)"),
            base?.appendingPathComponent("NIXVaultData/\(relativePath)")
        ].compactMap { $0 }
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func jsonObject(_ relativePath: String) throws -> Any {
        guard let url = resourceURL(relativePath) else {
            throw NSError(domain: "REINNIXCustomization", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing bundled resource: \(relativePath)"])
        }
        return try JSONSerialization.jsonObject(with: Data(contentsOf: url), options: [.fragmentsAllowed])
    }

    private func objectRows(_ value: Any?) -> [[String: Any]] {
        value as? [[String: Any]] ?? []
    }

    private func string(_ value: Any?) -> String {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return ""
    }

    private func loadResources() {
        do {
            let radiant = try jsonObject("flutter_assets/data/radiant_kit.json") as? [String: Any] ?? [:]
            let graffiti = try jsonObject("flutter_assets/data/graffiti.json") as? [String: Any] ?? [:]
            let vehicle = try jsonObject("flutter_assets/data/flying_vehicle.json") as? [String: Any] ?? [:]
            let preparation = try jsonObject("flutter_assets/data/mlbb/preparation_en_US.json")
            let loadingScreens = try jsonObject("flutter_assets/data/loading_intro.json")
            let sounds = try jsonObject("flutter_assets/data/custom_bg_sounds.json") as? [String: Any] ?? [:]
            let manifest = try jsonObject("../nix_vault_manifest.json") as? [String: Any] ?? [:]

            let radiantRows = objectRows(radiant["data"])
            let radiantUnavailable = Set(objectRows(radiant["unavailable"]).map { string($0["name"]) })
            entries["Radiant Kits"] = radiantRows.map { row in
                let name = string(row["name"])
                let full = (row["full_effects"] as? Bool) ?? (string(row["backup_status"]) == "full" && name != "StarLight")
                let state = radiantUnavailable.contains(name) ? "UNAVAILABLE IN SOURCE INVENTORY" : (full ? "FULL EFFECT METADATA • SCRIPT ZIP EXTERNAL" : "PARTIAL / UI-ONLY SOURCE")
                return NIXCustomizationEntry(id: string(row["id"]), title: name, detail: string(row["description"]), status: state, bundledPath: nil, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }

            let graffitiRows = objectRows(graffiti["data"])
            let unavailableGraffiti = Set(objectRows(graffiti["unavailable"]).map { string($0["id"]) })
            entries["Graffiti"] = graffitiRows.map { row in
                let id = string(row["id"])
                let unavailable = unavailableGraffiti.contains(id)
                return NIXCustomizationEntry(id: id, title: string(row["name"]), detail: "Graffiti slot ID \(id)", status: unavailable ? "MISSING EFFECT RESOURCE" : "SLOT METADATA AVAILABLE", bundledPath: nil, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }

            let vehicleData = objectRows(vehicle["data"])
            let targets = vehicleData.first?["targets"] as? [[String: Any]] ?? []
            let vehicleSlots = ["sand-cloud": "301234", "flying-moon": "301275", "astral-jellyfish": "301287"]
            entries["Flying Vehicles"] = targets.map { row in
                let id = string(row["id"])
                let slot = vehicleSlots[id] ?? ""
                let local = slot.isEmpty ? nil : "flyingvehicle/\(slot).zip"
                return NIXCustomizationEntry(id: id, title: string(row["name"]), detail: string(row["description"]), status: local == nil ? "PACKAGE NOT BUNDLED" : "MODEL, PLATFORM EFFECTS AND UI ZIP BUNDLED", bundledPath: local, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }

            let prepRows = objectRows(preparation)
            entries["Preparation"] = prepRows.map { row in
                let category = string(row["category"])
                let name = string(row["name"])
                return NIXCustomizationEntry(id: "\(category)-\(string(row["order"]))-\(name)", title: name, detail: "\(category) • \(string(row["source"]))", status: "PREPARATION CATALOG ENTRY", bundledPath: nil, imageURL: string(row["image"]).isEmpty ? nil : string(row["image"]))
            }

            let loadingRows = objectRows(loadingScreens)
            entries["Backgrounds"] = loadingRows.map { row in
                let id = string(row["id"])
                let name = string(row["name"])
                let url = string(row["script"])
                return NIXCustomizationEntry(
                    id: "loading-\(id)",
                    title: name,
                    detail: "Loading screen • \(string(row["category"])) • Downloads \(string(row["download_count"]))",
                    status: "DIRECT GITHUB ZIP • CHECKED WHEN DOWNLOADING",
                    bundledPath: nil,
                    downloadURL: url.isEmpty ? nil : url
                )
            }

            let soundRows = objectRows(sounds["data"])
            entries["Background Sounds"] = soundRows.map { row in
                let title = string(row["title"])
                return NIXCustomizationEntry(id: title, title: title, detail: string(row["artist"]), status: "CATALOG ENTRY — SOUND ZIP IS EXTERNAL, NOT IN APK", bundledPath: nil)
            }

            entries["Templates & Restore"] = [
                NIXCustomizationEntry(id: "bounce", title: "Bounce Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/bounce.zip"),
                NIXCustomizationEntry(id: "soft-pop", title: "Soft Pop Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/soft-pop.zip"),
                NIXCustomizationEntry(id: "quick-pop", title: "Quick Pop Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/quick-pop.zip"),
                NIXCustomizationEntry(id: "float", title: "Float Emote Template", detail: "Original bundled emote template ZIP", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/emote_templates/float.zip"),
                NIXCustomizationEntry(id: "restore-normal", title: "Restore Normal", detail: "Restoration protection package", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/restoration_protection/restore_normal.zip"),
                NIXCustomizationEntry(id: "enable-protection", title: "Enable Protection", detail: "Restoration protection package", status: "BUNDLED ZIP", bundledPath: "flutter_assets/data/restoration_protection/enable_protection.zip"),
                NIXCustomizationEntry(id: "maincity-bgm", title: "Main City BGM", detail: "Bundled BNK audio bank; copied unchanged", status: "BUNDLED BNK", bundledPath: "flutter_assets/data/bgm_templates/bgm_maincity.2021.bnk")
            ]

            let manifestFiles = objectRows(manifest["files"])
            let otherArchives = manifestFiles.filter {
                let source = string($0["source"])
                return source.lowercased().hasSuffix(".zip") &&
                    (source.hasPrefix("assets/restoration/") || source.hasPrefix("com/nixhub/guide/"))
            }
            entries["Other Bundled"] = otherArchives.map { row in
                let source = string(row["source"])
                let name = URL(fileURLWithPath: source).lastPathComponent
                let size = string(row["size"])
                let folder = source.hasPrefix("assets/restoration/") ? "restoration" : "guide"
                let kind = folder == "restoration" ? "NIX restoration / priming archive" : "NIX guide / visual / recovery archive"
                return NIXCustomizationEntry(id: source, title: name, detail: "\(kind) • \(size) bytes", status: "BUNDLED ZIP", bundledPath: "\(folder)/\(name)")
            }

            counts["Radiant Kits"] = radiantRows.count
            counts["Graffiti"] = graffitiRows.count
            counts["Flying Vehicles"] = targets.count
            counts["Preparation"] = prepRows.count
            counts["Backgrounds"] = loadingRows.count
            counts["Background Sounds"] = soundRows.count
            counts["ZIP Archives"] = (manifest["zip_archive_count"] as? Int) ?? 0
            counts["Bundled Files"] = (manifest["file_count"] as? Int) ?? 0
            counts["Templates & Restore"] = entries["Templates & Restore"]?.count ?? 0
            counts["Other Bundled"] = otherArchives.count
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func downloadExternal(_ entry: NIXCustomizationEntry) {
        guard let raw = entry.downloadURL,
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com" else {
            statusMessage = "Blocked invalid external ZIP link for \(entry.title)."
            return
        }
        statusMessage = "Downloading \(entry.title)…"
        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
            let trustedHosts: Set<String> = [
                "github.com", "release-assets.githubusercontent.com",
                "objects.githubusercontent.com", "codeload.github.com"
            ]
            let http = response as? HTTPURLResponse
            guard error == nil,
                  let http,
                  (200...299).contains(http.statusCode),
                  let finalURL = http.url,
                  finalURL.scheme?.lowercased() == "https",
                  trustedHosts.contains(finalURL.host?.lowercased() ?? ""),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    statusMessage = "Download failed: \(error?.localizedDescription ?? "invalid GitHub response")."
                }
                return
            }
            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0, size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINNIXCustomization", code: 2, userInfo: [NSLocalizedDescriptionKey: "ZIP is empty or exceeds the 1 GB safety limit."])
                }
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINNIXCustomization", code: 3, userInfo: [NSLocalizedDescriptionKey: "GitHub response is not a ZIP archive."])
                }
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads/NIXVault", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                var destination = folder.appendingPathComponent(url.lastPathComponent)
                if FileManager.default.fileExists(atPath: destination.path) {
                    destination = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(url.lastPathComponent)")
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                DispatchQueue.main.async {
                    statusMessage = "Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
                }
            } catch {
                DispatchQueue.main.async {
                    statusMessage = "Download failed: \(error.localizedDescription)"
                }
            }
        }.resume()
    }

    private func saveBundledAsset(_ entry: NIXCustomizationEntry) {
        guard let relative = entry.bundledPath, let source = resourceURL(relative) else {
            statusMessage = "Bundled file is missing: \(entry.title)"
            return
        }
        do {
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("REINDownloads/NIXVault", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var destination = folder.appendingPathComponent(source.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                let suffix = String(UUID().uuidString.prefix(8))
                destination = folder.appendingPathComponent("\(suffix)_\(source.lastPathComponent)")
            }
            try FileManager.default.copyItem(at: source, to: destination)
            statusMessage = "Saved to Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }
}
