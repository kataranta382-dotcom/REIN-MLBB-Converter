import SwiftUI

/// Normalized view model for every ZIP package shown in the local skin vault.
private struct REINVaultEntry: Identifiable {
    let id: String
    let category: String
    let hero: String
    let fromSkin: String?
    let skin: String
    let source: String
    let url: String
    let imageURL: String?
}

/// REIN's clean custom-skin vault with target-first artwork and package metadata.
/// ZIP downloads are saved locally only; this view never imports or converts them.
struct REINCustomSkinsView: View {
    @AppStorage("rein.customSkins.editableSlots.v1") private var storedUserSlots = "[]"
    @State private var showingSlotManager = false
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var downloadingID: String?
    @State private var downloadedIDs: Set<String> = []
    @State private var statusMessage = ""
    @State private var heroArtworkByKey: [String: URL] = [:]
    @State private var liveHeroesByKey: [String: REINJuanchoHeroCatalog.Hero] = [:]
    @State private var liveSkinArtworkByKey: [String: URL] = [:]
    @State private var liveSkinArtworkByTier: [String: URL] = [:]
    @State private var loadedSkinDetailHeroes: Set<String> = []
    @State private var loadingSkinDetailHeroes: Set<String> = []
    @State private var cachedEntries: [REINVaultEntry] = []
    @State private var displayedEntryLimit = 60

    private let red = Color(red: 0.96, green: 0.76, blue: 0.29)
    private let darkPanel = Color(red: 0.045, green: 0.105, blue: 0.22)

    // Keep the full category catalogue available; only the four common filters
    // are shown directly so the browser stays uncluttered on a phone screen.
    private let categories = ["All", "Skin Slots", "Skin Upgrades", "Custom Skins", "Skins", "Vulcan Skins", "Meme Skins", "Suggested Skins", "Backup Slots", "Radiant Kits", "My Slots"]
    private let primaryFilters: [(title: String, category: String)] = [
        ("ALL", "All"),
        ("SKINS", "Skins"),
        ("CUSTOM", "Custom Skins"),
        ("MEME", "Meme Skins"),
        ("SUGGESTED", "Suggested Skins")
    ]
    private let moreCategories = ["Skin Upgrades", "Vulcan Skins", "Skin Slots", "Backup Slots", "Radiant Kits", "My Slots"]

