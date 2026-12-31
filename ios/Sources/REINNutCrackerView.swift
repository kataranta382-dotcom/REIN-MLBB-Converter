import Foundation
import SwiftUI

private struct REINNutCrackerCatalog: Decodable {
    struct Hero: Decodable, Identifiable {
        let name: String
        let packageCount: Int
        let imageURL: String?
        var id: String { name }
        enum CodingKeys: String, CodingKey {
            case name
            case packageCount = "package_count"
            case imageURL = "image_url"
        }
    }

    struct Entry: Decodable, Identifiable {
        let hero: String
        let fromSkin: String
        let replacementSkin: String
        let baseSlot: String
        let fileName: String
        let url: String
        let imageURL: String?
        let source: String?
        let unfinished: Bool?
        var id: String { url }
        enum CodingKeys: String, CodingKey {
            case hero
            case fromSkin = "from_skin"
            case replacementSkin = "replacement_skin"
            case baseSlot = "base_slot"
            case fileName = "file_name"
            case url
            case imageURL = "image_url"
            case source
            case unfinished
        }
    }

    let schemaVersion: Int
    let heroCount: Int
    let packageCount: Int
    let heroes: [Hero]
    let entries: [Entry]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case heroCount = "hero_count"
        case packageCount = "package_count"
        case heroes
        case entries
    }

    static func load() -> REINNutCrackerCatalog {
        guard
            let url = Bundle.main.url(forResource: "nutcracker_catalog", withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: "nutcracker_catalog", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalog = try? JSONDecoder().decode(REINNutCrackerCatalog.self, from: data)
        else {
            return REINNutCrackerCatalog(schemaVersion: 1, heroCount: 0, packageCount: 0, heroes: [], entries: [])
        }
        return catalog
    }
}

private struct REINNutCrackerHeroSelection: Identifiable {
    let hero: REINNutCrackerCatalog.Hero
    var id: String { hero.name }
}

private struct REINNutCrackerSourceSlot: Identifiable {
    let name: String
    let displayName: String
    let baseSlot: String
    let artworkURL: URL?
    let entries: [REINNutCrackerCatalog.Entry]
    var id: String { "\(reinNutcrackerKey(name))|\(reinNutcrackerKey(baseSlot))" }
}

private struct REINNutCrackerSkinSelection: Identifiable {
    let heroName: String
    let originalName: String
    let baseSlot: String
    let sourceArtworkURL: URL?
    let heroArtworkURL: URL?
    let availableSkins: [REINJuanchoHeroCatalog.Skin]
    let entries: [REINNutCrackerCatalog.Entry]
    var id: String { "\(heroName)|\(originalName)|\(baseSlot)" }
}

private func reinNutcrackerKey(_ value: String) -> String {
    value.lowercased().filter { $0.isLetter || $0.isNumber }
}

private func reinNutcrackerArtwork(_ url: URL?) -> some View {
    Group {
        if let url {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFill()
                case .failure: Color(red: 0.07, green: 0.06, blue: 0.10).overlay(Image(systemName: "person.crop.square").foregroundColor(.purple))
                case .empty: Color(red: 0.07, green: 0.06, blue: 0.10).overlay(ProgressView().tint(.purple))
                @unknown default: Color.black
                }
            }
        } else {
            Color(red: 0.07, green: 0.06, blue: 0.10).overlay(Image(systemName: "person.crop.square").foregroundColor(.purple))
        }
    }
}

struct REINNutCrackerView: View {
    @State private var catalog = REINNutCrackerCatalog.load()
    @State private var heroMetadata: [String: REINJuanchoHeroCatalog.Hero] = [:]
    @State private var searchText = ""
    @State private var selectedHero: REINNutCrackerHeroSelection?
    @State private var status = ""
    @Environment(\.dismiss) private var dismiss

