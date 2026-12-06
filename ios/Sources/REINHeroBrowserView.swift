import SwiftUI

/// MLBBDex-backed hero browser using the current public hero records:
/// portrait, role, lane and complete skin count come from one data source.
struct REINHeroBrowserView: View {
    let onSelectSkin: (URL, String) -> Void

    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINLiveSkinCatalog.Hero?
    @State private var isDownloadingPackage = false
    @State private var packageDownloadStatus: String?

    private let accent = Color(red: 0.92, green: 0.055, blue: 0.095)
    private let panel = Color(red: 0.055, green: 0.045, blue: 0.055)
    private let roles = ["All", "Tank", "Fighter", "Assassin", "Mage", "Marksman", "Support", "Other"]

    private var filteredHeroes: [REINLiveSkinCatalog.Hero] {
        heroes.filter { hero in
            let roleTokens = hero.role.split(whereSeparator: { $0.isWhitespace || $0 == "/" })
            let roleMatch = selectedRole == "All" || roleTokens.contains { String($0).localizedCaseInsensitiveCompare(selectedRole) == .orderedSame }
            let queryMatch = searchText.isEmpty
                || hero.name.localizedCaseInsensitiveContains(searchText)
            return roleMatch && queryMatch
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HEROES", systemImage: "person.3.fill")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(filteredHeroes.count) / \(heroes.count)")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.72))
            }

            Text("Choose a hero, then select an available skin package to download and convert.")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            if isDownloadingPackage || packageDownloadStatus != nil {
                HStack(spacing: 8) {
                    if isDownloadingPackage { ProgressView().tint(accent) }
                    Text(packageDownloadStatus ?? "Preparing package…")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(isDownloadingPackage ? accent : .gray)
                        .lineLimit(2)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search heroes", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 11))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(roles, id: \.self) { role in
                        Button { selectedRole = role } label: {
                            Text(role.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedRole == role ? .white : .gray)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(selectedRole == role ? accent : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if isLoading && heroes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().tint(accent)
                    Text("Loading live heroes…")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(28)
            } else if let loadError, heroes.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("Could not load the live hero list")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text(loadError)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                    Button("RETRY") { loadHeroes() }
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(accent)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            } else if filteredHeroes.isEmpty {
                Text("No heroes match your search.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredHeroes) { hero in
                        Button { selectedHero = hero } label: {
                            HStack(spacing: 12) {
                                heroPortrait(hero)
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hero.name)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(accent)
                                        .lineLimit(1)
                                    Text("\(hero.skins.count) SKINS")
                                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.gray)
                                }

                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.gray)
                            }
                            .padding(10)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !heroes.isEmpty {
                HStack {
                    Text("LIVE HERO DATA")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.gray)
                    Spacer()
                    Button {
                        loadHeroes()
                    } label: {
                        Label("REFRESH", systemImage: "arrow.clockwise")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading)
                }
            }
        }
        .onAppear {
            if heroes.isEmpty { loadHeroes() }
        }
        .sheet(item: $selectedHero) { hero in
            REINHeroDetailSheet(hero: hero) { url, title in
                selectedHero = nil
                downloadPackageAndConvert(url, title: title)
            }
        }
    }

    /// Download the selected remote package into app Documents before starting
    /// conversion. The converter only accepts a local file URL, never a web URL.
    private func downloadPackageAndConvert(_ remoteURL: URL, title: String) {
        guard !isDownloadingPackage else { return }
        let fileExtension = remoteURL.pathExtension.lowercased()
        guard fileExtension == "zip" || fileExtension == "unity3d" else {
            packageDownloadStatus = "This entry is not a direct ZIP or Unity bundle."
            return
        }

        isDownloadingPackage = true
        packageDownloadStatus = "Downloading \\(title)…"
        URLSession.shared.downloadTask(with: remoteURL) { temporaryURL, response, error in
            if let error {
                DispatchQueue.main.async {
                    isDownloadingPackage = false
                    packageDownloadStatus = "Download failed: \\(error.localizedDescription)"
                }
                return
            }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                DispatchQueue.main.async {
                    isDownloadingPackage = false
                    packageDownloadStatus = "Download failed: server returned an invalid response."
                }
                return
            }

            do {
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let proposedName = remoteURL.lastPathComponent.isEmpty
                    ? "REIN-\\(UUID().uuidString).\\(fileExtension)"
                    : remoteURL.lastPathComponent
                let baseURL = folder.appendingPathComponent(proposedName)
                let destination: URL
                if FileManager.default.fileExists(atPath: baseURL.path) {
                    destination = folder.appendingPathComponent(
                        "\\(baseURL.deletingPathExtension().lastPathComponent)-\\(UUID().uuidString.prefix(8)).\\(fileExtension)"
                    )
                } else {
                    destination = baseURL
                }
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                DispatchQueue.main.async {
                    isDownloadingPackage = false
                    packageDownloadStatus = "Package downloaded. Starting conversion…"
                    onSelectSkin(destination, title)
                }
            } catch {
                DispatchQueue.main.async {
                    isDownloadingPackage = false
                    packageDownloadStatus = "Could not save package: \\(error.localizedDescription)"
                }
            }
        }.resume()
    }

    @ViewBuilder
    private func heroPortrait(_ hero: REINLiveSkinCatalog.Hero) -> some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.35), Color.black.opacity(0.9)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let url = hero.portraitURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.crop.square")
                            .font(.system(size: 25))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            } else {
                Image(systemName: "person.crop.square")
                    .font(.system(size: 25))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .clipped()
    }

    private func loadHeroes() {
        guard !isLoading else { return }
        isLoading = true
        loadError = nil
        Task {
            do {
                let loaded = try await REINLiveSkinCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    loadError = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}


/// Hero detail sheet with the complete MLBBDex per-hero skin gallery.
private struct REINHeroDetailSheet: View {
    let hero: REINLiveSkinCatalog.Hero
    let onSelectSkin: (URL, String) -> Void
    @State private var selectedBaseSkin = ""
    @Environment(\.dismiss) private var dismiss

    private let accent = Color(red: 0.92, green: 0.055, blue: 0.095)
    private let panel = Color(red: 0.055, green: 0.045, blue: 0.055)
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private var bannerURL: URL? {
        hero.skins.reversed().compactMap(\.imageURL).first ?? hero.portraitURL
    }

    private func normalizedSkinLabel(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    /// Uses the skin's own artwork first, then a matching package thumbnail,
    /// and finally the hero portrait so the gallery does not show empty photo tiles.
    private func artworkURL(for skin: REINLiveSkinCatalog.Skin) -> URL? {
        if let imageURL = skin.imageURL { return imageURL }
        let heroKey = normalizedSkinLabel(hero.name)
        let skinKey = normalizedSkinLabel(skin.name)
        let packageArtwork = REINSkinCatalogData.entries.first(where: {
            normalizedSkinLabel($0.hero) == heroKey
                && normalizedSkinLabel($0.skin) == skinKey
                && $0.imageURL != nil
        }).flatMap { URL(string: $0.imageURL ?? "") }
        return packageArtwork ?? hero.portraitURL
    }

    /// Source-skin choices come from package metadata. Default/base is preferred.
    private var baseSkinOptions: [String] {
        let values = REINSkinCatalogData.entries.compactMap { entry -> String? in
            guard normalizedSkinLabel(entry.hero) == normalizedSkinLabel(hero.name),
                  let source = entry.fromSkin?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !source.isEmpty else { return nil }
            return source
        }
        return Array(Set(values)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private func defaultBaseSkin(in options: [String]) -> String {
        for preferred in ["Basic", "Normal", "Default"] {
            if let match = options.first(where: { normalizedSkinLabel($0) == normalizedSkinLabel(preferred) }) {
                return match
            }
        }
        return options.first ?? ""
    }

    /// Match FROM and TO skin. Previously fromSkin was ignored, so a package
    /// such as Elite-to-Collector could be selected for a default-to-Collector
    /// request and produce a valid patch for the wrong base skin.
    private func packageLink(for skin: REINLiveSkinCatalog.Skin) -> (url: URL, isDirect: Bool, isSearch: Bool)? {
        let selectedBase = normalizedSkinLabel(selectedBaseSkin)
        guard !selectedBase.isEmpty else { return nil }
        let matches = REINSkinCatalogData.entries.compactMap { entry -> (url: URL, isDirect: Bool, isSearch: Bool)? in
            let sameHero = normalizedSkinLabel(entry.hero) == normalizedSkinLabel(hero.name)
            guard let sourceSkin = entry.fromSkin,
                  normalizedSkinLabel(sourceSkin) == selectedBase else { return nil }
            let packageSkin = normalizedSkinLabel(entry.skin)
            let selectedSkin = normalizedSkinLabel(skin.name)
            let isBeatrixSkyForceMaverick = normalizedSkinLabel(hero.name) == "beatrix"
                && selectedSkin == "skyforcemaverick"
            let sameSkin = packageSkin == selectedSkin
                || (!skin.type.isEmpty && normalizedSkinLabel(skin.type) != "skin"
                    && packageSkin == normalizedSkinLabel(skin.type))
                || (isBeatrixSkyForceMaverick && packageSkin == "fmvp")
            guard sameHero && sameSkin,
                  let url = URL(string: entry.url),
                  url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased() else { return nil }
            let ext = url.pathExtension.lowercased()
            guard ext == "zip" || ext == "unity3d",
                  host != "sfile.co", host != "www.sfile.co" else { return nil }
            return (url, true, false)
        }
        return matches.first
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(
                            colors: [accent.opacity(0.4), Color.black.opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        if let bannerURL {
                            AsyncImage(url: bannerURL) { phase in
                                if let image = phase.image {
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } else {
                                    Image(systemName: "person.crop.square")
                                        .font(.system(size: 50))
                                        .foregroundColor(.white.opacity(0.7))
                                }
                            }
                        }
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.82)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hero.name.uppercased())
                                .font(.system(size: 23, weight: .black))
                                .foregroundColor(.white)
                            Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(accent)
                        }
                        .padding(16)
                    }
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 15))

                    HStack {
                        Label("\(hero.skins.count) SKINS", systemImage: "square.grid.2x2.fill")
                        Spacer()
                        Text("LIVE HERO DATA")
                    }
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.gray)

                    if !baseSkinOptions.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("REPLACE FROM")
                                .font(.system(size: 10, weight: .black))
                                .foregroundColor(.gray)
                            Picker("Source skin", selection: $selectedBaseSkin) {
                                ForEach(baseSkinOptions, id: \.self) { source in
                                    Text(source).tag(source)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(accent)
                            Text("Default/base is selected automatically when available. Packages are matched by both source and target skin.")
                                .font(.system(size: 9))
                                .foregroundColor(.gray)
                        }
                        .padding(12)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .onAppear {
                            if !baseSkinOptions.contains(where: { normalizedSkinLabel($0) == normalizedSkinLabel(selectedBaseSkin) }) {
                                selectedBaseSkin = defaultBaseSkin(in: baseSkinOptions)
                            }
                        }
                    } else {
                        Text("No source-skin package metadata is available for this hero.")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    }

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(hero.skins) { skin in
                            let package = packageLink(for: skin)
                            Button {
                                if let package, package.isDirect {
                                    let title = "\(hero.name) - \(selectedBaseSkin) to \(skin.name)"
                                    onSelectSkin(package.url, title)
                                }
                            } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                ZStack {
                                    LinearGradient(
                                        colors: [accent.opacity(0.22), Color.black.opacity(0.88)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    if let imageURL = artworkURL(for: skin) {
                                        AsyncImage(url: imageURL) { phase in
                                            if let image = phase.image {
                                                image.resizable().scaledToFit()
                                            } else {
                                                Image(systemName: "photo")
                                                    .font(.system(size: 25))
                                                    .foregroundColor(.gray)
                                            }
                                        }
                                    } else {
                                        Image(systemName: "photo")
                                            .font(.system(size: 25))
                                            .foregroundColor(.gray)
                                    }
                                }
                                .frame(height: 145)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                                Text(skin.name)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(2)
                                    .frame(height: 32, alignment: .topLeading)

                                Text("SKIN RECORD ID  •  \(skin.id)")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundColor(accent)
                                    .lineLimit(1)

                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(package?.isDirect == true ? Color.green : (package == nil ? Color.gray : Color.orange))
                                        .frame(width: 6, height: 6)
                                    Text(package?.isDirect == true
                                         ? "TAP TO DOWNLOAD & CONVERT"
                                         : "PACKAGE NOT AVAILABLE")
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundColor(package?.isDirect == true ? .green : .gray)
                                }
                            }
                            .padding(9)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                            )
                            }
                            .buttonStyle(.plain)
                            .disabled(package?.isDirect != true)
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(red: 0.018, green: 0.012, blue: 0.038).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("CLOSE") { dismiss() }
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
