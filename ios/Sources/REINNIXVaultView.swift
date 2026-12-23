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
    @AppStorage("rein.nix.nameOverrides.v1") private var customNamesJSON = "{}"
    @State private var nameDrafts: [String: String] = [:]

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
                displayHeroName(for: record).localizedCaseInsensitiveContains(query) ||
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
            displayHeroName(for: $0).localizedCaseInsensitiveContains(query) ||
            displaySkinName(for: $0).localizedCaseInsensitiveContains(query) ||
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
                Text("Name Editor").tag("Names")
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
            } else if selectedSection == "Names" {
                nameEditorSection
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
                        Text(displaySkinName(for: record))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(displayHeroName(for: record))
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
                            Text(displaySkinName(for: skin))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(displayHeroName(for: skin))  •  Hero ID \(skin.hero_id.map(String.init) ?? "—")")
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

    private var customNames: [String: String] {
        guard let data = customNamesJSON.data(using: .utf8),
              let values = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return values
    }

    private func heroNameKey(_ hero: String, _ heroID: Int?) -> String {
        "hero:" + (heroID.map(String.init) ?? normalizedSkinName(hero))
    }

    private func displayHeroName(for skin: NIXSkinIndexRecord) -> String {
        customNames[heroNameKey(skin.hero, skin.hero_id)] ?? skin.hero
    }

    private func displaySkinName(for skin: NIXSkinIndexRecord) -> String {
        customNames["skin:" + skin.id] ?? skin.name
    }

    private func displayHeroName(for record: NIXScriptRecord) -> String {
        customNames[heroNameKey(record.hero, record.hero_id)] ?? record.hero
    }

    private func displaySkinName(for record: NIXScriptRecord) -> String {
        if let match = matchingSkin(for: record) {
            return customNames["skin:" + match.id] ?? record.skin
        }
        return customNames["script:" + record.id] ?? record.skin
    }

    private var nameEditorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeading(
                "CUSTOMIZE HERO & SKIN NAME",
                subtitle: "Edit display labels for the NIX catalog • \\(filteredSkins.count) matching skins"
            )
            Text("Changes are saved on this device and update the names shown in NIX Vault. Game Skin IDs, script IDs, download URLs, ZIP filenames and original catalog data stay unchanged.")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)

            if filteredSkins.isEmpty {
                emptyState("No skin records match this search.")
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredSkins) { skin in
                        nameEditorRow(skin)
                    }
                }
            }

            HStack {
                Spacer()
                Button {
                    nameDrafts = customNames
                    statusMessage = "Name editor drafts restored from saved custom names."
                } label: {
                    Label("RELOAD SAVED NAMES", systemImage: "arrow.clockwise")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(panel)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            nameDrafts = customNames
        }
    }

    private func nameEditorRow(_ skin: NIXSkinIndexRecord) -> some View {
        let heroKey = heroNameKey(skin.hero, skin.hero_id)
        let skinKey = "skin:" + skin.id
        let heroBinding = Binding<String>(
            get: { nameDrafts[heroKey] ?? displayHeroName(for: skin) },
            set: { nameDrafts[heroKey] = $0 }
        )
        let skinBinding = Binding<String>(
            get: { nameDrafts[skinKey] ?? displaySkinName(for: skin) },
            set: { nameDrafts[skinKey] = $0 }
        )

        return HStack(alignment: .top, spacing: 9) {
            artworkImage(skin.image, dimension: 58)
            VStack(alignment: .leading, spacing: 7) {
                Text("HERO NAME")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(red)
                TextField("Hero name", text: heroBinding)
                    .font(.system(size: 11, weight: .semibold))
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                Text("SKIN NAME")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(red)
                TextField("Skin name", text: skinBinding)
                    .font(.system(size: 11, weight: .semibold))
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                HStack(spacing: 7) {
                    Button {
                        saveCustomNames(for: skin, heroKey: heroKey, skinKey: skinKey)
                    } label: {
                        Label("SAVE", systemImage: "checkmark")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(red)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        var values = customNames
                        values.removeValue(forKey: heroKey)
                        values.removeValue(forKey: skinKey)
                        customNamesJSON = encodeCustomNames(values)
                        nameDrafts[heroKey] = skin.hero
                        nameDrafts[skinKey] = skin.name
                        statusMessage = "Reset names: \\(skin.hero) • \\(skin.name)"
                    } label: {
                        Label("RESET", systemImage: "arrow.uturn.backward")
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.white.opacity(0.82))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Text("ID \\(skin.id)")
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.42))
                        .lineLimit(1)
                }
            }
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func encodeCustomNames(_ values: [String: String]) -> String {
        guard let data = try? JSONEncoder().encode(values),
              let encoded = String(data: data, encoding: .utf8) else { return "{}" }
        return encoded
    }

    private func saveCustomNames(for skin: NIXSkinIndexRecord, heroKey: String, skinKey: String) {
        var values = customNames
        let hero = (nameDrafts[heroKey] ?? skin.hero).trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (nameDrafts[skinKey] ?? skin.name).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hero.isEmpty, !name.isEmpty else {
            statusMessage = "Hero name and skin name cannot be blank."
            return
        }
        if hero.compare(skin.hero, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame {
            values.removeValue(forKey: heroKey)
        } else {
            values[heroKey] = hero
        }
        if name.compare(skin.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame {
            values.removeValue(forKey: skinKey)
        } else {
            values[skinKey] = name
        }
        customNamesJSON = encodeCustomNames(values)
        nameDrafts[heroKey] = hero
        nameDrafts[skinKey] = name
        statusMessage = "Saved display names: \\(hero) • \\(name)"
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
        // NIX catalog snapshots contain a mix of absolute, protocol-relative,
        // JSON-escaped and legacy HTTP artwork URLs. Normalize these before
        // handing them to AsyncImage; rejecting anything except an already
        // absolute HTTPS URL silently replaced valid catalog artwork with a
        // placeholder.
        var value = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "&amp;", with: "&")
        guard !value.isEmpty else { return nil }
        if value.hasPrefix("//") {
            value = "https:" + value
        } else if value.lowercased().hasPrefix("http://") {
            value = "https://" + String(value.dropFirst("http://".count))
        } else if !value.contains("://") {
            // Some catalog records store a host/path without the scheme.
            let first = value.split(separator: "/", maxSplits: 1).first.map(String.init) ?? ""
            if first.contains(".") && !first.contains(" ") {
                value = "https://" + value
            } else {
                return nil
            }
        }
        guard var components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased(),
              host.contains("."),
              components.user == nil,
              components.password == nil else { return nil }
        components.scheme = "https"
        return components.url
    }

    private func artworkPlaceholder(dimension: CGFloat) -> some View {
        ZStack {
            Color.white.opacity(0.045)
            Image(systemName: "person.crop.square")
                .font(.system(size: dimension * 0.42, weight: .medium))
                .foregroundColor(red.opacity(0.78))
        }
        .frame(width: dimension, height: dimension)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    @ViewBuilder
    private func artworkImage(_ rawValue: String?, dimension: CGFloat) -> some View {
        if let url = artworkURL(rawValue) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                } else if phase.error != nil {
                    artworkPlaceholder(dimension: dimension)
                } else {
                    ZStack {
                        Color.white.opacity(0.045)
                        ProgressView().tint(red)
                    }
                    .frame(width: dimension, height: dimension)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .frame(width: dimension, height: dimension)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.07), lineWidth: 1))
        } else {
            artworkPlaceholder(dimension: dimension)
        }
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
            let skinURL = Bundle.main.url(forResource: "nix_skins_index", withExtension: "json", subdirectory: "NIXLatest")
                ?? Bundle.main.url(forResource: "nix_skins_index", withExtension: "json", subdirectory: "Catalog/NIXLatest")
                ?? Bundle.main.url(forResource: "nix_skins_index", withExtension: "json")
                ?? Bundle.main.url(forResource: "nix_skins_index", withExtension: "json", subdirectory: "Catalog")
            let scriptURL = Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json", subdirectory: "NIXLatest")
                ?? Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json", subdirectory: "Catalog/NIXLatest")
                ?? Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json")
                ?? Bundle.main.url(forResource: "nix_script_skin_index", withExtension: "json", subdirectory: "Catalog")
            guard let skinURL, let scriptURL else {
                throw NSError(domain: "REINNIXVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "The verified NIX Vault catalogs were not bundled. Rebuild through the REIN iOS workflow to fetch the current catalog snapshot."])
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
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com" else {
            statusMessage = "Blocked invalid GitHub download URL for \(record.archive_name)."
            return
        }

        downloadingIDs.insert(record.id)
        statusMessage = "Downloading \(record.archive_name)…"

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 120
        request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")
        request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: request) { temporaryURL, response, error in
            func finish(_ message: String, downloaded: Bool = false) {
                DispatchQueue.main.async {
                    downloadingIDs.remove(record.id)
                    if downloaded { downloadedCount += 1 }
                    statusMessage = message
                }
            }

            if let error {
                finish("Download failed: \(error.localizedDescription)")
                return
            }

            guard let http = response as? HTTPURLResponse else {
                finish("Download failed: GitHub returned a non-HTTP response.")
                return
            }
            guard (200...299).contains(http.statusCode) else {
                let host = http.url?.host ?? "unknown host"
                finish("Download failed: GitHub HTTP \(http.statusCode) from \(host). Check whether the source repository/release is public and the URL is current.")
                return
            }

            let finalURL = http.url ?? url
            let finalHost = finalURL.host?.lowercased() ?? ""
            let isTrustedHost = finalHost == "github.com"
                || finalHost == "codeload.github.com"
                || finalHost == "api.github.com"
                || finalHost == "raw.githubusercontent.com"
                || finalHost.hasSuffix(".githubusercontent.com")
            guard finalURL.scheme?.lowercased() == "https", isTrustedHost else {
                finish("Download blocked: GitHub redirected to an untrusted host (\(finalHost.isEmpty ? "unknown" : finalHost)).")
                return
            }
            guard let temporaryURL else {
                finish("Download failed: HTTP \(http.statusCode) succeeded but no temporary file was returned.")
                return
            }

            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0, size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINNIXVault", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded archive is empty or exceeds the 1 GB safety limit."
                    ])
                }

                let signatureHandle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = signatureHandle.readData(ofLength: 4)
                try signatureHandle.close()
                let bytes = Array(signature)
                let isZIP = bytes.starts(with: [0x50, 0x4B, 0x03, 0x04])
                    || bytes.starts(with: [0x50, 0x4B, 0x05, 0x06])
                    || bytes.starts(with: [0x50, 0x4B, 0x07, 0x08])
                guard isZIP else {
                    let contentType = http.value(forHTTPHeaderField: "Content-Type") ?? "unknown content type"
                    throw NSError(domain: "REINNIXVault", code: 4, userInfo: [
                        NSLocalizedDescriptionKey: "GitHub returned HTTP \(http.statusCode), but the body is not a ZIP archive (\(contentType)). This can be a missing/private release asset or an expired source URL."
                    ])
                }

                let downloads = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                let folder = downloads.appendingPathComponent("NIXVault", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

                let baseName = URL(fileURLWithPath: record.archive_name).lastPathComponent
                let safeName = baseName.replacingOccurrences(
                    of: #"[^A-Za-z0-9._-]"#,
                    with: "_",
                    options: .regularExpression
                )
                var destination = folder.appendingPathComponent(safeName.isEmpty ? "nix-\(record.script_id).zip" : safeName)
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
                finish("Saved: Documents/REINDownloads/NIXVault/\(destination.lastPathComponent)", downloaded: true)
            } catch {
                finish("Download failed: \(error.localizedDescription)")
            }
        }.resume()
    }
    }