    private let accent = Color(red: 0.62, green: 0.39, blue: 0.98)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var filteredHeroes: [REINNutCrackerCatalog.Hero] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return catalog.heroes }
        return catalog.heroes.filter { hero in
            hero.name.localizedCaseInsensitiveContains(query)
                || catalog.entries.contains {
                    $0.hero == hero.name
                        && ($0.fromSkin.localizedCaseInsensitiveContains(query)
                            || $0.replacementSkin.localizedCaseInsensitiveContains(query)
                            || $0.fileName.localizedCaseInsensitiveContains(query))
                }
                || heroMetadata[reinNutcrackerKey(hero.name)]?.skins.contains {
                    $0.name.localizedCaseInsensitiveContains(query)
                        || ($0.sourceSkinID?.contains(query) ?? false)
                } == true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(accent)
                    .frame(width: 45, height: 45)
                    .background(accent.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text("NUTCRACKER")
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(.white)
                    Text("\(catalog.heroCount) HEROES • \(catalog.packageCount) SOURCE ZIP LINKS")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(accent)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white.opacity(0.72))
                        .frame(width: 32, height: 32)
                        .background(panel)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close NutCracker catalog")
            }

            Text("Mapped ZIP links are checked for a valid HTTP response and ZIP signature before saving.")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.55))

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.white.opacity(0.52))
                TextField("Search hero, skin or Skin ID", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.white.opacity(0.48))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 15)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            HStack {
                Text(searchText.isEmpty ? "ALL HEROES" : "SEARCH RESULTS")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(filteredHeroes.count) HEROES")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
            }

            if catalog.heroes.isEmpty {
                Text("Hindi mabasa ang NutCracker data.")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.orange)
                    .padding(16)
            } else if filteredHeroes.isEmpty {
                Text("Walang hero, skin, o Skin ID na tumugma sa search.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(18)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(filteredHeroes) { hero in
                        Button {
                            selectedHero = REINNutCrackerHeroSelection(hero: hero)
                        } label: {
                            heroRow(hero)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !status.isEmpty {
                Text(status)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.orange)
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(red: 0.075, green: 0.025, blue: 0.14), Color(red: 0.018, green: 0.022, blue: 0.028)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(accent.opacity(0.24), lineWidth: 1))
        .sheet(item: $selectedHero) { selection in
            REINNutCrackerHeroDetail(
                hero: selection.hero,
                heroMetadata: heroMetadata[reinNutcrackerKey(selection.hero.name)],
                allEntries: catalog.entries.filter { $0.hero == selection.hero.name }
            )
        }
        .task {
            do {
                let heroes = try await REINJuanchoHeroCatalog.fetchHeroes()
                var lookup: [String: REINJuanchoHeroCatalog.Hero] = [:]
                for hero in heroes {
                    lookup[reinNutcrackerKey(hero.name)] = hero
                }
                heroMetadata = lookup
            } catch {
                status = "Hero artwork/skin details unavailable; source ZIP links remain accessible."
            }
        }
    }

    private func heroRow(_ hero: REINNutCrackerCatalog.Hero) -> some View {
        let metadata = heroMetadata[reinNutcrackerKey(hero.name)]
        let imageURL = metadata?.portraitURL ?? hero.imageURL.flatMap(URL.init(string:))
        let heroEntries = catalog.entries.filter { $0.hero == hero.name }
        let skinCount = Set(heroEntries.map {
            "\(reinNutcrackerKey($0.fromSkin))|\(reinNutcrackerKey($0.baseSlot))"
        }).count
        return HStack(spacing: 13) {
            reinNutcrackerArtwork(imageURL)
                .frame(width: 82, height: 102)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 6) {
                Text(hero.name)
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(.white)
                Text("\(skinCount) ORIGINAL SLOTS")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(Color(red: 0.91, green: 0.19, blue: 0.30))
                Text("\(hero.packageCount) REPLACEMENT ZIP LINKS")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(Color(red: 0.10, green: 0.84, blue: 0.36))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }
}

private struct REINNutCrackerHeroDetail: View {
    let hero: REINNutCrackerCatalog.Hero
    let heroMetadata: REINJuanchoHeroCatalog.Hero?
    let allEntries: [REINNutCrackerCatalog.Entry]

    @Environment(\.dismiss) private var dismiss
    @State private var selectedType = "ALL"
    @State private var selectedSkin: REINNutCrackerSkinSelection?
    @State private var searchText = ""

    private let accent = Color(red: 0.62, green: 0.39, blue: 0.98)
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    // The NutCracker JSON is the authority for original-slot -> replacement links.
    // Do not infer packages from unrelated rarity tags in the community skins index.
    // Each from_skin + base_slot pair gets its own card and owns its own ZIP links.
    private var skins: [REINNutCrackerSourceSlot] {
        let grouped = Dictionary(grouping: allEntries) {
            "\(reinNutcrackerKey($0.fromSkin))|\(reinNutcrackerKey($0.baseSlot))"
        }
        return grouped.values.compactMap { entries in
            guard let first = entries.first else { return nil }
            let typeKey = reinNutcrackerKey(first.baseSlot)
            let sourceNameKey = reinNutcrackerKey(first.fromSkin)
            let sourceSkin = heroMetadata?.skins.first {
                reinNutcrackerKey($0.name) == sourceNameKey
            } ?? heroMetadata?.skins.first {
                reinNutcrackerKey($0.type) == typeKey
            }
            let isGenericSlot = reinNutcrackerKey(first.fromSkin).contains("slot")
            let displayName = isGenericSlot ? (sourceSkin?.name ?? first.fromSkin) : first.fromSkin
            let artworkURL = sourceSkin?.imageURL
                ?? entries.compactMap { $0.imageURL.flatMap(URL.init(string:)) }.first
            return REINNutCrackerSourceSlot(
                name: first.fromSkin,
                displayName: displayName,
                baseSlot: first.baseSlot,
                artworkURL: artworkURL,
                entries: entries.sorted {
                    $0.replacementSkin.localizedStandardCompare($1.replacementSkin) == .orderedAscending
                }
            )
        }
        .sorted {
            let nameOrder = $0.displayName.localizedStandardCompare($1.displayName)
            if nameOrder == .orderedSame {
                return $0.baseSlot.localizedStandardCompare($1.baseSlot) == .orderedAscending
            }
            return nameOrder == .orderedAscending
        }
    }

    private var types: [String] {
        ["ALL"] + Array(Set(skins.map { $0.baseSlot.uppercased() })).sorted()
    }

    private var visibleSkins: [REINNutCrackerSourceSlot] {
        skins.filter { source in
            let matchesType = selectedType == "ALL" || source.baseSlot.uppercased() == selectedType
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || source.displayName.localizedCaseInsensitiveContains(query)
                || source.baseSlot.localizedCaseInsensitiveContains(query)
            return matchesType && matchesSearch
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    HStack(spacing: 12) {
                        reinNutcrackerArtwork(heroMetadata?.portraitURL ?? hero.imageURL.flatMap(URL.init(string:)))
                            .frame(width: 75, height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hero.name.uppercased())
                                .font(.system(size: 20, weight: .black))
                                .foregroundColor(.white)
                            Text("\(skins.count) ORIGINAL SLOTS")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundColor(Color(red: 0.91, green: 0.19, blue: 0.30))
                            Text("\(allEntries.count) REPLACEMENT ZIP LINKS")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .foregroundColor(.green)
                        }
                        Spacer()
                    }
                    .padding(.top, 5)

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundColor(.white.opacity(0.5))
                        TextField("Search skin or Skin ID", text: $searchText)
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                            .autocorrectionDisabled()
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.white.opacity(0.5))
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(11)
                    .background(Color(red: 0.045, green: 0.04, blue: 0.075))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(types, id: \.self) { type in
                                Button { selectedType = type } label: {
                                    Text(type)
                                        .font(.system(size: 9, weight: .black))
                                        .foregroundColor(selectedType == type ? .white : .white.opacity(0.68))
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 10)
                                        .background(selectedType == type ? Color(red: 0.78, green: 0.16, blue: 0.28) : Color(red: 0.045, green: 0.04, blue: 0.075))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text("\(visibleSkins.count) SKINS IN THIS TYPE")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.55))

                    if visibleSkins.isEmpty {
                        Text("Walang verified skin/package match para sa hero na ito.")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.62))
                            .padding(16)
                    } else {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(visibleSkins) { skin in
                                Button {
                                    selectedSkin = REINNutCrackerSkinSelection(
                                        heroName: hero.name,
                                        originalName: skin.displayName,
                                        baseSlot: skin.baseSlot,
                                        sourceArtworkURL: skin.artworkURL,
                                        heroArtworkURL: heroMetadata?.portraitURL ?? hero.imageURL.flatMap(URL.init(string:)),
                                        availableSkins: heroMetadata?.skins ?? [],
                                        entries: skin.entries
                                    )
                                } label: {
                                    skinCard(skin)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(14)
            }
            .background(Color.black)
            .navigationTitle(hero.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $selectedSkin) { selection in
            REINNutCrackerSkinDetail(selection: selection)
        }
    }

    private func skinCard(_ skin: REINNutCrackerSourceSlot) -> some View {
        let links = skin.entries
        return VStack(alignment: .leading, spacing: 5) {
            reinNutcrackerArtwork(skin.artworkURL ?? heroMetadata?.portraitURL)
                .frame(height: 135)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 9))
            Text(skin.displayName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
            Text("ORIGINAL SLOT • \(skin.baseSlot.uppercased())")
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .foregroundColor(.white.opacity(0.58))
                .lineLimit(1)
            Text("\(links.count) DOWNLOAD LINKS")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(links.isEmpty ? .red : Color(red: 0.10, green: 0.84, blue: 0.36))
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.045, green: 0.04, blue: 0.075))
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }
}

