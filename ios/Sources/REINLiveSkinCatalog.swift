import Foundation
import CommonCrypto

/// Read-only iOS adapter for Yuyu's public hero/skin catalogue.
/// Skin identity, portrait, artwork and package URL are kept as separate fields.
enum REINLiveSkinCatalog {
    private static let endpoint = URL(string: "https://luminadata-v2.pages.dev/heroes-bytes.txt")!
    private static let key = Data(hex: "4a3f2e1d8c7b6a5f9e0d1c2b3a4f5e6d7c8b9a0e1f2d3c4b5a6f7e8d9c0b1a2f")
    private static let iv = Data(hex: "1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d")

    struct Hero: Identifiable {
        let id: Int
        let name: String
        let portraitURL: URL?
        let role: String
        let lane: String
        let skins: [Skin]
    }

    struct Skin: Identifiable {
        let id: Int
        let name: String
        let type: String
        let imageURL: URL?
        let downloadURL: URL?
        let fromSkin: String?
    }

    private struct PayloadHero: Decodable {
        let heroInfo: HeroInfo
        let skins: [PayloadSkin]
        let defaultSkins: [SkinPackage]?
        let skinToSkin: [[SkinPackage]]?

        struct HeroInfo: Decodable {
            let id: Int?
            let name: String
            let portraitIcon: String?
            let role: String?
            let lane: String?
        }

        struct PayloadSkin: Decodable {
            let id: Int
            let name: String
            let image: String?
            let type: String?
        }

        struct SkinPackage: Decodable {
            let skinInfo: Int
            let sc: String
        }
    }

    static func fetchHeroes() async throws -> [Hero] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 30
        request.setValue("text/plain", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        guard let encoded = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              let encrypted = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters) else {
            throw CatalogError.invalidPayload
        }

        let json = try decrypt(encrypted)
        let payload = try JSONDecoder().decode([PayloadHero].self, from: json)

        return payload.enumerated().map { index, item in
            let skinsByID = Dictionary(item.skins.map { ($0.id, $0) },
                                       uniquingKeysWith: { first, _ in first })
            let skins = item.skins.map { rawSkin -> Skin in
                var packageURL = item.defaultSkins?
                    .first(where: { $0.skinInfo == rawSkin.id })
                    .flatMap { validPackageURL($0.sc) }
                var sourceSkinName: String?

                // Yuyu's Skin-to-Skin groups store the replacement at the LAST
                // element. Do not match the first/source element as a target.
                if packageURL == nil {
                    for group in item.skinToSkin ?? [] {
                        guard let target = group.last,
                              target.skinInfo == rawSkin.id,
                              let candidate = validPackageURL(target.sc) else { continue }
                        packageURL = candidate
                        if let source = group.first, source.skinInfo != rawSkin.id {
                            sourceSkinName = skinsByID[source.skinInfo]?.name
                        }
                        break
                    }
                }

                return Skin(
                    id: rawSkin.id,
                    name: rawSkin.name,
                    type: rawSkin.type ?? "",
                    imageURL: validImageURL(rawSkin.image),
                    downloadURL: packageURL,
                    fromSkin: sourceSkinName
                )
            }

            return Hero(
                id: item.heroInfo.id ?? index + 1,
                name: item.heroInfo.name,
                portraitURL: validImageURL(item.heroInfo.portraitIcon),
                role: item.heroInfo.role ?? "Other",
                lane: item.heroInfo.lane ?? "",
                skins: skins
            )
        }
    }

    private static func validImageURL(_ value: String?) -> URL? {
        guard let value,
              let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              url.host != nil else { return nil }
        return url
    }

    private static func validPackageURL(_ value: String) -> URL? {
        guard let url = URL(string: value),
              url.scheme?.lowercased() == "https",
              url.host != nil,
              ["zip", "unity3d"].contains(url.pathExtension.lowercased()) else {
            return nil
        }
        return url
    }

    private static func decrypt(_ input: Data) throws -> Data {
        guard key.count == kCCKeySizeAES256,
              iv.count == kCCBlockSizeAES128 else {
            throw CatalogError.invalidKey
        }

        let outputCapacity = input.count + kCCBlockSizeAES128
        var output = Data(count: outputCapacity)
        var moved: size_t = 0
        let status = output.withUnsafeMutableBytes { outputBytes in
            input.withUnsafeBytes { inputBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            key.count,
                            ivBytes.baseAddress,
                            inputBytes.baseAddress,
                            input.count,
                            outputBytes.baseAddress,
                            outputCapacity,
                            &moved
                        )
                    }
                }
            }
        }

        guard status == kCCSuccess else {
            throw CatalogError.decryptionFailed(status)
        }
        output.count = moved
        return output
    }

    private enum CatalogError: LocalizedError {
        case invalidPayload
        case invalidKey
        case decryptionFailed(CCCryptorStatus)

        var errorDescription: String? {
            switch self {
            case .invalidPayload:
                return "The live skin catalogue returned invalid data."
            case .invalidKey:
                return "The live catalogue key is invalid."
            case .decryptionFailed(let status):
                return "Could not decrypt live catalogue data (\(status))."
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
            if let byte = UInt8(hex[index..<next], radix: 16) {
                bytes.append(byte)
            }
            index = next
        }
        self.init(bytes)
    }
}
