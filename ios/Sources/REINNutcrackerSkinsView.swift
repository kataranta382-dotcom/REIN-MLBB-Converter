import SwiftUI
import Foundation
import UIKit
import Compression

private struct REINSkins3Catalog: Decodable { let heroes: [REINSkins3Hero] }
private struct REINSkins3Hero: Decodable, Identifiable {
    let heroId: Int
    let skins: [REINSkins3Skin]
    var id: Int { heroId }
}
private struct REINSkins3Skin: Decodable, Identifiable {
    let skinId: Int
    let category: Int
    let name: String
    let type: String
    let portrait: String
    let landscape: String
    let backupArchive: String
    let upgrades: [REINSkins3Upgrade]
    var id: String { "\(category):\(skinId)" }
}
private struct REINSkins3Upgrade: Decodable {
    let archive: String
    let targetCategory: Int
    let targetSkinId: Int
}
private struct REINSkins3Manifest: Decodable {
    let verified_urls: [String]
    let verified_count: Int?
    let failed_count: Int?
    let verified_at: String?
}
private struct REINSkins3Slot: Identifiable {
    let id: String
    let title: String
    let url: URL
    let backup: Bool
}
private enum REINSkins3Slots {
    static func archiveURL(_ raw: String) -> URL? {
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              let host = c.host?.lowercased(),
              ["github.com", "raw.githubusercontent.com", "codeload.github.com"].contains(host),
              URL(fileURLWithPath: c.path).pathExtension.lowercased() == "zip" else { return nil }
        return c.url
    }
    static func forSkin(_ target: REINSkins3Skin, hero: REINSkins3Hero) -> [REINSkins3Slot] {
        var rows: [REINSkins3Slot] = []
        var seen = Set<String>()
        for base in hero.skins {
            for upgrade in base.upgrades where upgrade.targetSkinId == target.skinId && upgrade.targetCategory == target.category {
                guard let url = archiveURL(upgrade.archive), seen.insert(url.absoluteString.lowercased()).inserted else { continue }
                rows.append(.init(id: "up:\(base.skinId):\(target.skinId):\(url.absoluteString)",
                                  title: "\(base.name) → \(target.name)", url: url, backup: false))
            }
        }
        if let url = archiveURL(target.backupArchive), seen.insert(url.absoluteString.lowercased()).inserted {
            rows.append(.init(id: "backup:\(target.skinId):\(url.absoluteString)",
                              title: "\(target.name) Backup", url: url, backup: true))
        }
        return rows.sorted { !$0.backup && $1.backup }
    }
}

struct REINNutcrackerSkinsView: View {
    @State private var catalog: REINSkins3Catalog?
    @State private var verifiedURLs = Set<String>()
    @State private var heroNames = [Int: String]()
    @State private var search = ""
    @State private var errorMessage: String?