    private func buildAllEntries() -> [REINVaultEntry] {
        let communityEntries = REINCommunityPackageCatalog.entries.map { item in
            let mapping = REINSkinPackageMapping.pair(
                url: URL(string: item.url),
                hero: item.hero,
                skin: item.skin,
                explicitFrom: item.fromSkin
            )
            return REINVaultEntry(
                id: item.id,
                category: item.category,
                hero: item.hero,
                fromSkin: mapping?.from ?? item.fromSkin,
                skin: mapping?.to ?? item.skin,
                source: item.source,
                url: item.url,
                imageURL: item.imageURL
            )
        }
        let masterkitEntries = REINJuanchoMasterKitCatalog.entries.map { item in
            REINVaultEntry(
                id: item.id,
                category: item.category,
                hero: item.hero,
                fromSkin: item.fromSkin,
                skin: item.skin,
                source: item.source,
                url: item.url,
                imageURL: item.imageURL
            )
        }
        // Include the indexed Tin0521/community ZIP archive in the vault as a
        // separate Skin Upgrades filter. It retains the actual base → target
        // mapping and exact source URL; no package is imported or auto-converted.
        let repositoryPackages: [REINVaultEntry] = REINMissnapokitaRepositoryCatalog.entries.compactMap { item in
            guard let url = item.url,
                  url.scheme?.lowercased() == "https",
                  URL(fileURLWithPath: url.path).pathExtension.lowercased() == "zip" else { return nil }
            let mapping = REINSkinPackageMapping.pair(
                url: url,
                hero: item.hero,
                skin: item.skin,
                explicitFrom: item.fromSkin
            )
            return REINVaultEntry(
                id: "repository-\(item.id.uuidString)",
                category: item.category == "Skins" ? "Skin Upgrades" : item.category,
                hero: item.hero,
                fromSkin: mapping?.from ?? item.fromSkin,
                skin: mapping?.to ?? item.skin,
                source: item.source,
                url: url.absoluteString,
                imageURL: item.imageURL?.absoluteString
            )
        }
        let skinSlots: [REINVaultEntry] = REINExternalCatalogData.entries.compactMap { item in
            guard item.category == "Skins", let url = item.url else { return nil }
            let mapping = REINSkinPackageMapping.pair(
                url: url,
                hero: item.hero,
                skin: item.skin,
                explicitFrom: item.fromSkin
            )
            return .init(
                id: "skin-slot-\(item.id.uuidString)",
                category: "Skin Slots",
                hero: item.hero,
                fromSkin: mapping?.from ?? item.fromSkin,
                skin: mapping?.to ?? item.skin,
                source: item.source,
                url: url.absoluteString,
                imageURL: item.imageURL?.absoluteString
            )
        }

        let mySlots: [REINUserCustomSkinSlot] = {
            guard let data = storedUserSlots.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([REINUserCustomSkinSlot].self, from: data) else { return [] }
            return decoded
        }()
        let savedSlotEntries: [REINVaultEntry] = mySlots.compactMap { slot in
            guard let rawURL = slot.downloadURL,
                  let url = URL(string: rawURL),
                  url.scheme?.lowercased() == "https",
                  URL(fileURLWithPath: url.path).pathExtension.lowercased() == "zip" else { return nil }
            return .init(
                id: "my-slot-\(slot.id)",
                category: "My Slots",
                hero: slot.hero,
                fromSkin: nil,
                skin: slot.skin,
                source: "MY EDITABLE SLOTS",
                url: url.absoluteString,
                imageURL: slot.imageURL
            )
        }

        let combined = communityEntries
            + masterkitEntries
            + repositoryPackages
            + skinSlots
            + savedSlotEntries
        var seen = Set<String>()
        return combined
            .filter { entry in
                let key = [
                    entry.category.lowercased(),
                    entry.hero.lowercased(),
                    entry.fromSkin?.lowercased() ?? "",
                    entry.skin.lowercased(),
                    entry.url.lowercased()
                ].joined(separator: "|")
                return seen.insert(key).inserted
            }
            .sorted {
                if $0.hero.localizedCaseInsensitiveCompare($1.hero) != .orderedSame {
                    return $0.hero.localizedCaseInsensitiveCompare($1.hero) == .orderedAscending
                }
                return $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
            }
    }

    private func rebuildEntryCache() {
        cachedEntries = buildAllEntries()
    }

    private var visibleEntries: [REINVaultEntry] {
        cachedEntries.filter { entry in
            let matchesCategory = selectedCategory == "All" || entry.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || entry.hero.localizedCaseInsensitiveContains(query)
                || entry.skin.localizedCaseInsensitiveContains(query)
                || (entry.fromSkin?.localizedCaseInsensitiveContains(query) ?? false)
                || entry.source.localizedCaseInsensitiveContains(query)
                || packageFilename(for: entry).localizedCaseInsensitiveContains(query)
            return matchesCategory && matchesSearch
        }
    }

    private var moreFilterLabel: String {
        switch selectedCategory {
        case "Skin Upgrades": return "UPGRADES"
        case "Vulcan Skins": return "VULCAN"
        case "Skin Slots": return "SLOTS"
        case "Backup Slots": return "BACKUP"
        case "Radiant Kits": return "RADIANT"
        case "My Slots": return "MY SLOTS"
        default: return "MORE"
        }
    }

    var body: some View {
        let visible = visibleEntries
        let displayed = Array(visible.prefix(displayedEntryLimit))
        return VStack(alignment: .leading, spacing: 13) {
            header
            searchField
            categoryFilters

            HStack(alignment: .center) {
                Text("\(visible.count) PACKAGES")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(red)
                Spacer()
                Label("ZIP DOWNLOAD ONLY", systemImage: "arrow.down.to.line")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundColor(.white.opacity(0.62))
            }
            .padding(.horizontal, 2)

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(statusMessage.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.28))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if visible.isEmpty {
                emptyState
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    alignment: .center,
                    spacing: 11
                ) {
                    ForEach(displayed) { entry in
                        packageCard(entry)
                    }
                }
            }