private struct REINNutCrackerSkinDetail: View {
    let selection: REINNutCrackerSkinSelection

    @Environment(\.dismiss) private var dismiss
    @State private var downloadingURL: String?
    @State private var savedFiles: [String: String] = [:]
    @State private var status = ""
    @State private var errorText: String?

    private let accent = Color(red: 0.78, green: 0.16, blue: 0.28)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let columns = [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)]

    private var replacementOptions: [REINNutCrackerCatalog.Entry] {
        selection.entries.sorted {
            let nameOrder = $0.replacementSkin.localizedStandardCompare($1.replacementSkin)
            if nameOrder == .orderedSame {
                return $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending
            }
            return nameOrder == .orderedAscending
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    ZStack {
                        reinNutcrackerArtwork(selection.sourceArtworkURL ?? selection.heroArtworkURL)
                            .frame(height: 110)
                            .clipped()
                            .blur(radius: 7)
                            .overlay(Color.black.opacity(0.48))
                        Text(selection.originalName)
                            .font(.system(size: 19, weight: .black))
                            .foregroundColor(.white)
                            .lineLimit(2)
                            .padding(.horizontal, 14)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 13))

                    Text("ORIGINAL SKIN SELECTED")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)
                    Text(selection.originalName)
                        .font(.system(size: 24, weight: .black))
                        .foregroundColor(.white)
                    Text("\(selection.heroName.uppercased()) • ORIGINAL SLOT: \(selection.baseSlot.uppercased())")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.58))

                    HStack(spacing: 9) {
                        statBox("\(Set(replacementOptions.map { reinNutcrackerKey($0.replacementSkin) }).count)", "REPLACEMENT OPTIONS")
                        statBox("\(replacementOptions.count)", "AVAILABLE SOURCE ZIPS")
                    }

                    Text("1. SELECT REPLACEMENT SKIN")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(accent)

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(replacementOptions) { entry in
                            replacementCard(entry)
                        }
                    }

                    if !status.isEmpty {
                        Text(status)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(errorText == nil ? .green : .orange)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
                .padding(14)
            }
            .background(Color.black)
            .navigationTitle(selection.originalName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.foregroundColor(.white.opacity(0.85))
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func statBox(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(size: 23, weight: .black)).foregroundColor(.white)
            Text(label).font(.system(size: 8, weight: .black)).foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func replacementCard(_ entry: REINNutCrackerCatalog.Entry) -> some View {
        let target = heroSkin(named: entry.replacementSkin)
        let isSaved = savedFiles[entry.id] != nil
        return VStack(alignment: .leading, spacing: 7) {
            reinNutcrackerArtwork(entry.imageURL.flatMap(URL.init(string:)) ?? target?.imageURL ?? selection.heroArtworkURL)
                .frame(height: 132)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 9))
            Text(entry.replacementSkin)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 31, alignment: .topLeading)
            Text(target?.sourceSkinID.map { "ID \($0) • VERIFIED" } ?? "SOURCE ZIP AVAILABLE")
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .foregroundColor(.green)
                .lineLimit(1)
            Text("\(selection.originalName) → \(entry.replacementSkin)")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(Color(red: 0.91, green: 0.19, blue: 0.30))
                .lineLimit(2)
                .frame(minHeight: 26, alignment: .topLeading)
            Button {
                download(entry)
            } label: {
                HStack(spacing: 6) {
                    if downloadingURL == entry.id {
                        ProgressView().tint(.white).scaleEffect(0.75)
                    } else {
                        Image(systemName: isSaved ? "checkmark" : "arrow.down")
                    }
                    Text(isSaved ? "SAVED" : downloadingURL == entry.id ? "DOWNLOADING" : "DOWNLOAD ZIP")
                        .font(.system(size: 9, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(accent)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            .disabled(downloadingURL != nil || isSaved)
        }
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func heroSkin(named name: String) -> REINJuanchoHeroCatalog.Skin? {
        selection.availableSkins.first { reinNutcrackerKey($0.name) == reinNutcrackerKey(name) }
    }

    private func download(_ entry: REINNutCrackerCatalog.Entry) {
        guard let url = URL(string: entry.url),
              url.scheme?.lowercased() == "https",
              url.user == nil,
              url.password == nil,
              url.pathExtension.lowercased() == "zip" else {
            status = "Invalid package URL; download blocked."
            errorText = "Invalid URL"
            return
        }

        let host = url.host?.lowercased()
        let allowed = host == "raw.githubusercontent.com"
            || (host == "github.com" && url.path.hasPrefix("/Mr-Nutcracker/ntx/releases/download/"))
        guard allowed else {
            status = "Untrusted package host; download blocked."
            errorText = "Untrusted host"
            return
        }

        downloadingURL = entry.id
        errorText = nil
        status = "Downloading \(entry.fileName)…"
        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: url)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    throw NSError(domain: "REINNutCracker", code: 2, userInfo: [NSLocalizedDescriptionKey: "The download server did not return a valid ZIP."])
                }
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = try handle.read(upToCount: 4) ?? Data()
                try handle.close()
                guard signature.count == 4, signature.prefix(2) == Data([0x50, 0x4B]) else {
                    throw NSError(domain: "REINNutCracker", code: 3, userInfo: [NSLocalizedDescriptionKey: "The server response is not a ZIP archive."])
                }
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("NutCracker", isDirectory: true)
                    .appendingPathComponent(selection.heroName, isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safeName = URL(fileURLWithPath: entry.fileName).lastPathComponent
                let destination = folder.appendingPathComponent(safeName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                await MainActor.run {
                    savedFiles[entry.id] = destination.path
                    downloadingURL = nil
                    status = "Saved to Documents/NutCracker/\(selection.heroName)/\(safeName)"
                    errorText = nil
                }
            } catch {
                await MainActor.run {
                    downloadingURL = nil
                    status = "Download failed: \(error.localizedDescription)"
                    errorText = error.localizedDescription
                }
            }
        }
    }
}
