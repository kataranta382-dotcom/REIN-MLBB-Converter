import SwiftUI
import Foundation
import UniformTypeIdentifiers

/// A user-managed catalogue of external skin download links.
/// REIN does not host or redistribute MLBB game assets.
struct REINSkinDownloadsView: View {
    let onDownloaded: (URL, String) -> Void
    var onDownloadedWithSkinID: ((URL, String, String?) -> Void)? = nil
    var selectedHero: String? = nil
    var initialCategory: String? = nil
    var downloadOnly: Bool = false
    var categoryChoices: [String]? = nil
    var allowedCategories: [String]? = nil
    var scriptOffset: Int? = nil

    @AppStorage("rein.skinDownloads.catalog.v1") private var savedCatalog = "[]"
    @AppStorage("rein.skinDownloads.favorites.v1") private var savedFavoriteKeysJSON = "[]"
    @AppStorage("rein.skinSwap.prefill.hero") private var skinSwapPrefillHero = ""
    @AppStorage("rein.skinSwap.prefill.sourceSlot") private var skinSwapPrefillSourceSlot = ""
    @AppStorage("rein.skinSwap.prefill.replacement") private var skinSwapPrefillReplacement = ""
    @AppStorage("rein.skinSwap.prefill.sourceSkinID") private var skinSwapPrefillSourceSkinID = ""
    @AppStorage("rein.skinSwap.prefill.offset") private var skinSwapPrefillOffset = 1000
    @State private var entries: [SkinDownload] = []
    @State private var liveHeroArtwork: [String: URL] = [:]
    @State private var liveArtworkByKey: [String: URL] = [:]
    @State private var liveArtworkByTier: [String: URL] = [:]
    @State private var liveSkinIDByName: [String: String] = [:]
    @State private var liveSkinIDByTier: [String: String] = [:]
    @State private var catalogSnapshot: [SkinDownload] = []
    @State private var displayedItemLimit = 36
    @State private var isLoadingLiveCatalog = false
    @State private var hasLoadedLiveCatalog = false
    @State private var bundledVisualEntries: [SkinDownload] = []
    @State private var liveCatalogStatus = "Using bundled Juancho hero, image and ZIP data…"
    @State private var previewImageURL = ""
    @State private var downloadingIDs: Set<String> = []
    @State private var downloadStatus: String?
    @State private var showDownloadCompletedAlert = false
    @State private var downloadCompletionMessage = ""
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var selectedTier = "All"
    @State private var showFavoritesOnly = false
    @State private var showingAddForm = false
    @State private var heroName = ""
    @State private var skinName = ""
    @State private var downloadURL = ""
    @State private var version = ""
    @State private var formError: String?
    @State private var selectedEffectGroup: EffectGroup?
    @State private var selectedMapVariants: [String: String] = [:]

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var favoriteKeys: Set<String> {
        let values = (try? JSONDecoder().decode(
            [String].self,
            from: Data(savedFavoriteKeysJSON.utf8)
        )) ?? []
        return Set(values)
    }

    private func favoriteKey(for item: SkinDownload) -> String {
        [
            normalizedArtworkKey(item.category ?? "Skins"),
            normalizedArtworkKey(item.hero),
            normalizedArtworkKey(item.fromSkin ?? ""),
            normalizedArtworkKey(item.skin),
            item.url?.absoluteString.lowercased() ?? ""
        ].joined(separator: "|")
    }

    private func isFavorite(_ item: SkinDownload) -> Bool {
        favoriteKeys.contains(favoriteKey(for: item))
    }

    private func toggleFavorite(_ item: SkinDownload) {
        var values = favoriteKeys
        let key = favoriteKey(for: item)
        if values.contains(key) {
            values.remove(key)
        } else {
            values.insert(key)
        }
        savedFavoriteKeysJSON = String(
            data: (try? JSONEncoder().encode(values.sorted())) ?? Data("[]".utf8),
            encoding: .utf8
        ) ?? "[]"
    }

    private func buildCatalogEntries() -> [SkinDownload] {
        // The skin library is sourced only from the bundled Juancho catalogue.
        // Map/recall/emote resources and user-added entries remain separate.
        let juanchoEntries = REINJuanchoMasterKitCatalog.entries
            .filter {
                $0.source.localizedCaseInsensitiveContains("missnapokita/masterkiter")
                    || $0.source.localizedCaseInsensitiveContains("tin0521/")
            }
            .map { item in
                SkinDownload(
                    id: UUID(uuidString: item.id) ?? UUID(),
                    hero: item.hero,
                    skin: item.skin,
                    version: item.source,
                    url: URL(string: item.url).flatMap { candidate in
                        guard candidate.scheme?.lowercased() == "https",
                              candidate.host != nil,
                              candidate.pathExtension.lowercased() == "zip" else { return nil }
                        return candidate
                    },
                    imageURL: item.imageURL.flatMap { URL(string: $0) },
                    fromSkin: item.fromSkin,
                    source: item.source,
                    category: item.category
                )
            }

        let repositoryEntries = REINMissnapokitaRepositoryCatalog.entries.map { item in
            SkinDownload(
                id: item.id,
                hero: item.hero,
                skin: item.skin,
                version: item.source,
                url: item.url,
                imageURL: item.imageURL,
                fromSkin: item.fromSkin,
                source: item.source,
                category: item.category,
                tier: item.tier,
                series: item.series,
                catalogUpdatedAt: item.catalogUpdatedAt
            )
        }

        let externalFeaturedEntries = REINExternalCatalogData.entries
            .filter { ["Most Popular", "Unreleased"].contains($0.category) }
            .map { item in
                SkinDownload(
                    id: item.id,
                    hero: item.hero,
                    skin: item.skin,
                    version: item.source,
                    url: item.url,
                    imageURL: item.imageURL,
                    fromSkin: item.fromSkin,
                    source: item.source,
                    category: item.category
                )
            }

        let allPackages = juanchoEntries + repositoryEntries + bundledVisualEntries + externalFeaturedEntries + entries
        var seenPackageKeys = Set<String>()
        let uniquePackages = allPackages.filter { package in
            // A package repeated across multiple source-slot groups is still one
            // downloadable ZIP. Ignore source-slot metadata for catalogue identity.
            let key = [
                normalizedArtworkKey(package.category ?? "Skins"),
                normalizedArtworkKey(package.hero),
                normalizedArtworkKey(package.skin),
                package.url?.absoluteString.lowercased() ?? "no-direct-zip"
            ].joined(separator: "|")
            return seenPackageKeys.insert(key).inserted
        }
        return uniquePackages.map { package in
            let mappingCategories = [
                "Skins", "Skin Upgrades", "Backup Slots",
                "Custom Skins", "Meme Skins", "Vulcan Skins", "Anime Skins", "Skin Slots"
            ]
            let inferredPair = mappingCategories.contains(package.category ?? "Skins")
                ? REINSkinPackageMapping.pair(
                    url: package.url,
                    hero: package.hero,
                    skin: package.skin,
                    explicitFrom: package.fromSkin
                )
                : nil
            let targetSkin = inferredPair?.to ?? package.skin
            let artworkKey = normalizedArtworkKey(package.hero) + "|" + normalizedArtworkKey(targetSkin)
            let exactJuanchoImage = package.imageURL
            let indexedJuanchoImage = liveArtworkByKey[artworkKey]
                ?? liveArtworkByTier[normalizedArtworkKey(package.hero) + "|" + normalizedArtworkKey(targetSkin)]

            return SkinDownload(
                id: package.id,
                hero: package.hero,
                skin: inferredPair?.to ?? package.skin,
                version: package.version,
                url: package.url,
                imageURL: exactJuanchoImage ?? indexedJuanchoImage,
                fromSkin: inferredPair?.from ?? package.fromSkin,
                source: package.source,
                category: package.category,
                tier: package.tier,
                series: package.series,
                catalogUpdatedAt: package.catalogUpdatedAt,
                mapVariants: package.mapVariants
            )
        }
    }

    private func rebuildCatalogSnapshot() {
        catalogSnapshot = buildCatalogEntries()
    }

