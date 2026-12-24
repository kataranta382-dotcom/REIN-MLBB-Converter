import SwiftUI
import UIKit
import Foundation

/// Reuses the artwork already shipped with REIN's public skin catalogs.
final class NIXArtworkCatalog {
    static let shared = NIXArtworkCatalog()

    private var heroArtwork: [String: String] = [:]
    private var skinArtwork: [String: String] = [:]
    private var skinNameArtwork: [String: String] = [:]
    private var loadingArtwork: [String: String] = [:]
    private var heroNames: [String] = []

    private init() {
        loadSkinCatalog()
        loadUpgradeCatalog()
        loadLoadingIntroCatalog()
        heroNames = Array(Set(heroNames)).sorted { $0.count > $1.count }
    }

    private func normalized(_ value: String) -> String {
        String(value.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        })
    }

    private func catalogJSON(_ name: String) -> [String: Any]? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return object
    }

    private func imageValue(_ row: [String: Any], keys: [String] = ["image", "image_url", "imageUrl", "thumbnail", "preview"]) -> String? {
        for key in keys {
            if let value = row[key] as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return nil
    }

    private func remember(hero: String, skin: String, image: String) {
        let heroKey = normalized(hero)
        let skinKey = normalized(skin)
        guard !heroKey.isEmpty, !skinKey.isEmpty, !image.isEmpty else { return }
        skinArtwork["\(heroKey)|\(skinKey)"] = image
        if skinKey.count >= 6 {
            if skinNameArtwork[skinKey] == nil {
                skinNameArtwork[skinKey] = image
            } else if skinNameArtwork[skinKey] != image {
                skinNameArtwork.removeValue(forKey: skinKey)
            }
        }
        if heroArtwork[heroKey] == nil {
            heroArtwork[heroKey] = image
        }
        if !heroNames.contains(where: { normalized($0) == heroKey }) {
            heroNames.append(hero)
        }
    }

    private func loadSkinCatalog() {
        guard let root = catalogJSON("skins") else { return }
        for hero in root["heroes"] as? [[String: Any]] ?? [] {
            let heroName = hero["name"] as? String ?? ""
            guard !heroName.isEmpty else { continue }
            for skin in hero["skins"] as? [[String: Any]] ?? [] {
                let name = (skin["skin_name"] as? String) ?? (skin["name"] as? String) ?? ""
                guard let image = imageValue(skin), !name.isEmpty else { continue }
                remember(hero: heroName, skin: name, image: image)
            }
        }
    }

    private func loadUpgradeCatalog() {
        guard let root = catalogJSON("skin_upgrades") else { return }
        for item in root["skin_upgrades"] as? [[String: Any]] ?? [] {
            let hero = item["hero"] as? String ?? ""
            guard !hero.isEmpty else { continue }
            if let baseName = item["base_name"] as? String,
               let baseImage = imageValue(item, keys: ["base_image"]) {
                remember(hero: hero, skin: baseName, image: baseImage)
            }
            for target in item["targets"] as? [[String: Any]] ?? [] {
                let targetName = target["name"] as? String ?? ""
                guard let image = imageValue(target), !targetName.isEmpty else { continue }
                remember(hero: hero, skin: targetName, image: image)
            }
        }
    }

    private func loadLoadingIntroCatalog() {
        guard let base = Bundle.main.resourceURL else { return }
        let candidates = [
            base.appendingPathComponent("NIXVault/NIXVaultData/flutter_assets/assets/data/loading_intro.json"),
            base.appendingPathComponent("NIXVaultData/flutter_assets/assets/data/loading_intro.json")
        ]
        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            guard let data = try? Data(contentsOf: url),
                  let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { continue }
            let rows: [[String: Any]]
            if let array = value as? [[String: Any]] {
                rows = array
            } else if let object = value as? [String: Any] {
                rows = (object["data"] as? [[String: Any]]) ?? (object["items"] as? [[String: Any]]) ?? []
            } else {
                rows = []
            }
            for row in rows {
                guard let image = imageValue(row) else { continue }
                for field in ["id", "name", "title", "code"] {
                    if let value = row[field] as? String, !value.isEmpty {
                        loadingArtwork[normalized(value)] = image
                    }
                }
            }
            if !loadingArtwork.isEmpty { return }
        }
    }

    func candidates(forHero hero: String?, skin: String? = nil) -> [String] {
        guard let hero, !hero.isEmpty else { return [] }
        let heroKey = normalized(hero)
        var result: [String] = []
        if let skin, let exact = skinArtwork["\(heroKey)|\(normalized(skin))"] {
            result.append(exact)
        }
        if let fallback = heroArtwork[heroKey] {
            result.append(fallback)
        }
        var seen = Set<String>()
        return result.filter { seen.insert($0).inserted }
    }

    func candidates(forText text: String) -> [String] {
        let textKey = normalized(text)
        guard !textKey.isEmpty else { return [] }
        if let loadingImage = loadingArtwork[textKey] {
            return [loadingImage]
        }

        let skinMatches = skinNameArtwork.keys
            .filter { $0.count >= 6 && textKey.contains($0) }
            .sorted { $0.count > $1.count }
        if let first = skinMatches.first, let image = skinNameArtwork[first] {
            return [image]
        }

        if let hero = heroNames.first(where: { textKey.contains(normalized($0)) }) {
            return candidates(forHero: hero)
        }
        return []
    }

    func candidatesForPack(named name: String, category: String) -> [String] {
        let nameKey = normalized(name)
        if category.localizedCaseInsensitiveContains("loading"),
           let image = loadingArtwork[nameKey] {
            return [image]
        }

        let firstToken = name.split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? name
        let tokenKey = normalized(firstToken)
        let aliases = ["bea": "Beatrix", "karie": "Karrie"]
        let resolved = aliases[tokenKey] ?? heroNames.first(where: { normalized($0) == tokenKey })
        if let resolved {
            return candidates(forHero: resolved)
        }
        return candidates(forText: name)
    }
}

