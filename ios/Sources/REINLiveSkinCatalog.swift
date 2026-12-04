import Foundation
import CommonCrypto

/// Read-only adapter for the public Yuyu/Lumina hero catalog.
/// Skin images and package links are matched by exact skin IDs, never by fallback.
enum REINLiveSkinCatalog {
    private static let endpoint = URL(string: "https://luminadata-v2.pages.dev/heroes-bytes.txt")!
    private static let key = Data(hex: "4a3f2e1d8c7b6a5f9e0d1c2b3a4f5e6d7c8b9a0e1f2d3c4b5a6f7e8d9c0b1a2f")
    private static let iv = Data(hex: "1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d")

    struct Package {
        let hero: String
        let skin: String
        let fromSkin: String?
        let imageURL: URL?
        let downloadURL: URL
    }

    private struct PayloadHero: Decodable {
        let heroInfo: HeroInfo
        let skins: [Skin]
        let defaultSkins: [SkinPackage]?
        let skinToSkin: [[SkinPackage]]?
        struct HeroInfo: Decodable { let name: String }
        struct Skin: Decodable { let id: Int; let name: String; let image: String }
        struct SkinPackage: Decodable { let skinInfo: Int; let sc: String }
    }

    static func fetchPackages() async throws -> [Package] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let encoded = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              let encrypted = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters) else {
            throw CatalogError.invalidPayload
        }
        let json = try decrypt(encrypted)
        let heroes = try JSONDecoder().decode([PayloadHero].self, from: json)
        var output: [Package] = []
        for hero in heroes {
            let skinsByID = Dictionary(uniqueKeysWithValues: hero.skins.map { ($0.id, $0) })
            for skin in hero.skins {
                var packageURL: URL?
                var sourceSkin: String?
                if let item = (hero.defaultSkins ?? []).first(where: { $0.skinInfo == skin.id }) {
                    packageURL = validPackageURL(item.sc)
                }
                if packageURL == nil {
                    for group in hero.skinToSkin ?? [] {
                        guard let target = group.first(where: { $0.skinInfo == skin.id }),
                              let candidate = validPackageURL(target.sc) else { continue }
                        packageURL = candidate
                        if let source = group.first, source.skinInfo != skin.id {
                            sourceSkin = skinsByID[source.skinInfo]?.name
                        }
                        break
                    }
                }
                guard let packageURL else { continue }
                let image = URL(string: skin.image)
                output.append(Package(
                    hero: hero.heroInfo.name,
                    skin: skin.name,
                    fromSkin: sourceSkin,
                    imageURL: image?.scheme?.lowercased() == "https" ? image : nil,
                    downloadURL: packageURL
                ))
            }
        }
        return output
    }

    private static func validPackageURL(_ value: String) -> URL? {
        guard let url = URL(string: value), url.scheme?.lowercased() == "https",
              ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else { return nil }
        return url
    }

    private static func decrypt(_ input: Data) throws -> Data {
        guard key.count == kCCKeySizeAES256, iv.count == kCCBlockSizeAES128 else {
            throw CatalogError.invalidKey
        }
        var output = Data(count: input.count + kCCBlockSizeAES128)
        var moved: size_t = 0
        let status = output.withUnsafeMutableBytes { outputBytes in
            input.withUnsafeBytes { inputBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(kCCOptionPKCS7Padding),
                                keyBytes.baseAddress, key.count, ivBytes.baseAddress,
                                inputBytes.baseAddress, input.count,
                                outputBytes.baseAddress, output.count, &moved)
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw CatalogError.decryptionFailed(status) }
        output.count = moved
        return output
    }

    private enum CatalogError: LocalizedError {
        case invalidPayload
        case invalidKey
        case decryptionFailed(CCCryptorStatus)
        var errorDescription: String? {
            switch self {
            case .invalidPayload: return "The live skin catalog returned invalid data."
            case .invalidKey: return "The live catalog key is invalid."
            case .decryptionFailed(let status): return "Could not decrypt live catalog data (\(status))."
            }
        }
    }
}

private extension Data {
    init(hex: String) {
        var bytes = [UInt8]()
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            if let byte = UInt8(hex[index..<next], radix: 16) { bytes.append(byte) }
            index = next
        }
        self.init(bytes)
    }
}
