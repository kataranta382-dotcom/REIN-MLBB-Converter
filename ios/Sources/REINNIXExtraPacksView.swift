import SwiftUI
import Foundation

private struct NIXExtraPack: Decodable, Identifiable {
    let category: String
    let name: String
    let url: String
    let image: String
    var id: String { url }
}

struct REINNIXExtraPacksView: View {
    @State private var category = "Skin Upgrade"
    @State private var query = ""
    @State private var message = ""
    @State private var busy: Set<String> = []
    private let categories = ["Skin Upgrade", "Loading Intro", "Interface", "Effect File"]
    private let red = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private static let packs: [NIXExtraPack] = {
        guard let data = REINProtectedCatalogStore.shared.data(named: "nix_extra_packs") else { return [] }
        return (try? JSONDecoder().decode([NIXExtraPack].self, from: data)) ?? []
    }()
    private let effectPreviews = ["https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/images-3.jpeg","https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/images-4.jpeg","https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/images-5.jpeg","https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/kimmy.png","https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/ruby.png","https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/vale.png"]
    private var filtered: [NIXExtraPack] {
        Self.packs.filter { $0.category == category && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(categories, id: \.self) { item in
                        Button {
                            category = item
                            query = ""
                        } label: {
                            Text(item.uppercased()).font(.system(size: 10, weight: .black))
                                .foregroundColor(.white).padding(10)
                                .background(category == item ? red : panel).clipShape(Capsule())
                        }.buttonStyle(.plain)
                    }
                }
            }
            TextField("Search packs", text: $query)
                .foregroundColor(.white).padding(10).background(panel)
            Text("\(category.uppercased()) • \(filtered.count) PACKS")
                .font(.system(size: 11, weight: .black)).foregroundColor(red)
            if category == "Effect File" && query.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(effectPreviews, id: \.self) { raw in
                            AsyncImage(url: URL(string: raw)) { phase in
                                if let image = phase.image { image.resizable().scaledToFill() }
                                else { Image(systemName: "photo").foregroundColor(.gray) }
                            }.frame(width: 90, height: 65).clipped().cornerRadius(8)
                        }
                    }
                }
                Text("Source previews • not mapped to individual ZIPs")
                    .font(.system(size: 9)).foregroundColor(.gray)
            }
            LazyVStack(spacing: 8) {
                ForEach(filtered) { pack in
                    HStack {
                        if let url = URL(string: pack.image), url.scheme == "https" {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image { image.resizable().scaledToFill() }
                                else { Image(systemName: "photo").foregroundColor(.gray) }
                            }.frame(width: 72, height: 60).clipped()
                        } else {
                            Image(systemName: "shippingbox").foregroundColor(.gray).frame(width: 72, height: 60)
                        }
                        Text(pack.name).font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        Spacer()
                        Button(busy.contains(pack.id) ? "WAIT" : "DOWNLOAD") { download(pack) }
                            .font(.system(size: 9, weight: .black)).foregroundColor(.white)
                            .padding(8).background(red).clipShape(Capsule())
                            .disabled(busy.contains(pack.id))
                    }.padding(10).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            if !message.isEmpty { Text(message).font(.system(size: 11)).foregroundColor(.white) }
        }
    }
    private func download(_ pack: NIXExtraPack) {
        guard let url = URL(string: pack.url), url.scheme == "https",
              url.host == "raw.githubusercontent.com"
                || url.host == REINLicenseConfig.projectURL.host else { return }
        let downloadRequest: URLRequest
        do {
            downloadRequest = try REINProtectedCatalogStore.shared.authorizedRequest(for: url)
        } catch {
            message = "Download blocked: \(error.localizedDescription)"
            return
        }
        busy.insert(pack.id)
        message = "Downloading \(pack.name)…"
        URLSession.shared.downloadTask(with: downloadRequest) { temp, response, error in
            do {
                guard error == nil, let temp, let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      http.url?.scheme == "https",
                      ["raw.githubusercontent.com", "github.com", "objects.githubusercontent.com", REINLicenseConfig.projectURL.host ?? ""].contains(http.url?.host ?? "") else {
                    throw NSError(domain: "NIX", code: 1, userInfo: [NSLocalizedDescriptionKey: "Download failed"])
                }
                let handle = try FileHandle(forReadingFrom: temp)
                let signature = handle.readData(ofLength: 2)
                try handle.close()
                guard signature == Data([0x50, 0x4b]) else {
                    throw NSError(domain: "NIX", code: 2, userInfo: [NSLocalizedDescriptionKey: "Not a ZIP archive"])
                }
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads/NIXVault/\(pack.category)", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                var dest = folder.appendingPathComponent(url.lastPathComponent)
                if FileManager.default.fileExists(atPath: dest.path) {
                    dest = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(url.lastPathComponent)")
                }
                try FileManager.default.moveItem(at: temp, to: dest)
                let saved = dest.lastPathComponent
                DispatchQueue.main.async {
                    busy.remove(pack.id)
                    message = "Saved: \(pack.category)/\(saved)"
                }
            } catch {
                DispatchQueue.main.async {
                    busy.remove(pack.id)
                    message = error.localizedDescription
                }
            }
        }.resume()
    }
}