    private func skinKey(_ hero: String, _ fromSkin: String?, _ skin: String) -> String {
        hero.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            + "|"
            + (fromSkin ?? "").folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            + "|"
            + skin.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private func effectOriginalName(for item: SkinDownload) -> String {
        if let source = item.fromSkin?.trimmingCharacters(in: .whitespacesAndNewlines), !source.isEmpty {
            return source
        }
        let value = item.skin.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [" → ", " -> ", " - ", " to "] {
            guard let range = value.range(of: separator, options: .caseInsensitive) else { continue }
            let original = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !original.isEmpty { return original }
        }
        return value
    }

    private struct MapVariant: Codable, Hashable, Identifiable {
        let name: String
        let url: URL
        var id: String { name }
    }

    private struct EffectGroup: Identifiable {
        let id: String
        let title: String
        let category: String
        let hero: String
        let sourceSkin: String?
        let displaysSkinCards: Bool
        let items: [SkinDownload]
    }

    /// Group related packages before rendering the catalogue. Effects use their
    /// original/source name, upgrades use hero + base skin, and ordinary skins
    /// use their hero. This keeps the main browser compact without dropping ZIPs.
    private var visibleEffectGroups: [EffectGroup] {
        let effectCategories: Set<String> = [
            "Recalls", "Emotes", "Elimination", "Trails", "Graffiti",
            "Battle Effects", "Borders", "Other Effects"
        ]
        let genericOrigins: Set<String> = [
            "recall", "recalls", "battle recall", "emote", "emotes",
            "battle emote", "battle emotes", "elimination", "elimination effect",
            "trail", "trails", "graffiti", "battle effect", "battle effects",
            "effects", "maps", "skin", "skins", "unknown"
        ]

        let grouped = Dictionary(grouping: filteredEntries) { item -> String in
            let category = item.category ?? "Skins"
            let heroKey = normalizedArtworkKey(item.hero)
            let sourceKey = normalizedArtworkKey(item.fromSkin ?? "")
            let skinKey = normalizedArtworkKey(item.skin)

            if category == "Skin Upgrades" || category == "Backup Slots" || category == "Skin Slots" {
                return [category, heroKey, sourceKey.isEmpty ? skinKey : sourceKey].joined(separator: "|")
            }

            if effectCategories.contains(category) {
                return [category, normalizedArtworkKey(effectOriginalName(for: item))].joined(separator: "|")
            }

            if !sourceKey.isEmpty {
                return [category, heroKey, sourceKey].joined(separator: "|")
            }
            if genericOrigins.contains(heroKey) {
                return [category, skinKey].joined(separator: "|")
            }
            return [category, heroKey].joined(separator: "|")
        }

        return grouped.compactMap { entry -> EffectGroup? in
            let key = entry.key
            let items = entry.value
            guard let first = items.first else { return nil }
            let category = first.category ?? "Skins"
            let heroKey = normalizedArtworkKey(first.hero)
            let sourceSkin = first.fromSkin
            let isEffect = effectCategories.contains(category)
            let isUpgrade = category == "Skin Upgrades" || category == "Backup Slots" || category == "Skin Slots"
            let isSkinGroup = !isEffect && category != "Maps"

            let title: String
            if isUpgrade, let sourceSkin, !sourceSkin.isEmpty {
                title = "\(first.hero) • \(sourceSkin)"
            } else if isEffect {
                title = effectOriginalName(for: first)
            } else if category == "Maps" {
                title = first.skin
            } else if genericOrigins.contains(heroKey) {
                title = sourceSkin ?? first.skin
            } else {
                title = first.hero
            }

            return EffectGroup(
                id: key,
                title: title,
                category: category,
                hero: first.hero,
                sourceSkin: sourceSkin,
                displaysSkinCards: isSkinGroup,
                items: items.sorted {
                    $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
                }
            )
        }.sorted {
            let categoryOrder = $0.category.localizedCaseInsensitiveCompare($1.category)
            if categoryOrder != .orderedSame { return categoryOrder == .orderedAscending }
            return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
    }

    private var availableTiers: [String] {
        let values = Set(catalogSnapshot.compactMap { item -> String? in
            guard let tier = item.tier?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !tier.isEmpty else { return nil }
            return tier
        })
        return ["All"] + values.sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
    }

    private var filteredEntries: [SkinDownload] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = catalogSnapshot.filter { item in
            guard let allowedCategories else { return true }
            return allowedCategories.contains(item.category ?? "Skins")
        }
        let heroFiltered = selectedHero.map { hero in all.filter { $0.hero.localizedCaseInsensitiveContains(hero) } } ?? all
        let categoryFiltered = selectedCategory == "All" ? heroFiltered : heroFiltered.filter { ($0.category ?? "Skins") == selectedCategory }
        let tierFiltered = selectedTier == "All"
            ? categoryFiltered
            : categoryFiltered.filter { $0.tier?.localizedCaseInsensitiveCompare(selectedTier) == .orderedSame }
        let favoritesFiltered = showFavoritesOnly
            ? tierFiltered.filter { isFavorite($0) }
            : tierFiltered
        guard !query.isEmpty else { return favoritesFiltered }
        return favoritesFiltered.filter {
            $0.hero.localizedCaseInsensitiveContains(query)
                || $0.skin.localizedCaseInsensitiveContains(query)
                || ($0.fromSkin?.localizedCaseInsensitiveContains(query) ?? false)
                || $0.version.localizedCaseInsensitiveContains(query)
                || packageFilename(for: $0).localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        let filtered = filteredEntries
        let displayed = Array(filtered.prefix(displayedItemLimit))
        let visibleGroups = visibleEffectGroups
        let displayedGroups = Array(visibleGroups.prefix(displayedItemLimit))
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("ASSET CATALOG", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(accent)
                    Spacer()
                    Text("\(filtered.count) ITEMS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.7))
                }
                Text(selectedHero.map { hero in "Showing packages for \(hero). Clear the hero filter to browse the full catalog." } ?? "Browse ZIP packages from the indexed skin collections. Original ZIP filenames are shown on each card; previews prioritize the replacement skin.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(categoryChoices ?? ["All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Radiant Kits", "Vulcan Skins", "Emotes", "Recalls", "Trails", "Maps", "Borders", "Anime Skins", "Other Assets"], id: \.self) { category in
                        Button { selectedCategory = category } label: {
                            Text(category.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedCategory == category ? .white : .gray)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 9)
                                .foregroundColor(selectedCategory == category ? .black : accent)
                                .background(selectedCategory == category ? accent : panel)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(accent.opacity(selectedCategory == category ? 0 : 0.35), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if availableTiers.count > 1 {
                VStack(alignment: .leading, spacing: 7) {
                    Text("SKIN TIER")
                        .font(.system(size: 9, weight: .black))
                        .tracking(0.7)
                        .foregroundColor(accent)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(availableTiers, id: \.self) { tier in
                                Button {
                                    selectedTier = tier
                                    displayedItemLimit = 36
                                } label: {
                                    Text(tier.uppercased())
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundColor(selectedTier == tier ? .white : .gray)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(selectedTier == tier ? accent.opacity(0.32) : panel)
                                        .clipShape(Capsule())
                                        .overlay(Capsule().stroke(
                                            accent.opacity(selectedTier == tier ? 0.7 : 0.25),
                                            lineWidth: 1
                                        ))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            Button {
                showFavoritesOnly.toggle()
                displayedItemLimit = 36
            } label: {
                Label(
                    showFavoritesOnly ? "SHOWING FAVORITES" : "SHOW FAVORITES",
                    systemImage: showFavoritesOnly ? "star.fill" : "star"
                )
                .font(.system(size: 9, weight: .black))
                .foregroundColor(showFavoritesOnly ? .white : accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(showFavoritesOnly ? accent.opacity(0.30) : panel)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(accent.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, skin or asset", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .padding(12)
            .background(panel)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))

            if !downloadOnly {
                Button {
                    showingAddForm.toggle()
                    formError = nil
                } label: {
                    Label(showingAddForm ? "CLOSE ADD SKIN" : "ADD SKIN TO GALLERY",
                          systemImage: showingAddForm ? "xmark" : "plus.circle.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(accent)
                        .cornerRadius(11)
                }
                .buttonStyle(.plain)

                if showingAddForm { addForm }
            }

            Text(liveCatalogStatus)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(liveCatalogStatus.localizedCaseInsensitiveContains("failed") ? .orange : .gray)

            if let downloadStatus {
                Text(downloadStatus)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(downloadStatus.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if filtered.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.rectangle.stack")
                        .font(.system(size: 34))
                        .foregroundColor(accent)
                    Text(catalogSnapshot.isEmpty ? "YOUR GALLERY IS EMPTY" : "NO MATCHING ITEMS")
                        .font(.system(size: 13, weight: .black))
                        .foregroundColor(.white)
                    Text(entries.isEmpty
                         ? "No catalog packages are available. Add a direct ZIP or Unity bundle link."
                         : "Try another hero or skin name.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(25)
                .background(panel)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 1))
            } else if isFieldsBrowser {
                LazyVStack(spacing: 14) {
                    ForEach(displayed) { item in mapCard(item) }
                }
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(displayedGroups) { group in effectRow(group) }
                }
            }

            if !isFieldsBrowser && displayedGroups.count < visibleGroups.count {
                Button {
                    displayedItemLimit = min(displayedItemLimit + 36, visibleGroups.count)
                } label: {
                    Text("LOAD MORE  •  SHOWING \(displayedGroups.count) OF \(visibleGroups.count)")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(accent)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }

            Text("Hero and skin artwork uses Juancho (Mobile Legends Wiki data, CC BY-SA). Recall, emote and map portraits use their matching bundled catalogue image URLs. Package links remain separate from artwork sources.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .sheet(item: $selectedEffectGroup) { group in
            NavigationView {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(group.items.filter { $0.url != nil }.count) downloadable option(s)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(accent)

                        if group.displaysSkinCards {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                ForEach(group.items) { item in
                                    skinCard(item)
                                }
                            }
                        } else {
                            let groupArtwork = group.items.compactMap { $0.imageURL }.first
                            ForEach(group.items) { item in
                                effectOptionRow(item, fallbackImageURL: groupArtwork)
                            }
                        }
                    }
                    .padding(16)
                }
                .background(Color(red: 0.018, green: 0.022, blue: 0.028).ignoresSafeArea())
                .navigationTitle(group.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { selectedEffectGroup = nil }
                            .foregroundColor(accent)
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .onAppear {
            if let initialCategory { selectedCategory = initialCategory }
            loadCatalog()
            loadBundledVisualCatalogs()
            rebuildCatalogSnapshot()

            // Bundled package metadata is shown immediately. Live artwork is
            // fetched asynchronously and indexed once when it arrives.
            let category = initialCategory ?? selectedCategory
            let needsSkinArtwork = !["Maps", "Recalls", "Emotes", "Trails"].contains(category)
            if needsSkinArtwork {
                loadJuanchoCatalog()
            }
        }
        .onChange(of: searchText) { _ in
            displayedItemLimit = 36
        }
        .onChange(of: selectedCategory) { _ in
            selectedTier = "All"
            displayedItemLimit = 36
        }
        .onChange(of: selectedTier) { _ in
            displayedItemLimit = 36
        }
        .alert("Download Complete", isPresented: $showDownloadCompletedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(downloadCompletionMessage)
        }
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Hero name (e.g. Thamuz)", text: $heroName)
                .textInputAutocapitalization(.words)
                .textFieldStyle(catalogField)
            TextField("Skin name", text: $skinName)
                .textInputAutocapitalization(.words)
                .textFieldStyle(catalogField)
            TextField("Version / patch (optional)", text: $version)
                .textFieldStyle(catalogField)
            TextField("Preview image URL (optional)", text: $previewImageURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(catalogField)
            TextField("Direct ZIP / Unity bundle URL (https://…)", text: $downloadURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(catalogField)

            if let formError {
                Text(formError)
                    .font(.system(size: 11))
                    .foregroundColor(.orange)
            }

            Button(action: addEntry) {
                Text("SAVE SKIN LINK")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(13)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.17, green: 0.075, blue: 0.30)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.43, green: 0.22, blue: 0.78).opacity(0.10), radius: 16, y: 7)
    }

    private var catalogField: some TextFieldStyle {
        RoundedBorderTextFieldStyle()
    }

    /// Remote catalogue images are preview-only. They are never treated as package URLs.
    @ViewBuilder
    private func remotePreview(_ url: URL, category: String? = nil) -> some View {
        AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .empty:
                VStack(spacing: 6) {
                    ProgressView().tint(accent)
                    Text("LOADING PREVIEW")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.65))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.18))
            case .failure:
                VStack(spacing: 5) {
                    Image(systemName: "photo")
                        .font(.system(size: 25))
                    Text("PREVIEW UNAVAILABLE")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundColor(.white.opacity(0.65))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.18))
            @unknown default:
                packageArtwork(category)
            }
        }
        .accessibilityLabel("Remote artwork preview")
    }

    private func packageArtwork(_ category: String?) -> some View {
        let kind = category ?? "Skins"
        let symbol: String
        switch kind {
        case "Recalls": symbol = "arrow.uturn.backward.circle.fill"
        case "Trails": symbol = "wind"
        case "Maps": symbol = "map.fill"
        case "Vulcan Skins": symbol = "flame.fill"
        case "Anime Skins": symbol = "sparkles.rectangle.stack"
        case "Borders": symbol = "rectangle.3.group"
        case "Custom Skins": symbol = "sparkles"
        default: symbol = "person.crop.square"
        }
        return VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 38, weight: .medium))
            Text(kind.uppercased())
                .font(.system(size: 9, weight: .black))
                .multilineTextAlignment(.center)
        }
        .foregroundColor(.white.opacity(0.78))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [accent.opacity(0.32), Color.black.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    private func replacementArtwork(hero: String, skin: String, fallback: URL?) -> some View {
        let heroKey = normalizedArtworkKey(hero)
        let skinKey = normalizedArtworkKey(skin)
        let aliases: Set<String> = (skinKey == "basic" || skinKey == "normal") ? ["default", "basic", "normal"] : [skinKey]
        let exactMatch = liveArtworkByKey[heroKey + "|" + skinKey]
        let tierMatch = liveArtworkByTier[heroKey + "|" + skinKey]
        let bundledMatch: URL? = nil
        let aliasMatch = aliases.lazy.compactMap { alias in
            liveArtworkByKey[heroKey + "|" + alias]
        }.first
        // If exact skin artwork is unavailable, show the matching hero portrait rather than an empty card.
        // Exact skin artwork and package-provided artwork always take precedence.
        let match = exactMatch ?? tierMatch ?? bundledMatch ?? aliasMatch ?? fallback ?? liveHeroArtwork[heroKey]

        return Group {
            if let match {
                remotePreview(match, category: "Custom Skins")
            } else {
                replacementArtworkPlaceholder(skin)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func replacementArtworkPlaceholder(_ skin: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: "person.crop.square")
                .font(.system(size: 25))
            Text(skin.uppercased())
                .font(.system(size: 8, weight: .black))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .foregroundColor(.white.opacity(0.72))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func catalogBadge(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 8, weight: .black))
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(accent.opacity(0.22))
            .clipShape(Capsule())
    }

    private var isFieldsBrowser: Bool {
        allowedCategories == ["Maps"]
    }

    private var isEffectsBrowser: Bool {
        allowedCategories?.contains("Recalls") == true
            && allowedCategories?.contains("Emotes") == true
    }

    private func mapCard(_ item: SkinDownload) -> some View {
        let variants = item.mapVariants ?? []
        let selectedName = selectedMapVariants[item.id.uuidString] ?? variants.first?.name
        let selectedVariant = variants.first { $0.name == selectedName }
        let selectedURL = selectedVariant?.url ?? item.url

        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if let imageURL = item.imageURL {
                    remotePreview(imageURL, category: "Maps")
                } else {
                    packageArtwork("Maps")
                }
            }
            .frame(height: 184)
            .frame(maxWidth: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 12))

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.skin)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Text(selectedURL == nil ? "PACKAGE FILE UNAVAILABLE" : packageFilename(for: item, url: selectedURL, variant: selectedVariant?.name))
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(accent.opacity(0.95))
                        .lineLimit(2)
                    Text(item.source ?? "BATTLE FIELD")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                }
                Spacer()
                Text("MAP PACK")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(Color.black)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(accent)
                    .clipShape(Capsule())
            }

            if !variants.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("MAP QUALITY")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(accent)
                    Picker("Map quality", selection: Binding(
                        get: { selectedName ?? variants[0].name },
                        set: { selectedMapVariants[item.id.uuidString] = $0 }
                    )) {
                        ForEach(variants) { variant in
                            Text(variant.name.uppercased()).tag(variant.name)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .tint(accent)
                }
            }

            Button {
                guard let url = selectedURL else { return }
                download(url, title: "\(item.skin) - \(selectedVariant?.name.uppercased() ?? "DEFAULT")", id: item.id.uuidString, fileName: packageFilename(for: item, url: url, variant: selectedVariant?.name))
            } label: {
                Label(
                    downloadingIDs.contains(item.id.uuidString)
                        ? "DOWNLOADING"
                        : (downloadOnly ? "DOWNLOAD ZIP" : "DOWNLOAD AND CONVERT"),
                    systemImage: "arrow.down.circle.fill"
                )
                .font(.system(size: 12, weight: .black))
                .foregroundColor(Color.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(accent)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(selectedURL == nil || !downloadingIDs.isEmpty)
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(accent.opacity(0.28), lineWidth: 1))
    }

    private func effectCategoryLabel(_ category: String?) -> String {
        switch category {
        case "Recalls": return "BATTLE RECALL"
        case "Emotes": return "BATTLE EMOTE"
        case "Elimination": return "ELIMINATION EFFECT"
        case "Trails": return "TRAIL EFFECT"
        default: return "BATTLE EFFECT"
        }
    }

    private func effectRow(_ group: EffectGroup) -> some View {
        let optionCount = group.items.filter { $0.url != nil }.count
        let groupArtwork = group.items.compactMap { $0.imageURL }.first
        return Button {
            selectedEffectGroup = group
        } label: {
            HStack(spacing: 13) {
                Group {
                    if let imageURL = groupArtwork {
                        remotePreview(imageURL, category: group.category)
                    } else if group.displaysSkinCards {
                        replacementArtwork(
                            hero: group.hero,
                            skin: group.sourceSkin ?? group.title,
                            fallback: nil
                        )
                    } else {
                        packageArtwork(group.category)
                    }
                }
                .frame(width: 76, height: 76)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 11))

                VStack(alignment: .leading, spacing: 5) {
                    Text(group.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text(group.displaysSkinCards ? group.category.uppercased() : effectCategoryLabel(group.category))
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)
                    Text(optionCount == 0 ? "PREVIEW ONLY" : "\(optionCount) downloadable option(s)")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.62))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(accent)
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(.plain)
    }

