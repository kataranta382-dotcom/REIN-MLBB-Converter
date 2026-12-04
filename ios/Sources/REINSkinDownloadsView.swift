import SwiftUI

/// A user-managed catalogue of external skin download links.
/// REIN does not host or redistribute MLBB game assets.
struct REINSkinDownloadsView: View {
    @AppStorage("rein.skinDownloads.catalog.v1") private var savedCatalog = "[]"
    @State private var entries: [SkinDownload] = []
    @State private var searchText = ""
    @State private var showingAddForm = false
    @State private var heroName = ""
    @State private var skinName = ""
    @State private var downloadURL = ""
    @State private var version = ""
    @State private var formError: String?

    private let accent = Color(red: 1, green: 0.12, blue: 0.20)
    private let panel = Color(red: 0.085, green: 0.085, blue: 0.11)

    private var filteredEntries: [SkinDownload] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return entries }
        return entries.filter {
            $0.hero.localizedCaseInsensitiveContains(query)
                || $0.skin.localizedCaseInsensitiveContains(query)
                || $0.version.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Label("MLBB SKIN DOWNLOADS", systemImage: "arrow.down.circle.fill")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(accent)
                Text("Save trusted external download links, search your catalogue, then open a link to download the file.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("COMMUNITY SOURCES")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.gray)
                Text("Browse external skin and map collections. These links open the original GitHub repositories; files are not hosted by REIN.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                ForEach(communitySources) { source in
                    Link(destination: source.url) {
                        HStack(spacing: 11) {
                            AsyncImage(url: source.previewURL) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    ZStack {
                                        Color.white.opacity(0.08)
                                        Image(systemName: source.icon)
                                            .font(.system(size: 22, weight: .semibold))
                                            .foregroundColor(accent)
                                    }
                                }
                            }
                            .frame(width: 68, height: 68)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(source.title)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                Text(source.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundColor(.gray)
                                Text("OPEN COLLECTION")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundColor(accent)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.gray)
                        }
                        .padding(10)
                        .background(panel)
                        .cornerRadius(10)
                    }
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero or skin", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .padding(12)
            .background(panel)
            .cornerRadius(10)

            Button {
                showingAddForm.toggle()
                formError = nil
            } label: {
                Label(showingAddForm ? "CLOSE ADD FORM" : "ADD DOWNLOAD LINK",
                      systemImage: showingAddForm ? "xmark" : "plus.circle.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(accent)
                    .cornerRadius(11)
            }
            .buttonStyle(.plain)

            if showingAddForm {
                addForm
            }

            HStack {
                Text("SAVED LINKS")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.gray)
                Spacer()
                Text("\(entries.count) ITEM(S)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
            }

            if filteredEntries.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "shippingbox")
                        .font(.system(size: 28))
                        .foregroundColor(.gray)
                    Text(entries.isEmpty ? "No skin links added yet" : "No matching skins")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Text(entries.isEmpty
                         ? "Add a verified download URL to build your REIN skin list. No unofficial game files are bundled with the app."
                         : "Try another hero or skin name.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(panel)
                .cornerRadius(13)
            } else {
                ForEach(filteredEntries) { item in
                    skinCard(item)
                }
            }

            Text("Downloads open external websites. Only add links to files you own or are authorized to download. REIN does not verify third-party files or modify MLBB accounts.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .onAppear(perform: loadCatalog)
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
            TextField("Direct or webpage download URL (https://…)", text: $downloadURL)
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
        .background(panel)
        .cornerRadius(12)
    }

    private var catalogField: some TextFieldStyle {
        RoundedBorderTextFieldStyle()
    }

    private func skinCard(_ item: SkinDownload) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.hero.uppercased())
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(accent)
                    Text(item.skin)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    if !item.version.isEmpty {
                        Text(item.version)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.gray)
                    }
                }
                Spacer()
                Button {
                    removeEntry(item)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.gray)
                        .padding(8)
                }
                .buttonStyle(.plain)
            }

            Link(destination: item.url) {
                Label("DOWNLOAD / OPEN LINK", systemImage: "arrow.down.to.line")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(accent)
                    .cornerRadius(9)
            }
        }
        .padding(14)
        .background(panel)
        .cornerRadius(12)
    }

    private func addEntry() {
        let hero = heroName.trimmingCharacters(in: .whitespacesAndNewlines)
        let skin = skinName.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawURL = downloadURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hero.isEmpty, !skin.isEmpty, let url = URL(string: rawURL),
              let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              url.host != nil else {
            formError = "Enter a hero, skin name, and valid http:// or https:// URL."
            return
        }

        let item = SkinDownload(
            id: UUID(),
            hero: hero,
            skin: skin,
            version: version.trimmingCharacters(in: .whitespacesAndNewlines),
            url: url
        )
        entries.insert(item, at: 0)
        saveCatalog()
        heroName = ""
        skinName = ""
        version = ""
        downloadURL = ""
        formError = nil
        showingAddForm = false
    }

    private func removeEntry(_ item: SkinDownload) {
        entries.removeAll { $0.id == item.id }
        saveCatalog()
    }

    private func loadCatalog() {
        guard let data = savedCatalog.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([SkinDownload].self, from: data) else {
            entries = []
            return
        }
        entries = decoded
    }

    private func saveCatalog() {
        guard let data = try? JSONEncoder().encode(entries),
              let value = String(data: data, encoding: .utf8) else { return }
        savedCatalog = value
    }

    private struct CommunitySource: Identifiable {
        let title: String
        let subtitle: String
        let url: URL
        let previewURL: URL?
        let icon: String
        var id: String { url.absoluteString }
    }

    private let communitySources: [CommunitySource] = [
        CommunitySource(title: "TikLoot BBLM", subtitle: "MLBB asset collection preview", url: URL(string: "https://github.com/mlbb-toolkit/tikloot-bblm")!, previewURL: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/assets/10001.jpg"), icon: "shippingbox"),
        CommunitySource(title: "Maps Collection", subtitle: "Dark / MPL map previews", url: URL(string: "https://github.com/missnapokita/maps")!, previewURL: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/image/maxresdefault.jpg"), icon: "map"),
        CommunitySource(title: "Bagong Custom Skins", subtitle: "Custom skin preview gallery", url: URL(string: "https://github.com/missnapokita/bagong-custom-skins")!, previewURL: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/nana%20epic.png"), icon: "person.crop.square"),
        CommunitySource(title: "Vulcan Skins", subtitle: "Vulcan skin collection preview", url: URL(string: "https://github.com/missnapokita/vulcan-skins")!, previewURL: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/Picsart_26-07-22_14-51-58-926.jpg"), icon: "flame"),
        CommunitySource(title: "REC4L", subtitle: "Recall effect ZIP collection", url: URL(string: "https://github.com/injctr/REC4L")!, previewURL: nil, icon: "sparkles"),
        CommunitySource(title: "TR4IL", subtitle: "Trail ZIP collection", url: URL(string: "https://github.com/injctr/TR4IL")!, previewURL: nil, icon: "shirt")
    ]

    private struct SkinDownload: Codable, Identifiable, Equatable {
        let id: UUID
        let hero: String
        let skin: String
        let version: String
        let url: URL
    }
}
