import SwiftUI
import Foundation
import UIKit

private struct NIXRepositoryRow: Identifiable {
    let name: String
    let url: String
    let count: Int
    var id: String { name }
}

private struct NIXSkinIndexFile: Decodable {
    let schema_version: Int
    let skins: [NIXSkinIndexRecord]
    let counts: NIXSkinCounts
}

private struct NIXSkinCounts: Decodable {
    let total: Int
    let custom: Int
    let visual: Int
    let painted: Int?
}

private struct NIXArtworkReference: Decodable {
    let url: String?
    let src: String?
    let image: String?
    let thumbnail: String?
}

private struct NIXSkinIndexRecord: Decodable, Identifiable {
    let id: String
    let hero: String
    let name: String
    let tier: String?
    let skin_type: String?
    let source: String?
    let image: String?
    let catalog: String?
    let script_endpoint: String?
    let enabled: Bool?
    let hero_id: Int?
    let archive_revision: String?

    private enum CodingKeys: String, CodingKey {
        case id, hero, name, tier, skin_type, source, image, image_url, imageURL
        case thumbnail, thumbnail_url, portrait, preview, icon, artwork
        case catalog, script_endpoint, enabled, hero_id, archive_revision
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        hero = try values.decode(String.self, forKey: .hero)
        name = try values.decode(String.self, forKey: .name)
        tier = try values.decodeIfPresent(String.self, forKey: .tier)
        skin_type = try values.decodeIfPresent(String.self, forKey: .skin_type)
        source = try values.decodeIfPresent(String.self, forKey: .source)
        image = Self.decodeArtwork(from: values)
        catalog = try values.decodeIfPresent(String.self, forKey: .catalog)
        script_endpoint = try values.decodeIfPresent(String.self, forKey: .script_endpoint)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled)
        if let number = try? values.decode(Int.self, forKey: .hero_id) {
            hero_id = number
        } else if let text = try? values.decode(String.self, forKey: .hero_id) {
            hero_id = Int(text)
        } else {
            hero_id = nil
        }
        archive_revision = try values.decodeIfPresent(String.self, forKey: .archive_revision)
    }

    private static func decodeArtwork(
        from values: KeyedDecodingContainer<CodingKeys>
    ) -> String? {
        let keys: [CodingKeys] = [
            .image, .image_url, .imageURL, .artwork, .thumbnail_url,
            .thumbnail, .portrait, .preview, .icon
        ]
        for key in keys {
            if let value = try? values.decode(String.self, forKey: key) {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
            if let reference = try? values.decode(NIXArtworkReference.self, forKey: key) {
                let candidates = [reference.url, reference.src, reference.image, reference.thumbnail]
                if let value = candidates.compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
                    .first(where: { !$0.isEmpty }) {
                    return value
                }
            }
        }
        return nil
    }
}

private struct NIXScriptIndexFile: Decodable {
    let schema_version: Int
    let generated_from: String?
    let repositories: [String: String]
    let records: [NIXScriptRecord]
    let collisions: [String: [String]]
}

private struct NIXScriptRecord: Decodable, Identifiable {
    let role: String
    let repository: String
    let hero_id: Int?
    let hero: String
    let skin: String
    let script_id: Int
    let archive_name: String
    let download_url: String

    var id: String { "\(repository)/\(script_id)/\(hero)/\(skin)" }
}

private struct NIXArtworkImageView: View {
    let url: URL?
    let dimension: CGFloat
    let accent: Color

    @State private var loadedImage: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .scaledToFill()
            } else if failed {
                placeholder
            } else {
                ZStack {
                    Color.white.opacity(0.045)
                    ProgressView().tint(accent)
                }
            }
        }
        .frame(width: dimension, height: dimension)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.07), lineWidth: 1))
        .task(id: url) {
            await loadArtwork()
        }
    }

    private var placeholder: some View {
        ZStack {
            Color.white.opacity(0.045)
            Image(systemName: "person.crop.square")
                .font(.system(size: dimension * 0.42, weight: .medium))
                .foregroundColor(accent.opacity(0.78))
        }
    }

    @MainActor
    private func loadArtwork() async {
        loadedImage = nil
        failed = false
        guard let url else {
            failed = true
            return
        }

        var request = URLRequest(
            url: url,
            cachePolicy: .returnCacheDataElseLoad,
            timeoutInterval: 25
        )
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 Version/16.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue(
            "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
            forHTTPHeaderField: "Accept"
        )

        let host = url.host?.lowercased() ?? ""
        if host.contains("wikia") || host.contains("fandom") {
            request.setValue(
                "https://mobile-legends.fandom.com/",
                forHTTPHeaderField: "Referer"
            )
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard !Task.isCancelled else { return }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  !data.isEmpty,
                  data.count <= 20 * 1024 * 1024,
                  let decoded = UIImage(data: data) else {
                failed = true
                return
            }
            loadedImage = decoded
        } catch {
            if !Task.isCancelled {
                failed = true
            }
        }
    }
}