    private func effectOptionRow(_ item: SkinDownload, fallbackImageURL: URL? = nil) -> some View {
        HStack(spacing: 10) {
            if let imageURL = item.imageURL ?? fallbackImageURL {
                remotePreview(imageURL, category: item.category)
                    .frame(width: 64, height: 64)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 9))
            } else {
                packageArtwork(item.category)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.skin)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Text(item.url == nil ? "No direct package link" : packageFilename(for: item))
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.6))
            }
            Spacer(minLength: 0)
            Button {
                guard let url = item.url else { return }
                download(url, title: item.skin, id: item.id.uuidString, fileName: packageFilename(for: item, url: url))
            } label: {
                Text(downloadOnly ? "SAVE" : "DOWNLOAD")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(item.url == nil || !downloadingIDs.isEmpty)
        }
        .padding(10)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func skinCard(_ item: SkinDownload) -> some View {
        let sourceSlotLabel = item.fromSkin ?? "Unknown"
        let conversionTitle = "\(item.hero) • \(sourceSlotLabel) → \(item.skin)"
        return VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if ["Recalls", "Emotes", "Maps", "Trails"].contains(item.category ?? ""), let imageURL = item.imageURL {
                        remotePreview(imageURL, category: item.category)
                    } else if item.source?.localizedCaseInsensitiveContains("missnapokita/masterkiter") == true,
                              let imageURL = item.imageURL {
                        // Keep the exact artwork paired with every Juancho/MasterKit entry,
                        // especially upgrade rows whose destination name may not match Juancho.
                        remotePreview(imageURL, category: item.category)
                    } else if item.fromSkin != nil {
                        // Preserve the source row's own thumbnail as the final fallback.
                        replacementArtwork(hero: item.hero, skin: item.skin, fallback: item.imageURL)
                    } else if let imageURL = item.imageURL {
                        remotePreview(imageURL, category: item.category)
                    } else if !["Recalls", "Emotes", "Maps", "Trails"].contains(item.category ?? "") {
                        // Resolve artwork by the target hero/skin even when the
                        // package metadata has no attached thumbnail URL.
                        replacementArtwork(hero: item.hero, skin: item.skin, fallback: nil)
                    } else {
                        packageArtwork(item.category)
                    }
                }
                .frame(height: 154)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [Color(red: 0.17, green: 0.075, blue: 0.30), Color.black.opacity(0.82)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipped()
                HStack(spacing: 6) {
                    Button {
                        toggleFavorite(item)
                    } label: {
                        Image(systemName: isFavorite(item) ? "star.fill" : "star")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(isFavorite(item) ? .yellow : .white)
                            .padding(8)
                            .background(Color.black.opacity(0.72))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isFavorite(item) ? "Remove from favorites" : "Add to favorites")

                    if item.source == nil {
                        Button { removeEntry(item) } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(8)
                                .background(Color.black.opacity(0.65))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(item.hero.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(accent)
                    .lineLimit(1)
                Text(item.fromSkin.map { "\($0)  →  \(item.skin)" } ?? item.skin)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(height: 34, alignment: .topLeading)
                Text(item.url == nil ? "PACKAGE FILE UNAVAILABLE" : "ZIP FILE  •  \(packageFilename(for: item))")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(accent.opacity(0.95))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if item.tier != nil || item.series != nil {
                    HStack(spacing: 5) {
                        if let tier = item.tier { catalogBadge(tier) }
                        if let series = item.series { catalogBadge(series) }
                    }
                }
                if let scriptOffset {
                    HStack(spacing: 5) {
                        if let sourceID = sourceSkinID(for: item) {
                            catalogBadge("SLOT ID \(sourceID)")
                            if let mappedID = REINScriptSkinID.resolve(sourceID: sourceID, offset: scriptOffset) {
                                catalogBadge("+\(scriptOffset) → \(mappedID)")
                            } else {
                                catalogBadge("SCRIPT ID UNVERIFIED")
                            }
                        } else {
                            catalogBadge("SLOT ID UNVERIFIED")
                            catalogBadge("+\(scriptOffset) NOT MAPPED")
                        }
                    }
                }
                if let catalogUpdatedAt = item.catalogUpdatedAt {
                    Text("SOURCE UPDATED \(catalogUpdatedAt)")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray.opacity(0.8))
                }
            }
            Button {
                guard let url = item.url else { return }
                if isSfileOrReshortURL(url) {
                    downloadStatus = "Shortened Sfile/ReShort links are not opened in Safari. Use the Ryuza Official in-app catalogue to complete provider verification and ZIP download."
                } else {
                    download(
                        url,
                        title: "\(item.hero) - \(item.skin)",
                        id: item.id.uuidString,
                        fileName: packageFilename(for: item, url: url),
                        conversionTitle: conversionTitle,
                        conversionSkinID: sourceSkinID(for: item),
                        skinSwapSelection: item.fromSkin.map {
                            (hero: item.hero, sourceSlot: $0, replacementSkin: item.skin, sourceSkinID: sourceSkinID(for: item))
                        }
                    )
                }
            } label: {
                Label(
                    downloadingIDs.contains(item.id.uuidString)
                        ? "DOWNLOADING"
                        : (item.url == nil ? "PACKAGE NOT AVAILABLE" : (isSfileOrReshortURL(item.url) ? "SFILE • USE IN-APP CATALOGUE" : (downloadOnly ? "DOWNLOAD" : "DOWNLOAD & IMPORT"))),
                    systemImage: item.url == nil ? "info.circle" : "arrow.down.to.line"
                )
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(accent)
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!downloadingIDs.isEmpty || item.url == nil)
        }
        .padding(9)
        .background(panel)
        .cornerRadius(13)
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func normalizedArtworkKey(_ value: String) -> String {
        value.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    /// Map a package's source slot to a numeric game Skin ID only when the
    /// exact skin name or its rarity has one unambiguous ID for this hero.
    private func sourceSkinID(for item: SkinDownload) -> String? {
        guard let sourceSlot = item.fromSkin else { return nil }
        let key = normalizedArtworkKey(item.hero) + "|" + normalizedArtworkKey(sourceSlot)
        return liveSkinIDByName[key] ?? liveSkinIDByTier[key]
    }

    private func isSfileOrReshortURL(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        let providers = ["sfile.co", "sfile.com", "sfile.mobi", "sfl.gl", "rshrt.com"]
        return providers.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    /// Generate a readable, stable package name from the skin replacement pair.
    /// Example: Basic → Vessel becomes Basic-to-Vessel.zip.
    private func packageFilename(for item: SkinDownload, url: URL? = nil, variant: String? = nil) -> String {
        let sourceURL = url ?? item.url
        if let sourceURL {
            let originalName = sourceURL.lastPathComponent.removingPercentEncoding ?? sourceURL.lastPathComponent
            if !originalName.isEmpty, originalName.contains(".") {
                return originalName
            }
        }

        let pairName = item.fromSkin.map { "\($0) to \(item.skin)" } ?? item.skin
        let fullName = [pairName, variant].compactMap { $0 }.joined(separator: " ")
        let safeName = fullName
            .replacingOccurrences(of: "&", with: " and ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let fileExtension = sourceURL?.pathExtension.lowercased() == "unity3d" ? "unity3d" : "zip"
        return "\(safeName.isEmpty ? "REIN-Skin-Package" : safeName).\(fileExtension)"
    }

    private func loadJuanchoCatalog() {
        guard !isLoadingLiveCatalog, !hasLoadedLiveCatalog else { return }
        isLoadingLiveCatalog = true
        Task {
            do {
                let heroes = try await REINJuanchoHeroCatalog.fetchAllHeroSkinDetails()
                let mapped = heroes.flatMap { hero in
                    hero.skins.map { skin in
                        SkinDownload(
                            id: UUID(),
                            hero: hero.name,
                            skin: skin.name,
                            version: "Juancho • \(skin.type)",
                            url: skin.downloadURL,
                            imageURL: skin.imageURL,
                            fromSkin: skin.fromSkin,
                            source: "Juancho"
                        )
                    }
                }
                let artworkBySkin = Dictionary(
                    mapped.compactMap { item -> (String, URL)? in
                        guard let url = item.imageURL else { return nil }
                        return (normalizedArtworkKey(item.hero) + "|" + normalizedArtworkKey(item.skin), url)
                    },
                    uniquingKeysWith: { first, _ in first }
                )
                let tierArtworkCandidates = Dictionary(grouping: mapped.compactMap { item -> (String, URL)? in
                    guard let url = item.imageURL else { return nil }
                    let type = item.version.replacingOccurrences(of: "Juancho • ", with: "")
                    let key = normalizedArtworkKey(item.hero) + "|" + normalizedArtworkKey(type)
                    return key.hasSuffix("|") ? nil : (key, url)
                }, by: { $0.0 })
                var artworkByTier: [String: URL] = [:]
                for (key, candidates) in tierArtworkCandidates {
                    let distinctURLs = Set(candidates.map { $0.1.absoluteString })
                    if distinctURLs.count == 1, let image = candidates.first?.1 {
                        artworkByTier[key] = image
                    }
                }
                let portraits = Dictionary(
                    heroes.compactMap { hero -> (String, URL)? in
                        guard let url = hero.portraitURL else { return nil }
                        return (normalizedArtworkKey(hero.name), url)
                    },
                    uniquingKeysWith: { first, _ in first }
                )
                var skinIDsByNameCandidates: [String: Set<String>] = [:]
                var unverifiedSkinNameKeys = Set<String>()
                var skinIDsByTierCandidates: [String: Set<String>] = [:]
                var unverifiedSkinTierKeys = Set<String>()
                for hero in heroes {
                    for skin in hero.skins {
                        let heroKey = normalizedArtworkKey(hero.name)
                        let nameKey = heroKey + "|" + normalizedArtworkKey(skin.name)
                        let tierKey = heroKey + "|" + normalizedArtworkKey(skin.type)
                        if let skinID = skin.sourceSkinID {
                            skinIDsByNameCandidates[nameKey, default: []].insert(skinID)
                            if !normalizedArtworkKey(skin.type).isEmpty {
                                skinIDsByTierCandidates[tierKey, default: []].insert(skinID)
                            }
                        } else {
                            unverifiedSkinNameKeys.insert(nameKey)
                            if !normalizedArtworkKey(skin.type).isEmpty {
                                unverifiedSkinTierKeys.insert(tierKey)
                            }
                        }
                    }
                }
                var skinIDsByName: [String: String] = [:]
                for (key, ids) in skinIDsByNameCandidates {
                    if ids.count == 1, !unverifiedSkinNameKeys.contains(key), let skinID = ids.first {
                        skinIDsByName[key] = skinID
                    }
                }
                var skinIDsByTier: [String: String] = [:]
                for (key, ids) in skinIDsByTierCandidates {
                    if ids.count == 1, !unverifiedSkinTierKeys.contains(key), let skinID = ids.first {
                        skinIDsByTier[key] = skinID
                    }
                }
                let artworkCount = mapped.filter { $0.imageURL != nil }.count
                await MainActor.run {
                    liveArtworkByKey = artworkBySkin
                    liveArtworkByTier = artworkByTier
                    liveSkinIDByName = skinIDsByName
                    liveSkinIDByTier = skinIDsByTier
                    liveHeroArtwork = portraits
                    liveCatalogStatus = "Juancho artwork: \(artworkCount) skin images • \(heroes.count) heroes loaded."
                    rebuildCatalogSnapshot()
                    hasLoadedLiveCatalog = true
                    isLoadingLiveCatalog = false
                }
            } catch {
                await MainActor.run {
                    liveCatalogStatus = "Juancho unavailable: \(error.localizedDescription). Reopen or retry when online."
                    isLoadingLiveCatalog = false
                }
            }
        }
    }

    private func addEntry() {
        let hero = heroName.trimmingCharacters(in: .whitespacesAndNewlines)
        let skin = skinName.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawURL = downloadURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hero.isEmpty, !skin.isEmpty, let url = URL(string: rawURL),
              url.scheme?.lowercased() == "https", url.host != nil,
              ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else {
            formError = "Enter a hero, skin, and direct HTTPS .zip or .unity3d file URL."
            return
        }
        let imageText = previewImageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageURL: URL?
        if imageText.isEmpty {
            imageURL = nil
        } else if let parsed = URL(string: imageText), parsed.scheme?.lowercased() == "https", parsed.host != nil {
            imageURL = parsed
        } else {
            formError = "Preview image must be a valid HTTPS URL."
            return
        }

        let item = SkinDownload(
            id: UUID(),
            hero: hero,
            skin: skin,
            version: version.trimmingCharacters(in: .whitespacesAndNewlines),
            url: url,
            imageURL: imageURL,
            fromSkin: nil,
            source: nil
        )
        entries.insert(item, at: 0)
        saveCatalog()
        rebuildCatalogSnapshot()
        heroName = ""
        skinName = ""
        version = ""
        previewImageURL = ""
        downloadURL = ""
        formError = nil
        showingAddForm = false
    }

    /// Load the bundled recall, emote and map catalogues into the same
    /// portrait-card grid used by the Skin Lab. Each card keeps its own artwork
    /// and downloadable source URL; no unrelated category image is substituted.
    private func loadBundledVisualCatalogs() {
        func readJSON(_ name: String) -> [String: Any]? {
            guard let data = REINProtectedCatalogStore.shared.data(named: name),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return object
        }

        func safeURL(_ value: Any?) -> URL? {
            guard let text = value as? String,
                  let url = URL(string: text),
                  url.scheme?.lowercased() == "https",
                  url.host != nil else { return nil }
            return url
        }

        var visualItems: [SkinDownload] = []

        if let root = readJSON("battle_recalls"),
           let recalls = root["replaceables"] as? [[String: Any]] {
            for recall in recalls {
                let recallName = recall["name"] as? String ?? "Recall"
                let replacements = recall["replacements"] as? [[String: Any]] ?? []
                for replacement in replacements {
                    let imageURL = safeURL(replacement["image"])
                    let scriptURL = safeURL(replacement["script"])
                    let name = replacement["name"] as? String ?? "Custom Recall"
                    visualItems.append(SkinDownload(
                        id: UUID(),
                        hero: "Recall: \(recallName)",
                        skin: name,
                        version: "Battle Recall",
                        url: scriptURL,
                        imageURL: imageURL,
                        fromSkin: recallName,
                        source: "Battle Recalls",
                        category: "Recalls"
                    ))
                }
            }
        }

        if let root = readJSON("battle_emotes"),
           let emotes = root["items"] as? [[String: Any]] {
            for emote in emotes {
                let imageURL = safeURL(emote["image"])
                let name = emote["name"] as? String ?? "Battle Emote"
                visualItems.append(SkinDownload(
                    id: UUID(),
                    hero: "Battle Emote",
                    skin: name,
                    version: "Battle Emote",
                    url: safeURL(emote["script"]),
                    imageURL: imageURL,
                    fromSkin: nil,
                    source: "Battle Emotes",
                    category: "Emotes"
                ))
            }
        }

        if let root = readJSON("maps"),
           let maps = root["items"] as? [[String: Any]] {
            for map in maps {
                let imageList = map["images"] as? [String] ?? []
                let imageURL = imageList.compactMap { safeURL($0) }.first
                    ?? safeURL(map["image"])
                guard let imageURL else { continue }
                let variants = map["variants"] as? [String: Any] ?? [:]
                let mapVariants = ["smooth", "medium", "high", "ultra"].compactMap { quality -> MapVariant? in
                    guard let url = safeURL(variants[quality]), url.pathExtension.lowercased() == "zip" else { return nil }
                    return MapVariant(name: quality, url: url)
                }
                let downloadURL = mapVariants.first?.url
                let name = map["name"] as? String ?? "Map"
                visualItems.append(SkinDownload(
                    id: UUID(),
                    hero: "Map",
                    skin: name,
                    version: "Map Pack",
                    url: downloadURL,
                    imageURL: imageURL,
                    fromSkin: nil,
                    source: "Maps",
                    category: "Maps",
                    mapVariants: mapVariants
                ))
            }
        }

        bundledVisualEntries = visualItems
    }

    private func loadCatalog() {
        guard let data = savedCatalog.data(using: .utf8) else {
            entries = []
            return
        }
        do {
            entries = try JSONDecoder().decode([SkinDownload].self, from: data)
        } catch {
            entries = []
            downloadStatus = "Saved catalog could not be read. Add the skin links again if needed."
        }
    }

    private func saveCatalog() {
        do {
            let data = try JSONEncoder().encode(entries)
            savedCatalog = String(data: data, encoding: .utf8) ?? "[]"
        } catch {
            downloadStatus = "Could not save the skin catalog: \(error.localizedDescription)"
        }
    }

    private func removeEntry(_ item: SkinDownload) {
        entries.removeAll { $0.id == item.id }
        saveCatalog()
        rebuildCatalogSnapshot()
    }

    private func download(
        _ url: URL,
        title: String,
        id: String,
        fileName: String? = nil,
        conversionTitle: String? = nil,
        conversionSkinID: String? = nil,
        skinSwapSelection: (hero: String, sourceSlot: String, replacementSkin: String, sourceSkinID: String?)? = nil
    ) {
        guard downloadingIDs.isEmpty else { return }
        downloadingIDs.insert(id)
        downloadStatus = "Downloading \(title)…"

        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: url)
        } catch {
            downloadingIDs.remove(id)
            downloadStatus = "Download blocked: \(error.localizedDescription)"
            return
        }
        URLSession.shared.downloadTask(with: downloadRequest) { temporaryURL, response, error in
            // URLSession's temporary file is only guaranteed to exist until this
            // completion handler returns. Move it BEFORE dispatching UI work.
            guard error == nil else {
                let message = "Download failed: \(error!.localizedDescription)"
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = message
                }
                return
            }

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download failed: the server returned an invalid response."
                }
                return
            }

            let ext = url.pathExtension.lowercased()
            guard ext == "zip" || ext == "unity3d" else {
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download failed: only .zip and .unity3d packages are supported."
                }
                return
            }

            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let packageSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard packageSize > 0, packageSize <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINDownloads", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded package is empty or exceeds the 1 GiB import safety limit."
                    ])
                }
                if ext == "zip" {
                    let signatureHandle = try FileHandle(forReadingFrom: temporaryURL)
                    let signature = signatureHandle.readData(ofLength: 4)
                    try signatureHandle.close()
                    guard signature.count >= 2,
                          signature[signature.startIndex] == 0x50,
                          signature[signature.index(after: signature.startIndex)] == 0x4B else {
                        throw NSError(domain: "REINDownloads", code: 2, userInfo: [
                            NSLocalizedDescriptionKey: "The server did not return a ZIP archive."
                        ])
                    }
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(
                    at: folder,
                    withIntermediateDirectories: true,
                    attributes: nil
                )

                let requestedName = fileName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let proposedName = (requestedName?.isEmpty == false ? requestedName : nil) ?? url.lastPathComponent
                let baseName = proposedName.isEmpty ? "REIN-\(UUID().uuidString).\(ext)" : proposedName
                let destination = folder.appendingPathComponent(baseName, isDirectory: false)

                // Keep one file per package name in REINDownloads. A repeat download
                // does not create another -2 / UUID copy.
                let finalDestination = destination
                if FileManager.default.fileExists(atPath: destination.path) {
                    try FileManager.default.removeItem(at: temporaryURL)
                } else {
                    // Move while URLSession's temporary file is still valid.
                    try FileManager.default.moveItem(at: temporaryURL, to: finalDestination)
                }

                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    if let skinSwapSelection {
                        skinSwapPrefillHero = skinSwapSelection.hero
                        skinSwapPrefillSourceSlot = skinSwapSelection.sourceSlot
                        skinSwapPrefillReplacement = skinSwapSelection.replacementSkin
                        skinSwapPrefillSourceSkinID = skinSwapSelection.sourceSkinID ?? ""
                        skinSwapPrefillOffset = (scriptOffset == 1000 || scriptOffset == 2000) ? (scriptOffset ?? 1000) : 1000
                    }
                    downloadStatus = downloadOnly
                        ? "Saved \(finalDestination.lastPathComponent) to Documents/REINDownloads."
                        : "Saved \(finalDestination.lastPathComponent). Opening converter…"
                    downloadCompletionMessage = downloadOnly
                        ? "\(finalDestination.lastPathComponent) is ready in Documents/REINDownloads."
                        : "\(finalDestination.lastPathComponent) downloaded successfully. Opening the converter."
                    showDownloadCompletedAlert = true
                    if !downloadOnly {
                        if let onDownloadedWithSkinID {
                            onDownloadedWithSkinID(finalDestination, conversionTitle ?? title, conversionSkinID)
                        } else {
                            onDownloaded(finalDestination, conversionTitle ?? title)
                        }
                    }
                }
            } catch {
                let message = "Could not save downloaded package: \(error.localizedDescription)"
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = message
                }
            }
        }.resume()
    }

    private struct SkinDownload: Codable, Identifiable, Equatable {
        let id: UUID
        let hero: String
        let skin: String
        let version: String
        let url: URL?
        let imageURL: URL?
        var fromSkin: String? = nil
        var source: String? = nil
        var category: String? = nil
        var tier: String? = nil
        var series: String? = nil
        var catalogUpdatedAt: String? = nil
        var mapVariants: [MapVariant]? = nil
    }
}


