import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation
import UIKit

private struct AetherFXCatalogEntry: Identifiable {
    let id: String
    let heroName: String
    let heroID: String
    let heroSlug: String
    let skinName: String
    let catalogSkinID: String
    let shortID: String
    let tier: String
    let tag: String
    let skinTag: String
    let skinTagURL: String
    let replaceTag: String
    let defSID: String
    let replaceSID: String
    let modelStem: String
    let portraitStem: String
    let downloadURL: String
    let portraitURL: String
    let landscapeURL: String
    let customScale: String
    let secondFormEnabled: Bool
    let radiantKitEnabled: Bool
    let dynamicPortraitEnabled: Bool

    var effectiveTargetSID: String {
        if Self.isPositiveID(replaceSID) { return replaceSID }
        if Self.isPositiveID(defSID) { return defSID }
        return "Not linked"
    }

    var hasBinaryIDs: Bool {
        Self.isPositiveID(defSID) && Self.isPositiveID(effectiveTargetSID)
    }

    static func isPositiveID(_ value: String) -> Bool {
        guard let number = Int(value), number > 0 else { return false }
        return true
    }

    static func parse(_ data: Data) throws -> [AetherFXCatalogEntry] {
        let root = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        var result: [AetherFXCatalogEntry] = []

        func append(_ row: [String: Any], hero: [String: Any]?, index: Int) {
            func field(_ keys: [String], inherited: [String: Any]? = nil, fallback: String = "—") -> String {
                for key in keys {
                    if let value = row[key], !(value is NSNull) {
                        let text = String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { return text }
                    }
                    if let value = inherited?[key], !(value is NSNull) {
                        let text = String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !text.isEmpty { return text }
                    }
                }
                return fallback
            }

            func flag(_ keys: [String]) -> Bool {
                for key in keys {
                    let value = row[key]
                    if let bool = value as? Bool { return bool }
                    if let number = value as? NSNumber { return number.intValue != 0 }
                    if let text = value as? String {
                        let normalized = text.lowercased()
                        if ["true", "1", "yes"].contains(normalized) { return true }
                    }
                }
                return false
            }

            let heroName = field(
                ["heroName", "hero_name", "hero"],
                inherited: hero,
                fallback: (hero?["name"] as? String) ?? "Unknown hero"
            )
            let heroID = field(["heroId", "hero_id"], inherited: hero)
            let heroSlug = field(
                ["heroSlug", "hero_slug", "slug"],
                inherited: hero,
                fallback: (hero?["id"] as? String) ?? heroName
            )
            let skinID = field(["id", "skin_id"], fallback: "—")
            let skinName = field(["name", "skinName", "skin_name", "rawName"], fallback: "Unnamed skin")
            let modelStem = field(["replaceModelStem", "skinModelStem", "defModelStem", "codename"])
            let portraitStem = field(["replacePortraitStem", "portraitStem", "defPortraitStem"])
            let downloadURL = field(["downloadUrl", "download_url", "zipUrl", "zip_url"], fallback: "")
            let portraitURL = field(["portraitUrl", "portrait_url", "skin_icon_url", "icon_url", "hero_icon_url", "heroIconUrl", "image", "icon"], fallback: "")
            let landscapeURL = field(["landscapeUrl", "landscape_url", "bannerUrl", "banner_url"], fallback: "")
            let skinTagURL = field(["skinTagUrl", "skin_tag_url"], fallback: "")

            result.append(AetherFXCatalogEntry(
                id: "\(heroSlug.lowercased())-\(skinID)-\(index)",
                heroName: heroName,
                heroID: heroID,
                heroSlug: heroSlug,
                skinName: skinName,
                catalogSkinID: skinID,
                shortID: field(["shortId", "wiki_skin_id", "defShortId"]),
                tier: field(["tier"]),
                tag: field(["tag"]),
                skinTag: field(["skinTag", "skin_tag"]),
                skinTagURL: skinTagURL,
                replaceTag: field(["replaceTag", "replace_tag"]),
                defSID: field(["defSid", "def_sid"], fallback: "Not set"),
                replaceSID: field(["replaceSid", "replace_sid"], fallback: "Not set"),
                modelStem: modelStem,
                portraitStem: portraitStem,
                downloadURL: downloadURL,
                portraitURL: portraitURL,
                landscapeURL: landscapeURL,
                customScale: field(["customScale", "custom_scale"], fallback: "1.0"),
                secondFormEnabled: flag(["secondFormEnabled", "second_form_enabled"]),
                radiantKitEnabled: flag(["radiantKitEnabled", "radiant_kit_enabled"]),
                dynamicPortraitEnabled: flag(["dynamicPortraitEnabled", "dynamic_portrait_enabled"])
            ))
        }

        if let dictionary = root as? [String: Any],
           let heroes = dictionary["heroes"] as? [[String: Any]] {
            var index = 0
            for hero in heroes {
                let rows = hero["skins"] as? [[String: Any]] ?? []
                for row in rows {
                    append(row, hero: hero, index: index)
                    index += 1
                }
            }
        } else {
            var rows = root as? [[String: Any]]
            if rows == nil, let dictionary = root as? [String: Any] {
                rows = dictionary["skins"] as? [[String: Any]]
                    ?? dictionary["data"] as? [[String: Any]]
                    ?? dictionary["catalog"] as? [[String: Any]]
                if rows == nil, let nested = dictionary["data"] as? [String: Any] {
                    rows = nested["skins"] as? [[String: Any]]
                }
                if rows == nil, let nested = dictionary["catalog"] as? [String: Any] {
                    rows = nested["skins"] as? [[String: Any]]
                }
            }
            for (index, row) in (rows ?? []).enumerated() {
                append(row, hero: nil, index: index)
            }
        }

        guard !result.isEmpty else {
            throw NSError(
                domain: "REINAetherFXCatalog",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Walang skin entries sa JSON. Expected a heroes[].skins[], skins[], data[], or catalog[] list."]
            )
        }
        return result
    }
}

private struct AetherFXNameEditTarget: Identifiable {
    let id: String
    let key: String
    let originalHero: String
    let originalSkin: String
    let hero: String
    let skin: String
}

private struct AetherFXActivitySheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// AetherFX catalog workspace with REIN's existing Android-to-iOS converter.
struct REINAetherFXView: View {
    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

    @AppStorage("rein.catalog.displayNameOverrides.v1") private var storedCatalogDisplayNames = "{}"
    @State private var nameEditorTarget: AetherFXNameEditTarget?
    @State private var showCatalogImporter = false
    @State private var catalogName = "No catalog loaded"
    @State private var entries: [AetherFXCatalogEntry] = []
    @State private var searchText = ""
    @State private var selectedEntryID: String?
    @State private var aetherFX44Entries: [AetherFXCatalogEntry] = []
    @State private var aetherFX44SearchText = ""
    @State private var selectedAetherFX44EntryID: String?
    @State private var aetherFX44CatalogStatus = "AetherFX 4.4 official metadata has not been imported."
    @State private var importError: String?
    @State private var aetherFXCatalogStatus = "AetherFX catalog snapshot has not been loaded."
    @State private var sourceHeroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var sourceSearchText = ""
    @State private var sourceStatus = "Loading community ZIP sources…"
    @State private var isLoadingSources = false
    @State private var aetherFXFeedEntries: [REINAetherFXPublicZIP] = []
    @State private var isLoadingAetherFXFeed = false
    @State private var didLoadAetherFXFeed = false
    @State private var aetherFXFeedStatus = "AetherFX public ZIP feed has not been checked."
    @State private var aetherFXExcludedZIPCount = 0
    @State private var aetherFXScannedPages = 0
    @State private var downloadingAetherFXID: String?
    @State private var downloadingCatalogEntryID: String?
    @State private var downloadingSourceKey: String?
    @State private var idScanSummary: String?
    @State private var idScanIsVerified = false
    @State private var isScanningArchive = false

    @State private var currentPage = "Heroes"
    @State private var selectedHeroSlug: String?
    @State private var selectedSkinKey: String?
    @State private var selectedBaseSkinKey: String?
    @State private var homeFilter = "All"
    @State private var skinFilter = "All"
    @State private var detailSection = "Skins"
    @State private var favoriteKeys: Set<String> = []
    @State private var injectedKeys: Set<String> = []
    @State private var showReplacementPicker = false
    @State private var secondFormEnabled = false
    @State private var radiantKitEnabled = false
    @State private var dynamicPortraitEnabled = false
    @State private var modelScale = 1.0
    @State private var slideOffset: CGFloat = 0
    @State private var activeArchiveURL: URL?
    @State private var localArchiveByKey: [String: URL] = [:]
    @State private var showPreflight = false
    @State private var preflightScanPassed = false
    @State private var preflightMessage = "Waiting for scan…"
    @State private var engineLogs: [String] = []
    @State private var isConvertingSource = false
    @State private var conversionProgress = 0.0
    @State private var conversionMessage = "Waiting for REIN conversion…"
    @State private var convertedOutputURL: URL?
    @State private var showConvertedShare = false
    @State private var metadataBackupURL: URL?
    @State private var showMetadataBackupShare = false
    @State private var downloadedArchiveShareURL: URL?
    @State private var showDownloadedArchiveShare = false

    private func displayNames(for entry: AetherFXCatalogEntry, namespace: String) -> REINCatalogDisplayNames {
        REINCatalogNameOverrideStore.resolve(
            key: "\(namespace)|\(entry.id)",
            originalHero: entry.heroName,
            originalSkin: entry.skinName,
            storedJSON: storedCatalogDisplayNames
        )
    }

    private func editNames(for entry: AetherFXCatalogEntry, namespace: String) {
        let key = "\(namespace)|\(entry.id)"
        let names = displayNames(for: entry, namespace: namespace)
        nameEditorTarget = AetherFXNameEditTarget(
            id: key,
            key: key,
            originalHero: entry.heroName,
            originalSkin: entry.skinName,
            hero: names.hero,
            skin: names.skin
        )
    }