            if displayed.count < visible.count {
                Button {
                    displayedEntryLimit = min(displayedEntryLimit + 60, visible.count)
                } label: {
                    Text("LOAD MORE  •  SHOWING \(displayed.count) OF \(visible.count)")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(red)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
            }

            Text("ZIP files are saved to Documents/CustomSkins. Nothing is imported into the converter automatically. Catalog labels are separate from in-game Skin ID Slots.")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(red: 0.035, green: 0.075, blue: 0.15), Color(red: 0.012, green: 0.025, blue: 0.055)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .onAppear {
            rebuildEntryCache()
            loadHeroArtwork()
        }
        .onChange(of: searchText) { _ in
            displayedEntryLimit = 60
        }
        .onChange(of: selectedCategory) { _ in
            displayedEntryLimit = 60
        }
        .onChange(of: storedUserSlots) { _ in
            rebuildEntryCache()
        }
        .sheet(isPresented: $showingSlotManager) {
            REINCustomSkinSlotsManager()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .fill(red.opacity(0.16))
                    .frame(width: 42, height: 42)
                Image(systemName: "flame.fill")
                    .font(.system(size: 19, weight: .black))
                    .foregroundColor(red)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("REIN SKIN VAULT")
                    .font(.system(size: 16, weight: .black))
                    .foregroundColor(.white)
                Text("COMMUNITY SKIN PACKAGES")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }

            Spacer(minLength: 3)

            Button {
                showingSlotManager = true
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .bold))
                    Text("EDIT SLOTS")
                        .font(.system(size: 7, weight: .black))
                }
                .foregroundColor(.white)
                .frame(width: 66, height: 42)
                .background(red.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(red.opacity(0.55), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(red.opacity(0.9))
            TextField("Search hero or skin...", text: $searchText)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color.black.opacity(0.38))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.075), lineWidth: 1))
    }

    private var categoryFilters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(0..<primaryFilters.count, id: \.self) { index in
                    let filter = primaryFilters[index]
                    filterChip(filter.title, selected: selectedCategory == filter.category) {
                        selectedCategory = filter.category
                    }
                }

                Menu {
                    ForEach(moreCategories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            if selectedCategory == category {
                                Label(category, systemImage: "checkmark")
                            } else {
                                Text(category)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(moreFilterLabel)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7, weight: .black))
                    }
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(moreCategories.contains(selectedCategory) ? .white : .gray)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(moreCategories.contains(selectedCategory) ? red.opacity(0.82) : Color.white.opacity(0.07))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(moreCategories.contains(selectedCategory) ? red : Color.white.opacity(0.08), lineWidth: 1))
                }
            }
        }
    }

    private func filterChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 8, weight: .black))
                .foregroundColor(selected ? .white : .gray)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(selected ? red : Color.white.opacity(0.07))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(selected ? red.opacity(0.9) : Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(red)
            Text("NO SKINS FOUND")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(.white)
            Text("Try another search or category.")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .background(darkPanel)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    private func packageCard(_ entry: REINVaultEntry) -> some View {
        let hasDirectZIP = directZIPURL(for: entry) != nil
        return VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topLeading) {
                if let imageURL = packageArtworkURL(for: entry) {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        case .empty:
                            ZStack {
                                artworkPlaceholder
                                ProgressView().tint(red)
                            }
                        case .failure:
                            artworkPlaceholder
                        @unknown default:
                            artworkPlaceholder
                        }
                    }
                } else {
                    artworkPlaceholder
                }

                LinearGradient(
                    colors: [.clear, Color.black.opacity(0.38)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                Text(categoryLabel(entry.category))
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.76))
                    .clipShape(Capsule())
                    .padding(8)
            }
            .frame(height: 142)
            .frame(maxWidth: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text(entry.hero.uppercased())
                .font(.system(size: 8, weight: .black))
                .foregroundColor(red)
                .lineLimit(1)

            Text(entry.fromSkin.map { "\($0) → \(entry.skin)" } ?? entry.skin)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 31, alignment: .topLeading)

            Text(packageFilename(for: entry))
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundColor(red.opacity(0.95))
                .lineLimit(2)

            Button {
                downloadZIP(entry)
            } label: {
                HStack(spacing: 5) {
                    if downloadingID == entry.id {
                        ProgressView().tint(.white).scaleEffect(0.72)
                    } else {
                        Image(systemName: hasDirectZIP
                            ? (downloadedIDs.contains(entry.id) ? "checkmark" : "arrow.down.to.line")
                            : "xmark.circle")
                            .font(.system(size: 9, weight: .black))
                    }
                    Text(downloadingID == entry.id
                        ? "SAVING…"
                        : (downloadedIDs.contains(entry.id) ? "DOWNLOADED" : (hasDirectZIP ? "DOWNLOAD ZIP" : "ZIP UNAVAILABLE")))
                        .font(.system(size: 8, weight: .black))
                }
                .foregroundColor(hasDirectZIP ? (downloadedIDs.contains(entry.id) ? .white : .black) : .gray)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(downloadedIDs.contains(entry.id) ? Color.green.opacity(0.55) : (hasDirectZIP ? red : Color.gray.opacity(0.16)))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!hasDirectZIP || downloadingID != nil)
            .opacity(!hasDirectZIP ? 0.65 : (downloadingID == nil || downloadingID == entry.id ? 1 : 0.55))
        }
        .padding(9)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .task(id: normalizedKey(entry.hero) + "|" + normalizedKey(entry.skin)) {
            await loadTargetSkinArtwork(for: entry)
        }
    }

    private func normalizedKey(_ value: String) -> String {
        let raw = value.lowercased().filter { $0.isLetter || $0.isNumber }
        let aliases = [
            "moscov": "moskov",
            "mosov": "moskov",
            "guin": "guinevere",
            "lans": "lancelot"
        ]
        return aliases[raw] ?? raw
    }

    private func packageFilename(for entry: REINVaultEntry) -> String {
        if let url = directZIPURL(for: entry) {
            let originalName = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
            if !originalName.isEmpty, originalName.lowercased().hasSuffix(".zip") {
                return originalName
            }
        }

        let pair: String
        if let fromSkin = entry.fromSkin?.trimmingCharacters(in: .whitespacesAndNewlines),
           !fromSkin.isEmpty {
            pair = "\(fromSkin)-to-\(entry.skin)"
        } else if let range = entry.skin.range(of: " to ", options: [.caseInsensitive]) {
            let from = entry.skin[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            let to = entry.skin[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
            pair = from.isEmpty || to.isEmpty ? entry.skin : "\(from)-to-\(to)"
        } else {
            pair = entry.skin
        }
        let safe = pair
            .replacingOccurrences(of: "&", with: " and ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        return "\(safe.isEmpty ? "REIN-Skin-Package" : safe).zip"
    }

    private func packageArtworkURL(for entry: REINVaultEntry) -> URL? {
        let heroKey = normalizedKey(entry.hero)
        let targetKey = heroKey + "|" + normalizedKey(entry.skin)
        // Exact target-skin artwork always wins over a possibly inherited
        // source-slot thumbnail attached to an upgrade ZIP.
        if let targetArtwork = liveSkinArtworkByKey[targetKey] {
            return targetArtwork
        }
        if let targetTierArtwork = liveSkinArtworkByTier[targetKey] {
            return targetTierArtwork
        }
        if let indexedArtwork = REINExternalArtworkSources.skinArtwork(hero: entry.hero, skin: entry.skin) {
            return indexedArtwork
        }
        if entry.fromSkin == nil,
           let raw = entry.imageURL,
           let url = URL(string: raw),
           url.scheme?.lowercased() == "https",
           url.host != nil {
            return url
        }
        return heroArtworkByKey[normalizedKey(entry.hero)]
    }

    @MainActor
    private func loadTargetSkinArtwork(for entry: REINVaultEntry) async {
        let heroKey = normalizedKey(entry.hero)
        let imageKey = heroKey + "|" + normalizedKey(entry.skin)
        if liveSkinArtworkByKey[imageKey] != nil || loadedSkinDetailHeroes.contains(heroKey) {
            return
        }
        guard !loadingSkinDetailHeroes.contains(heroKey) else { return }
        loadingSkinDetailHeroes.insert(heroKey)
        defer { loadingSkinDetailHeroes.remove(heroKey) }

        do {
            if liveHeroesByKey[heroKey] == nil {
                let heroes = try await REINJuanchoHeroCatalog.fetchHeroes()
                liveHeroesByKey = Dictionary(
                    heroes.map { (normalizedKey($0.name), $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                if heroArtworkByKey.isEmpty {
                    heroArtworkByKey = Dictionary(
                        heroes.compactMap { hero -> (String, URL)? in
                            guard let url = hero.portraitURL else { return nil }
                            return (normalizedKey(hero.name), url)
                        },
                        uniquingKeysWith: { first, _ in first }
                    )
                }
            }
            guard let liveHero = liveHeroesByKey[heroKey] else {
                loadedSkinDetailHeroes.insert(heroKey)
                return
            }
            let skins = try await REINJuanchoHeroCatalog.fetchSkinDetails(for: liveHero)
            for skin in skins {
                guard let image = skin.imageURL else { continue }
                let key = heroKey + "|" + normalizedKey(skin.name)
                liveSkinArtworkByKey[key] = image
                let tierKey = heroKey + "|" + normalizedKey(skin.type)
                if !normalizedKey(skin.type).isEmpty, liveSkinArtworkByTier[tierKey] == nil {
                    liveSkinArtworkByTier[tierKey] = image
                }
            }
            loadedSkinDetailHeroes.insert(heroKey)
        } catch {
            // Keep the valid source thumbnail/portrait fallback; do not block
            // the package list or repeat a failing request on every card redraw.
            loadedSkinDetailHeroes.insert(heroKey)
        }
    }

    private func loadHeroArtwork() {
        guard heroArtworkByKey.isEmpty else { return }
        Task {
            do {
                // This is an honest hero-portrait fallback, not a claim that the
                // custom replacement has exact matching artwork.
                let heroes = try await REINJuanchoHeroCatalog.fetchHeroes()
                let artwork = Dictionary(
                    heroes.compactMap { hero -> (String, URL)? in
                        guard let url = hero.portraitURL else { return nil }
                        return (normalizedKey(hero.name), url)
                    },
                    uniquingKeysWith: { first, _ in first }
                )
                await MainActor.run {
                    heroArtworkByKey = artwork
                }
            } catch {
                await MainActor.run {
                    if statusMessage.isEmpty {
                        statusMessage = "Hero portrait fallback unavailable while offline. Source artwork previews remain available."
                    }
                }
            }
        }
    }

    private func categoryLabel(_ category: String) -> String {
        switch category {
        case "Skin Upgrades": return "UPGRADE"
        case "Custom Skins": return "CUSTOM"
        case "Meme Skins": return "MEME"
        case "Suggested Skins": return "SUGGESTED"
        case "Vulcan Skins": return "VULCAN"
        case "Skin Slots": return "SLOT"
        case "Backup Slots": return "BACKUP"
        case "My Slots": return "MY SLOT"
        default: return category.uppercased()
        }
    }

    private var artworkPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.22, blue: 0.38), Color.black.opacity(0.86)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "person.crop.square")
                .font(.system(size: 31, weight: .light))
                .foregroundColor(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func directZIPURL(for entry: REINVaultEntry) -> URL? {
        guard let remoteURL = URL(string: entry.url),
              remoteURL.scheme?.lowercased() == "https",
              remoteURL.host != nil,
              remoteURL.pathExtension.lowercased() == "zip" else { return nil }
        return remoteURL
    }

    private func downloadZIP(_ entry: REINVaultEntry) {
        guard let remoteURL = directZIPURL(for: entry),
              downloadingID == nil else { return }

        downloadingID = entry.id
        statusMessage = "Downloading \(entry.hero) — \(entry.skin)…"

        Task {
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: remoteURL)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }

                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let packageSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
                guard packageSize > 0, packageSize <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINCustomSkins", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded ZIP is empty or exceeds the 1 GiB safety limit."
                    ])
                }

                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = handle.readData(ofLength: 4)
                try handle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINCustomSkins", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "The source did not return a ZIP archive."
                    ])
                }

                let manager = FileManager.default
                let folder = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("CustomSkins", isDirectory: true)
                try manager.createDirectory(at: folder, withIntermediateDirectories: true)

                let baseName = packageFilename(for: entry)
                let destination = folder.appendingPathComponent(baseName)
                let finalDestination: URL
                if manager.fileExists(atPath: destination.path) {
                    let stem = destination.deletingPathExtension().lastPathComponent
                    let shortID = String(entry.id.suffix(8))
                    let withID = folder.appendingPathComponent("\(stem)-\(shortID).zip")
                    finalDestination = manager.fileExists(atPath: withID.path)
                        ? folder.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(8)).zip")
                        : withID
                } else {
                    finalDestination = destination
                }
                // Never delete an earlier package when two entries share a display name.
                try manager.moveItem(at: temporaryURL, to: finalDestination)

                await MainActor.run {
                    downloadingID = nil
                    downloadedIDs.insert(entry.id)
                    statusMessage = "ZIP saved to Documents/CustomSkins/\(finalDestination.lastPathComponent). Ready for manual selection in the converter."
                }
            } catch {
                await MainActor.run {
                    downloadingID = nil
                    statusMessage = "Download failed: \(error.localizedDescription)"
                }
            }
        }
    }
}