/// Two-input skin replacement workflow. It validates the selected package types
/// and hands the replacement package to the existing REIN conversion pipeline.
struct REINSkinToSkinView: View {
    @State private var selectedHero = ""
    @State private var selectedSlot = "Basic"
    @AppStorage("rein.skinSwap.prefill.hero") private var skinSwapPrefillHero = ""
    @AppStorage("rein.skinSwap.prefill.sourceSlot") private var skinSwapPrefillSourceSlot = ""
    @AppStorage("rein.skinSwap.prefill.replacement") private var skinSwapPrefillReplacement = ""
    @AppStorage("rein.skinSwap.prefill.sourceSkinID") private var skinSwapPrefillSourceSkinID = ""
    @AppStorage("rein.skinSwap.prefill.offset") private var scriptOffset = 1000
    @State private var selectedPairID = ""
    @State private var isDownloading = false
    @State private var message = "Pumili ng hero, skin slot at replacement."
    @State private var liveHeroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var isLoadingArtwork = false
    @State private var artworkStatus = "Loading official skin artwork…"
    @State private var skinIDSlots: [REINJuanchoHeroCatalog.Skin] = []
    @State private var selectedSkinIDSlot = ""
    @State private var isLoadingSkinIDs = false
    @State private var skinIDLoadGeneration = 0
    let onConvert: (URL, String, String, Int, String) -> Void