struct REINNIXVaultView: View {
    @State private var skinIndex: NIXSkinIndexFile?
    @State private var scriptIndex: NIXScriptIndexFile?
    @State private var selectedSection = "Downloads"
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var downloadingIDs: Set<String> = []
    @State private var downloadedCount = 0
    @State private var statusMessage: String?
    @State private var loadError: String?

    private let red = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    private var roles: [String] {
        let values = Set(scriptIndex?.records.map { $0.role } ?? [])
        return ["All"] + values.sorted()
    }

    private var filteredScripts: [NIXScriptRecord] {
        let records = scriptIndex?.records ?? []
        return records.filter { record in
            let roleMatches = selectedRole == "All" || record.role == selectedRole
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let searchMatches = query.isEmpty ||
                record.hero.localizedCaseInsensitiveContains(query) ||
                record.skin.localizedCaseInsensitiveContains(query) ||
                record.repository.localizedCaseInsensitiveContains(query) ||
                String(record.script_id).contains(query)
            return roleMatches && searchMatches
        }
    }

    private var filteredSkins: [NIXSkinIndexRecord] {
        let records = skinIndex?.skins ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return records }
        return records.filter {
            $0.hero.localizedCaseInsensitiveContains(query) ||
            $0.name.localizedCaseInsensitiveContains(query) ||
            ($0.tier ?? "").localizedCaseInsensitiveContains(query) ||
            ($0.id).localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            statsGrid
            Picker("NIX Vault Section", selection: $selectedSection) {
                Text("Skin Downloads").tag("Downloads")
                Text("Skin Index").tag("Index")
                Text("Repositories").tag("Repositories")
                Text("Customization").tag("Customization")
            }
            .pickerStyle(.segmented)
            .tint(red)

            if selectedSection != "Repositories" && selectedSection != "Customization" {
                searchAndFilter
            }

            if selectedSection == "Customization" {
                REINNIXCustomizationView()
            } else if let loadError {
                statusCard(title: "Catalog unavailable", message: loadError, symbol: "exclamationmark.triangle.fill")
            } else if selectedSection == "Downloads" {
                downloadsSection
            } else if selectedSection == "Index" {
                skinIndexSection
            } else {
                repositoriesSection
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.82))
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            Text("NIX catalogs and bundled resources are read-only references. ZIP and BNK files you save are copied unchanged to Documents/REINDownloads/NIXVault; they are not automatically imported or applied to the game. External packages remain subject to their source availability.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear(perform: loadCatalogs)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "shippingbox.and.arrow.down.fill")
                    .font(.system(size: 23, weight: .black))
                    .foregroundColor(red)
                Text("NIX VAULT")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                Text("1.20.9")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(red)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(red.opacity(0.12))
                    .clipShape(Capsule())
            }
            Text("Skin catalog, script mappings, customization, preparation and bundled resources")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.62))
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(red.opacity(0.25), lineWidth: 1))
    }

    private var statsGrid: some View {
        let skinCount = skinIndex?.skins.count ?? 0
        let artworkCount = skinIndex?.skins.filter { artworkURL($0.image) != nil }.count ?? 0
        let scriptCount = scriptIndex?.records.count ?? 0
        let repositoryCount = scriptIndex?.repositories.count ?? 0
        let conflictCount = scriptIndex?.collisions.count ?? 0
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
            statCard(value: skinCount, label: "SKIN INDEX", symbol: "square.grid.2x2")
            statCard(value: artworkCount, label: "ARTWORK IMAGES", symbol: "photo")
            statCard(value: scriptCount, label: "DOWNLOAD MAPPINGS", symbol: "arrow.down.circle")
            statCard(value: repositoryCount, label: "REPOSITORIES", symbol: "folder")
            statCard(value: conflictCount, label: "ID CONFLICT GROUPS", symbol: "exclamationmark.triangle")
            statCard(value: downloadedCount, label: "DOWNLOADED HERE", symbol: "checkmark.circle")
        }
    }

    private func statCard(value: Int, label: String, symbol: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(red)
            VStack(alignment: .leading, spacing: 2) {
                Text(value.formatted())
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Text(label)
                    .font(.system(size: 8, weight: .black))
                    .tracking(0.5)
                    .foregroundColor(.white.opacity(0.56))
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private var searchAndFilter: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, skin, repository, or ID", text: $searchText)
                    .font(.system(size: 12))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundColor(.white)
            }
            .padding(11)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if selectedSection == "Downloads" {
                Picker("Role", selection: $selectedRole) {
                    ForEach(roles, id: \.self) { role in
                        Text(role).tag(role)
                    }
                }
                .pickerStyle(.menu)
                .tint(red)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var downloadsSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionHeading("DIRECT SCRIPT DOWNLOADS", subtitle: "\(filteredScripts.count) matching records")
            if filteredScripts.isEmpty {
                emptyState("No matching script records.")
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredScripts) { record in
                        scriptCard(record)
                    }
                }
            }
            if let collisions = scriptIndex?.collisions, !collisions.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("ID COLLISIONS NEED REVIEW")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(red)
                    Text("\(collisions.count) duplicate-ID groups are flagged in this source catalog. Search results are not auto-merged; repository + script ID are kept as the unique key.")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.62))
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
        }
    }

    private func scriptCard(_ record: NIXScriptRecord) -> some View {
        let collisionKey = "\(record.repository)/\(record.script_id)"
        let isAmbiguous = scriptIndex?.collisions[collisionKey] != nil
        return HStack(alignment: .top, spacing: 11) {
            artworkImage(matchingSkin(for: record)?.image, dimension: 78)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(record.skin)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(record.hero)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(red)
                    }
                    Spacer(minLength: 3)
                    Text(record.role.uppercased())
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                }

                Text("\(record.repository)  •  Script ID \(record.script_id)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.56))
                    .lineLimit(2)

                HStack(spacing: 6) {
                    if isAmbiguous {
                        Text("AMBIGUOUS SOURCE ID — DOWNLOAD BLOCKED")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.orange)
                    } else if record.hero_id == nil {
                        Text("MISSING HERO ID — MANUAL REVIEW")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.orange)
                    }
                    Spacer(minLength: 2)
                    Button {
                        download(record)
                    } label: {
                        HStack(spacing: 5) {
                            if downloadingIDs.contains(record.id) {
                                ProgressView().tint(.white).scaleEffect(0.7)
                            } else {
                                Image(systemName: "arrow.down.to.line")
                            }
                            Text(downloadingIDs.contains(record.id) ? "DOWNLOADING" : "DOWNLOAD ZIP")
                                .font(.system(size: 9, weight: .black))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(red)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!downloadingIDs.isEmpty || isAmbiguous)
                }
            }
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private var skinIndexSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionHeading("ALL SKIN INDEX RECORDS", subtitle: "\(filteredSkins.count) matching records")
            LazyVStack(spacing: 8) {
                ForEach(filteredSkins) { skin in
                    HStack(alignment: .center, spacing: 10) {
                        artworkImage(skin.image, dimension: 66)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(skin.name)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(skin.hero)  •  Hero ID \(skin.hero_id.map(String.init) ?? "—")")
                                .font(.system(size: 9))
                                .foregroundColor(red)
                            Text("\(skin.tier ?? skin.skin_type ?? "Unclassified")  •  \(skin.source ?? "Unknown source")")
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(2)
                        }
                        Spacer(minLength: 3)
                        if skin.enabled == false {
                            Text("DISABLED")
                                .font(.system(size: 8, weight: .black))
                                .foregroundColor(.orange)
                        } else if let endpoint = skin.script_endpoint, !endpoint.isEmpty {
                            Text("SCRIPT REF")
                                .font(.system(size: 8, weight: .black))
                                .foregroundColor(.green)
                        }
                    }
                    .padding(10)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private func normalizedSkinName(_ value: String) -> String {
        String(value.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        })
    }

    private func matchingSkin(for record: NIXScriptRecord) -> NIXSkinIndexRecord? {
        let target = normalizedSkinName(record.skin)
        guard !target.isEmpty else { return nil }
        let records = skinIndex?.skins ?? []
        let sameHero = records.filter { skin in
            let idMatches: Bool
            if let heroID = record.hero_id, let indexedHeroID = skin.hero_id {
                idMatches = heroID == indexedHeroID
            } else {
                idMatches = false
            }
            let nameMatches = skin.hero.compare(
                record.hero,
                options: [.caseInsensitive, .diacriticInsensitive]
            ) == .orderedSame
            return idMatches || nameMatches
        }
        if let exact = sameHero.first(where: {
            normalizedSkinName($0.name) == target
        }) {
            return exact
        }

        let partialMatches = sameHero.filter {
            let candidate = normalizedSkinName($0.name)
            return !candidate.isEmpty && (candidate.contains(target) || target.contains(candidate))
        }
        // Never attach an arbitrary portrait when the catalog has multiple
        // similarly named skins for the same hero.
        return partialMatches.count == 1 ? partialMatches[0] : nil
    }

    private func artworkURL(_ rawValue: String?) -> URL? {
        guard let rawValue else { return nil }
        // Catalog snapshots mix absolute, protocol-relative, old HTTP, escaped,
        // GitHub blob and raw image links. Normalize them before networking.
        var value = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: " ", with: "%20")
        guard !value.isEmpty else { return nil }

        if value.hasPrefix("//") {
            value = "https:" + value
        } else if value.lowercased().hasPrefix("http://") {
            value = "https://" + String(value.dropFirst("http://".count))
        } else if !value.contains("://") {
            let first = value.split(separator: "/", maxSplits: 1).first.map(String.init) ?? ""
            guard first.contains("."), !first.contains(" ") else { return nil }
            value = "https://" + value
        }

        guard var components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased(),
              host.contains("."),
              components.user == nil,
              components.password == nil else { return nil }

        // GitHub's /blob/ and /raw/ HTML routes can return a page instead of
        // image bytes. Convert those well-known paths to raw.githubusercontent.com.
        if host == "github.com" {
            let pathParts = components.percentEncodedPath
                .split(separator: "/")
                .map(String.init)
            if pathParts.count >= 5,
               ["blob", "raw"].contains(pathParts[2].lowercased()) {
                let rawParts = Array(pathParts.prefix(2)) + Array(pathParts.dropFirst(3))
                components.host = "raw.githubusercontent.com"
                components.percentEncodedPath = "/" + rawParts.joined(separator: "/")
                components.queryItems = components.queryItems?.filter {
                    $0.name.caseInsensitiveCompare("raw") != .orderedSame
                }
                if components.queryItems?.isEmpty == true {
                    components.queryItems = nil
                }
            }
        }

        components.scheme = "https"
        return components.url
    }

    private func artworkImage(_ rawValue: String?, dimension: CGFloat) -> some View {
        NIXArtworkImageView(
            url: artworkURL(rawValue),
            dimension: dimension,
            accent: red
        )
    }

    private var repositoriesSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionHeading("SOURCE REPOSITORIES", subtitle: "973 mappings across six repositories")
            ForEach(repositoryRows) { row in
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(row.name)
                            .font(.system(size: 13, weight: .black))
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(row.count) RECORDS")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(red)
                    }
                    Button {
                        if let url = URL(string: row.url) { UIApplication.shared.open(url) }
                    } label: {
                        Label("OPEN GITHUB REPOSITORY", systemImage: "arrow.up.right.square")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(10)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
        }
    }

    private var repositoryRows: [NIXRepositoryRow] {
        let counts = Dictionary(grouping: scriptIndex?.records ?? [], by: \.repository).mapValues { $0.count }
        return (scriptIndex?.repositories ?? [:]).keys.sorted().compactMap { name in
            guard let url = scriptIndex?.repositories[name] else { return nil }
            return NIXRepositoryRow(name: name, url: url, count: counts[name] ?? 0)
        }
    }

    private func sectionHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .black))
                .tracking(0.8)
                .foregroundColor(red)
            Text(subtitle)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusCard(title: String, message: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: symbol)
                .font(.system(size: 12, weight: .black))
                .foregroundColor(red)
            Text(message)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func emptyState(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11))
            .foregroundColor(.white.opacity(0.6))
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func loadCatalogs() {
        do {
            let skinURL = Bundle.main.url(forResource: "nix_skins_index", withExtension: "json")
                ?? Bundle.main.url(forResource: "nix_skins_index", withExtension: "json", subdirectory: "Catalog")
            let scriptURL = Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json")
                ?? Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json", subdirectory: "Catalog")
            guard let skinURL, let scriptURL else {
                throw NSError(domain: "REINNIXVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "The private NIX catalogs were not bundled. Rebuild through the REIN iOS workflow so it can fetch the private NIX release asset."])
            }
            let skinData = try Data(contentsOf: skinURL)
            let scriptData = try Data(contentsOf: scriptURL)
            skinIndex = try JSONDecoder().decode(NIXSkinIndexFile.self, from: skinData)
            scriptIndex = try JSONDecoder().decode(NIXScriptIndexFile.self, from: scriptData)
            guard skinIndex?.skins.count == 1554, scriptIndex?.records.count == 973 else {
                throw NSError(domain: "REINNIXVault", code: 2, userInfo: [NSLocalizedDescriptionKey: "The NIX catalog count check did not match the verified extraction."])
            }
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func download(_ record: NIXScriptRecord) {
        guard let url = URL(string: record.download_url),
              url.scheme == "https",
              url.host == "github.com" else {
            statusMessage = "Blocked invalid download URL for \(record.archive_name)."
            return
        }
        let catalogSkin = matchingSkin(for: record)
        downloadingIDs.insert(record.id)
        statusMessage = "Downloading \(record.archive_name)…"
        URLSession.shared.downloadTask(with: url) { temporaryURL, response, error in
            let trustedRedirectHosts: Set<String> = [
                "github.com",
                "release-assets.githubusercontent.com",
                "objects.githubusercontent.com",
                "codeload.github.com"
            ]
            let http = response as? HTTPURLResponse
            let finalURL = http?.url
            guard error == nil,
                  let http,
                  (200...299).contains(http.statusCode),
                  let finalURL,
                  finalURL.scheme?.lowercased() == "https",
                  trustedRedirectHosts.contains(finalURL.host?.lowercased() ?? ""),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    downloadingIDs.remove(record.id)
                    statusMessage = "Download failed: \(error?.localizedDescription ?? "server returned an invalid response")."
                }
                return
            }
            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0, size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINNIXVault", code: 3, userInfo: [NSLocalizedDescriptionKey: "The ZIP size is empty or exceeds the 1 GB safety limit."])
                }
                let signatureHandle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = signatureHandle.readData(ofLength: 4)
                try signatureHandle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINNIXVault", code: 4, userInfo: [NSLocalizedDescriptionKey: "The server response is not a ZIP archive."])
                }
                let downloads = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                let folder = downloads.appendingPathComponent("NIXVault", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safeName = record.archive_name
                    .replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: "\\", with: "-")
                var destination = folder.appendingPathComponent(safeName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    destination = folder.appendingPathComponent(
                        "\(record.repository)_\(record.script_id)_\(safeName)"
                    )
                }
                if FileManager.default.fileExists(atPath: destination.path) {
                    let unique = String(UUID().uuidString.prefix(8))
                    destination = folder.appendingPathComponent(
                        "\(record.script_id)_\(unique)_\(safeName)"
                    )
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                // Preserve the exact Browser catalog identity beside the ZIP.
                // The Skin Lab can then use the Hero ID and Skin ID without
                // asking the user to type either value manually.
                if let catalogSkin, let heroID = record.hero_id {
                    let metadata: [String: Any] = [
                        "hero": catalogSkin.hero,
                        "hero_id": heroID,
                        "skin": catalogSkin.name,
                        "skin_id": catalogSkin.id,
                        "script_id": record.script_id,
                        "archive_name": record.archive_name,
                        "repository": record.repository
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: metadata, options: [.sortedKeys]) {
                        let sidecar = destination.appendingPathExtension("rein-skin.json")
                        try? data.write(to: sidecar, options: .atomic)
                    }
                }
                DispatchQueue.main.async {
                    downloadingIDs.remove(record.id)
                    downloadedCount += 1
                    statusMessage = "Saved: Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)"
                }
            } catch {
                DispatchQueue.main.async {
                    downloadingIDs.remove(record.id)
                    statusMessage = "Download failed: \(error.localizedDescription)"
                }
            }
        }.resume()
    }
}
