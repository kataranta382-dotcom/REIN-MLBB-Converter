import Foundation
import ZIPFoundation

/// Holds the license-gated catalog in memory. Catalog resources are never written
/// to the app bundle or to a persistent on-disk cache.
final class REINProtectedCatalogStore {
    static let shared = REINProtectedCatalogStore()

    private let lock = NSLock()
    private var resources: [String: Data] = [:]
    private var activeLicenseKey = ""
    private var activeDeviceID = ""

    private init() {}

    enum StoreError: LocalizedError {
        case invalidResponse(Int)
        case invalidArchive
        case missingRequiredResources
        case resourceTooLarge(String)
        case notAuthorized

        var errorDescription: String? {
            switch self {
            case .invalidResponse(let status):
                return "Protected catalog server returned HTTP \(status)."
            case .invalidArchive:
                return "Protected catalog package is invalid."
            case .missingRequiredResources:
                return "Protected catalog is incomplete. Reinstall or contact REIN Admin."
            case .resourceTooLarge(let path):
                return "Protected catalog resource exceeds the safety limit: \(path)"
            case .notAuthorized:
                return "A valid REIN license is required to access protected downloads."
            }
        }
    }

    func preload(licenseKey: String, deviceID: String) async throws {
        var request = URLRequest(
            url: REINLicenseConfig.projectURL.appendingPathComponent("functions/v1/rein-catalog")
        )
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue(REINLicenseConfig.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(REINLicenseConfig.publishableKey)", forHTTPHeaderField: "Authorization")
        request.setValue(licenseKey, forHTTPHeaderField: "x-rein-license-key")
        request.setValue(deviceID, forHTTPHeaderField: "x-rein-device-id")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/zip", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["action": "catalog"])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw StoreError.invalidResponse((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        guard data.count <= 100 * 1024 * 1024 else {
            throw StoreError.resourceTooLarge("catalog-source.zip")
        }

        let archive: Archive
        do {
            archive = try Archive(data: data, accessMode: .read)
        } catch {
            throw StoreError.invalidArchive
        }

        var loaded: [String: Data] = [:]
        var totalBytes = 0
        for entry in archive where entry.type == .file {
            let rawPath = entry.path.replacingOccurrences(of: "\\\\", with: "/")
            let components = rawPath.split(separator: "/")
            guard !rawPath.hasPrefix("/"),
                  !components.isEmpty,
                  !components.contains(".."),
                  !components.contains(".") else {
                throw StoreError.invalidArchive
            }
            let path = components.map { $0.lowercased() }.joined(separator: "/")
            guard loaded[path] == nil else { throw StoreError.invalidArchive }

            var item = Data()
            do {
                _ = try archive.extract(entry) { chunk in
                    item.append(chunk)
                    if item.count > 32 * 1024 * 1024 {
                        throw StoreError.resourceTooLarge(path)
                    }
                }
            } catch {
                throw error
            }
            totalBytes += item.count
            guard totalBytes <= 128 * 1024 * 1024 else {
                throw StoreError.resourceTooLarge("catalog package")
            }
            loaded[path] = item
        }

        // Refuse to start the main UI with a partial catalog.
        let hasNutcracker = loaded["catalog/rein_nutcracker_catalog.json"] != nil
        let hasSkins = loaded["catalog/skins.json"] != nil
        let hasUpgrades = loaded["catalog/skin_upgrades.json"] != nil
        guard hasNutcracker && hasSkins && hasUpgrades else {
            throw StoreError.missingRequiredResources
        }

        store(resources: loaded, licenseKey: licenseKey, deviceID: deviceID)
    }

    private func store(resources: [String: Data], licenseKey: String, deviceID: String) {
        lock.lock()
        self.resources = resources
        activeLicenseKey = licenseKey
        activeDeviceID = deviceID
        lock.unlock()
    }

    func data(named name: String, subdirectory: String? = "Catalog") -> Data? {
        let file = name.lowercased().hasSuffix(".json") || name.lowercased().hasSuffix(".bin")
            ? name
            : "\(name).json"
        let path = [subdirectory, file]
            .compactMap { $0?.trimmingCharacters(in: CharacterSet(charactersIn: "/")) }
            .filter { !$0.isEmpty }
            .joined(separator: "/")
        lock.lock()
        defer { lock.unlock() }
        return resources[Self.normalizedPath(path)]
    }

    func containsResource(named name: String, subdirectory: String? = "Catalog") -> Bool {
        data(named: name, subdirectory: subdirectory) != nil
    }

    /// Adds license/device proof only to REIN's protected download-proxy URLs.
    /// User-added third-party links remain ordinary HTTPS downloads.
    func authorizedRequest(for url: URL) throws -> URLRequest {
        var request = URLRequest(url: url)
        let base = REINLicenseConfig.projectURL
        let isREINProxy = url.scheme?.lowercased() == "https"
            && url.host?.lowercased() == base.host?.lowercased()
            && url.path.contains("/functions/v1/rein-catalog/download/")

        guard isREINProxy else { return request }

        lock.lock()
        let licenseKey = activeLicenseKey
        let deviceID = activeDeviceID
        lock.unlock()

        guard !licenseKey.isEmpty, !deviceID.isEmpty else {
            throw StoreError.notAuthorized
        }
        request.setValue(REINLicenseConfig.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(REINLicenseConfig.publishableKey)", forHTTPHeaderField: "Authorization")
        request.setValue(licenseKey, forHTTPHeaderField: "x-rein-license-key")
        request.setValue(deviceID, forHTTPHeaderField: "x-rein-device-id")
        request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")
        return request
    }

    private static func normalizedPath(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "/")
            .split(separator: "/")
            .map { $0.lowercased() }
            .joined(separator: "/")
    }
}
