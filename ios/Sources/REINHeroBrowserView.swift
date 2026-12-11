import SwiftUI

/// MLBBDex-backed hero browser using the current public hero records:
/// portrait, role, lane and complete skin count come from one data source.
struct REINHeroBrowserView: View {
    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINLiveSkinCatalog.Hero?
    @State private var downloadedPackageURL: URL?
    @State private var downloadedPackageTitle = ""
    @State private var showDownloadedPackageShareSheet = false

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)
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

            Text("Choose a hero and download an available ZIP package. Downloads are not converted automatically.")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            if let downloadedPackageURL {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("ZIP DOWNLOADED")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                        Text(downloadedPackageTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button {
                        showDownloadedPackageShareSheet = true
                    } label: {
                        Label("SHARE ZIP", systemImage: "square.and.arrow.up")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(.white)
                            .padding(10)
                            .background(accent)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(downloadedPackageURL.lastPathComponent)
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 11))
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
                downloadedPackageURL = url
                downloadedPackageTitle = title
            }
        }
        .sheet(isPresented: $showDownloadedPackageShareSheet) {
            if let downloadedPackageURL {
                ActivityView(activityItems: [downloadedPackageURL])
            }
        }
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
    let onDownloadComplete: (URL, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var downloadingSkinID: Int?
    @State private var downloadError: String?
    @State private var skins: [REINLiveSkinCatalog.Skin] = []
    @State private var isLoadingSkins = true
    @State private var skinLoadError: String?

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private var bannerURL: URL? {
        skins.reversed().compactMap(\.imageURL).first ?? hero.portraitURL
    }

    private struct PackageCandidate {
        let url: URL
        let skin: String
        let isDirect: Bool
    }

    private func normalizedName(_ value: String) -> String {
        let aliases = ["moscov": "moskov", "mosov": "moskov", "guin": "guinevere", "lans": "lancelot"]
        return value.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map { aliases[String($0)] ?? String($0) }
            .joined(separator: " ")
    }

    private func skinMatchScore(_ target: String, _ candidate: String) -> Int {
        let ignored: Set<String> = ["to", "from", "the", "skin", "normal", "basic", "season", "elite", "nor", "s"]
        let targetWords = Set(normalizedName(target).split(separator: " ").map(String.init).filter { !ignored.contains($0) })
        let candidateWords = Set(normalizedName(candidate).split(separator: " ").map(String.init).filter { !ignored.contains($0) })
        return targetWords.intersection(candidateWords).count
    }

    /// Exact skin matches win. Otherwise use the closest available package for
    /// this same hero only. Recall, trail and map packages are never used here.
    private func packageLink(for skin: REINLiveSkinCatalog.Skin) -> (url: URL, isDirect: Bool, isApproximate: Bool)? {
        let wantedHero = normalizedName(hero.name)
        var candidates: [PackageCandidate] = []

        for entry in REINSkinCatalogData.entries
        where normalizedName(entry.hero) == wantedHero {
            guard let url = URL(string: entry.url),
                  url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased() else { continue }
            if host == "sfile.co" || host == "www.sfile.co" {
                candidates.append(PackageCandidate(url: url, skin: entry.skin, isDirect: false))
            } else if ["zip", "unity3d"].contains(url.pathExtension.lowercased()) {
                candidates.append(PackageCandidate(url: url, skin: entry.skin, isDirect: true))
            }
        }

        for entry in REINCommunityPackageCatalog.entries
        where (entry.category == "Custom Skins" || entry.category == "Vulcan Skins")
            && normalizedName(entry.hero) == wantedHero {
            guard let url = URL(string: entry.url),
                  url.scheme?.lowercased() == "https",
                  ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { continue }
            candidates.append(PackageCandidate(url: url, skin: entry.skin, isDirect: true))
        }

        for entry in REINMissnapokitaCatalog.entries
        where ["Skins", "Skin Upgrades", "Anime Skins", "Custom Skins", "Vulcan Skins"].contains(entry.category)
            && normalizedName(entry.hero) == wantedHero {
            guard let url = entry.url,
                  url.scheme?.lowercased() == "https",
                  url.pathExtension.lowercased() == "zip" else { continue }
            candidates.append(PackageCandidate(url: url, skin: entry.skin, isDirect: true))
        }

        for entry in REINMissnapokitaRepositoryCatalog.entries
        where ["Skins", "Skin Upgrades", "Anime Skins", "Custom Skins", "Vulcan Skins"].contains(entry.category)
            && normalizedName(entry.hero) == wantedHero {
            guard let url = entry.url,
                  url.scheme?.lowercased() == "https",
                  url.pathExtension.lowercased() == "zip" else { continue }
            candidates.append(PackageCandidate(url: url, skin: entry.skin, isDirect: true))
        }

        let exact = candidates.filter { normalizedName($0.skin) == normalizedName(skin.name) }
        if let match = exact.first(where: \.isDirect) ?? exact.first {
            return (match.url, match.isDirect, false)
        }

        let ranked = candidates.filter(\.isDirect).sorted {
            let left = skinMatchScore(skin.name, $0.skin)
            let right = skinMatchScore(skin.name, $1.skin)
            if left != right { return left > right }
            return $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
        }
        guard let best = ranked.first else { return nil }
        return (best.url, true, true)
    }

    private func downloadPackage(
        _ remoteURL: URL,
        title: String,
        skinID: Int
    ) {
        guard downloadingSkinID == nil else { return }
        let ext = remoteURL.pathExtension.lowercased()
        guard ext == "zip" else {
            downloadError = "Unsupported package format. Only ZIP archives are accepted."
            return
        }

        downloadingSkinID = skinID
        downloadError = nil
        URLSession.shared.downloadTask(with: remoteURL) { temporaryURL, response, error in
            func finish(_ message: String) {
                DispatchQueue.main.async {
                    downloadingSkinID = nil
                    downloadError = message
                }
            }

            guard error == nil else {
                finish("Download failed: \(error!.localizedDescription)")
                return
            }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temporaryURL else {
                finish("Download failed: the server did not return a valid package.")
                return
            }

            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
                guard size > 0 else {
                    throw NSError(domain: "REINDownload", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded package is empty."
                    ])
                }

                if ext == "zip" {
                    let handle = try FileHandle(forReadingFrom: temporaryURL)
                    let signature = handle.readData(ofLength: 4)
                    try handle.close()
                    guard signature.count >= 2,
                          signature[signature.startIndex] == 0x50,
                          signature[signature.index(after: signature.startIndex)] == 0x4B else {
                        throw NSError(domain: "REINDownload", code: 2, userInfo: [
                            NSLocalizedDescriptionKey: "The link did not return a ZIP archive. The package may have been removed or the URL may be invalid."
                        ])
                    }
                }

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let folder = documents.appendingPathComponent("REINDownloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

                let originalName = remoteURL.lastPathComponent.removingPercentEncoding ?? remoteURL.lastPathComponent
                let safeName = originalName.isEmpty ? "REIN-\(UUID().uuidString).\(ext)" : originalName
                let destination = folder.appendingPathComponent("\(UUID().uuidString)_\(safeName)")
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                guard FileManager.default.fileExists(atPath: destination.path),
                      (try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 0 else {
                    throw NSError(domain: "REINDownload", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded package could not be saved locally."
                    ])
                }

                DispatchQueue.main.async {
                    downloadingSkinID = nil
                    onDownloadComplete(destination, title)
                }
            } catch {
                finish("Could not save package: \(error.localizedDescription)")
            }
        }.resume()
    }

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [accent.opacity(0.4), Color.black.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let bannerURL {
                AsyncImage(url: bannerURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.crop.square").font(.system(size: 50)).foregroundColor(.white.opacity(0.7))
                    }
                }
            }
            LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 5) {
                Text(hero.name.uppercased()).font(.system(size: 23, weight: .black)).foregroundColor(.white)
                Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                    .font(.system(size: 10, weight: .bold)).foregroundColor(accent)
            }.padding(16)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    private func skinCard(_ skin: REINLiveSkinCatalog.Skin) -> some View {
        let package = packageLink(for: skin)
        return Button {
            guard let package else { return }
            let title = "\(hero.name) - \(skin.name)"
            if package.isDirect {
                downloadPackage(package.url, title: title, skinID: skin.id)
            } else {
                UIApplication.shared.open(package.url)
            }
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    LinearGradient(colors: [accent.opacity(0.22), Color.black.opacity(0.88)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let imageURL = skin.imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else {
                                Image(systemName: "photo").font(.system(size: 25)).foregroundColor(.gray)
                            }
                        }
                    } else {
                        Image(systemName: "photo").font(.system(size: 25)).foregroundColor(.gray)
                    }
                }
                .frame(height: 145)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                Text(skin.name).font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                    .lineLimit(2).frame(height: 32, alignment: .topLeading)
                HStack(spacing: 4) {
                    Circle().fill(package?.isDirect == true ? Color.green : (package == nil ? Color.gray : Color.orange)).frame(width: 6, height: 6)
                    Text(packageStatus(package: package, skin: skin))
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(package?.isApproximate == true ? .orange : (package?.isDirect == true ? .green : .orange))
                }
            }
            .padding(9)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(package == nil || package?.isApproximate == true || downloadingSkinID != nil)
    }

    private func packageStatus(package: (url: URL, isDirect: Bool, isApproximate: Bool)?, skin: REINLiveSkinCatalog.Skin) -> String {
        guard let package else { return "PACKAGE NOT AVAILABLE" }
        if downloadingSkinID == skin.id { return "DOWNLOADING…" }
        if package.isApproximate { return "SIMILAR PACKAGE — NOT CONVERTIBLE" }
        return package.isDirect ? "TAP TO DOWNLOAD ZIP" : "OPEN DOWNLOAD PAGE"
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    heroBanner
                    HStack {
                        Label("\(skins.count) SKINS", systemImage: "square.grid.2x2.fill")
                        Spacer()
                        Text("LIVE HERO DATA")
                    }
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.gray)
                    if isLoadingSkins {
                        HStack(spacing: 10) {
                            ProgressView().tint(accent)
                            Text("Loading skins for \(hero.name)…")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.gray)
                        }
                        .frame(maxWidth: .infinity).padding(24)
                    } else if let skinLoadError {
                        VStack(spacing: 8) {
                            Text(skinLoadError).font(.system(size: 10)).foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                            Button("RETRY") { Task { await loadSkinDetails() } }
                                .font(.system(size: 10, weight: .black)).foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity).padding(20)
                    }
                    if let downloadError {
                        Text(downloadError).font(.system(size: 10, weight: .semibold)).foregroundColor(.red)
                            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(skins) { skin in
                            skinCard(skin)
                        }
                    }
                }.padding(16)
            }
            .background(Color(red: 0.018, green: 0.012, blue: 0.038).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("CLOSE") { dismiss() }.font(.system(size: 10, weight: .black)).foregroundColor(accent)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await loadSkinDetails() }
    }

    @MainActor
    private func loadSkinDetails() async {
        guard skins.isEmpty else { return }
        isLoadingSkins = true
        skinLoadError = nil
        do {
            let loaded = try await REINLiveSkinCatalog.fetchSkinDetails(for: hero)
            skins = loaded
            if loaded.isEmpty { skinLoadError = "No skin entries were returned for this hero." }
        } catch {
            skinLoadError = "Could not load this hero's skins: \(error.localizedDescription)"
        }
        isLoadingSkins = false
    }
}
