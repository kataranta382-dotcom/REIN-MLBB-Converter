import SwiftUI

/// REIN's custom-skin vault. Uses the public community catalogue structure
/// (hero groups, skin artwork, and ZIP links) with a REIN-native interface.
/// Downloads are saved locally only; this view never hands a ZIP to the converter.
struct REINCustomSkinsView: View {
    @AppStorage("rein.customSkins.editableSlots.v1") private var storedUserSlots = "[]"
    @State private var showingSlotManager = false
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var downloadingID: String?
    @State private var downloadedIDs: Set<String> = []
    @State private var statusMessage = ""

    private let red = Color(red: 0.94, green: 0.08, blue: 0.16)
    private let darkPanel = Color(red: 0.055, green: 0.025, blue: 0.045)
    private let categories = ["All", "Skin Slots", "Custom Skins", "Vulcan Skins", "Meme Skins", "Suggested Skins", "Backup Slots", "My Slots"]

    private var allEntries: [REINCommunityPackageCatalog.Entry] {
        let skinSlots: [REINCommunityPackageCatalog.Entry] = REINExternalCatalogData.entries.compactMap { item in
            guard item.category == "Skins", let url = item.url else { return nil }
            return .init(
                id: "skin-slot-\(item.id.uuidString)",
                category: "Skin Slots",
                hero: item.hero,
                skin: item.skin,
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
        let savedSlotEntries: [REINCommunityPackageCatalog.Entry] = mySlots.compactMap { slot in
            guard let rawURL = slot.downloadURL,
                  let url = URL(string: rawURL),
                  url.scheme?.lowercased() == "https",
                  URL(fileURLWithPath: url.path).pathExtension.lowercased() == "zip" else { return nil }
            return .init(
                id: "my-slot-\(slot.id)",
                category: "My Slots",
                hero: slot.hero,
                skin: slot.skin,
                source: "MY EDITABLE SLOTS",
                url: url.absoluteString,
                imageURL: slot.imageURL
            )
        }

        let combined = REINCommunityPackageCatalog.entries
            + REINJuanchoMasterKitCatalog.entries
            + skinSlots
            + savedSlotEntries
        var seen = Set<String>()
        return combined
            .filter { entry in
                let key = "\(entry.hero.lowercased())|\(entry.skin.lowercased())|\(entry.url.lowercased())"
                return seen.insert(key).inserted
            }
            .sorted {
                if $0.hero.localizedCaseInsensitiveCompare($1.hero) != .orderedSame {
                    return $0.hero.localizedCaseInsensitiveCompare($1.hero) == .orderedAscending
                }
                return $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
            }
    }

    private var visibleEntries: [REINCommunityPackageCatalog.Entry] {
        allEntries.filter { entry in
            let matchesCategory = selectedCategory == "All" || entry.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || entry.hero.localizedCaseInsensitiveContains(query)
                || entry.skin.localizedCaseInsensitiveContains(query)
                || entry.source.localizedCaseInsensitiveContains(query)
            return matchesCategory && matchesSearch
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            header

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.gray)
                TextField("Search hero, skin, or source", text: $searchText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(Color.black.opacity(0.38))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            Text(category.uppercased())
                                .font(.system(size: 8, weight: .black))
                                .tracking(0.35)
                                .foregroundColor(selectedCategory == category ? .white : .gray)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 9)
                                .background(
                                    Capsule().fill(selectedCategory == category
                                        ? LinearGradient(colors: [red, Color(red: 0.53, green: 0.025, blue: 0.09)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        : LinearGradient(colors: [Color.white.opacity(0.08), Color.white.opacity(0.04)], startPoint: .top, endPoint: .bottom)
                                    )
                                )
                                .overlay(Capsule().stroke(selectedCategory == category ? red.opacity(0.8) : Color.white.opacity(0.07), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Text("\(visibleEntries.count) PACKAGES")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(red)
                Spacer()
                Text("ZIP DOWNLOAD ONLY")
                    .font(.system(size: 8, weight: .heavy))
                    .tracking(0.4)
                    .foregroundColor(.white.opacity(0.65))
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(statusMessage.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            if visibleEntries.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundColor(red)
                    Text("NO SKINS FOUND")
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.white)
                    Text("Try another hero name or category.")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 34)
                .background(darkPanel)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    alignment: .center,
                    spacing: 11
                ) {
                    ForEach(visibleEntries) { entry in
                        packageCard(entry)
                    }
                }
            }

            Text("Sources: missnapokita/masterkiter and the existing REIN community catalogue. Images and ZIPs load from their original HTTPS URLs. Catalog IDs are not numeric MLBB Skin ID Slots; select the actual slot separately in the converter.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(red: 0.085, green: 0.018, blue: 0.045), Color(red: 0.035, green: 0.018, blue: 0.035)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .sheet(isPresented: $showingSlotManager) {
            REINCustomSkinSlotsManager()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 19, weight: .black))
                    .foregroundColor(red)
                Text("CUSTOM SKIN VAULT")
                    .font(.system(size: 19, weight: .black))
                    .tracking(0.5)
                    .foregroundColor(.white)
                Spacer(minLength: 0)
                Button {
                    showingSlotManager = true
                } label: {
                    Label("EDIT SLOTS", systemImage: "slider.horizontal.3")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(red.opacity(0.3))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(red.opacity(0.65), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Text("Hero slots • community customs • meme skins • direct ZIP packages")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.gray)
            HStack(spacing: 7) {
                statPill("\(allEntries.count)", "TOTAL")
                statPill("\(allEntries.filter { $0.category == "Custom Skins" }.count)", "CUSTOM")
                statPill("\(allEntries.filter { $0.category == "Meme Skins" }.count)", "MEME")
                statPill("\(allEntries.filter { $0.category == "My Slots" }.count)", "MINE")
            }
        }
    }

    private func statPill(_ value: String, _ label: String) -> some View {
        HStack(spacing: 5) {
            Text(value)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 7, weight: .heavy))
                .foregroundColor(.gray)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.28))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func packageCard(_ entry: REINCommunityPackageCatalog.Entry) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topLeading) {
                Group {
                    if let imageURL = entry.imageURL.flatMap(URL.init(string:)) {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                artworkPlaceholder
                            }
                        }
                    } else {
                        artworkPlaceholder
                    }
                }
                .frame(height: 132)
                .frame(maxWidth: .infinity)
                .clipped()

                Text(entry.category.uppercased())
                    .font(.system(size: 7, weight: .black))
                    .tracking(0.25)
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.75))
                    .clipShape(Capsule())
                    .padding(7)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text(entry.hero.uppercased())
                .font(.system(size: 8, weight: .black))
                .tracking(0.6)
                .foregroundColor(red)
                .lineLimit(1)

            Text(entry.skin)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 31, alignment: .topLeading)

            Text(entry.source)
                .font(.system(size: 7, weight: .medium))
                .foregroundColor(.gray)
                .lineLimit(1)

            Button {
                downloadZIP(entry)
            } label: {
                HStack(spacing: 5) {
                    if downloadingID == entry.id {
                        ProgressView().tint(.white).scaleEffect(0.72)
                    } else {
                        Image(systemName: downloadedIDs.contains(entry.id) ? "checkmark" : "arrow.down.to.line")
                            .font(.system(size: 9, weight: .black))
                    }
                    Text(downloadingID == entry.id ? "SAVING…" : (downloadedIDs.contains(entry.id) ? "DOWNLOADED" : "DOWNLOAD ZIP"))
                        .font(.system(size: 8, weight: .black))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(downloadedIDs.contains(entry.id) ? Color.green.opacity(0.55) : red)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(downloadingID != nil)
            .opacity(downloadingID == nil || downloadingID == entry.id ? 1 : 0.55)
        }
        .padding(9)
        .background(Color.black.opacity(0.27))
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private var artworkPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.18, green: 0.045, blue: 0.075), Color.black.opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "person.crop.square")
                .font(.system(size: 31, weight: .light))
                .foregroundColor(.white.opacity(0.35))
        }
    }

    private func downloadZIP(_ entry: REINCommunityPackageCatalog.Entry) {
        guard let remoteURL = URL(string: entry.url),
              remoteURL.scheme?.lowercased() == "https",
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
                guard packageSize > 0, packageSize <= 512 * 1024 * 1024 else {
                    throw NSError(domain: "REINCustomSkins", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded ZIP is empty or exceeds the 512 MiB safety limit."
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

                func safeName(_ value: String) -> String {
                    let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|")
                    return value.components(separatedBy: invalid).filter { !$0.isEmpty }.joined(separator: "_")
                }

                let baseName = "\(safeName(entry.hero)) - \(safeName(entry.skin))"
                let shortID = String(entry.id.suffix(6))
                let destination = folder.appendingPathComponent("\(baseName) [\(shortID)].zip")
                if manager.fileExists(atPath: destination.path) {
                    try manager.removeItem(at: destination)
                }
                try manager.moveItem(at: temporaryURL, to: destination)

                await MainActor.run {
                    downloadingID = nil
                    downloadedIDs.insert(entry.id)
                    statusMessage = "ZIP saved to Documents/CustomSkins/\(destination.lastPathComponent). Ready for manual selection in the converter."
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