    private var filteredEntries: [AetherFXCatalogEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return entries }
        return entries.filter { entry in
            let names = displayNames(for: entry, namespace: "aetherfx")
            return [entry.heroName, entry.skinName, names.hero, names.skin, entry.tier, entry.tag, entry.skinTag, entry.replaceTag]
                .joined(separator: " ")
                .lowercased()
                .contains(query)
        }
    }

    private var selectedEntry: AetherFXCatalogEntry? {
        entries.first { $0.id == selectedEntryID }
    }

    private var filteredAetherFX44Entries: [AetherFXCatalogEntry] {
        let query = aetherFX44SearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return aetherFX44Entries }
        return aetherFX44Entries.filter { entry in
            let names = displayNames(for: entry, namespace: "aetherfx44")
            return [entry.heroName, entry.skinName, names.hero, names.skin, entry.tier, entry.tag, entry.skinTag, entry.replaceTag]
                .joined(separator: " ")
                .localizedCaseInsensitiveContains(query)
        }
    }

    private var selectedAetherFX44Entry: AetherFXCatalogEntry? {
        aetherFX44Entries.first { $0.id == selectedAetherFX44EntryID }
    }

    private var selectedHero: REINJuanchoHeroCatalog.Hero? {
        sourceHeroes.first { $0.slug == selectedHeroSlug }
    }

    private var selectedSkin: REINJuanchoHeroCatalog.Skin? {
        selectedHero?.skins.first { $0.catalogKey == selectedSkinKey }
    }

    private var selectedBaseSkin: REINJuanchoHeroCatalog.Skin? {
        selectedHero?.skins.first { $0.catalogKey == selectedBaseSkinKey }
    }

    private func sourceKey(_ hero: REINJuanchoHeroCatalog.Hero, _ skin: REINJuanchoHeroCatalog.Skin) -> String {
        "\(hero.slug)|\(skin.catalogKey ?? skin.name)"
    }

    private var homeHeroes: [REINJuanchoHeroCatalog.Hero] {
        let query = sourceSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return sourceHeroes.filter { hero in
            let searchMatches = query.isEmpty
                || hero.name.localizedCaseInsensitiveContains(query)
                || hero.skins.contains { $0.name.localizedCaseInsensitiveContains(query) }
            let roleMatches = homeFilter == "All"
                || (homeFilter == "Favorites" && hero.skins.contains { favoriteKeys.contains(sourceKey(hero, $0)) })
                || (homeFilter == "Injected" && hero.skins.contains { injectedKeys.contains(sourceKey(hero, $0)) })
                || hero.role.localizedCaseInsensitiveContains(homeFilter)
            return searchMatches && roleMatches
        }
    }

    private var visibleHeroSkins: [REINJuanchoHeroCatalog.Skin] {
        guard let selectedHero else { return [] }
        return selectedHero.skins.filter { skin in
            if skinFilter == "All" { return true }
            if skinFilter == "Legend / Epic" {
                return ["Legend", "Epic"].contains(skin.type)
            }
            if skinFilter == "Special / Star" {
                return ["Special", "Starlight", "Zodiac", "Collector"].contains(skin.type)
            }
            if skinFilter == "Basic" || skinFilter == "Default" {
                return ["Basic", "Default", "Skin"].contains(skin.type)
            }
            return skin.type.localizedCaseInsensitiveContains(skinFilter)
        }
    }

    private var filteredSourceHeroes: [REINJuanchoHeroCatalog.Hero] {
        let query = sourceSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sourceHeroes }
        return sourceHeroes.filter { hero in
            hero.name.localizedCaseInsensitiveContains(query)
                || hero.skins.contains { $0.name.localizedCaseInsensitiveContains(query) }
        }
    }

    private var sourceSkinCount: Int {
        sourceHeroes.reduce(0) { $0 + $1.skins.count }
    }

    private var sourceZIPCount: Int {
        sourceHeroes.reduce(0) { count, hero in
            count + hero.skins.filter { $0.downloadURL != nil }.count
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            companionHeader

            Group {
                switch currentPage {
                case "Detail":
                    heroDetailPage
                case "Menu":
                    sourceCatalogSection
                case "4.4":
                    aetherFX44UpdatesPage
                case "Settings":
                    settingsPage
                default:
                    heroesHomePage
                }
            }

            companionNavigation
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .fileImporter(
            isPresented: $showCatalogImporter,
            allowedContentTypes: currentPage == "4.4" ? [.json, .zip] : [.zip, .json],
            allowsMultipleSelection: false,
            onCompletion: importCatalog
        )
        .sheet(item: $nameEditorTarget) { target in
            REINCatalogNameEditor(
                title: "EDIT AETHERFX NAMES",
                heroName: target.hero,
                skinName: target.skin
            ) { hero, skin in
                storedCatalogDisplayNames = REINCatalogNameOverrideStore.updating(
                    storedJSON: storedCatalogDisplayNames,
                    key: target.key,
                    hero: hero,
                    skin: skin,
                    originalHero: target.originalHero,
                    originalSkin: target.originalSkin
                )
            }
        }
        .sheet(isPresented: $showReplacementPicker) {
            replacementPicker
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showPreflight) {
            preflightProgressSheet
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showDownloadedArchiveShare) {
            if let downloadedArchiveShareURL {
                AetherFXActivitySheet(activityItems: [downloadedArchiveShareURL])
                    .preferredColorScheme(.dark)
            }
        }
        .sheet(isPresented: $showMetadataBackupShare) {
            if let metadataBackupURL {
                AetherFXActivitySheet(activityItems: [metadataBackupURL])
                    .preferredColorScheme(.dark)
            }
        }
        .onAppear {
            loadBundledAetherFXCatalog()
            loadAetherFX44Catalog()
            loadSourceCatalog()
            loadAetherFXPublicCatalog()
        }
        .alert(
            "AetherFX Catalog Error",
            isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "Unknown catalog error.")
        }
    }

    private var companionHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(accent.opacity(0.14))
                    .frame(width: 48, height: 48)
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(accent)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("AETHERFX")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundColor(.white)
                Text("REIN MLBB HERO COMPANION")
                    .font(.system(size: 8, weight: .black))
                    .tracking(1.2)
                    .foregroundColor(accent)
            }
            Spacer()
            Text("REIN")
                .font(.system(size: 10, weight: .black))
                .tracking(1)
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.07))
                .clipShape(Capsule())
        }
        .padding(.bottom, 4)
    }

    private var heroesHomePage: some View {
        VStack(alignment: .leading, spacing: 11) {
            featuredHeroCarousel

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)
                TextField("Search hero name…", text: $sourceSearchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                if !sourceSearchText.isEmpty {
                    Button {
                        sourceSearchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.gray)
                    }
                }
                Button {
                    currentPage = "Menu"
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundColor(accent)
                        .padding(.leading, 8)
                }
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
            .clipShape(Capsule())

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip("All")
                    filterChip("Injected")
                    filterChip("Favorites")
                    ForEach(["Assassin", "Fighter", "Mage", "Marksman", "Tank", "Support"], id: \.self) {
                        filterChip($0)
                    }
                }
            }

            HStack {
                Text(homeFilter == "All" ? "ALL HEROES" : homeFilter.uppercased())
                    .font(.system(size: 10, weight: .black))
                    .tracking(1)
                    .foregroundColor(.white)
                Spacer()
                Text("\(homeHeroes.count) HEROES")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(accent)
            }

            if isLoadingSources {
                HStack {
                    ProgressView().tint(accent)
                    Text("Loading hero catalogue…")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                .padding(.vertical, 24)
            } else if homeHeroes.isEmpty {
                Text("Walang match sa search/filter.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                    .padding(.vertical, 20)
            } else {
                ForEach(homeHeroes) { hero in
                    heroHomeRow(hero)
                }
            }

            Button {
                showCatalogImporter = true
            } label: {
                Label("IMPORT AETHERFX ZIP / MANIFEST", systemImage: "doc.badge.plus")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(accent.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
        }
    }

    private var featuredHeroCarousel: some View {
        TabView {
            ForEach(Array(sourceHeroes.prefix(6))) { hero in
                featuredHeroBanner(hero)
                    .padding(.horizontal, 2)
            }
        }
        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .automatic))
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private func featuredHeroBanner(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        let skin = hero.skins.first
        return Button {
            openHero(hero)
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let url = skin?.imageURL ?? hero.portraitURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.black.opacity(0.3)
                        }
                    }
                    .frame(height: 158)
                    .frame(maxWidth: .infinity)
                    .clipped()
                } else {
                    Color.black.opacity(0.3).frame(height: 158)
                }
                LinearGradient(
                    colors: [.clear, .black.opacity(0.8)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: 5) {
                    Text("FEATURED HERO")
                        .font(.system(size: 8, weight: .black))
                        .tracking(1)
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(accent.opacity(0.85))
                        .clipShape(Capsule())
                    Text(hero.name)
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("\(hero.role)  •  \(hero.skins.count) catalog skins")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(13)
            }
            .frame(height: 158)
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func filterChip(_ title: String) -> some View {
        let selected = homeFilter == title
        return Button {
            homeFilter = title
        } label: {
            Text(title.uppercased())
                .font(.system(size: 8, weight: .black))
                .tracking(0.5)
                .foregroundColor(selected ? .white : .gray)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(selected ? accent.opacity(0.25) : Color.black.opacity(0.24))
                .overlay(Capsule().stroke(selected ? accent.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func heroHomeRow(_ hero: REINJuanchoHeroCatalog.Hero) -> some View {
        Button {
            openHero(hero)
        } label: {
            HStack(spacing: 11) {
                if let url = hero.portraitURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.black.opacity(0.25)
                        }
                    }
                    .frame(width: 62, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                } else {
                    RoundedRectangle(cornerRadius: 11)
                        .fill(Color.black.opacity(0.25))
                        .frame(width: 62, height: 62)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.gray))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(hero.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Text(hero.role)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(accent)
                    Text("\(hero.skins.count) skins • \(hero.skins.filter { $0.downloadURL != nil }.count) ZIP links")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.gray)
                    if let active = hero.skins.first {
                        Text("Featured: \(active.name)")
                            .font(.system(size: 8, weight: .medium))
                            .foregroundColor(.white.opacity(0.72))
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(accent)
            }
            .padding(9)
            .background(Color.black.opacity(0.24))
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var heroDetailPage: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let hero = selectedHero {
                HStack {
                    Button {
                        currentPage = "Heroes"
                    } label: {
                        Label("HEROES", systemImage: "chevron.left")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    Spacer()
                    Text(hero.role.uppercased())
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.gray)
                }

                ZStack(alignment: .bottomLeading) {
                    if let url = selectedSkin?.imageURL ?? hero.portraitURL {
                        AsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                Color.black.opacity(0.3)
                            }
                        }
                        .frame(height: 138)
                        .frame(maxWidth: .infinity)
                        .clipped()
                    } else {
                        Color.black.opacity(0.3).frame(height: 138)
                    }
                    LinearGradient(colors: [.clear, .black.opacity(0.86)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(hero.name)
                            .font(.system(size: 21, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("\(selectedSkin?.name ?? "Choose a skin")  •  \(selectedSkin?.type ?? "Skin catalog")")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                    }
                    .padding(13)
                }
                .frame(height: 138)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                HStack(spacing: 7) {
                    detailTabChip("Skins")
                    detailTabChip("Overview")
                    detailTabChip("Skills")
                }

                if detailSection == "Skins" {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(["All", "Legend / Epic", "Special / Star", "Basic"], id: \.self) {
                                skinFilterChip($0)
                            }
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(visibleHeroSkins) { skin in
                                skinCarouselCard(skin, hero: hero)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    if let skin = selectedSkin {
                        selectedSkinSetup(skin, hero: hero)
                    } else {
                        Text("Pumili ng skin para makita ang setup.")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                } else if detailSection == "Overview" {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("HERO OVERVIEW")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(accent)
                        detailValue("Hero", hero.name)
                        detailValue("Hero ID", hero.gameHeroID ?? "Not supplied by source")
                        detailValue("Role", hero.role)
                        detailValue("Skin records", String(hero.skins.count))
                        detailValue("ZIP source links", String(hero.skins.filter { $0.downloadURL != nil }.count))
                        Text("Win rate, pick rate, ban rate at in-game attributes ay hindi kasama sa bundled catalog snapshot; hindi tayo magpapakita ng hinulaang stats.")
                            .font(.system(size: 8))
                            .foregroundColor(.gray)
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                } else {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("SKILL PREVIEWS")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(accent)
                        Text("Walang verified skill metadata sa bundled source catalog para sa hero na ito.")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                }
            } else {
                Text("Pumili muna ng hero sa Heroes tab.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                Button("Back to Heroes") { currentPage = "Heroes" }
                    .foregroundColor(accent)
            }
        }
    }

    private func detailTabChip(_ title: String) -> some View {
        let chosen = detailSection == title
        return Button {
            detailSection = title
        } label: {
            Text(title.uppercased())
                .font(.system(size: 8, weight: .black))
                .foregroundColor(chosen ? .white : .gray)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(chosen ? accent.opacity(0.24) : Color.black.opacity(0.24))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func skinFilterChip(_ title: String) -> some View {
        let chosen = skinFilter == title
        return Button {
            skinFilter = title
        } label: {
            Text(title.uppercased())
                .font(.system(size: 7, weight: .black))
                .foregroundColor(chosen ? .white : .gray)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(chosen ? accent.opacity(0.25) : Color.black.opacity(0.22))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func skinCarouselCard(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero
    ) -> some View {
        let chosen = selectedSkinKey == skin.catalogKey
        return Button {
            selectedSkinKey = skin.catalogKey
            activeArchiveURL = localArchiveByKey[sourceKey(hero, skin)]
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    if let url = skin.imageURL {
                        AsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                Color.black.opacity(0.25)
                            }
                        }
                        .frame(width: 178, height: 98)
                        .clipped()
                    } else {
                        Color.black.opacity(0.25).frame(width: 178, height: 98)
                    }
                    Text(skin.type.uppercased())
                        .font(.system(size: 6, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.72))
                        .clipShape(Capsule())
                        .padding(6)
                    if chosen {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 19))
                            .foregroundColor(accent)
                            .padding(7)
                    }
                }
                Text(skin.name)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(skin.downloadURL == nil ? "NO ZIP SOURCE" : "ZIP SOURCE AVAILABLE")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(skin.downloadURL == nil ? .gray : accent)
            }
            .frame(width: 178, alignment: .leading)
            .padding(7)
            .background(chosen ? accent.opacity(0.13) : Color.black.opacity(0.22))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(chosen ? accent : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func selectedSkinSetup(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(skin.type.uppercased())
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(accent.opacity(0.26))
                    .clipShape(Capsule())
                Spacer()
                Text("REIN iOS CONVERSION AVAILABLE")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(Capsule())
            }
            HStack(spacing: 10) {
                if let url = skin.imageURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.black.opacity(0.25)
                        }
                    }
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(skin.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Text("\(hero.name)  •  \(skin.type)")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.gray)
                    Text(skin.catalogKey ?? "Catalog key unavailable")
                        .font(.system(size: 7, weight: .medium, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                Button {
                    let key = sourceKey(hero, skin)
                    if favoriteKeys.contains(key) {
                        favoriteKeys.remove(key)
                    } else {
                        favoriteKeys.insert(key)
                    }
                } label: {
                    Image(systemName: favoriteKeys.contains(sourceKey(hero, skin)) ? "star.fill" : "star")
                        .foregroundColor(accent)
                }
                .buttonStyle(.plain)
            }

            idMetadataPanel(skin, hero: hero)

            HStack {
                Label("Replace Slot", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button {
                    showReplacementPicker = true
                } label: {
                    Text(selectedBaseSkin?.name ?? "Choose base skin")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(accent.opacity(0.22))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .background(Color.black.opacity(0.22))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            featureToggleRow("Second Form", detail: "Additional hero form assets", badge: "WATCH AD", value: $secondFormEnabled)
            featureToggleRow("Radiant Kit", detail: "Additional HUD / radiant assets", badge: "LEGACY", value: $radiantKitEnabled)
            featureToggleRow("Dynamic Portrait", detail: "Animated portrait assets", badge: "LIVE", value: $dynamicPortraitEnabled)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Model Scale", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text(String(format: "%.2fx", modelScale))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                Slider(value: $modelScale, in: 0.7...1.5, step: 0.05)
                    .tint(accent)
                HStack {
                    ForEach([0.7, 0.85, 1.0, 1.25, 1.5], id: \.self) { value in
                        Button {
                            modelScale = value
                        } label: {
                            Text(value == 1.0 ? "Normal" : String(format: "%.2fx", value))
                                .font(.system(size: 7, weight: .black))
                                .foregroundColor(abs(modelScale - value) < 0.001 ? .white : .gray)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(abs(modelScale - value) < 0.001 ? accent.opacity(0.28) : Color.black.opacity(0.25))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Saved as pending setup only. It is not applied to game files until the verified AetherFX binary adapter is available.")
                    .font(.system(size: 7))
                    .foregroundColor(.orange)
            }
            .padding(11)
            .background(accent.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            if let url = skin.downloadURL {
                Button {
                    downloadCommunitySkin(skin, hero: hero, source: url)
                } label: {
                    Label(downloadingSourceKey == sourceKey(hero, skin) ? "DOWNLOADING…" : "DOWNLOAD SKIN ZIP", systemImage: "arrow.down.circle.fill")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(11)
                        .background(accent.opacity(0.24))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(downloadingSourceKey != nil)
            } else {
                Text("Walang direct ZIP source para sa skin na ito.")
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
            }

            slideToInjectControl
        }
        .padding(12)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(accent.opacity(0.4), lineWidth: 1))
    }

    private func idMetadataPanel(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("HERO & SKIN IDS", systemImage: "number")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                Text("SOURCE CATALOG")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(accent)
            }
            HStack(spacing: 8) {
                idValueCard("HERO ID", hero.gameHeroID, fallback: "Not supplied")
                idValueCard("SKIN ID", skin.sourceSkinID, fallback: "Scan ZIP")
            }
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .foregroundColor(.orange)
                Text("IDs from catalog metadata are candidates only. ZIP scan must confirm the actual game IDs before any patch is allowed.")
                    .font(.system(size: 7, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(Color.black.opacity(0.24))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func idValueCard(_ title: String, _ value: String?, fallback: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 7, weight: .black))
                .foregroundColor(.gray)
            Text(value ?? fallback)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(value == nil ? .orange : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(accent.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func featureToggleRow(
        _ title: String,
        detail: String,
        badge: String,
        value: Binding<Bool>
    ) -> some View {
        HStack(spacing: 9) {
            Image(systemName: title == "Second Form" ? "square.stack.3d.up.fill" : title == "Radiant Kit" ? "sparkles" : "play.rectangle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(accent)
                .frame(width: 34, height: 34)
                .background(accent.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                    Text(badge)
                        .font(.system(size: 6, weight: .black))
                        .foregroundColor(.orange)
                }
                Text(detail + " • setup only")
                    .font(.system(size: 7))
                    .foregroundColor(.gray)
            }
            Spacer()
            Toggle(title, isOn: value)
                .labelsHidden()
                .tint(accent)
                .scaleEffect(0.78)
        }
        .padding(10)
        .background(Color.black.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func detailValue(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundColor(.gray)
            Spacer()
            Text(value).foregroundColor(.white)
        }
        .font(.system(size: 9, weight: .semibold))
    }

    private var replacementPicker: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Piliin ang base skin slot na papalitan ng selected AetherFX skin.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                    .padding(.horizontal)
                if let hero = selectedHero {
                    List {
                        ForEach(hero.skins) { skin in
                            Button {
                                selectedBaseSkinKey = skin.catalogKey
                                showReplacementPicker = false
                            } label: {
                                HStack(spacing: 10) {
                                    if let url = skin.imageURL {
                                        AsyncImage(url: url) { phase in
                                            if let image = phase.image {
                                                image.resizable().scaledToFill()
                                            } else {
                                                Color.black.opacity(0.2)
                                            }
                                        }
                                        .frame(width: 46, height: 46)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(skin.name)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(.white)
                                        Text("\(skin.type) • \(skin.catalogKey ?? "Catalog key unavailable")")
                                            .font(.system(size: 8))
                                            .foregroundColor(.gray)
                                        Text("Base slot candidate — verify before applying")
                                            .font(.system(size: 7))
                                            .foregroundColor(.orange)
                                    }
                                    Spacer()
                                    if selectedBaseSkinKey == skin.catalogKey {
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(accent)
                                    }
                                }
                            }
                            .listRowBackground(Color(red: 0.075, green: 0.085, blue: 0.105))
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .background(panel)
            .navigationTitle("Skin-to-Skin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { showReplacementPicker = false }
                        .foregroundColor(accent)
                }
            }
        }
    }

    private var aetherFX44PackageFindingsSection: some View {
        Group {
            if let findings = REINAetherFX44PackageFindings.loadBundled() {
                VStack(alignment: .leading, spacing: 9) {
                    Label("AETHERFX 4.4 CLOUD VAULT FINDINGS", systemImage: "externaldrive.badge.checkmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)

                    Text("\(findings.source.file) • SHA-256 \(findings.source.sha256.prefix(12))…")
                        .font(.system(size: 7, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)

                    HStack(spacing: 6) {
                        auditMetric("APK SPLITS", String(findings.source.nestedAPKCount))
                        auditMetric("FILES", String(findings.source.archiveEntries))
                        auditMetric("TEXT", String(findings.source.textResourceCount))
                        auditMetric("URL STRINGS", String(findings.source.candidateURLCount))
                    }

                    Text("The URL strings are unverified candidates, not confirmed skin ZIP downloads.")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Bundled JSON: \(findings.packagedJSONFiles.map(\.path).joined(separator: ", ")). It is an ad-viewer config, not a skin catalog.")
                        .font(.system(size: 8))
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)

                    DisclosureGroup("RUNTIME JSON REFERENCES (\(findings.jsonNamesReferencedByAppCode.count))") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(findings.jsonNamesReferencedByAppCode) { item in
                                HStack(alignment: .top, spacing: 7) {
                                    Text(item.name)
                                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.white)
                                    Spacer(minLength: 4)
                                    Text("NOT IN APK")
                                        .font(.system(size: 6, weight: .black))
                                        .foregroundColor(.orange)
                                }
                            }
                        }
                        .padding(.top, 5)
                    }
                    .font(.system(size: 8, weight: .black))
                    .tint(accent)

                    DisclosureGroup("CLOUD VAULT TRANSPORT") {
                        VStack(alignment: .leading, spacing: 6) {
                            detailValue("Key route", findings.cloudVaultTransport.keyEndpoint)
                            detailValue("Bundle route", findings.cloudVaultTransport.bundleEndpoint)
                            detailValue("Session header", findings.cloudVaultTransport.sessionHeader)
                            Text(findings.cloudVaultTransport.bundleFormat)
                                .font(.system(size: 7))
                                .foregroundColor(.gray)
                            Text(findings.cloudVaultTransport.status)
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 5)
                    }
                    .font(.system(size: 8, weight: .black))
                    .tint(accent)

                    DisclosureGroup("BACKUP / RESTORE REFERENCES") {
                        findingsList(findings.backupRestoreMarkers)
                    }
                    .font(.system(size: 8, weight: .black))
                    .tint(accent)

                    DisclosureGroup("FORM / TRANSFORMATION / CUSTOM ACTION") {
                        findingsList(findings.customActionAndTransformationMarkers)
                        Text("Skin labels found: \(findings.customActionSkinLabelsFound.joined(separator: ", ")).")
                            .font(.system(size: 7))
                            .foregroundColor(.gray)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: 8, weight: .black))
                    .tint(accent)

                    DisclosureGroup("INTERNAL RESOURCE NAMES") {
                        findingsList(findings.moduleOrPackageNamesReferencedByAppCode)
                    }
                    .font(.system(size: 8, weight: .black))
                    .tint(accent)

                    Text("Backup paths and .afx/.pak names are reference-only. They are not standalone files REIN can restore or download. Game-table and transformation writes remain behind the existing binary-verification gate.")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(Color.black.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.25), lineWidth: 1))
            } else {
                Text("AetherFX 4.4 package findings file is missing from the app bundle.")
                    .font(.system(size: 8))
                    .foregroundColor(.orange)
            }
        }
    }

    private func auditMetric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 6, weight: .black))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private func findingsList(_ values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(values, id: \.self) { value in
                Text("• \(value)")
                    .font(.system(size: 7))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 5)
    }

    private func exportAetherFXMetadataBackup() {
        let url = currentPage == "4.4" ? aetherFX44CatalogStorageURL() : aetherFXCatalogStorageURL()
        guard let url, FileManager.default.fileExists(atPath: url.path) else {
            sourceStatus = currentPage == "4.4"
                ? "Walang saved AetherFX 4.4 metadata. Mag-import muna ng official 4.4 export."
                : "Walang saved AetherFX JSON catalog. Mag-import muna ng authorized metadata export."
            return
        }
        metadataBackupURL = url
        showMetadataBackupShare = true
        sourceStatus = "Ready to export AetherFX metadata backup. This contains catalog JSON only, not MLBB stock game files."
    }

    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AETHERFX SETUP")
                .font(.system(size: 13, weight: .black))
                .foregroundColor(.white)
            Text("Ang original REIN license at converter settings ay hindi binabago ng AetherFX module.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
            detailValue("Community heroes", String(sourceHeroes.count))
            detailValue("Skin records", String(sourceSkinCount))
            detailValue("Community ZIP links", String(sourceZIPCount))
            detailValue("AetherFX public cosmetic ZIPs", String(aetherFXFeedEntries.count))
            detailValue("AetherFX excluded gameplay ZIPs", String(aetherFXExcludedZIPCount))
            detailValue("Bundled AetherFX catalog", aetherFXCatalogStatus)
            detailValue("AetherFX feed", aetherFXFeedStatus)
            detailValue("REIN Android → iOS", "Available through built-in converter")
            detailValue("AetherFX table injection", "Pending binary adapter verification")
            detailValue("Last source status", sourceStatus)
            aetherFX44PackageFindingsSection
            REINAetherFXVaultView()
            Button {
                showCatalogImporter = true
            } label: {
                Label("IMPORT / RESTORE JSON OR ZIP", systemImage: "square.and.arrow.down")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(accent.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)

            Button(action: exportAetherFXMetadataBackup) {
                Label("EXPORT METADATA BACKUP", systemImage: "square.and.arrow.up")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)

            Text("Metadata backup only — this exports the imported AetherFX catalog JSON. It does not back up or restore MLBB game resources.")
                .font(.system(size: 7, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var companionNavigation: some View {
        HStack(spacing: 8) {
            companionNavButton("Heroes", symbol: "house.fill")
            companionNavButton("4.4", symbol: "sparkles")
            companionNavButton("Menu", symbol: "line.3.horizontal")
            companionNavButton("Settings", symbol: "gearshape.fill")
        }
        .padding(8)
        .background(Color.black.opacity(0.3))
        .clipShape(Capsule())
    }

    private func companionNavButton(_ title: String, symbol: String) -> some View {
        let chosen = currentPage == title || (title == "Heroes" && currentPage == "Detail")
        return Button {
            currentPage = title
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 14, weight: .bold))
                Text(title.uppercased()).font(.system(size: 7, weight: .black))
            }
            .foregroundColor(chosen ? .white : .gray)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(chosen ? accent.opacity(0.26) : Color.clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var slideToInjectControl: some View {
        GeometryReader { geometry in
            let maxOffset = max(0, geometry.size.width - 52)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.56))
                Capsule().stroke(accent.opacity(0.65), lineWidth: 1)
                Text("SLIDE TO SCAN & CONVERT • \(selectedSkin?.name ?? "AETHERFX SKIN")")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white.opacity(0.75))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.leading, 52)
                    .padding(.trailing, 6)
                Circle()
                    .fill(accent)
                    .frame(width: 46, height: 46)
                    .overlay(Image(systemName: "chevron.right.2").font(.system(size: 16, weight: .black)).foregroundColor(.white))
                    .offset(x: min(max(slideOffset, 0), maxOffset))
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                slideOffset = min(max(value.translation.width, 0), maxOffset)
                            }
                            .onEnded { value in
                                if value.translation.width >= geometry.size.width * 0.58 {
                                    slideOffset = maxOffset
                                    startPreflight()
                                } else {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                                        slideOffset = 0
                                    }
                                }
                            }
                    )
                    .padding(4)
            }
        }
        .frame(height: 54)
    }

    private var preflightProgressSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(convertedOutputURL != nil ? "iOS CONVERSION COMPLETE" : isConvertingSource ? "REIN CONVERSION" : preflightScanPassed ? "SCAN COMPLETE" : "AETHERFX PREFLIGHT")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(convertedOutputURL != nil ? .green : accent)
                    Spacer()
                    Text(convertedOutputURL != nil ? "50%" : isConvertingSource ? "\(Int(25 + conversionProgress * 0.25))%" : preflightScanPassed ? "25%" : isScanningArchive ? "SCANNING" : "0%")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                }
                ProgressView(value: convertedOutputURL != nil ? 0.5 : isConvertingSource ? (0.25 + conversionProgress / 400.0) : preflightScanPassed ? 0.25 : (isScanningArchive ? 0.12 : 0.0))
                    .tint(preflightScanPassed ? .green : accent)
                HStack(spacing: 5) {
                    preflightStage("Scan", status: preflightScanPassed ? .complete : isScanningArchive ? .running : .waiting)
                    preflightStage("Convert", status: convertedOutputURL != nil ? .complete : isConvertingSource ? .running : preflightScanPassed ? .waiting : .blocked)
                    preflightStage("Tables", status: .blocked)
                    preflightStage("Deploy", status: .blocked)
                }
                Text(preflightMessage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle().fill(.red).frame(width: 7, height: 7)
                        Circle().fill(.orange).frame(width: 7, height: 7)
                        Circle().fill(.green).frame(width: 7, height: 7)
                        Text("ENGINE LOG")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .foregroundColor(.gray)
                        Spacer()
                        Text("REIN")
                            .font(.system(size: 7, weight: .black))
                            .foregroundColor(accent)
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(engineLogs.enumerated()), id: \.offset) { item in
                                Text(item.element)
                                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                                    .foregroundColor(item.element.contains("BLOCKED") ? .orange : item.element.contains("VERIFIED") ? .green : .white.opacity(0.82))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 230)
                }
                .padding(10)
                .background(Color.black.opacity(0.58))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                Spacer(minLength: 0)
                Text("Ang Convert stage ay gumagamit ng built-in REIN converter para gumawa ng iOS ZIP. Hindi pa nito ina-apply ang AetherFX O1Il / HeroCostume / Trigger table injection.")
                    .font(.system(size: 8))
                    .foregroundColor(.orange)
                if preflightScanPassed {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("REIN ANDROID → iOS CONVERSION")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                        if isConvertingSource {
                            ProgressView(value: conversionProgress, total: 100)
                                .tint(accent)
                            Text("\(Int(conversionProgress))% • \(conversionMessage)")
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(conversionMessage)
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(.gray)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button {
                            convertSourceToIOS()
                        } label: {
                            HStack {
                                if isConvertingSource {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                }
                                Text(isConvertingSource ? "CONVERTING SOURCE ZIP…" : "CONVERT AND BUILD iOS ZIP")
                                    .font(.system(size: 9, weight: .black))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(accent.opacity(0.3))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(isConvertingSource)
                        if let output = convertedOutputURL {
                            Button {
                                showConvertedShare = true
                            } label: {
                                Label("EXPORT \(output.lastPathComponent)", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(10)
                                    .background(Color.green.opacity(0.2))
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(.plain)
                        }
                        Text("The REIN converter converts supported Android Unity bundles and normalizes their package paths to iOS. This does not mean the remaining AetherFX O1Il / HeroCostume injection stages are complete.")
                            .font(.system(size: 7))
                            .foregroundColor(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(Color.black.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                Button {
                    showPreflight = false
                    slideOffset = 0
                } label: {
                    Text("DONE")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(accent.opacity(0.28))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
            .padding(15)
            .background(panel.ignoresSafeArea())
            .navigationTitle("AetherFX Engine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { showPreflight = false }
                        .foregroundColor(accent)
                }
            }
            .sheet(isPresented: $showConvertedShare) {
                if let output = convertedOutputURL {
                    AetherFXActivitySheet(activityItems: [output])
                }
            }
        }
    }

    private enum PreflightStepStatus {
        case complete, running, waiting, blocked
    }

    private func preflightStage(_ title: String, status: PreflightStepStatus) -> some View {
        VStack(spacing: 5) {
            Image(systemName: status == .complete ? "checkmark.circle.fill" :
                    status == .blocked ? "lock.circle.fill" :
                    status == .running ? "arrow.triangle.2.circlepath.circle.fill" : "circle")
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(status == .complete ? .green : status == .blocked ? .orange : status == .running ? accent : .gray)
            Text(title)
                .font(.system(size: 7, weight: .black))
                .foregroundColor(.white.opacity(status == .waiting ? 0.45 : 0.85))
        }
        .frame(maxWidth: .infinity)
    }

    private func openHero(_ hero: REINJuanchoHeroCatalog.Hero) {
        selectedHeroSlug = hero.slug
        if selectedSkinKey == nil || !hero.skins.contains(where: { $0.catalogKey == selectedSkinKey }) {
            let preferred = hero.skins.first(where: {
                !$0.name.localizedCaseInsensitiveContains("backup")
            }) ?? hero.skins.first
            selectedSkinKey = preferred?.catalogKey
        }
        if selectedBaseSkinKey == nil {
            selectedBaseSkinKey = hero.skins.first?.catalogKey
        }
        detailSection = "Skins"
        skinFilter = "All"
        activeArchiveURL = selectedSkin.flatMap { skin in
            localArchiveByKey[sourceKey(hero, skin)]
        }
        currentPage = "Detail"
    }

    private func convertSourceToIOS() {
        guard let archive = activeArchiveURL,
              FileManager.default.fileExists(atPath: archive.path) else {
            conversionMessage = "Missing source ZIP. Download or import the skin ZIP again."
            return
        }
        guard !isConvertingSource else { return }
        isConvertingSource = true
        conversionProgress = 0
        convertedOutputURL = nil
        conversionMessage = "Preparing Android source package for REIN conversion…"
        let outputRoot = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AetherFXConverted", isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: outputRoot,
                withIntermediateDirectories: true
            )
        } catch {
            isConvertingSource = false
            conversionMessage = "Could not create output folder: \(error.localizedDescription)"
            engineLogs.append("[CONVERT] ERROR — \(error.localizedDescription)")
            return
        }
        engineLogs.append("[CONVERT] Sending \(archive.lastPathComponent) to the existing REIN iOS converter.")
        PythonConverter.shared.convert(
            input: archive,
            outputDirectory: outputRoot,
            progress: { value, message in
                conversionProgress = min(max(value, 0), 100)
                conversionMessage = message
            },
            completion: { result in
                isConvertingSource = false
                switch result {
                case .success(let output):
                    convertedOutputURL = output
                    conversionProgress = 100
                    conversionMessage = "iOS-converted ZIP ready: \(output.lastPathComponent)"
                    engineLogs.append("[CONVERT] SUCCESS — \(output.path)")
                    engineLogs.append("[CONVERT] REIN normalized Android asset paths and converted supported Unity bundles.")
                    engineLogs.append("[AETHERFX] Full O1Il / HeroCostume / Trigger injection remains separately gated.")
                case .failure(let error):
                    convertedOutputURL = nil
                    conversionMessage = "REIN conversion failed: \(error.localizedDescription)"
                    engineLogs.append("[CONVERT] ERROR — \(error.localizedDescription)")
                }
            }
        )
    }

    private func startPreflight() {
        guard let archive = activeArchiveURL,
              FileManager.default.fileExists(atPath: archive.path) else {
            showCatalogImporter = true
            sourceStatus = "Pumili o i-download muna ang skin ZIP bago mag-scan."
            withAnimation { slideOffset = 0 }
            return
        }
        preflightScanPassed = false
        isScanningArchive = true
        preflightMessage = "Scanning ZIP metadata and checking explicit ID fields…"
        engineLogs = ["00.0s [SCAN] Opened \(archive.lastPathComponent)"]
        showPreflight = true
        PythonConverter.shared.scanAetherFXArchive(in: archive) { result in
            isScanningArchive = false
            switch result {
            case .success(let scan):
                preflightScanPassed = true
                let hasUnmatchedModelBundleNames = scan.containerSummaries.contains {
                    $0.contains("no exact model bundle filename match:")
                }
                preflightMessage = hasUnmatchedModelBundleNames
                    ? "MLBB structure is readable, but one or more HeroModelSplit references have no exact filename match. UnityFS contents are not parsed, so this does not prove the model is absent or an existing Document edit is missing."
                    : "ZIP and MLBB container inspection passed. Binary skin transformation is still locked."
                engineLogs.append("[SCAN] Metadata files: \(scan.metadataFilesScanned) • Unity bundles: \(scan.unityBundlesFound)")
                engineLogs.append("[SCAN] MLBB game-data containers structurally inspected: \(scan.mlbbContainersInspected)")
                engineLogs.append("[SCAN] Game Hero ID: \(scan.heroID ?? "not found") • Game Skin ID: \(scan.skinID ?? "not found")")
                engineLogs.append("[SCAN] AetherFX defSid: \(scan.defSID ?? "not found") • replaceSid: \(scan.replaceSID ?? "not found")")
                if hasUnmatchedModelBundleNames {
                    engineLogs.append("[SCAN] NOTE — filename-only comparison; UnityFS contents and existing Document edits were not inspected.")
                }
                for summary in scan.containerSummaries {
                    engineLogs.append("[TABLES] \(summary)")
                }
                engineLogs.append("[PATCH] BLOCKED — O1Il parameter mapping and BattleConfig/Trigger payload writers are not fixture-verified.")
                engineLogs.append("[TABLES] PARTIAL — standalone HeroModelSplit container writer is verified; AetherFX apply remains blocked until IDs, HeroCostume, and remaining table stages are validated.")
                engineLogs.append("[DEPLOY] BLOCKED — no complete transformed payload to deploy.")
            case .failure(let error):
                preflightScanPassed = false
                preflightMessage = "ZIP scan failed. No assets were modified."
                engineLogs.append("[SCAN] ERROR — \(error.localizedDescription)")
                engineLogs.append("[PATCH] BLOCKED — scan did not pass.")
                engineLogs.append("[TABLES] BLOCKED — scan did not pass.")
                engineLogs.append("[DEPLOY] BLOCKED — scan did not pass.")
            }
        }
    }

    private var bundledAetherFXCatalogSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("AETHERFX SKIN METADATA")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text("\(entries.count) bundled records • \(filteredEntries.count) matches • \(catalogName)")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(entries.isEmpty ? .gray : accent)
            }

            TextField("Search AetherFX hero, skin, tier or tag", text: $searchText)
                .font(.system(size: 10))
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            if entries.isEmpty {
                Text(aetherFXCatalogStatus)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if filteredEntries.isEmpty {
                Text("Walang AetherFX skin metadata na tumutugma sa search.")
                    .font(.system(size: 8))
                    .foregroundColor(.gray)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(Array(filteredEntries.prefix(60))) { entry in
                            let names = displayNames(for: entry, namespace: "aetherfx")
                            Button {
                                selectedEntryID = entry.id
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(names.hero)
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundColor(.gray)
                                        .lineLimit(1)
                                    Text(names.skin)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                    Text("ID \(entry.catalogSkinID)")
                                        .font(.system(size: 7, weight: .semibold, design: .monospaced))
                                        .foregroundColor(accent)
                                }
                                .frame(width: 124, alignment: .leading)
                                .padding(9)
                                .background(selectedEntryID == entry.id ? accent.opacity(0.24) : Color.black.opacity(0.3))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(
                                    selectedEntryID == entry.id ? accent.opacity(0.7) : Color.white.opacity(0.06),
                                    lineWidth: 1
                                ))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let selectedEntry {
                    selectedSkinCard(selectedEntry, namespace: "aetherfx")
                }
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.24))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.28), lineWidth: 1))
    }

    private var aetherFX44UpdatesPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Label("AETHERFX 4.4 UPDATED SKINS", systemImage: "sparkles")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(.white)
                Text("Hiwalay na listahan para sa AetherFX 4.4. Hindi kasama rito ang community catalog mula sa ibang repository.")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                auditMetric("4.4 SKINS", String(aetherFX44Entries.count))
                auditMetric("DOWNLOAD LINKS", String(aetherFX44Entries.filter { validHTTPSURL($0.downloadURL) != nil }.count))
                auditMetric("CHANNEL ZIPs", String(aetherFXFeedEntries.count))
            }

            Text(aetherFX44CatalogStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(aetherFX44Entries.isEmpty ? .orange : .gray)
                .fixedSize(horizontal: false, vertical: true)

            Text(sourceStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                showCatalogImporter = true
            } label: {
                Label("IMPORT AETHERFX 4.4 JSON / SKIN ZIP", systemImage: "square.and.arrow.down")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(11)
                    .background(accent.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)

            Text("JSON para sa 4.4 skin catalog at metadata; ZIP para sa mismong AetherFX skin package. Ang direct link ay ida-download muna, ite-test bilang tunay na ZIP at CRC-check lahat ng entries bago i-save at i-share sa Files. Hindi huhulaan ang download URL mula sa artwork.")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)

            if aetherFX44Entries.isEmpty {
                Text("Wala pang official 4.4 catalog metadata. Maaari kang mag-import ng authorized JSON export para sa listahan, o original AetherFX skin ZIP para sa package scan. Hindi ito papalitan ng generic catalog.")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.82))
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            } else {
                TextField("Search AetherFX 4.4 hero or skin", text: $aetherFX44SearchText)
                    .font(.system(size: 10))
                    .foregroundColor(.white)
                    .padding(10)
                    .background(Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                if filteredAetherFX44Entries.isEmpty {
                    Text("Walang 4.4 skin na tumutugma sa search.")
                        .font(.system(size: 8))
                        .foregroundColor(.gray)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(filteredAetherFX44Entries.prefix(80))) { entry in
                                let names = displayNames(for: entry, namespace: "aetherfx44")
                                Button {
                                    selectedAetherFX44EntryID = entry.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        if let imageURL = validHTTPSURL(entry.landscapeURL.isEmpty ? entry.portraitURL : entry.landscapeURL) {
                                            AsyncImage(url: imageURL) { phase in
                                                if let image = phase.image {
                                                    image.resizable().scaledToFill()
                                                } else {
                                                    Color.black.opacity(0.25)
                                                }
                                            }
                                            .frame(width: 132, height: 76)
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                        } else {
                                            Image(systemName: "person.crop.square")
                                                .font(.system(size: 24))
                                                .foregroundColor(.gray)
                                                .frame(width: 132, height: 76)
                                                .background(Color.black.opacity(0.25))
                                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                        }
                                        Text(names.hero.uppercased())
                                            .font(.system(size: 7, weight: .black))
                                            .foregroundColor(.gray)
                                            .lineLimit(1)
                                        Text(names.skin)
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(.white)
                                            .lineLimit(2)
                                        Text("ID \(entry.catalogSkinID)")
                                            .font(.system(size: 7, weight: .semibold, design: .monospaced))
                                            .foregroundColor(accent)
                                        Text(validHTTPSURL(entry.downloadURL) == nil ? "METADATA ONLY" : "DOWNLOAD LINK")
                                            .font(.system(size: 6, weight: .black))
                                            .foregroundColor(validHTTPSURL(entry.downloadURL) == nil ? .orange : .green)
                                    }
                                    .padding(8)
                                    .frame(width: 150, alignment: .leading)
                                    .background(selectedAetherFX44EntryID == entry.id ? accent.opacity(0.22) : Color.black.opacity(0.28))
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(
                                        selectedAetherFX44EntryID == entry.id ? accent.opacity(0.65) : Color.white.opacity(0.07),
                                        lineWidth: 1
                                    ))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if let selectedAetherFX44Entry {
                        selectedSkinCard(selectedAetherFX44Entry, namespace: "aetherfx44")
                    }
                }
            }

            aetherFXPublicCatalogSection
        }
        .padding(12)
        .background(Color.black.opacity(0.24))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.3), lineWidth: 1))
    }

    private var aetherFXPublicCatalogSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(currentPage == "4.4" ? "AETHERFX CHANNEL ZIP FALLBACK" : "AETHERFX PUBLIC ZIP CATALOG")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text("\(aetherFXFeedEntries.count) direct channel ZIPs  •  \(aetherFXExcludedZIPCount) excluded")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                if isLoadingAetherFXFeed {
                    ProgressView().tint(accent)
                }
            }

            Text(aetherFXFeedStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(aetherFXFeedEntries.isEmpty ? .orange : .gray)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button {
                    loadAetherFXPublicCatalog(force: true)
                } label: {
                    Label(isLoadingAetherFXFeed ? "SYNCING…" : "SYNC AETHERFX", systemImage: "arrow.clockwise")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .background(accent.opacity(0.26))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(isLoadingAetherFXFeed)

                Link(destination: REINAetherFXPublicCatalog.channelURL) {
                    Label("OPEN SOURCE", systemImage: "paperplane")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
            }

            if aetherFXFeedEntries.isEmpty && !isLoadingAetherFXFeed {
                Text("Walang verified cosmetic ZIP attachment sa public AetherFX feed ngayon. Ang gameplay-cheat ZIPs ay awtomatikong ibinubukod. Maaari kang mag-import ng original AetherFX cosmetic ZIP para masubukan ang REIN scan at Android-to-iOS conversion.")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if currentPage == "4.4" {
                Text("Fallback lamang ito mula sa public AetherFX channel; hindi awtomatikong ipinapakahulugang Cloud Vault 4.4 entry ang bawat attachment.")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(aetherFXFeedEntries) { item in
                HStack(spacing: 8) {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 34, height: 34)
                        .background(accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.fileName)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                        Text("AetherFX Telegram attachment • ZIP only")
                            .font(.system(size: 7))
                            .foregroundColor(.gray)
                    }
                    Spacer(minLength: 4)
                    Button {
                        downloadAetherFXZIP(item)
                    } label: {
                        if downloadingAetherFXID == item.id {
                            ProgressView().tint(.white)
                                .frame(width: 72, height: 30)
                        } else {
                            Text("DOWNLOAD")
                                .font(.system(size: 7, weight: .black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 9)
                                .background(accent.opacity(0.28))
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(downloadingAetherFXID != nil)
                }
                .padding(.vertical, 5)
            }

            Button {
                showCatalogImporter = true
            } label: {
                Label("IMPORT AETHERFX ZIP FOR TESTING", systemImage: "square.and.arrow.down")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(10)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color.black.opacity(0.24))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.28), lineWidth: 1))
    }

    private var sourceCatalogSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            REINMLBBPublicDataDownloaderView()
            bundledAetherFXCatalogSection
            aetherFXPublicCatalogSection

            REINRyuzaOfficialCatalogView { archiveURL, title in
                activeArchiveURL = archiveURL
                sourceStatus = "Downloaded \(archiveURL.lastPathComponent). Starting REIN ZIP preflight for \(title)…"
                // Let the in-app Sfile sheet finish dismissing before presenting
                // the existing REIN preflight sheet.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    startPreflight()
                }
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("COMMUNITY ZIP SOURCES")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.white)
                    Text("\(sourceHeroes.count) heroes  •  \(sourceSkinCount) skins  •  \(sourceZIPCount) ZIP links")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
                Spacer()
                if isLoadingSources {
                    ProgressView().tint(accent)
                }
            }

            TextField("Search hero or skin source", text: $sourceSearchText)
                .font(.system(size: 11))
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            Text(sourceStatus)
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)

            if filteredSourceHeroes.isEmpty && !isLoadingSources {
                Text("No matching source entries.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .padding(.vertical, 10)
            } else {
                ForEach(filteredSourceHeroes) { hero in
                    DisclosureGroup {
                        ForEach(hero.skins) { skin in
                            sourceSkinRow(skin, hero: hero)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(hero.name)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text("\(hero.skins.count) SKINS")
                                .font(.system(size: 8, weight: .black, design: .monospaced))
                                .foregroundColor(.gray)
                        }
                        .padding(10)
                        .background(Color.black.opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .tint(accent)
                }
            }
        }
        .padding(12)
        .background(panel.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func sourceSkinRow(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero
    ) -> some View {
        HStack(spacing: 8) {
            if let imageURL = skin.imageURL {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.black.opacity(0.25)
                    }
                }
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(skin.name)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text("\(skin.type)  •  \(skin.catalogKey ?? "source key unavailable")")
                    .font(.system(size: 7, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                if let gameID = skin.sourceSkinID {
                    Text("Numeric source ID: \(gameID) — not independently verified")
                        .font(.system(size: 7))
                        .foregroundColor(.orange)
                } else {
                    Text("Game Skin ID: scan ZIP to detect")
                        .font(.system(size: 7))
                        .foregroundColor(.gray)
                }
            }
            Spacer(minLength: 3)
            if let url = skin.downloadURL {
                Button {
                    downloadCommunitySkin(skin, hero: hero, source: url)
                } label: {
                    if downloadingSourceKey == "\(hero.slug)|\(skin.catalogKey ?? skin.name)" {
                        ProgressView().tint(.white)
                            .frame(width: 58, height: 30)
                    } else {
                        Text("DOWNLOAD")
                            .font(.system(size: 7, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 9)
                            .background(accent.opacity(0.28))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
                .buttonStyle(.plain)
                .disabled(downloadingSourceKey != nil)
            } else {
                Text("NO ZIP")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(.gray)
            }
        }
        .padding(.vertical, 6)
    }

    private func loadAetherFXPublicCatalog(force: Bool = false) {
        guard !isLoadingAetherFXFeed, force || !didLoadAetherFXFeed else { return }
        isLoadingAetherFXFeed = true
        aetherFXFeedStatus = "Scanning AetherFX public Telegram ZIP attachments…"
        Task {
            do {
                let snapshot = try await REINAetherFXPublicCatalog.fetchAllPublicZIPs()
                aetherFXFeedEntries = snapshot.entries
                aetherFXExcludedZIPCount = snapshot.excludedZIPCount
                aetherFXScannedPages = snapshot.scannedPages
                didLoadAetherFXFeed = true
                let pageLimitNote = snapshot.reachedPageLimit ? " Reached the 30-page scan safety limit; sync again to continue checking later." : ""
                if snapshot.entries.isEmpty {
                    aetherFXFeedStatus = "Scanned \(snapshot.scannedPosts) public posts across \(snapshot.scannedPages) pages. \(snapshot.excludedZIPCount) gameplay-cheat ZIP(s) excluded. No verified cosmetic ZIP attachment is currently available in this public feed.\(pageLimitNote)"
                } else {
                    aetherFXFeedStatus = "Found \(snapshot.entries.count) downloadable cosmetic ZIP(s) in \(snapshot.scannedPosts) public posts across \(snapshot.scannedPages) pages. \(snapshot.excludedZIPCount) gameplay-cheat ZIP(s) excluded.\(pageLimitNote)"
                }
            } catch {
                didLoadAetherFXFeed = true
                aetherFXFeedStatus = "AetherFX feed sync failed: \(error.localizedDescription). You can retry SYNC AETHERFX or import an original ZIP."
            }
            isLoadingAetherFXFeed = false
        }
    }

    private func downloadAetherFXZIP(_ item: REINAetherFXPublicZIP) {
        guard downloadingAetherFXID == nil else { return }
        downloadingAetherFXID = item.id
        aetherFXFeedStatus = "Downloading \(item.fileName)…"
        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: item.downloadURL)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                    throw NSError(
                        domain: "REINAetherFXDownload",
                        code: status,
                        userInfo: [NSLocalizedDescriptionKey: "AetherFX source returned HTTP \(status)."]
                    )
                }
                let finalURL = http.url ?? item.downloadURL
                guard finalURL.scheme?.lowercased() == "https" else {
                    throw NSError(
                        domain: "REINAetherFXDownload",
                        code: 22,
                        userInfo: [NSLocalizedDescriptionKey: "The AetherFX attachment redirected away from HTTPS."]
                    )
                }
                let bytes = (try FileManager.default.attributesOfItem(atPath: temporaryURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard bytes > 0, bytes <= 1_073_741_824 else {
                    throw NSError(
                        domain: "REINAetherFXDownload",
                        code: 20,
                        userInfo: [NSLocalizedDescriptionKey: "ZIP download is empty or exceeds the 1 GB safety limit."]
                    )
                }
                let archiveSummary = try REINSkinZIPPreflight.inspect(at: temporaryURL)

                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("AetherFXDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let safeName = item.fileName.replacingOccurrences(
                    of: #"[^A-Za-z0-9._-]"#,
                    with: "_",
                    options: .regularExpression
                )
                let finalName = safeName.lowercased().hasSuffix(".zip") ? safeName : "\(safeName).zip"
                let destination = root.appendingPathComponent(finalName)
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                activeArchiveURL = destination
                downloadingAetherFXID = nil
                aetherFXFeedStatus = "Downloaded \(destination.lastPathComponent) — \(archiveSummary.fileCount) files CRC-checked. Opening REIN ZIP preflight…"
                startPreflight()
            } catch {
                downloadingAetherFXID = nil
                aetherFXFeedStatus = "Download failed: \(error.localizedDescription)"
            }
        }
    }

    private func aetherFXCatalogStorageURL() -> URL? {
        guard let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else { return nil }
        return support
            .appendingPathComponent("REIN", isDirectory: true)
            .appendingPathComponent("AetherFX", isDirectory: true)
            .appendingPathComponent("aetherfx_catalog.json")
    }

    private func aetherFX44CatalogStorageURL() -> URL? {
        guard let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else { return nil }
        return support
            .appendingPathComponent("REIN", isDirectory: true)
            .appendingPathComponent("AetherFX", isDirectory: true)
            .appendingPathComponent("aetherfx44_catalog.json")
    }

    private func persistAetherFX44Catalog(_ payload: Data) throws {
        let parsed = try AetherFXCatalogEntry.parse(payload)
        guard !parsed.isEmpty, isAetherFX44MetadataExport(payload, fileName: "mlbb_hero_wiki_assets.json") else {
            throw NSError(
                domain: "REINAetherFX44Catalog",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "The file is not a recognized AetherFX 4.4 wiki metadata export."]
            )
        }
        guard let destination = aetherFX44CatalogStorageURL() else {
            throw NSError(
                domain: "REINAetherFX44Catalog",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Could not resolve the AetherFX 4.4 catalog storage folder."]
            )
        }
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try payload.write(to: destination, options: .atomic)
    }

    private func isAetherFX44MetadataExport(_ payload: Data, fileName: String) -> Bool {
        guard let root = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let heroes = root["heroes"] as? [[String: Any]],
              !heroes.isEmpty else { return false }

        let source = (root["source"] as? String ?? "").lowercased()
        let format = (root["metadata_format"] as? String ?? "").lowercased()
        let officialName = fileName.caseInsensitiveCompare("mlbb_hero_wiki_assets.json") == .orderedSame
        let identifies44 = officialName
            || format == "mlbb_hero_wiki_assets.json"
            || source.contains("aetherfx 4.4 cloud vault")

        let has44SkinMetadata = heroes.contains { hero in
            let skins = hero["skins"] as? [[String: Any]] ?? []
            return skins.contains { skin in
                let hasSkinID = skin["skin_id"] != nil || skin["id"] != nil
                let versionFields = [
                    "wiki_skin_id", "skin_tag", "skin_tag_url", "landscape_url",
                    "portrait_url", "skin_icon_url", "icon_url", "hero_icon_url"
                ]
                return hasSkinID && versionFields.contains { skin[$0] != nil }
            }
        }
        return identifies44 && has44SkinMetadata
    }

    private func persistAetherFXCatalog(_ payload: Data) throws {
        let parsed = try AetherFXCatalogEntry.parse(payload)
        guard !parsed.isEmpty else {
            throw NSError(
                domain: "REINAetherFXCatalog",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "The imported AetherFX catalog contains no skin records."]
            )
        }
        guard let destination = aetherFXCatalogStorageURL() else {
            throw NSError(
                domain: "REINAetherFXCatalog",
                code: 5,
                userInfo: [NSLocalizedDescriptionKey: "Could not resolve the app's catalog storage folder."]
            )
        }
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try payload.write(to: destination, options: .atomic)
    }

    private func loadAetherFX44Catalog() {
        guard aetherFX44Entries.isEmpty else { return }
        guard let savedURL = aetherFX44CatalogStorageURL(),
              FileManager.default.fileExists(atPath: savedURL.path) else {
            aetherFX44CatalogStatus = "No AetherFX 4.4 metadata is stored. Import the official mlbb_hero_wiki_assets.json export, or import an original AetherFX skin ZIP for package preflight and ID scan."
            return
        }
        do {
            let payload = try Data(contentsOf: savedURL)
            guard isAetherFX44MetadataExport(payload, fileName: "mlbb_hero_wiki_assets.json") else {
                throw NSError(
                    domain: "REINAetherFX44Catalog",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "The saved file no longer matches the AetherFX 4.4 metadata format."]
                )
            }
            let loaded = try AetherFXCatalogEntry.parse(payload)
            aetherFX44Entries = loaded
            selectedAetherFX44EntryID = loaded.first?.id
            let downloadable = loaded.filter { validHTTPSURL($0.downloadURL) != nil }.count
            aetherFX44CatalogStatus = "Loaded \(loaded.count) AetherFX 4.4 skin records. \(downloadable) have explicit HTTPS ZIP sources; \(loaded.count - downloadable) are metadata-only."
        } catch {
            aetherFX44CatalogStatus = "Could not load saved AetherFX 4.4 metadata: \(error.localizedDescription)"
        }
    }

    private func loadBundledAetherFXCatalog() {
        guard entries.isEmpty else { return }
        let savedURL = aetherFXCatalogStorageURL()
        let bundledURL = Bundle.main.url(
            forResource: "aetherfx_catalog",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(forResource: "aetherfx_catalog", withExtension: "json")
        let candidates = [savedURL, bundledURL].compactMap { $0 }
            .filter { FileManager.default.fileExists(atPath: $0.path) }

        guard !candidates.isEmpty else {
            aetherFXCatalogStatus = "No bundled AetherFX JSON catalog is available. For 4.4, import the exported mlbb_hero_wiki_assets.json; the .apks package does not contain the runtime Cloud Vault JSON."
            return
        }

        var lastError: Error?
        for catalogURL in candidates {
            do {
                let payload = try Data(contentsOf: catalogURL)
                let loaded = try AetherFXCatalogEntry.parse(payload)
                guard !loaded.isEmpty else {
                    throw NSError(
                        domain: "REINAetherFXCatalog",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "The AetherFX catalog contains no skin records."]
                    )
                }
                entries = loaded
                let isSaved = savedURL.map {
                    $0.standardizedFileURL == catalogURL.standardizedFileURL
                } ?? false
                catalogName = isSaved ? "Saved AetherFX catalog" : "AetherFX bundled catalog"
                selectedEntryID = loaded.first?.id
                searchText = ""
                aetherFXCatalogStatus = "Loaded \(loaded.count) records from \(catalogName). Imported metadata is kept on this device between launches."
                return
            } catch {
                lastError = error
            }
        }
        aetherFXCatalogStatus = "Could not load the saved or bundled AetherFX catalog: \(lastError?.localizedDescription ?? "unknown error")"
    }

    private func downloadCatalogSkin(_ entry: AetherFXCatalogEntry) {
        guard downloadingCatalogEntryID == nil,
              downloadingAetherFXID == nil,
              let source = validHTTPSURL(entry.downloadURL) else {
            sourceStatus = "Walang direktang HTTPS download link para sa AetherFX skin na ito."
            return
        }

        downloadingCatalogEntryID = entry.id
        sourceStatus = "Downloading AetherFX skin: \(entry.heroName) / \(entry.skinName)…"

        Task {
            do {
                var request = URLRequest(url: source)
                request.httpMethod = "GET"
                request.timeoutInterval = 90
                request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")

                let (temporaryURL, response) = try await URLSession.shared.download(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw NSError(
                        domain: "REINAetherFXCatalogDownload",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Hindi HTTP response ang ibinalik ng AetherFX download source."]
                    )
                }
                guard (200...299).contains(http.statusCode) else {
                    let host = http.url?.host ?? source.host ?? "unknown host"
                    throw NSError(
                        domain: "REINAetherFXCatalogDownload",
                        code: http.statusCode,
                        userInfo: [NSLocalizedDescriptionKey: "AetherFX download source returned HTTP \(http.statusCode) from \(host)."]
                    )
                }
                let finalURL = http.url ?? source
                guard finalURL.scheme?.lowercased() == "https",
                      finalURL.user == nil,
                      finalURL.password == nil else {
                    throw NSError(
                        domain: "REINAetherFXCatalogDownload",
                        code: 2,
                        userInfo: [NSLocalizedDescriptionKey: "The AetherFX download redirected to an unsafe URL."]
                    )
                }

                let byteCount = (try FileManager.default.attributesOfItem(atPath: temporaryURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard byteCount > 0, byteCount <= 1_073_741_824 else {
                    throw NSError(
                        domain: "REINAetherFXCatalogDownload",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "The downloaded file is empty or exceeds the 1 GB safety limit."]
                    )
                }

                // A 2xx response is not enough: reject HTML/error pages and
                // corrupt archives by opening the ZIP and streaming every entry
                // through ZIPFoundation's CRC validation before saving it.
                let archiveSummary = try REINSkinZIPPreflight.inspect(at: temporaryURL)

                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("AetherFXDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

                func safeComponent(_ value: String) -> String {
                    value.replacingOccurrences(
                        of: #"[^A-Za-z0-9._-]"#,
                        with: "_",
                        options: .regularExpression
                    )
                }
                let hero = safeComponent(entry.heroSlug.isEmpty ? entry.heroName : entry.heroSlug)
                let skin = safeComponent(entry.catalogSkinID == "—" ? entry.skinName : entry.catalogSkinID)
                let destination = root.appendingPathComponent("\(hero)_\(skin)_\(UUID().uuidString.prefix(8)).zip")
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                activeArchiveURL = destination
                downloadedArchiveShareURL = destination
                downloadingCatalogEntryID = nil
                sourceStatus = "Na-download at na-CRC-check ang \(destination.lastPathComponent) (\(archiveSummary.fileCount) files). Piliin ang Save to Files sa share sheet; sinisimulan din ang REIN ID scan."
                scanArchive(destination, contextTitle: "\(entry.heroName) - \(entry.skinName)")
                showDownloadedArchiveShare = true
            } catch {
                downloadingCatalogEntryID = nil
                sourceStatus = "AetherFX ZIP download failed: \(error.localizedDescription)"
            }
        }
    }

    private func loadSourceCatalog() {
        guard !isLoadingSources, sourceHeroes.isEmpty else { return }
        isLoadingSources = true
        sourceStatus = "Reading bundled community catalogue…"
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()
                sourceHeroes = loaded
                sourceStatus = "Bundled source snapshot loaded. IDs are verified only after explicit metadata is scanned."
            } catch {
                sourceStatus = "Could not load bundled ZIP catalogue: \(error.localizedDescription)"
            }
            isLoadingSources = false
        }
    }

    private func downloadCommunitySkin(
        _ skin: REINJuanchoHeroCatalog.Skin,
        hero: REINJuanchoHeroCatalog.Hero,
        source: URL
    ) {
        let key = "\(hero.slug)|\(skin.catalogKey ?? skin.name)"
        guard downloadingSourceKey == nil else { return }
        downloadingSourceKey = key
        sourceStatus = "Downloading \(hero.name) / \(skin.name)…"
        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: source)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                    throw NSError(domain: "REINAetherFXSource", code: status,
                                  userInfo: [NSLocalizedDescriptionKey: "Source returned HTTP \(status)."])
                }
                let finalURL = http.url ?? source
                guard finalURL.scheme?.lowercased() == "https" else {
                    throw NSError(domain: "REINAetherFXSource", code: 22,
                                  userInfo: [NSLocalizedDescriptionKey: "The community skin source redirected away from HTTPS."])
                }
                let downloadedBytes = (try FileManager.default.attributesOfItem(atPath: temporaryURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard downloadedBytes > 0, downloadedBytes <= 1_073_741_824 else {
                    throw NSError(domain: "REINAetherFXSource", code: 20,
                                  userInfo: [NSLocalizedDescriptionKey: "ZIP download is empty or exceeds the 1 GB safety limit."])
                }
                let archiveSummary = try REINSkinZIPPreflight.inspect(at: temporaryURL)
                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("AetherFXDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let safeHero = hero.slug.replacingOccurrences(of: #"[^A-Za-z0-9_-]"#, with: "_", options: .regularExpression)
                let safeSkin = (skin.catalogKey ?? skin.name).replacingOccurrences(of: #"[^A-Za-z0-9_-]"#, with: "_", options: .regularExpression)
                let destination = root.appendingPathComponent("\(safeHero)_\(safeSkin).zip")
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: destination)
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                localArchiveByKey[key] = destination
                activeArchiveURL = destination
                selectedHeroSlug = hero.slug
                selectedSkinKey = skin.catalogKey
                currentPage = "Detail"
                downloadingSourceKey = nil
                sourceStatus = "Downloaded \(destination.lastPathComponent) — \(archiveSummary.fileCount) files CRC-checked. Scanning explicit AetherFX and game ID metadata…"
                scanArchive(destination, contextTitle: "\(hero.name) - \(skin.name)")
            } catch {
                downloadingSourceKey = nil
                sourceStatus = "Download failed: \(error.localizedDescription)"
            }
        }
    }

    private func scanArchive(_ archive: URL, contextTitle: String) {
        isScanningArchive = true
        idScanSummary = "Scanning \(archive.lastPathComponent) for explicit game Hero ID / Skin ID metadata…"
        idScanIsVerified = false
        PythonConverter.shared.scanAetherFXArchive(in: archive) { result in
            isScanningArchive = false
            switch result {
            case .success(let detection):
                let hero = detection.heroID ?? "not found"
                let gameSkin = detection.skinID ?? "not found"
                let defSID = detection.defSID ?? "not found"
                let replaceSID = detection.replaceSID ?? "not found"
                idScanIsVerified = detection.heroID != nil || detection.skinID != nil
                let containerInfo = detection.containerSummaries.joined(separator: " | ")
                let hasUnmatchedModelBundleNames = detection.containerSummaries.contains {
                    $0.contains("no exact model bundle filename match:")
                }
                idScanSummary = "Game IDs — Hero: \(hero), Skin: \(gameSkin). AetherFX mapping — defSid: \(defSID), replaceSid: \(replaceSID). Source: \(detection.detectionSource). Scanned \(detection.metadataFilesScanned) metadata files, \(detection.unityBundlesFound) Unity bundles, and structurally inspected \(detection.mlbbContainersInspected) MLBB containers. \(containerInfo) UnityFS asset payloads were not parsed. Context: \(contextTitle)."
                sourceStatus = hasUnmatchedModelBundleNames
                    ? "Preflight found no exact filename match for one or more HeroModelSplit references. UnityFS contents were not parsed, so the referenced assets may exist under another internal name; no transformation was applied."
                    : "ZIP preflight finished for \(archive.lastPathComponent). Binary rewrite is still separately gated."
            case .failure(let error):
                idScanIsVerified = false
                idScanSummary = "No unambiguous IDs detected: \(error.localizedDescription)"
                sourceStatus = "ZIP is imported, but IDs need verified metadata or manual review."
            }
        }
    }

    private func localArchiveCopy(_ source: URL) throws -> URL {
        let size = (try FileManager.default.attributesOfItem(atPath: source.path)[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0, size <= 1_073_741_824 else {
            throw NSError(domain: "REINAetherFXImport", code: 22,
                          userInfo: [NSLocalizedDescriptionKey: "ZIP must be non-empty and no larger than 1 GB."])
        }
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AetherFXImports", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let safeName = source.lastPathComponent.replacingOccurrences(
            of: #"[^A-Za-z0-9._-]"#, with: "_", options: .regularExpression
        )
        let destination = root.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(safeName)")
        try FileManager.default.copyItem(at: source, to: destination)
        return destination
    }

    private func validHTTPSURL(_ raw: String) -> URL? {
        guard let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              components.host?.isEmpty == false else { return nil }
        return components.url
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("AETHERFX SKIN SYSTEM", systemImage: "sparkles")
                .font(.system(size: 14, weight: .black))
                .foregroundColor(.white)
            Text("Dedicated catalog and integration workspace")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
        }
    }

    private func selectedSkinCard(_ entry: AetherFXCatalogEntry, namespace: String) -> some View {
        let names = displayNames(for: entry, namespace: namespace)
        VStack(alignment: .leading, spacing: 9) {
            Text("SELECTED SKIN DETAILS")
                .font(.system(size: 9, weight: .black))
                .foregroundColor(accent)
            Button {
                editNames(for: entry, namespace: namespace)
            } label: {
                Label("EDIT HERO & SKIN DISPLAY NAMES", systemImage: "pencil")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(accent.opacity(0.22))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            if let imageURL = validHTTPSURL(entry.landscapeURL.isEmpty ? entry.portraitURL : entry.landscapeURL) {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        ZStack {
                            Color.black.opacity(0.25)
                            Image(systemName: "person.crop.square").foregroundColor(.gray)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 138)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            detailRow("Hero", names.hero)
            detailRow("Hero ID", entry.heroID)
            detailRow("Skin", names.skin)
            detailRow("AetherFX catalog ID", entry.catalogSkinID)
            detailRow("Short ID", entry.shortID)
            detailRow("Tier / Tag", [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / ").isEmpty ? "—" : [entry.tier, entry.tag, entry.skinTag, entry.replaceTag].filter { $0 != "—" }.joined(separator: " / "))
            detailRow("AetherFX defSid", entry.defSID)
            detailRow("AetherFX replaceSid", entry.replaceSID)
            detailRow("Effective target", entry.effectiveTargetSID)
            detailRow("Model stem", entry.modelStem)
            detailRow("Portrait stem", entry.portraitStem)
            detailRow("Skin tag artwork", entry.skinTagURL)
            detailRow("Custom scale", entry.customScale)
            if validHTTPSURL(entry.downloadURL) != nil {
                Button {
                    downloadCatalogSkin(entry)
                } label: {
                    Label(
                        downloadingCatalogEntryID == entry.id ? "DOWNLOADING…" : "DOWNLOAD SKIN ZIP",
                        systemImage: "arrow.down.circle.fill"
                    )
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(11)
                    .background(accent.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .disabled(downloadingCatalogEntryID != nil || downloadingAetherFXID != nil)
            }
            if validHTTPSURL(entry.downloadURL) == nil {
                Text("This AetherFX metadata record has no direct HTTPS ZIP source. Artwork and tier data remain usable; REIN will not guess a download link.")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            detailRow("Second form", entry.secondFormEnabled ? "Enabled" : "Disabled")
            detailRow("Radiant Kit", entry.radiantKitEnabled ? "Enabled" : "Disabled")
            detailRow("Dynamic portrait", entry.dynamicPortraitEnabled ? "Enabled" : "Disabled")
            Text(entry.hasBinaryIDs
                 ? "Both AetherFX binary IDs are present, but the binary engine still requires game-version fixture verification."
                 : "Missing defSid or replacement SID. This entry is metadata-only and cannot be used to infer a replacement mapping.")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.27))
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.gray)
            Spacer(minLength: 6)
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private func importCatalog(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription
        case .success(let urls):
            guard let selectedURL = urls.first else { return }
            let access = selectedURL.startAccessingSecurityScopedResource()
            defer {
                if access { selectedURL.stopAccessingSecurityScopedResource() }
            }
            do {
                if selectedURL.pathExtension.lowercased() == "zip" {
                    let localURL = try localArchiveCopy(selectedURL)
                    activeArchiveURL = localURL

                    if currentPage == "4.4" {
                        let archiveSummary = try REINSkinZIPPreflight.inspect(at: localURL)
                        guard let archive = Archive(url: localURL, accessMode: .read) else {
                            throw NSError(
                                domain: "REINAetherFX44Import",
                                code: 10,
                                userInfo: [NSLocalizedDescriptionKey: "Hindi mabuksan ang AetherFX 4.4 ZIP archive."]
                            )
                        }

                        let jsonEntries = archive.filter {
                            $0.type == .file && $0.path.lowercased().hasSuffix(".json")
                        }
                        var metadataExports: [(path: String, entries: [AetherFXCatalogEntry], payload: Data)] = []
                        for item in jsonEntries.prefix(100) {
                            if item.uncompressedSize > 8 * 1024 * 1024 { continue }
                            let components = item.path.split(separator: "/", omittingEmptySubsequences: false)
                            guard !components.contains(".."), !item.path.hasPrefix("/") else { continue }

                            var payload = Data()
                            try archive.extract(item) { chunk in payload.append(chunk) }
                            let fileName = URL(fileURLWithPath: item.path).lastPathComponent
                            guard isAetherFX44MetadataExport(payload, fileName: fileName) else { continue }
                            let parsed = try AetherFXCatalogEntry.parse(payload)
                            metadataExports.append((item.path, parsed, payload))
                        }

                        if metadataExports.count > 1 {
                            let officialNameMatches = metadataExports.filter {
                                URL(fileURLWithPath: $0.path).lastPathComponent
                                    .caseInsensitiveCompare("mlbb_hero_wiki_assets.json") == .orderedSame
                            }
                            guard officialNameMatches.count == 1 else {
                                throw NSError(
                                    domain: "REINAetherFX44Import",
                                    code: 14,
                                    userInfo: [NSLocalizedDescriptionKey: "Maraming AetherFX 4.4 metadata JSON ang nasa ZIP at walang iisang official filename. Hindi ligtas pumili nang hulaan."]
                                )
                            }
                            metadataExports = officialNameMatches
                        }

                        if let metadata = metadataExports.first {
                            try persistAetherFX44Catalog(metadata.payload)
                            aetherFX44Entries = metadata.entries
                            selectedAetherFX44EntryID = metadata.entries.first?.id
                            aetherFX44SearchText = ""
                            let directZIPCount = metadata.entries.filter {
                                validHTTPSURL($0.downloadURL) != nil
                            }.count
                            aetherFX44CatalogStatus = "Imported official AetherFX 4.4 metadata from ZIP: \(metadata.entries.count) skin records. Explicit HTTPS ZIP sources: \(directZIPCount); metadata-only: \(metadata.entries.count - directZIPCount)."
                        } else {
                            aetherFX44CatalogStatus = "AetherFX 4.4 skin ZIP imported: \(archiveSummary.fileCount) files passed ZIP integrity checks. No official 4.4 catalog JSON was found inside; the package is ready for REIN ID scanning."
                        }

                        sourceStatus = "AetherFX 4.4 ZIP imported and CRC-checked. Scanning explicit Hero ID / Skin ID metadata…"
                        idScanSummary = nil
                        scanArchive(localURL, contextTitle: selectedURL.deletingPathExtension().lastPathComponent)
                        return
                    }

                    var imported: [AetherFXCatalogEntry] = []
                    if let archive = Archive(url: localURL, accessMode: .read) {
                        let jsonEntries = archive.filter {
                            $0.type == .file && $0.path.lowercased().hasSuffix(".json")
                        }
                        if jsonEntries.count <= 100 {
                            var valid: [(path: String, entries: [AetherFXCatalogEntry], payload: Data)] = []
                            for item in jsonEntries {
                                if item.uncompressedSize > 8 * 1024 * 1024 { continue }
                                let components = item.path.split(separator: "/", omittingEmptySubsequences: false)
                                guard !components.contains(".."), !item.path.hasPrefix("/") else { continue }
                                var payload = Data()
                                try archive.extract(item) { chunk in payload.append(chunk) }
                                if let parsed = try? AetherFXCatalogEntry.parse(payload) {
                                    valid.append((item.path, parsed, payload))
                                }
                            }
                            var importedCatalogPayload: Data?
                            if valid.count == 1 {
                                imported = valid[0].entries
                                importedCatalogPayload = valid[0].payload
                            } else if valid.count > 1 {
                                let preferred = valid.filter {
                                    let name = $0.path.lowercased()
                                    return name.contains("aether") || name.contains("catalog")
                                        || name.contains("manifest") || name.contains("skin")
                                }
                                guard preferred.count == 1 else {
                                    throw NSError(domain: "REINAetherFXImport", code: 14,
                                                  userInfo: [NSLocalizedDescriptionKey: "Maraming JSON file ang mukhang skin catalog. Hindi ligtas pumili nang hulaan."])
                                }
                                imported = preferred[0].entries
                                importedCatalogPayload = preferred[0].payload
                            }
                            if let importedCatalogPayload, !imported.isEmpty {
                                try persistAetherFXCatalog(importedCatalogPayload)
                            }
                        } else {
                            throw NSError(domain: "REINAetherFXImport", code: 12,
                                          userInfo: [NSLocalizedDescriptionKey: "Sobra ang JSON entries sa ZIP; tinanggihan para sa safety."])
                        }
                    } else {
                        throw NSError(domain: "REINAetherFXImport", code: 10,
                                      userInfo: [NSLocalizedDescriptionKey: "Hindi mabuksan ang ZIP archive."])
                    }
                    entries = imported
                    catalogName = selectedURL.lastPathComponent
                    selectedEntryID = imported.first?.id
                    searchText = ""
                    if imported.isEmpty {
                        sourceStatus = "ZIP imported. Walang embedded AetherFX JSON manifest; running metadata-only ID scan."
                    } else {
                        sourceStatus = "Imported \(imported.count) catalog entries from ZIP. Running ID scan."
                    }
                    idScanSummary = nil
                    scanArchive(localURL, contextTitle: selectedURL.deletingPathExtension().lastPathComponent)
                } else {
                    let data = try Data(contentsOf: selectedURL)
                    if currentPage == "4.4" {
                        guard isAetherFX44MetadataExport(data, fileName: selectedURL.lastPathComponent) else {
                            throw NSError(
                                domain: "REINAetherFX44Import",
                                code: 1,
                                userInfo: [NSLocalizedDescriptionKey: "Hindi ito kinilalang AetherFX 4.4 mlbb_hero_wiki_assets.json export. Hindi ito isinama sa 4.4 tab."]
                            )
                        }
                        let imported = try AetherFXCatalogEntry.parse(data)
                        try persistAetherFX44Catalog(data)
                        aetherFX44Entries = imported
                        selectedAetherFX44EntryID = imported.first?.id
                        aetherFX44SearchText = ""
                        let directZIPCount = imported.filter { validHTTPSURL($0.downloadURL) != nil }.count
                        aetherFX44CatalogStatus = "Imported \(imported.count) official AetherFX 4.4 skin records. Explicit HTTPS ZIP sources: \(directZIPCount); metadata-only records: \(imported.count - directZIPCount)."
                    } else {
                        let imported = try AetherFXCatalogEntry.parse(data)
                        try persistAetherFXCatalog(data)
                        entries = imported
                        catalogName = selectedURL.lastPathComponent
                        selectedEntryID = imported.first?.id
                        searchText = ""
                        let sourceCount = imported.filter { validHTTPSURL($0.downloadURL) != nil }.count
                        let metadataOnlyCount = imported.count - sourceCount
                        sourceStatus = "Imported \(imported.count) JSON skin records. Explicit HTTPS download sources: \(sourceCount); metadata-only records: \(metadataOnlyCount). Catalog IDs and wiki IDs are not treated as MLBB defSid/replaceSid."
                    }
                }
            } catch {
                importError = error.localizedDescription
            }
        }
    }
}