    private let accent = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let skinSlots = ["Basic", "Normal", "Elite", "Special", "Epic", "Collector", "Legend", "Zodiac", "Starlight", "Season", "Other"]

    private struct SkinSlotPackage: Identifiable {
        let id: String
        let hero: String
        let fromSkin: String
        let skin: String
        let source: String
        let url: URL
        let imageURL: URL?
        let sourceSkinID: String?
        let sourceTier: String?
    }

    private var pairs: [SkinSlotPackage] {
        var result: [SkinSlotPackage] = []
        for item in REINJuanchoMasterKitCatalog.entries
        where item.source.localizedCaseInsensitiveContains("missnapokita/masterkiter") {
            guard let fromSkin = item.fromSkin,
                  let url = URL(string: item.url),
                  url.scheme?.lowercased() == "https",
                  url.host != nil,
                  url.pathExtension.lowercased() == "zip" else { continue }
            result.append(SkinSlotPackage(
                id: item.id,
                hero: item.hero,
                fromSkin: fromSkin,
                skin: item.skin,
                source: item.source,
                url: url,
                imageURL: item.imageURL.flatMap { URL(string: $0) },
                sourceSkinID: item.catalogSkinID,
                sourceTier: item.fromSkinTier
            ))
        }

        var seen = Set<String>()
        return result.filter {
            let key = [
                artworkKey($0.hero),
                artworkKey($0.fromSkin),
                artworkKey($0.skin),
                $0.url.absoluteString.lowercased()
            ].joined(separator: "|")
            return seen.insert(key).inserted
        }
    }

