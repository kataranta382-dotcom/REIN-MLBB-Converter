import Foundation

/// Read-only facts recovered from the AetherFX 4.4 APKS package.
/// This model deliberately distinguishes bundled files, runtime-only JSON
/// references, and app-session-gated Cloud Vault metadata.
struct REINAetherFX44PackageFindings: Decodable {
    struct Source: Decodable {
        let file: String
        let sha256: String
        let nestedAPKCount: Int
        let archiveEntries: Int
        let extractedBytes: Int
        let candidateURLCount: Int
        let textResourceCount: Int

        enum CodingKeys: String, CodingKey {
            case file, sha256
            case nestedAPKCount = "nested_apk_count"
            case archiveEntries = "archive_entries"
            case extractedBytes = "extracted_bytes"
            case candidateURLCount = "candidate_url_count"
            case textResourceCount = "text_resource_count"
        }
    }

    struct PackagedJSON: Decodable, Identifiable {
        let path: String
        let purpose: String
        let skinCatalog: Bool

        var id: String { path }

        enum CodingKeys: String, CodingKey {
            case path, purpose
            case skinCatalog = "skin_catalog"
        }
    }

    struct JSONReference: Decodable, Identifiable {
        let name: String
        let status: String
        let downloadableDirectURLFound: Bool

        var id: String { name }

        enum CodingKeys: String, CodingKey {
            case name, status
            case downloadableDirectURLFound = "downloadable_direct_url_found"
        }
    }

    struct CloudVaultTransport: Decodable {
        let keyEndpoint: String
        let bundleEndpoint: String
        let sessionHeader: String
        let bundleFormat: String
        let requiresOfficialAppSession: Bool
        let directREINSyncEnabled: Bool
        let status: String

        enum CodingKeys: String, CodingKey {
            case status
            case keyEndpoint = "key_endpoint"
            case bundleEndpoint = "bundle_endpoint"
            case sessionHeader = "session_header"
            case bundleFormat = "bundle_format"
            case requiresOfficialAppSession = "requires_official_app_session"
            case directREINSyncEnabled = "direct_rein_sync_enabled"
        }
    }

    let source: Source
    let packagedJSONFiles: [PackagedJSON]
    let jsonNamesReferencedByAppCode: [JSONReference]
    let cloudVaultTransport: CloudVaultTransport
    let backupRestoreMarkers: [String]
    let customActionAndTransformationMarkers: [String]
    let customActionSkinLabelsFound: [String]
    let moduleOrPackageNamesReferencedByAppCode: [String]
    let metadataFields: [String]
    let interpretation: [String]

    enum CodingKeys: String, CodingKey {
        case source, interpretation
        case packagedJSONFiles = "packaged_json_files"
        case jsonNamesReferencedByAppCode = "json_names_referenced_by_app_code"
        case cloudVaultTransport = "cloud_vault_transport"
        case backupRestoreMarkers = "backup_restore_markers"
        case customActionAndTransformationMarkers = "custom_action_and_transformation_markers"
        case customActionSkinLabelsFound = "custom_action_skin_labels_found"
        case moduleOrPackageNamesReferencedByAppCode = "module_or_package_names_referenced_by_app_code"
        case metadataFields = "metadata_fields"
    }

    static func loadBundled() -> REINAetherFX44PackageFindings? {
        guard let url = Bundle.main.url(
            forResource: "aetherfx44_package_findings",
            withExtension: "json",
            subdirectory: "Catalog"
        ) ?? Bundle.main.url(
            forResource: "aetherfx44_package_findings",
            withExtension: "json"
        ), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(REINAetherFX44PackageFindings.self, from: data)
    }
}