struct NIXArtworkThumbnail: View {
    let candidates: [String]
    let title: String
    let category: String
    let dimension: CGFloat

    @State private var loadedImage: UIImage?

    private static let imageCache = NSCache<NSString, UIImage>()

    private var requestKey: String {
        candidates.joined(separator: "|")
    }

    var body: some View {
        ZStack {
            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(width: dimension, height: dimension)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.09), lineWidth: 1))
        .task(id: requestKey) {
            await loadPreview()
        }
    }

    private var placeholder: some View {
        let key = category.lowercased()
        let accent: Color = {
            if key.contains("interface") { return Color(red: 0.42, green: 0.28, blue: 0.82) }
            if key.contains("effect") || key.contains("radiant") { return Color(red: 0.76, green: 0.24, blue: 0.32) }
            if key.contains("loading") || key.contains("background") { return Color(red: 0.18, green: 0.48, blue: 0.72) }
            if key.contains("emote") || key.contains("preparation") { return Color(red: 0.14, green: 0.58, blue: 0.48) }
            return Color(red: 0.72, green: 0.16, blue: 0.22)
        }()
        let symbol: String = {
            if key.contains("interface") { return "rectangle.3.group.fill" }
            if key.contains("effect") || key.contains("radiant") { return "sparkles" }
            if key.contains("loading") || key.contains("background") { return "photo.artframe" }
            if key.contains("sound") { return "waveform" }
            if key.contains("vehicle") { return "car.fill" }
            if key.contains("emote") || key.contains("preparation") { return "face.smiling.fill" }
            if key.contains("restore") || key.contains("template") { return "shippingbox.fill" }
            return "person.crop.square.fill"
        }()
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [accent.opacity(0.75), Color.black.opacity(0.96)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.system(size: dimension * 0.38, weight: .bold))
                .foregroundColor(.white.opacity(0.72))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 2) {
                Text(category.uppercased())
                    .font(.system(size: max(6, dimension * 0.075), weight: .black))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
                Text(title)
                    .font(.system(size: max(7, dimension * 0.105), weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.65)
            }
            .padding(5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.35))
        }
    }

    @MainActor
    private func loadPreview() async {
        loadedImage = nil
        var seen = Set<String>()
        for raw in candidates {
            guard let url = normalizedURL(raw), seen.insert(url.absoluteString).inserted else { continue }
            let cacheKey = url.absoluteString as NSString
            if let cached = Self.imageCache.object(forKey: cacheKey) {
                loadedImage = cached
                return
            }

            var request = URLRequest(url: url)
            request.timeoutInterval = 18
            request.setValue("image/avif,image/webp,image/apng,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Mobile", forHTTPHeaderField: "User-Agent")

            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let image = UIImage(data: data) else {
                continue
            }
            Self.imageCache.setObject(image, forKey: cacheKey)
            loadedImage = image
            return
        }
    }

    private func normalizedURL(_ rawValue: String) -> URL? {
        var value = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "&amp;", with: "&")
        guard !value.isEmpty else { return nil }
        if value.hasPrefix("//") {
            value = "https:" + value
        } else if value.lowercased().hasPrefix("http://") {
            value = "https://" + String(value.dropFirst("http://".count))
        }
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host,
              host.contains("."),
              components.user == nil,
              components.password == nil else {
            return nil
        }
        return components.url
    }
}