    private var heroes: [String] {
        Array(Set(pairs.map(\.hero) + liveHeroes.map(\.name))).sorted()
    }

    private func slotMatches(_ pair: SkinSlotPackage) -> Bool {
        let sourceNameKey = artworkKey(pair.fromSkin)
        let indexedTier = selectedLiveHero?.skins.first {
            artworkKey($0.name) == sourceNameKey
        }?.type
        let actualTier = artworkKey(pair.sourceTier ?? indexedTier ?? pair.fromSkin)
        let standardTiers: Set<String> = [
            "default", "basic", "normal", "elite", "special", "epic",
            "collector", "legend", "zodiac", "starlight", "season",
            "mythic", "anniversary"
        ]
        switch artworkKey(selectedSlot) {
        case "basic", "normal":
            return ["basic", "normal", "default"].contains(actualTier)
        case "other":
            return !standardTiers.contains(actualTier)
        default:
            return actualTier == artworkKey(selectedSlot)
        }
    }

    private var slotPairs: [SkinSlotPackage] {
        pairs.filter { $0.hero == selectedHero && slotMatches($0) }
            .sorted { $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending }
    }

    private var selectedPair: SkinSlotPackage? {
        slotPairs.first { $0.id == selectedPairID }
    }

    private var selectedLiveHero: REINJuanchoHeroCatalog.Hero? {
        liveHeroes.first { $0.name.localizedCaseInsensitiveCompare(selectedHero) == .orderedSame }
    }

    private var eligibleSkinIDSlots: [REINJuanchoHeroCatalog.Skin] {
        let requestedTier = artworkKey(selectedSlot)
        let standardTiers: Set<String> = [
            "default", "basic", "normal", "elite", "special", "epic",
            "collector", "legend", "zodiac", "starlight", "season",
            "mythic", "anniversary"
        ]
        var result = skinIDSlots.filter { skin in
            let actualTier = artworkKey(skin.type)
            switch requestedTier {
            case "basic", "normal":
                return actualTier == "basic" || actualTier == "normal" || actualTier == "default"
            case "other":
                return !standardTiers.contains(actualTier)
            default:
                return actualTier == requestedTier
            }
        }

        // Some upgrade groups carry an exact source artwork ID absent from skins.json.
        // The HeroNNN filename is accepted only after official hero-prefix validation.
        if let pair = selectedPair,
           slotMatches(pair),
           let sourceID = pair.sourceSkinID,
           REINOfficialSkinIDCatalog.validatedBaseID(sourceID, forHeroName: pair.hero) == sourceID,
           !result.contains(where: { $0.sourceSkinID == sourceID }) {
            result.append(REINJuanchoHeroCatalog.Skin(
                id: Int.min,
                sourceSkinID: sourceID,
                catalogKey: nil,
                name: pair.fromSkin,
                type: selectedSlot,
                imageURL: pair.imageURL,
                downloadURL: pair.url,
                fromSkin: nil,
                assetNames: [],
                zipScanStatus: "Verified from the replacement's source Hero artwork ID"
            ))
        }
        return result
    }

    private var selectedSkinIDSlotSkin: REINJuanchoHeroCatalog.Skin? {
        eligibleSkinIDSlots.first { $0.sourceSkinID == selectedSkinIDSlot }
    }

    private var scriptSkinID: String? {
        REINScriptSkinID.resolve(sourceID: selectedSkinIDSlot, offset: scriptOffset)
    }