    private let red = Color(red: 0.78, green: 0.20, blue: 0.28)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var heroes: [REINSkins3Hero] { catalog?.heroes ?? [] }
    private var filtered: [REINSkins3Hero] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return heroes }
        return heroes.filter { h in
            heroName(h).localizedCaseInsensitiveContains(q) ||
            String(h.heroId).contains(q) ||
            h.skins.contains { $0.name.localizedCaseInsensitiveContains(q) || String($0.skinId).contains(q) }
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("REIN SKINS 3")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("NutCracker 1.8.2 • select a hero, open a skin, then choose a verified slot.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.62))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [red.opacity(0.25), panel, .black.opacity(0.8)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    HStack(spacing: 8) {
                        stat(heroes.count, "HEROES")
                        stat(heroes.reduce(0) { $0 + $1.skins.count }, "SKINS")
                        stat(verifiedURLs.count, "VERIFIED ZIPs")
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundColor(.gray)
                        TextField("Search hero, skin or Skin ID", text: $search)
                            .font(.system(size: 12))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundColor(.white)
                    }
                    .padding(11)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    if let errorMessage {
                        notice("CATALOG ERROR", errorMessage, color: .orange)
                    } else if catalog == nil {
                        notice("LOADING", "Reading the bundled NutCracker skin catalog…", color: red)
                    } else if verifiedURLs.isEmpty {
                        notice("ZIP VERIFICATION PENDING",
                               "Previews are ready. Download slots stay locked until their source links pass the live HTTP and ZIP-signature audit.",
                               color: .orange)
                    }

                    LazyVStack(spacing: 9) {
                        ForEach(filtered) { hero in
                            NavigationLink(destination: REINSkins3HeroView(
                                hero: hero, name: heroName(hero), verified: verifiedURLs, red: red, panel: panel
                            )) {
                                heroRow(hero)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("Catalog source: NutCracker Tools 1.8.2. Downloads are saved locally and are not automatically imported or applied.")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.45))
                }
                .padding(13)
            }
            .background(Color(red: 0.012, green: 0.015, blue: 0.022))
            .navigationTitle("REIN Skins 3")
            .navigationBarTitleDisplayMode(.inline)
        }
        .navigationViewStyle(.stack)
        .onAppear(perform: load)
    }

    private func stat(_ value: Int, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value.formatted()).font(.system(size: 17, weight: .black)).foregroundColor(.white)
            Text(title).font(.system(size: 7, weight: .black)).foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func notice(_ title: String, _ message: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 10, weight: .black)).foregroundColor(color)
            Text(message).font(.system(size: 10)).foregroundColor(.white.opacity(0.68))
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func heroName(_ hero: REINSkins3Hero) -> String {
        heroNames[hero.heroId] ?? "Hero \(hero.heroId)"
    }

    private func heroRow(_ hero: REINSkins3Hero) -> some View {
        let art = hero.skins.first(where: { !$0.portrait.isEmpty })?.portrait
        let slots = hero.skins.reduce(0) { count, skin in
            count + REINSkins3Slots.forSkin(skin, hero: hero).filter { verifiedURLs.contains($0.url.absoluteString.lowercased()) }.count
        }
        return HStack(spacing: 10) {
            artwork(art, height: 66, width: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(heroName(hero)).font(.system(size: 13, weight: .black)).foregroundColor(.white)
                Text("HERO ID \(hero.heroId) • \(hero.skins.count) SKINS")
                    .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundColor(red)
                Text("\(slots) VERIFIED SLOTS")
                    .font(.system(size: 8, weight: .black)).foregroundColor(slots > 0 ? .green : .white.opacity(0.45))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .black)).foregroundColor(.gray)
        }
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    @ViewBuilder
    private func artwork(_ raw: String?, height: CGFloat, width: CGFloat) -> some View {
        if let raw, let url = URL(string: raw), url.scheme?.lowercased() == "https" {
            AsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() }
                else { ZStack { Color.white.opacity(0.05); ProgressView().tint(red) } }
            }
            .frame(width: width, height: height)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Image(systemName: "person.crop.square")
                .font(.system(size: 25)).foregroundColor(red)
                .frame(width: width, height: height)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func inflate(_ data: Data) -> Data? {
        let capacity = 4 * 1024 * 1024
        var output = [UInt8](repeating: 0, count: capacity)
        let size: Int = data.withUnsafeBytes { src in
            output.withUnsafeMutableBytes { dst in
                guard let s = src.bindMemory(to: UInt8.self).baseAddress,
                      let d = dst.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(d, capacity, s, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        return size > 0 && size < capacity ? Data(output.prefix(size)) : nil
    }

    private func load() {
        do {
            var compressedCatalog = Data()
            for index in 1...10 {
                let name = String(format: "rein_skins_3_catalog_part_%02d", index)
                guard let url = Bundle.main.url(forResource: name, withExtension: "bin", subdirectory: "Catalog")
                        ?? Bundle.main.url(forResource: name, withExtension: "bin") else {
                    throw NSError(domain: "REINSkins3", code: 1, userInfo: [NSLocalizedDescriptionKey: "Catalog part \(index) is missing from the app bundle."])
                }
                compressedCatalog.append(try Data(contentsOf: url))
            }
            guard let json = inflate(compressedCatalog) else {
                throw NSError(domain: "REINSkins3", code: 2, userInfo: [NSLocalizedDescriptionKey: "The bundled catalog could not be decoded."])
            }
            catalog = try JSONDecoder().decode(REINSkins3Catalog.self, from: json)

            if let url = Bundle.main.url(forResource: "rein_skins_3_verified_archives", withExtension: "json", subdirectory: "Catalog")
                    ?? Bundle.main.url(forResource: "rein_skins_3_verified_archives", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let manifest = try? JSONDecoder().decode(REINSkins3Manifest.self, from: data) {
                verifiedURLs = Set(manifest.verified_urls.map { $0.lowercased() })
            }

            Task { @MainActor in
                if let existing = try? await REINJuanchoHeroCatalog.fetchHeroes() {
                    var names = [Int: String]()
                    for hero in existing {
                        if let id = hero.gameHeroID.flatMap(Int.init) { names[id] = hero.name }
                    }
                    heroNames = names
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct REINSkins3HeroView: View {
    let hero: REINSkins3Hero
    let name: String
    let verified: Set<String>
    let red: Color
    let panel: Color

    private var skins: [REINSkins3Skin] { hero.skins.sorted { $0.skinId < $1.skinId } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                Text(name.uppercased()).font(.system(size: 21, weight: .black)).foregroundColor(.white)
                Text("HERO ID \(hero.heroId) • \(skins.count) SKINS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(red)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                    ForEach(skins) { skin in
                        NavigationLink(destination: REINSkins3SkinView(
                            hero: hero, heroName: name, skin: skin, verified: verified, red: red, panel: panel
                        )) {
                            let count = REINSkins3Slots.forSkin(skin, hero: hero).filter { verified.contains($0.url.absoluteString.lowercased()) }.count
                            VStack(alignment: .leading, spacing: 5) {
                                AsyncImage(url: URL(string: skin.portrait)) { phase in
                                    if let image = phase.image { image.resizable().scaledToFill() }
                                    else { Rectangle().fill(Color.white.opacity(0.05)) }
                                }
                                .frame(height: 132).frame(maxWidth: .infinity).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(skin.name).font(.system(size: 10, weight: .bold)).foregroundColor(.white).lineLimit(2)
                                Text("ID \(skin.skinId) • \(count) VERIFIED SLOTS")
                                    .font(.system(size: 7, weight: .black, design: .monospaced))
                                    .foregroundColor(count > 0 ? .green : red)
                            }
                            .padding(8).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(13)
        }
        .background(Color(red: 0.012, green: 0.015, blue: 0.022))
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct REINSkins3SkinView: View {
    let hero: REINSkins3Hero
    let heroName: String
    let skin: REINSkins3Skin
    let verified: Set<String>
    let red: Color
    let panel: Color

    @State private var downloading = Set<String>()
    @State private var message: String?
    @State private var alertText = ""
    @State private var showAlert = false

    private var allSlots: [REINSkins3Slot] { REINSkins3Slots.forSkin(skin, hero: hero) }
    private var slots: [REINSkins3Slot] { allSlots.filter { verified.contains($0.url.absoluteString.lowercased()) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                AsyncImage(url: URL(string: skin.landscape)) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Rectangle().fill(Color.white.opacity(0.05)) }
                }
                .frame(height: 178).frame(maxWidth: .infinity).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                Text(heroName.uppercased()).font(.system(size: 9, weight: .black)).foregroundColor(red)
                Text(skin.name).font(.system(size: 22, weight: .black)).foregroundColor(.white)
                Text("HERO ID \(hero.heroId) • SKIN ID \(skin.skinId) • CATEGORY \(skin.category)")
                    .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundColor(.white.opacity(0.55))
                HStack {
                    slotCount(allSlots.count, "SOURCE SLOTS")
                    slotCount(slots.count, "VERIFIED SLOTS")
                }
                if slots.isEmpty {
                    Text(allSlots.isEmpty
                         ? "No replacement or backup ZIP mapping is listed for this skin."
                         : "The catalog lists \(allSlots.count) archive slot(s), but none passed the live ZIP verification. Downloads remain disabled.")
                        .font(.system(size: 10)).foregroundColor(.orange)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    Text("AVAILABLE DOWNLOAD SLOTS").font(.system(size: 10, weight: .black)).foregroundColor(red)
                    ForEach(slots) { slot in
                        VStack(alignment: .leading, spacing: 7) {
                            Label(slot.title, systemImage: slot.backup ? "archivebox.fill" : "arrow.left.arrow.right")
                                .font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                            Text("SOURCE VERIFIED • ZIP SIGNATURE").font(.system(size: 8, weight: .black, design: .monospaced)).foregroundColor(.green)
                            Button { download(slot) } label: {
                                HStack {
                                    if downloading.contains(slot.id) { ProgressView().tint(.white) }
                                    else { Image(systemName: "arrow.down.to.line") }
                                    Text(downloading.contains(slot.id) ? "DOWNLOADING…" : "DOWNLOAD SLOT")
                                        .font(.system(size: 9, weight: .black))
                                }
                                .foregroundColor(.white).frame(maxWidth: .infinity).padding(10)
                                .background(red).clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain).disabled(!downloading.isEmpty)
                        }
                        .padding(11).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                if let message { Text(message).font(.system(size: 10)).foregroundColor(message.contains("failed") ? .orange : .green) }
                Text("Saved ZIPs go to Documents/REINDownloads/REINSkins3. No automatic import or conversion.")
                    .font(.system(size: 9)).foregroundColor(.white.opacity(0.48))
            }
            .padding(13)
        }
        .background(Color(red: 0.012, green: 0.015, blue: 0.022))
        .navigationTitle(skin.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("REIN Skins 3", isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        } message: { Text(alertText) }
    }

    private func slotCount(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value.formatted()).font(.system(size: 17, weight: .black)).foregroundColor(.white)
            Text(label).font(.system(size: 7, weight: .black)).foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(9)
        .background(panel).clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func download(_ slot: REINSkins3Slot) {
        guard verified.contains(slot.url.absoluteString.lowercased()), downloading.isEmpty else { return }
        downloading.insert(slot.id)
        message = "Downloading \(slot.title)…"
        var request = URLRequest(url: slot.url)
        request.httpMethod = "GET"
        request.timeoutInterval = 120
        request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")
        request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: request) { temp, response, error in
            func finish(_ text: String, saved: URL? = nil) {
                DispatchQueue.main.async {
                    downloading.remove(slot.id)
                    message = text
                    if let saved {
                        alertText = "Downloaded and ZIP structure checked. CRC is checked by the converter during extraction. Saved to Documents/REINDownloads/REINSkins3/\(saved.lastPathComponent)"
                        showAlert = true
                    }
                }
            }
            if let error { finish("Download failed: \(error.localizedDescription)"); return }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temp else {
                finish("Download failed: source returned an invalid HTTP response."); return
            }
            let final = http.url ?? slot.url
            let host = final.host?.lowercased() ?? ""
            guard final.scheme?.lowercased() == "https",
                  host == "github.com" || host == "raw.githubusercontent.com" || host == "codeload.github.com" || host.hasSuffix(".githubusercontent.com") else {
                finish("Download blocked: unexpected redirect host."); return
            }
            do {
                let size = (try FileManager.default.attributesOfItem(atPath: temp.path)[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0 && size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "REINSkins3", code: 3, userInfo: [NSLocalizedDescriptionKey: "Archive is empty or exceeds 1 GB."])
                }
                let handle = try FileHandle(forReadingFrom: temp)
                let signature = Array(handle.readData(ofLength: 4))
                try handle.close()
                let isZIP = signature.starts(with: [0x50, 0x4B, 0x03, 0x04]) ||
                            signature.starts(with: [0x50, 0x4B, 0x05, 0x06]) ||
                            signature.starts(with: [0x50, 0x4B, 0x07, 0x08])
                guard isZIP else { throw NSError(domain: "REINSkins3", code: 4, userInfo: [NSLocalizedDescriptionKey: "Downloaded data is not a ZIP archive."]) }
                let summary = try REINSkinZIPPreflight.inspect(at: temp)
                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                    .appendingPathComponent("REINSkins3", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let base = slot.url.deletingPathExtension().lastPathComponent.replacingOccurrences(
                    of: #"[^A-Za-z0-9._-]"#, with: "_", options: .regularExpression
                )
                let file = "\(heroName)_\(skin.skinId)_\(base)_\(UUID().uuidString.prefix(8)).zip"
                let destination = root.appendingPathComponent(file)
                try FileManager.default.moveItem(at: temp, to: destination)
                finish("Saved after ZIP structure check: \(summary.fileCount) files. CRC will be checked by the converter during extraction.", saved: destination)
            } catch {
                finish("Download failed: \(error.localizedDescription)")
            }
        }.resume()
    }
}
