import SwiftUI

/// Dedicated catalogue for community-made replacement skins.
/// It consumes the same verified ZIP index as the Skin Browser, but keeps
/// Custom and Vulcan packages separate from official MLBBDex skin entries.
struct REINCustomSkinsView: View {
    let onConvert: (URL, String, String?, Int) -> Void

    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var downloadingID: UUID?
    @State private var statusMessage = ""
    @State private var sourceSlotIDs: [UUID: String] = [:]
    @State private var selectedScriptOffset = 1000

    private let red = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let categories = ["All", "Custom Skins", "Vulcan Skins"]

    private var entries: [REINMissnapokitaRepositoryCatalog.Entry] {
        REINMissnapokitaRepositoryCatalog.entries
            .filter { ["Custom Skins", "Vulcan Skins"].contains($0.category) }
            .filter {
                selectedCategory == "All" || $0.category == selectedCategory
            }
            .filter {
                searchText.isEmpty
                || $0.hero.localizedCaseInsensitiveContains(searchText)
                || $0.skin.localizedCaseInsensitiveContains(searchText)
                || $0.source.localizedCaseInsensitiveContains(searchText)
            }
            .sorted {
                if $0.hero.localizedCaseInsensitiveCompare($1.hero) != .orderedSame {
                    return $0.hero.localizedCaseInsensitiveCompare($1.hero) == .orderedAscending
                }
                return $0.skin.localizedCaseInsensitiveCompare($1.skin) == .orderedAscending
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("CUSTOM SKINS")
                    .font(.system(size: 22, weight: .black))
                    .tracking(1.2)
                    .foregroundColor(.white)
                Text("Community-made skins • direct ZIP import")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.gray)
                Text("\(entries.count) package(s) shown")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(red)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, custom skin, or source", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(Color.black.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 11))

            HStack(spacing: 10) {
                Text("SCRIPT OFFSET")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(.gray)
                Picker("Script Offset", selection: $selectedScriptOffset) {
                    Text("+1000").tag(1000)
                    Text("+2000").tag(2000)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 170)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            Text(category.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .foregroundColor(selectedCategory == category ? .white : .gray)
                                .background(Capsule().fill(selectedCategory == category ? red.opacity(0.35) : Color.white.opacity(0.06)))
                                .overlay(Capsule().stroke(selectedCategory == category ? red.opacity(0.65) : Color.white.opacity(0.08), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if entries.isEmpty {
                Text("Walang custom skin package na tumugma sa filter.")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                LazyVStack(spacing: 11) {
                    ForEach(entries) { entry in
                        packageCard(entry)
                    }
                }
            }

            Text("The ZIP is scanned for its actual Skin ID first. When the archive has no numeric slot ID, enter the source Skin ID Slot above. Unknown slots are never silently replaced with Default; choose the +1000 or +2000 script mapping before import.")
                .font(.system(size: 9))
                .foregroundColor(.gray)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(Color(red: 0.075, green: 0.025, blue: 0.04).opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func packageCard(_ entry: REINMissnapokitaRepositoryCatalog.Entry) -> some View {
        HStack(spacing: 11) {
            Group {
                if let imageURL = entry.imageURL {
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
            .frame(width: 82, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 5) {
                Text(entry.hero.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .tracking(0.8)
                    .foregroundColor(red)
                Text(entry.skin)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text(entry.category.uppercased())
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundColor(.cyan)
                Text(entry.source)
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                if let fromSkin = entry.fromSkin {
                    Text("FROM: \(fromSkin)")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("SOURCE SKIN ID SLOT")
                        .font(.system(size: 8, weight: .black))
                        .foregroundColor(.gray)
                    TextField("Leave blank to scan ZIP", text: Binding(
                        get: { sourceSlotIDs[entry.id] ?? "" },
                        set: { rawValue in
                            sourceSlotIDs[entry.id] = String(rawValue.filter(\.isNumber))
                        }
                    ))
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .keyboardType(.numberPad)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .background(Color.black.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                Spacer(minLength: 2)
                Button {
                    downloadAndConvert(entry)
                } label: {
                    HStack(spacing: 6) {
                        if downloadingID == entry.id {
                            ProgressView().tint(.white).scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.down.to.line")
                        }
                        Text(downloadingID == entry.id ? "DOWNLOADING" : "DOWNLOAD & CONVERT")
                            .font(.system(size: 9, weight: .black))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(red)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(entry.url == nil || downloadingID != nil)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private var artworkPlaceholder: some View {
        ZStack {
            Color.black.opacity(0.45)
            Image(systemName: "person.crop.square")
                .font(.system(size: 28))
                .foregroundColor(.gray)
        }
    }

    private func downloadAndConvert(_ entry: REINMissnapokitaRepositoryCatalog.Entry) {
        guard let remoteURL = entry.url, downloadingID == nil else { return }
        let selectedSourceSlot = sourceSlotIDs[entry.id].flatMap { rawValue -> String? in
            let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        let selectedOffset = selectedScriptOffset
        let sourceLabel = entry.fromSkin ?? "UNSPECIFIED SOURCE SLOT"
        let packageTitle = "\(entry.hero) • \(sourceLabel) → \(entry.skin)"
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
                        NSLocalizedDescriptionKey: "The downloaded ZIP is empty or exceeds the 512 MiB import safety limit."
                    ])
                }
                let signatureHandle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = signatureHandle.readData(ofLength: 4)
                try signatureHandle.close()
                guard signature.count >= 2,
                      signature[signature.startIndex] == 0x50,
                      signature[signature.index(after: signature.startIndex)] == 0x4B else {
                    throw NSError(domain: "REINCustomSkins", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "The download did not return a ZIP archive."
                    ])
                }

                let fileManager = FileManager.default
                let folder = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("CustomSkins", isDirectory: true)
                try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)

                let safeHero = entry.hero.replacingOccurrences(of: "/", with: "_")
                let safeSkin = entry.skin.replacingOccurrences(of: "/", with: "_")
                let destination = folder.appendingPathComponent("\(safeHero) - \(safeSkin).zip")
                if fileManager.fileExists(atPath: destination.path) {
                    try fileManager.removeItem(at: destination)
                }
                try fileManager.moveItem(at: temporaryURL, to: destination)

                await MainActor.run {
                    downloadingID = nil
                    statusMessage = "ZIP downloaded. Opening converter…"
                    onConvert(destination, packageTitle, selectedSourceSlot, selectedOffset)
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