    private func artworkKey(_ value: String) -> String {
        value.lowercased()
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private func artworkURL(for skinName: String, rarityFallback: Bool = false) -> URL? {
        guard let hero = selectedLiveHero else { return nil }
        let requested = artworkKey(skinName)
        if let exact = hero.skins.first(where: { artworkKey($0.name) == requested }),
           let url = exact.imageURL { return url }
        if let byTier = hero.skins.first(where: { artworkKey($0.type) == requested }),
           let url = byTier.imageURL { return url }
        if rarityFallback {
            let aliases: [String]
            switch skinName.lowercased() {
            case "basic", "normal": aliases = ["default", "classic", "night's edge", "nights edge", "basic", "normal"]
            default: aliases = []
            }
            if let namedBase = hero.skins.first(where: { aliases.contains(artworkKey($0.name)) }),
               let url = namedBase.imageURL { return url }
            if let byRarity = hero.skins.first(where: { artworkKey($0.type) == requested }),
               let url = byRarity.imageURL { return url }
        }
        // Do not substitute the hero portrait: it can depict a different skin.
        return nil
    }

    private var originalArtworkURL: URL? {
        artworkURL(for: selectedSkinIDSlotSkin?.name ?? selectedSlot, rarityFallback: selectedSkinIDSlotSkin == nil)
    }

    private var replacementArtworkURL: URL? {
        guard let pair = selectedPair else { return nil }
        // The live catalogue is authoritative when it has an exact skin-name match.
        if let exact = artworkURL(for: pair.skin) { return exact }
        // Upgrade rows can inherit a base-skin image. Only use a supplied image
        // for a non-upgrade row; otherwise show the unavailable placeholder.
        if pair.fromSkin == nil, let url = pair.imageURL,
           url.scheme?.lowercased() == "https",
           !url.path.lowercased().contains("-portrait.") {
            return url
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("SKIN SLOTS", systemImage: "square.grid.2x2.fill")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Text("Pumili ng hero, pagkatapos piliin ang skin slot gaya ng Basic, Normal, Elite, Epic o Legend. Ipapakita ang mga replacement na may available na package.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            pickerField("HERO") {
                Picker("Hero", selection: $selectedHero) {
                    Text("Select hero").tag("")
                    ForEach(heroes, id: \.self) { hero in Text(hero).tag(hero) }
                }
            }
            .onChange(of: selectedHero) { _ in
                skinIDLoadGeneration += 1
                isLoadingSkinIDs = false
                selectedPairID = ""
                selectedSkinIDSlot = ""
                skinIDSlots = []
                message = "Pumili ng skin slot."
                loadSkinIDSlots()
            }

            pickerField("SKIN SLOT") {
                Picker("Skin Slot", selection: $selectedSlot) {
                    ForEach(skinSlots, id: \.self) { slot in Text(slot).tag(slot) }
                }
            }
            .onChange(of: selectedSlot) { _ in
                selectedPairID = ""
                selectedSkinIDSlot = ""
                if selectedHero.localizedCaseInsensitiveCompare(skinSwapPrefillHero) == .orderedSame,
                   artworkKey(selectedSlot) == artworkKey(skinSwapPrefillSourceSlot) {
                    applyPendingReplacementPair()
                } else if slotPairs.isEmpty {
                    message = "Wala pang naka-index na replacement package para sa slot na ito."
                } else if !isLoadingSkinIDs && !eligibleSkinIDSlots.isEmpty {
                    message = "Pumili ng verified \(selectedSlot) source Skin ID."
                } else if !isLoadingSkinIDs && !skinIDSlots.isEmpty {
                    message = "Walang verified \(selectedSlot) Skin ID. Hindi gagamitin ang Default ID."
                } else {
                    message = "Pumili ng replacement skin at hintaying ma-load ang verified source Skin IDs."
                }
            }

            pickerField("SKIN ID SLOT") {
                Picker("Skin ID Slot", selection: $selectedSkinIDSlot) {
                    Text(isLoadingSkinIDs ? "Loading verified slots…" : "Select the skin ID slot").tag("")
                    ForEach(eligibleSkinIDSlots) { skin in
                        Text("\(skin.name) • \(skin.sourceSkinID ?? "")")
                            .tag(skin.sourceSkinID ?? "")
                    }
                }
            }
            .disabled(selectedHero.isEmpty || isLoadingSkinIDs || eligibleSkinIDSlots.isEmpty)

            if !selectedHero.isEmpty && !isLoadingSkinIDs && !skinIDSlots.isEmpty && eligibleSkinIDSlots.isEmpty {
                Text("Walang verified \(selectedSlot) Skin ID. Blocked ang conversion para hindi Default skin ang mapalitan.")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            pickerField("SCRIPT OFFSET") {
                Picker("Script Offset", selection: $scriptOffset) {
                    Text("+1000 Script Offset").tag(1000)
                    Text("+2000 Script Offset").tag(2000)
                }
                .pickerStyle(.segmented)
                .tint(accent)
            }

            pickerField("REPLACEMENT SKIN") {
                Picker("Replacement", selection: $selectedPairID) {
                    Text(slotPairs.isEmpty ? "No package available" : "Select replacement").tag("")
                    ForEach(slotPairs) { pair in Text(pair.skin).tag(pair.id) }
                }
            }
            .disabled(selectedHero.isEmpty || slotPairs.isEmpty)
            .onChange(of: selectedPairID) { _ in
                guard let pair = selectedPair else {
                    selectedSkinIDSlot = ""
                    return
                }
                if let sourceID = pair.sourceSkinID,
                   eligibleSkinIDSlots.contains(where: { $0.sourceSkinID == sourceID }) {
                    selectedSkinIDSlot = sourceID
                    message = "Verified exact source: \(pair.fromSkin) • Skin ID \(sourceID) • +\(scriptOffset)."
                } else if !eligibleSkinIDSlots.contains(where: { $0.sourceSkinID == selectedSkinIDSlot }) {
                    selectedSkinIDSlot = ""
                    message = "Pumili ng verified exact source Skin ID para sa \(pair.fromSkin)."
                }
            }

            if !selectedHero.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("SKIN PREVIEW")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(accent)
                        Spacer()
                        Text("Juancho ARTWORK")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(.gray)
                    }
                    HStack(spacing: 10) {
                        skinPreviewCard(title: "ORIGINAL • \(selectedSkinIDSlotSkin?.name ?? selectedSlot)", url: originalArtworkURL)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 15, weight: .black))
                            .foregroundColor(accent)
                        skinPreviewCard(title: "REPLACEMENT", subtitle: selectedPair?.skin ?? "Choose a skin", url: replacementArtworkURL)
                    }
                    Text(artworkStatus)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.gray)
                }
                .padding(11)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            if let pair = selectedPair {
                VStack(alignment: .leading, spacing: 6) {
                    Text(pair.hero.uppercased())
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.gray)
                    Text("\(selectedSlot)  →  \(pair.skin)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Text("Original package slot: \(pair.fromSkin ?? selectedSlot) • ZIP • \(pair.source)")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.gray)
                    Text("SKIN ID SLOT: \(selectedSkinIDSlotSkin?.name ?? "Not selected")")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(selectedSkinIDSlotSkin == nil ? .orange : .white)
                    Text("BASE SLOT ID: \(selectedSkinIDSlot.isEmpty ? "—" : selectedSkinIDSlot)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(selectedSkinIDSlot.isEmpty ? .orange : .white.opacity(0.8))
                    Text("SSkinScale iSkinID (+\(scriptOffset)): \(scriptSkinID ?? "UNVERIFIED")")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(scriptSkinID == nil ? .orange : accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(13)
                .background(Color.black.opacity(0.30))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            Text(message)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(message.lowercased().contains("failed") || message.lowercased().contains("error") ? .red : .gray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Button(action: downloadSelectedPair) {
                HStack(spacing: 8) {
                    if isDownloading { ProgressView().tint(.white) }
                    Label(isDownloading ? "DOWNLOADING PACKAGE…" : "DOWNLOAD & LOAD SSkinScale", systemImage: "arrow.down.circle.fill")
                }
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(15)
                .background(LinearGradient(colors: [accent, Color(red: 0.30, green: 0.12, blue: 0.52)], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(selectedPair == nil || selectedSkinIDSlotSkin == nil || scriptSkinID == nil || isDownloading)

            Text("Hindi nawawala ang skin slots kahit walang package. Lalabas lang na walang available replacement ang slot na wala pang matching ZIP sa catalog.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
        }
        .padding(15)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .onAppear {
            if liveHeroes.isEmpty {
                loadSkinArtwork()
            } else if !skinSwapPrefillHero.isEmpty {
                applyPendingSkinSwapPrefill()
            } else {
                if selectedHero.isEmpty, let first = heroes.first { selectedHero = first }
                loadSkinIDSlots()
            }
        }
    }

    private func skinPreviewCard(title: String, subtitle: String? = nil, url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 8, weight: .black))
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [accent.opacity(0.25), Color.black.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing))
                if let url {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else if phase.error != nil {
                            previewPlaceholder
                        } else {
                            ProgressView().tint(accent)
                        }
                    }
                } else {
                    previewPlaceholder
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(height: 24, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var previewPlaceholder: some View {
        VStack(spacing: 5) {
            Image(systemName: "person.crop.square")
                .font(.system(size: 25))
                .foregroundColor(.white.opacity(0.65))
            Text("ARTWORK UNAVAILABLE")
                .font(.system(size: 7, weight: .black))
                .foregroundColor(.gray)
        }
    }

    private func applyPendingSkinSwapPrefill() {
        guard !skinSwapPrefillHero.isEmpty,
              !skinSwapPrefillSourceSlot.isEmpty,
              !skinSwapPrefillReplacement.isEmpty else {
            if selectedHero.isEmpty, let first = heroes.first { selectedHero = first }
            return
        }
        guard let hero = heroes.first(where: {
            $0.localizedCaseInsensitiveCompare(skinSwapPrefillHero) == .orderedSame
        }) else {
            message = "Downloaded package recorded, but hero \(skinSwapPrefillHero) is not in the live replacement catalog."
            return
        }

        selectedHero = hero
        selectedSlot = skinSlots.first(where: {
            $0.localizedCaseInsensitiveCompare(skinSwapPrefillSourceSlot) == .orderedSame
        }) ?? "Other"
        if ![1000, 2000].contains(scriptOffset) {
            scriptOffset = 1000
        }

        // Wait for SwiftUI's selection observers to process the hero/slot changes
        // before applying the exact catalog match and requesting the verified ID.
        DispatchQueue.main.async {
            applyPendingReplacementPair()
            loadSkinIDSlots()
        }
    }

    private func applyPendingReplacementPair() {
        guard selectedHero.localizedCaseInsensitiveCompare(skinSwapPrefillHero) == .orderedSame,
              artworkKey(selectedSlot) == artworkKey(skinSwapPrefillSourceSlot) else { return }

        if let matchingPair = slotPairs.first(where: {
            artworkKey($0.hero) == artworkKey(skinSwapPrefillHero)
                && artworkKey($0.fromSkin) == artworkKey(skinSwapPrefillSourceSlot)
                && artworkKey($0.skin) == artworkKey(skinSwapPrefillReplacement)
        }) {
            selectedPairID = matchingPair.id
            message = "Auto-selected: \(matchingPair.hero) • \(matchingPair.fromSkin) → \(matchingPair.skin). Verify the Skin ID Slot and +\(scriptOffset) mapping below."
        } else {
            selectedPairID = ""
            message = "Downloaded \(skinSwapPrefillReplacement), but there is no exact compatible replacement entry for \(skinSwapPrefillHero) • \(skinSwapPrefillSourceSlot). No replacement was guessed."
        }
    }

    private func loadSkinIDSlots() {
        guard !selectedHero.isEmpty,
              let hero = liveHeroes.first(where: {
                  $0.name.localizedCaseInsensitiveCompare(selectedHero) == .orderedSame
              }) else { return }
        let requestedHero = hero.name
        let requestGeneration = skinIDLoadGeneration
        isLoadingSkinIDs = true
        skinIDSlots = []
        selectedSkinIDSlot = ""
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchSkinDetails(for: hero)
                await MainActor.run {
                    // A slower response for a previously selected hero must not
                    // overwrite the IDs belonging to the hero now on screen.
                    guard requestGeneration == skinIDLoadGeneration,
                          selectedHero.localizedCaseInsensitiveCompare(requestedHero) == .orderedSame else {
                        return
                    }
                    var updatedHeroes = liveHeroes
                    if let index = updatedHeroes.firstIndex(where: {
                        $0.name.localizedCaseInsensitiveCompare(requestedHero) == .orderedSame
                    }) {
                        let existing = updatedHeroes[index]
                        updatedHeroes[index] = REINJuanchoHeroCatalog.Hero(
                            id: existing.id,
                            slug: existing.slug,
                            name: existing.name,
                            gameHeroID: existing.gameHeroID,
                            portraitURL: existing.portraitURL,
                            role: existing.role,
                            lane: existing.lane,
                            skins: loaded
                        )
                        liveHeroes = updatedHeroes
                    }
                    skinIDSlots = loaded.filter { $0.sourceSkinID != nil }
                    isLoadingSkinIDs = false
                    if !skinSwapPrefillSourceSkinID.isEmpty,
                       selectedHero.localizedCaseInsensitiveCompare(skinSwapPrefillHero) == .orderedSame,
                       eligibleSkinIDSlots.contains(where: { $0.sourceSkinID == skinSwapPrefillSourceSkinID }) {
                        selectedSkinIDSlot = skinSwapPrefillSourceSkinID
                    }
                    if skinIDSlots.isEmpty {
                        message = "Walang verified numeric Skin ID Slot para sa hero na ito. Hindi puwedeng hulaan ang ID."
                    }
                }
            } catch {
                await MainActor.run {
                    guard requestGeneration == skinIDLoadGeneration,
                          selectedHero.localizedCaseInsensitiveCompare(requestedHero) == .orderedSame else {
                        return
                    }
                    isLoadingSkinIDs = false
                    skinIDSlots = []
                    message = "Hindi ma-load ang verified Skin ID Slots: \(error.localizedDescription)"
                }
            }
        }
    }

    private func loadSkinArtwork() {
        guard liveHeroes.isEmpty, !isLoadingArtwork else { return }
        isLoadingArtwork = true
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchHeroes()
                await MainActor.run {
                    liveHeroes = loaded
                    isLoadingArtwork = false
                    artworkStatus = "Official hero and skin artwork loaded from Juancho."
                    if !skinSwapPrefillHero.isEmpty {
                        applyPendingSkinSwapPrefill()
                    } else {
                        if selectedHero.isEmpty, let first = heroes.first { selectedHero = first }
                        if !selectedHero.isEmpty { loadSkinIDSlots() }
                    }
                }
            } catch {
                await MainActor.run {
                    isLoadingArtwork = false
                    artworkStatus = "Artwork catalogue unavailable. Package image or placeholder will be shown."
                }
            }
        }
    }

    private func pickerField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 10, weight: .black)).foregroundColor(accent)
            content()
                .pickerStyle(.menu)
                .tint(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(Color.black.opacity(0.30))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func downloadSelectedPair() {
        guard !isDownloading, let pair = selectedPair else { return }
        let sourceIDMatches: Bool = {
            if let packageSourceID = pair.sourceSkinID {
                return packageSourceID == selectedSkinIDSlot
            }
            return artworkKey(selectedSkinIDSlotSkin?.name ?? "") == artworkKey(pair.fromSkin)
        }()
        guard selectedSkinIDSlotSkin != nil,
              scriptSkinID != nil,
              sourceIDMatches else {
            message = "Walang verified exact source Skin ID para sa \(pair.fromSkin). Hindi gagamit ng Default ID o ibang skin slot."
            return
        }
        let remoteURL = pair.url
        guard remoteURL.scheme?.lowercased() == "https" else {
            message = "Error: invalid package URL."
            return
        }
        isDownloading = true
        message = "Downloading \(pair.hero): \(selectedSlot) → \(pair.skin)…"

        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: remoteURL)
        } catch {
            isDownloading = false
            message = "Download blocked: \(error.localizedDescription)."
            return
        }
        URLSession.shared.downloadTask(with: downloadRequest) { temporaryURL, response, error in
            func finish(_ text: String) {
                DispatchQueue.main.async {
                    isDownloading = false
                    message = text
                }
            }

            guard error == nil, let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode), let temporaryURL else {
                finish("Download failed: \(error?.localizedDescription ?? "server did not return a package").")
                return
            }

            do {
                let data = try Data(contentsOf: temporaryURL)
                guard data.count >= 4, data[0] == 0x50, data[1] == 0x4B else {
                    throw NSError(domain: "REINSkinSlots", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The source did not return a valid ZIP package."
                    ])
                }
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("SkinSlots", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safeHero = pair.hero.replacingOccurrences(of: " ", with: "-")
                let safeName = "\(safeHero)-\(selectedSlot)-to-\(pair.skin).zip"
                    .replacingOccurrences(of: "/", with: "-")
                // Keep the readable package name first; number only true duplicates.
                let baseDestination = folder.appendingPathComponent(safeName)
                var destination = baseDestination
                if FileManager.default.fileExists(atPath: baseDestination.path) {
                    let stem = baseDestination.deletingPathExtension().lastPathComponent
                    var suffix = 2
                    repeat {
                        destination = folder.appendingPathComponent("\(stem)-\(suffix).zip")
                        suffix += 1
                    } while FileManager.default.fileExists(atPath: destination.path)
                }
                try FileManager.default.copyItem(at: temporaryURL, to: destination)
                DispatchQueue.main.async {
                    isDownloading = false
                    message = "Package downloaded. Using the selected Skin ID Slot and +\(scriptOffset) offset…"
                    guard let scriptSkinID,
                          selectedSkinIDSlotSkin != nil,
                          sourceIDMatches,
                          scriptSkinID == REINScriptSkinID.resolve(sourceID: selectedSkinIDSlot, offset: scriptOffset) else {
                        message = "Hindi tugma ang exact source Skin ID at script offset. Walang conversion na sinimulan."
                        return
                    }
                    onConvert(
                        destination,
                        "\(pair.hero) - \(selectedSlot) to \(pair.skin)",
                        selectedSkinIDSlot,
                        scriptOffset,
                        selectedSkinIDSlotSkin?.name ?? selectedSlot
                    )
                }
            } catch {
                finish("Download failed: \(error.localizedDescription)")
            }
        }.resume()
    }
}