import SwiftUI
import Foundation

/// A user-managed catalogue of external skin download links.
/// REIN does not host or redistribute MLBB game assets.
struct REINSkinDownloadsView: View {
    let onDownloaded: (URL, String) -> Void

    @AppStorage("rein.skinDownloads.catalog.v1") private var savedCatalog = "[]"
    @State private var entries: [SkinDownload] = []
    @State private var previewImageURL = ""
    @State private var downloadingIDs: Set<String> = []
    @State private var downloadStatus: String?
    @State private var searchText = ""
    @State private var showingAddForm = false
    @State private var heroName = ""
    @State private var skinName = ""
    @State private var downloadURL = ""
    @State private var version = ""
    @State private var formError: String?

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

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
                Text("Choose a skin, download it inside REIN, then automatically convert and validate the replacement package.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("COMMUNITY SOURCES")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.gray)
                Text("Collection previews only. Use DIRECT DOWNLOADS below to download individual ZIP files.")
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
                        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.075), lineWidth: 1))
                        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
                    }
                }
            }


            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("DIRECT DOWNLOADS")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(.gray)
                    Spacer()
                    Text("\(filteredCommunityDownloads.count) FILES")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(accent)
                }
                Text("Downloads stay inside REIN. A successful ZIP download is sent straight to the converter and .3105 validator.")
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                ForEach(filteredCommunityDownloads) { item in
                    HStack(spacing: 10) {
                        ZStack {
                            Color.white.opacity(0.07)
                            if let preview = previewURL(for: item.category) {
                                AsyncImage(url: preview) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        Image(systemName: categoryIcon(item.category))
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundColor(accent)
                                    }
                                }
                            } else {
                                Image(systemName: categoryIcon(item.category))
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(accent)
                            }
                        }
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(2)
                            Text(item.category)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(.gray)
                        }
                        Spacer(minLength: 4)
                        Button {
                            download(item.url, title: item.title, id: item.id)
                        } label: {
                            Label(downloadingIDs.contains(item.id) ? "DOWNLOADING" : "DOWNLOAD & CONVERT",
                                  systemImage: downloadingIDs.contains(item.id) ? "arrow.down.circle" : "arrow.down.to.line")
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(accent)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .disabled(!downloadingIDs.isEmpty)
                    }
                    .padding(9)
                    .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .cornerRadius(9)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.075), lineWidth: 1))
                    .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
                }
            }

            if let downloadStatus {
                Text(downloadStatus)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(downloadStatus.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero or skin", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
            }
            .padding(12)
            .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.075), lineWidth: 1))
            .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)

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
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(13)
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
            } else {
                ForEach(filteredEntries) { item in
                    skinCard(item)
                }
            }

            Text("Only download files you own or are authorized to use. REIN checks the downloaded archive before conversion and does not modify MLBB files.")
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
    }

    private var catalogField: some TextFieldStyle {
        RoundedBorderTextFieldStyle()
    }

    private func skinCard(_ item: SkinDownload) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Color.white.opacity(0.07)
                    if let imageURL = item.imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                Image(systemName: "person.crop.square")
                                    .foregroundColor(accent)
                            }
                        }
                    } else {
                        Image(systemName: "person.crop.square")
                            .font(.system(size: 24))
                            .foregroundColor(accent)
                    }
                }
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 9))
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

            Button {
                download(item.url, title: "\(item.hero) - \(item.skin)", id: item.id.uuidString)
            } label: {
                Label(downloadingIDs.contains(item.id.uuidString) ? "DOWNLOADING..." : "DOWNLOAD & AUTO CONVERT",
                      systemImage: "arrow.down.to.line")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(accent)
                    .cornerRadius(9)
            }
            .buttonStyle(.plain)
            .disabled(!downloadingIDs.isEmpty)
        }
        .padding(14)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.075), lineWidth: 1))
        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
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
            imageURL: imageURL
        )
        entries.insert(item, at: 0)
        saveCatalog()
        heroName = ""
        skinName = ""
        version = ""
        previewImageURL = ""
        downloadURL = ""
        formError = nil
        showingAddForm = false
    }

    private func categoryIcon(_ category: String) -> String {
        switch category {
        case "Maps": return "map"
        case "Recall Effects": return "sparkles"
        case "Trail Effects": return "wind"
        case "Vulcan Skins": return "flame"
        default: return "shippingbox"
        }
    }

    private func previewURL(for category: String) -> URL? {
        let raw: String?
        switch category {
        case "TikLoot":
            raw = "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/assets/10001.jpg"
        case "Maps":
            raw = "https://raw.githubusercontent.com/missnapokita/maps/HEAD/image/maxresdefault.jpg"
        case "Custom Skins":
            raw = "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/nana%20epic.png"
        case "Vulcan Skins":
            raw = "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/Picsart_26-07-22_14-51-58-926.jpg"
        default:
            raw = nil
        }
        return raw.flatMap(URL.init(string:))
    }

    private func download(_ remoteURL: URL, title: String, id: String) {
        guard remoteURL.scheme?.lowercased() == "https" else {
            downloadStatus = "Download failed: only HTTPS sources are accepted."
            return
        }
        guard downloadingIDs.isEmpty else { return }
        downloadingIDs.insert(id)
        downloadStatus = "Downloading \(title)..."

        URLSession.shared.downloadTask(with: remoteURL) { temporaryURL, response, error in
            do {
                if let error { throw error }
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let temporaryURL else {
                    throw DownloadError.badResponse
                }

                let ext = remoteURL.pathExtension.lowercased()
                guard ["zip", "unity3d"].contains(ext) else {
                    throw DownloadError.unsupportedFile
                }
                let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 8, size <= 512 * 1024 * 1024 else {
                    throw DownloadError.invalidSize
                }

                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = try handle.read(upToCount: 8) ?? Data()
                try handle.close()
                if ext == "zip" {
                    guard signature.starts(with: [0x50, 0x4B]) else {
                        throw DownloadError.notArchive
                    }
                } else {
                    let prefix = String(data: signature, encoding: .ascii) ?? ""
                    guard ["UnityFS", "UnityRaw", "UnityWeb"].contains(where: { prefix.hasPrefix($0) }) else {
                        throw DownloadError.notUnityBundle
                    }
                }

                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("Downloads", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safeTitle = title.replacingOccurrences(of: "/", with: "_")
                    .replacingOccurrences(of: "\\", with: "_")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let destination = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(safeTitle).\(ext)")
                try FileManager.default.moveItem(at: temporaryURL, to: destination)

                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Downloaded and verified: \(destination.lastPathComponent). Starting conversion..."
                    onDownloaded(destination, title)
                }
            } catch {
                DispatchQueue.main.async {
                    downloadingIDs.remove(id)
                    downloadStatus = "Download failed: \(error.localizedDescription)"
                }
            }
        }.resume()
    }

    private enum DownloadError: LocalizedError {
        case badResponse, unsupportedFile, invalidSize, notArchive, notUnityBundle
        var errorDescription: String? {
            switch self {
            case .badResponse: return "The server did not return a successful file response."
            case .unsupportedFile: return "Only direct .zip and .unity3d files are supported. Web pages cannot be converted."
            case .invalidSize: return "The file is empty or exceeds the 512 MB safety limit."
            case .notArchive: return "The downloaded file is not a valid ZIP archive."
            case .notUnityBundle: return "The downloaded file does not have a recognized Unity bundle header."
            }
        }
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


    private var filteredCommunityDownloads: [CommunityDownload] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return communityDownloads }
        return communityDownloads.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.category.localizedCaseInsensitiveContains(query)
        }
    }

    private struct CommunityDownload: Identifiable {
        let title: String
        let category: String
        let url: URL
        var id: String { url.absoluteString }
    }

    private let communityDownloads: [CommunityDownload] = [
        CommunityDownload(title: "_0100001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/1/_0100001.zip")!),
        CommunityDownload(title: "_0100002", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/1/_0100002.zip")!),
        CommunityDownload(title: "_01001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/1/_01001.zip")!),
        CommunityDownload(title: "10001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/10/10001.zip")!),
        CommunityDownload(title: "10300001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/103/10300001.zip")!),
        CommunityDownload(title: "1100001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/11/1100001.zip")!),
        CommunityDownload(title: "11300001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/113/11300001.zip")!),
        CommunityDownload(title: "11700001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/117/11700001.zip")!),
        CommunityDownload(title: "1300001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/13/1300001.zip")!),
        CommunityDownload(title: "15001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/15/15001.zip")!),
        CommunityDownload(title: "16001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/16/16001.zip")!),
        CommunityDownload(title: "18001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/18/18001.zip")!),
        CommunityDownload(title: "2600001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/26/2600001.zip")!),
        CommunityDownload(title: "2600002", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/26/2600002.zip")!),
        CommunityDownload(title: "2600003", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/26/2600003.zip")!),
        CommunityDownload(title: "2600004", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/26/2600004.zip")!),
        CommunityDownload(title: "3700001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/37/3700001.zip")!),
        CommunityDownload(title: "45001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/45/45001.zip")!),
        CommunityDownload(title: "581001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/58/581001.zip")!),
        CommunityDownload(title: "_0600001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/6/_0600001.zip")!),
        CommunityDownload(title: "_0700001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/7/_0700001.zip")!),
        CommunityDownload(title: "_0700002", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/7/_0700002.zip")!),
        CommunityDownload(title: "_0700003", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/7/_0700003.zip")!),
        CommunityDownload(title: "_07001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/7/_07001.zip")!),
        CommunityDownload(title: "7000001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/70/7000001.zip")!),
        CommunityDownload(title: "70001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/70/70001.zip")!),
        CommunityDownload(title: "7300001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/73/7300001.zip")!),
        CommunityDownload(title: "8700001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/87/8700001.zip")!),
        CommunityDownload(title: "9400001", category: "TikLoot", url: URL(string: "https://raw.githubusercontent.com/mlbb-toolkit/tikloot-bblm/HEAD/94/9400001.zip")!),
        CommunityDownload(title: "dark high", category: "Maps", url: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/dark%20high.zip")!),
        CommunityDownload(title: "dark low", category: "Maps", url: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/dark%20low.zip")!),
        CommunityDownload(title: "dark ultra", category: "Maps", url: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/dark%20ultra.zip")!),
        CommunityDownload(title: "lol high", category: "Maps", url: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/lol/lol%20high.zip")!),
        CommunityDownload(title: "mpl high", category: "Maps", url: URL(string: "https://raw.githubusercontent.com/missnapokita/maps/HEAD/mpl%20high.zip")!),
        CommunityDownload(title: "aamon soul", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/aamon%20soul.zip")!),
        CommunityDownload(title: "alpha home lander", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/alpha%20home%20lander.zip")!),
        CommunityDownload(title: "alpha igris", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/alpha%20igris.zip")!),
        CommunityDownload(title: "argus blade of rakasha", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/argus%20blade%20of%20rakasha.zip")!),
        CommunityDownload(title: "balmond big smoke", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/balmond%20big%20smoke.zip")!),
        CommunityDownload(title: "guin electric diva", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/guin%20electric%20diva.zip")!),
        CommunityDownload(title: "kadita all star", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/kadita%20all%20star.zip")!),
        CommunityDownload(title: "khufra jake", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/khufra%20jake.zip")!),
        CommunityDownload(title: "lans", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/lans.zip")!),
        CommunityDownload(title: "moscov collector", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/moscov%20collector.zip")!),
        CommunityDownload(title: "moscov elite to collector", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/moscov%20elite%20to%20collector.zip")!),
        CommunityDownload(title: "moscov nor to collector", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/moscov%20nor%20to%20collector.zip")!),
        CommunityDownload(title: "moscov s to collector", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/moscov%20s%20to%20collector.zip")!),
        CommunityDownload(title: "mosov old star to collector", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/mosov%20old%20star%20to%20collector.zip")!),
        CommunityDownload(title: "paihi", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/paihi.zip")!),
        CommunityDownload(title: "paquito cj", category: "Custom Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/bagong-custom-skins/HEAD/paquito%20cj.zip")!),
        CommunityDownload(title: "argus elite to vulcan ", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/argus%20elite%20to%20vulcan%20.zip")!),
        CommunityDownload(title: "argus nor to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/argus%20nor%20to%20vulcan.zip")!),
        CommunityDownload(title: "argus s tp vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/argus%20s%20tp%20vulcan.zip")!),
        CommunityDownload(title: "argus vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/argus%20vulcan.zip")!),
        CommunityDownload(title: "balmond elite g to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/balmond%20elite%20g%20to%20vulcan.zip")!),
        CommunityDownload(title: "balmond elite s to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/balmond%20elite%20s%20to%20vulcan.zip")!),
        CommunityDownload(title: "balmond nor to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/balmond%20nor%20to%20vulcan.zip")!),
        CommunityDownload(title: "balmond vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/balmond%20vulcan.zip")!),
        CommunityDownload(title: "baxia msc", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/baxia%20msc.zip")!),
        CommunityDownload(title: "baxia nor to msc", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/baxia%20nor%20to%20msc.zip")!),
        CommunityDownload(title: "baxia s to msc", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/baxia%20s%20to%20msc.zip")!),
        CommunityDownload(title: "hc elite to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/hc%20elite%20to%20vulcan.zip")!),
        CommunityDownload(title: "hc nor to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/hc%20nor%20to%20vulcan.zip")!),
        CommunityDownload(title: "hc vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/hc%20vulcan.zip")!),
        CommunityDownload(title: "sun elitem to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/sun%20elitem%20to%20vulcan.zip")!),
        CommunityDownload(title: "sun s to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/sun%20s%20to%20vulcan.zip")!),
        CommunityDownload(title: "sun spe to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/sun%20spe%20to%20vulcan.zip")!),
        CommunityDownload(title: "sun star to vulcan", category: "Vulcan Skins", url: URL(string: "https://raw.githubusercontent.com/missnapokita/vulcan-skins/HEAD/sun%20star%20to%20vulcan.zip")!),
        CommunityDownload(title: "1. Recall Backup", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/1.%20Recall%20Backup.zip")!),
        CommunityDownload(title: "515! Shuttle! - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20AOT.zip")!),
        CommunityDownload(title: "515! Shuttle! - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "515! Shuttle! - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Exorcist.zip")!),
        CommunityDownload(title: "515! Shuttle! - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "515! Shuttle! - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Orochi.zip")!),
        CommunityDownload(title: "515! Shuttle! - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "515! Shuttle! - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/515!%20Shuttle!%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Atomic Pop - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20AOT.zip")!),
        CommunityDownload(title: "Atomic Pop - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Atomic Pop - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Evos.zip")!),
        CommunityDownload(title: "Atomic Pop - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Atomic Pop - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20FNOP.zip")!),
        CommunityDownload(title: "Atomic Pop - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Atomic Pop - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20GEEK.zip")!),
        CommunityDownload(title: "Atomic Pop - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Orochi.zip")!),
        CommunityDownload(title: "Atomic Pop - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20RSG.zip")!),
        CommunityDownload(title: "Atomic Pop - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Atomic Pop - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Atomic Pop - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20TLID.zip")!),
        CommunityDownload(title: "Atomic Pop - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20TLPH.zip")!),
        CommunityDownload(title: "Atomic Pop - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Atomic%20Pop%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "Blazing West - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20AOT.zip")!),
        CommunityDownload(title: "Blazing West - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Blazing West - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Blazing West - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Blazing West - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Orochi.zip")!),
        CommunityDownload(title: "Blazing West - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Blazing West - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Blazing West - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Blazing%20West%20-%20TLPH.zip")!),
        CommunityDownload(title: "Classic - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20AOT.zip")!),
        CommunityDownload(title: "Classic - Alpha Legend", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Alpha%20Legend.zip")!),
        CommunityDownload(title: "Classic - Avatar of Time", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Avatar%20of%20Time.zip")!),
        CommunityDownload(title: "Classic - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Classic - Cyber Dragon", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Cyber%20Dragon.zip")!),
        CommunityDownload(title: "Classic - Dashing Cat", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Dashing%20Cat.zip")!),
        CommunityDownload(title: "Classic - Ducati", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Ducati.zip")!),
        CommunityDownload(title: "Classic - Ethereal Butterfly", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Ethereal%20Butterfly.zip")!),
        CommunityDownload(title: "Classic - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Evos.zip")!),
        CommunityDownload(title: "Classic - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20FNOP.zip")!),
        CommunityDownload(title: "Classic - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Classic - Foreboding Return", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Foreboding%20Return.zip")!),
        CommunityDownload(title: "Classic - Fortification Return", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Fortification%20Return.zip")!),
        CommunityDownload(title: "Classic - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20GEEK.zip")!),
        CommunityDownload(title: "Classic - KOF", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20KOF.zip")!),
        CommunityDownload(title: "Classic - Kagura Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Kagura%20Exorcist.zip")!),
        CommunityDownload(title: "Classic - Neobeast", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Neobeast.zip")!),
        CommunityDownload(title: "Classic - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Orochi.zip")!),
        CommunityDownload(title: "Classic - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20RSG.zip")!),
        CommunityDownload(title: "Classic - Return of Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Return%20of%20Exorcist.zip")!),
        CommunityDownload(title: "Classic - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Classic - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Classic - Shadow Knight", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Shadow%20Knight.zip")!),
        CommunityDownload(title: "Classic - Shadow Wisdom", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Shadow%20Wisdom.zip")!),
        CommunityDownload(title: "Classic - Snowman", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Snowman.zip")!),
        CommunityDownload(title: "Classic - Summer Gala", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Summer%20Gala.zip")!),
        CommunityDownload(title: "Classic - Super Return", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Super%20Return.zip")!),
        CommunityDownload(title: "Classic - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20TLID.zip")!),
        CommunityDownload(title: "Classic - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20TLPH.zip")!),
        CommunityDownload(title: "Classic - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "Classic - Wings of Judgement", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Wings%20of%20Judgement.zip")!),
        CommunityDownload(title: "Classic - Wonder Park", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20Wonder%20Park.zip")!),
        CommunityDownload(title: "Classic - YZ Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Classic%20-%20YZ%20Exorcist.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - Blazing West", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20Blazing%20West.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - Sparkle", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20Sparkle.zip")!),
        CommunityDownload(title: "[Recall] Dashing Cat - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Dashing%20Cat/%5BRecall%5D%20Dashing%20Cat%20-%20Starwars.zip")!),
        CommunityDownload(title: "Document", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Document.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Golden Month 2026", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Golden%20Month%202026.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Light & Dark", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Light%20%26%20Dark.zip")!),
        CommunityDownload(title: "[Recall] FLCN - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] FLCN - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] FLCN - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] FLCN - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Oriental Fighter", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Oriental%20Fighter.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Seal Of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Seal%20Of%20Anvil.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Snowman", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Snowman.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Sparkle", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Sparkle.zip")!),
        CommunityDownload(title: "[Recall] FLCN - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/FLCN/%5BRecall%5D%20FLCN%20-%20Starwars.zip")!),
        CommunityDownload(title: "Halloween - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Halloween%20-%20Evos.zip")!),
        CommunityDownload(title: "Halloween - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Halloween%20-%20GEEK.zip")!),
        CommunityDownload(title: "Halloween - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Halloween%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Halloween - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Halloween%20-%20TLPH.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Oriental Fighter", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Oriental%20Fighter.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Snowman", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Snowman.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Sparkle", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Sparkle.zip")!),
        CommunityDownload(title: "[Recall] Julian Naruto - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Julian%20Naruto/%5BRecall%5D%20Julian%20Naruto%20-%20Starwars.zip")!),
        CommunityDownload(title: "Light & Dark - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Light & Dark - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Light & Dark - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20GEEK.zip")!),
        CommunityDownload(title: "Light & Dark - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20Orochi.zip")!),
        CommunityDownload(title: "Light & Dark - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Light & Dark - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Light%20%26%20Dark%20-%20TLPH.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Blazing West", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Blazing%20West.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Oriental Fighter", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Oriental%20Fighter.zip")!),
        CommunityDownload(title: "[Recall] Lucky Golden Egg - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Lucky%20Golden%20Egg/%5BRecall%5D%20Lucky%20Golden%20Egg%20-%20Starwars.zip")!),
        CommunityDownload(title: "M3 - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20Evos.zip")!),
        CommunityDownload(title: "M3 - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20FNOP.zip")!),
        CommunityDownload(title: "M3 - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20GEEK.zip")!),
        CommunityDownload(title: "M3 - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20RSG.zip")!),
        CommunityDownload(title: "M3 - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "M3 - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20TLID.zip")!),
        CommunityDownload(title: "M3 - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20TLPH.zip")!),
        CommunityDownload(title: "M3 - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M3%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "M4 - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20Evos.zip")!),
        CommunityDownload(title: "M4 - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20FNOP.zip")!),
        CommunityDownload(title: "M4 - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20GEEK.zip")!),
        CommunityDownload(title: "M4 - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20RSG.zip")!),
        CommunityDownload(title: "M4 - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "M4 - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20TLID.zip")!),
        CommunityDownload(title: "M4 - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20TLPH.zip")!),
        CommunityDownload(title: "M4 - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M4%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "M5 - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M5%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "M5 - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M5%20-%20TLPH.zip")!),
        CommunityDownload(title: "M5 - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/M5%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "Naruto - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "Naruto - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20Classic.zip")!),
        CommunityDownload(title: "Naruto - M3", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20M3.zip")!),
        CommunityDownload(title: "Naruto - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20M4.zip")!),
        CommunityDownload(title: "Naruto - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20M5.zip")!),
        CommunityDownload(title: "Naruto - Oriental Fighter", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20Oriental%20Fighter.zip")!),
        CommunityDownload(title: "Naruto - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Naruto%20-%20Starwars.zip")!),
        CommunityDownload(title: "[Recall] Navi - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Navi - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "[Recall] Navi - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] Navi - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Navi - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] Navi - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] Navi - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] Navi - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "[Recall] Navi - Sparkle", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20Sparkle.zip")!),
        CommunityDownload(title: "[Recall] Navi - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Navi/%5BRecall%5D%20Navi%20-%20TLPH.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - 515 Party", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20515%20Party.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Blazing West", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Blazing%20West.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Golden Month 2026", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Golden%20Month%202026.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Halloween", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Halloween.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Light & Dark", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Light%20%26%20Dark.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20M7.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Seal Of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Seal%20Of%20Anvil.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Snowman", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Snowman.zip")!),
        CommunityDownload(title: "[Recall] Neobeast 2 - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Neobeast%202/%5BRecall%5D%20Neobeast%202%20-%20Starwars.zip")!),
        CommunityDownload(title: "Oriental Fighter - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20Evos.zip")!),
        CommunityDownload(title: "Oriental Fighter - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20FNOP.zip")!),
        CommunityDownload(title: "Oriental Fighter - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Oriental Fighter - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20GEEK.zip")!),
        CommunityDownload(title: "Oriental Fighter - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20RSG.zip")!),
        CommunityDownload(title: "Oriental Fighter - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Oriental Fighter - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20TLID.zip")!),
        CommunityDownload(title: "Oriental Fighter - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20TLPH.zip")!),
        CommunityDownload(title: "Oriental Fighter - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighter%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "Oriental Fighters - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighters%20-%20AOT.zip")!),
        CommunityDownload(title: "Oriental Fighters - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighters%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Oriental Fighters - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighters%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Oriental Fighters - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighters%20-%20Orochi.zip")!),
        CommunityDownload(title: "Oriental Fighters - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Oriental%20Fighters%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Party King - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20AOT.zip")!),
        CommunityDownload(title: "Party King - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Party King - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Party King - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Party King - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Orochi.zip")!),
        CommunityDownload(title: "Party King - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Party King - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Party King - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20King%20-%20TLPH.zip")!),
        CommunityDownload(title: "Party Star - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20AOT.zip")!),
        CommunityDownload(title: "Party Star - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Party Star - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Party Star - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Party Star - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Orochi.zip")!),
        CommunityDownload(title: "Party Star - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Party Star - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Party%20Star%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Return of Storm - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Return%20of%20Storm%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Return of Storm - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Return%20of%20Storm%20-%20TLPH.zip")!),
        CommunityDownload(title: "Return of Sword - Seal Of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Return%20of%20Sword%20-%20Seal%20Of%20Anvil.zip")!),
        CommunityDownload(title: "Snowman - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Snowman%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - 515 Party", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20515%20Party.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Atomic Pop", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Atomic%20Pop.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Blazing West", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Blazing%20West.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Golden Month 2025", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Golden%20Month%202025.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Light & Dark", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Light%20%26%20Dark.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - M5", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20M5.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - M6", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20M6.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Oriental Fighter", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Oriental%20Fighter.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Saint Seiya", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Saint%20Seiya.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Snowman", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Snowman.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Sparkle", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Sparkle.zip")!),
        CommunityDownload(title: "[Recall] Spongebob - Starwars", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/SpongeBob/%5BRecall%5D%20Spongebob%20-%20Starwars.zip")!),
        CommunityDownload(title: "Starwars - AOT", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20AOT.zip")!),
        CommunityDownload(title: "Starwars - Black Void", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Black%20Void.zip")!),
        CommunityDownload(title: "Starwars - Evos", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Evos.zip")!),
        CommunityDownload(title: "Starwars - Exorcist", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Exorcist.zip")!),
        CommunityDownload(title: "Starwars - FNOP", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20FNOP.zip")!),
        CommunityDownload(title: "Starwars - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Starwars - GEEK", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20GEEK.zip")!),
        CommunityDownload(title: "Starwars - Orochi", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Orochi.zip")!),
        CommunityDownload(title: "Starwars - RSG", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20RSG.zip")!),
        CommunityDownload(title: "Starwars - Rhythmic Echo", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Rhythmic%20Echo.zip")!),
        CommunityDownload(title: "Starwars - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Starwars - TLID", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20TLID.zip")!),
        CommunityDownload(title: "Starwars - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20TLPH.zip")!),
        CommunityDownload(title: "Starwars - Vale Annual Star", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Starwars%20-%20Vale%20Annual%20Star.zip")!),
        CommunityDownload(title: "Stellar Brilliance - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Stellar%20Brilliance%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Super Return - Fire Crown", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Super%20Return%20-%20Fire%20Crown.zip")!),
        CommunityDownload(title: "Super Return - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Super%20Return%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "Super Return - TLPH", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Super%20Return%20-%20TLPH.zip")!),
        CommunityDownload(title: "[Recall] Thamuz 11.11 - Classic", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Thamuz%2011.11/%5BRecall%5D%20Thamuz%2011.11%20-%20Classic.zip")!),
        CommunityDownload(title: "[Recall] Thamuz 11.11 - M4", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Thamuz%2011.11/%5BRecall%5D%20Thamuz%2011.11%20-%20M4.zip")!),
        CommunityDownload(title: "[Recall] Thamuz 11.11 - M7", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Thamuz%2011.11/%5BRecall%5D%20Thamuz%2011.11%20-%20M7.zip")!),
        CommunityDownload(title: "Transformers - Seal of Anvil", category: "Recall Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/REC4L/HEAD/Transformers%20-%20Seal%20of%20Anvil.zip")!),
        CommunityDownload(title: "1 Gord Legend", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/1%20Gord%20Legend.zip")!),
        CommunityDownload(title: "10 Roger M3", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/10%20Roger%20M3.zip")!),
        CommunityDownload(title: "11 Beatrix Prime", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/11%20Beatrix%20Prime.zip")!),
        CommunityDownload(title: "12 Thamus Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/12%20Thamus%20Star.zip")!),
        CommunityDownload(title: "13 Edith Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/13%20Edith%20Star.zip")!),
        CommunityDownload(title: "14 Layla Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/14%20Layla%20Star.zip")!),
        CommunityDownload(title: "15 Melissa Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/15%20Melissa%20Star.zip")!),
        CommunityDownload(title: "16 Arlott Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/16%20Arlott%20Star.zip")!),
        CommunityDownload(title: "17 Minsitthar Star", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/17%20Minsitthar%20Star.zip")!),
        CommunityDownload(title: "2 Alucard Legend", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/2%20Alucard%20Legend.zip")!),
        CommunityDownload(title: "3 Valir Legends", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/3%20Valir%20Legends.zip")!),
        CommunityDownload(title: "4 Gusion Legend", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/4%20Gusion%20Legend.zip")!),
        CommunityDownload(title: "5 Franco Legend", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/5%20Franco%20Legend.zip")!),
        CommunityDownload(title: "6 Saber Legend", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/6%20Saber%20Legend.zip")!),
        CommunityDownload(title: "7 Yu Zhong Prime", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/7%20Yu%20Zhong%20Prime.zip")!),
        CommunityDownload(title: "8 Yu Zhong M5", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/8%20Yu%20Zhong%20M5.zip")!),
        CommunityDownload(title: "9 Roger Prime", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/9%20Roger%20Prime.zip")!),
        CommunityDownload(title: "Trail Backup", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/Trail%20Backup.zip")!),
        CommunityDownload(title: "Trail Claude Prime - Classic", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/Trail%20Claude%20Prime%20-%20Classic.zip")!),
        CommunityDownload(title: "Trail Johnson Legend - Classic", category: "Trail Effects", url: URL(string: "https://raw.githubusercontent.com/injctr/TR4IL/HEAD/Trail%20Johnson%20Legend%20-%20Classic.zip")!)
    ]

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
        let imageURL: URL?
    }
}
