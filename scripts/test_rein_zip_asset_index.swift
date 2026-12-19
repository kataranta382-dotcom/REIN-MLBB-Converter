import Foundation

func append16(_ value: UInt16, to data: inout Data) {
    data.append(UInt8(value & 0xff))
    data.append(UInt8((value >> 8) & 0xff))
}

func append32(_ value: UInt32, to data: inout Data) {
    append16(UInt16(value & 0xffff), to: &data)
    append16(UInt16((value >> 16) & 0xffff), to: &data)
}

func makeZIP(names: [String]) -> Data {
    var local = Data()
    var central = Data()
    for name in names {
        let nameData = Data(name.utf8)
        let offset = UInt32(local.count)
        append32(0x04034b50, to: &local)
        append16(20, to: &local); append16(0, to: &local); append16(0, to: &local)
        append16(0, to: &local); append16(0, to: &local)
        append32(0, to: &local); append32(0, to: &local); append32(0, to: &local)
        append16(UInt16(nameData.count), to: &local); append16(0, to: &local)
        local.append(nameData)

        append32(0x02014b50, to: &central)
        append16(20, to: &central); append16(20, to: &central); append16(0, to: &central)
        append16(0, to: &central); append16(0, to: &central); append16(0, to: &central)
        append32(0, to: &central); append32(0, to: &central); append32(0, to: &central)
        append16(UInt16(nameData.count), to: &central)
        append16(0, to: &central); append16(0, to: &central); append16(0, to: &central)
        append16(0, to: &central); append32(0, to: &central); append32(offset, to: &central)
        central.append(nameData)
    }
    var archive = local
    let centralOffset = UInt32(archive.count)
    archive.append(central)
    append32(0x06054b50, to: &archive)
    append16(0, to: &archive); append16(0, to: &archive)
    append16(UInt16(names.count), to: &archive); append16(UInt16(names.count), to: &archive)
    append32(UInt32(central.count), to: &archive); append32(centralOffset, to: &archive)
    append16(0, to: &archive)
    return archive
}

@main
struct REINZIPAssetIndexTests {
    static func main() throws {
        let valid = [
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin.add",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin01",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin02.add",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin03.add"
        ]
        let excluded = [
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin_high_add.unity3d",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/h/hero_xiongmeng_skin_low_add.unity3d",
            "com.mobile.legends/Documents/dragon2017/assets/Art/android/l/hero_xiongmeng_skin.add",
            "com.mobile.legends/Documents/dragon2017/assets/Art/ios/h/hero_xiongmeng_skin.add"
        ]
        let archiveURL = FileManager.default.temporaryDirectory.appendingPathComponent("rein-zip-index-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: archiveURL) }
        try makeZIP(names: valid + excluded).write(to: archiveURL)

        let detected = try REINZIPAssetIndex.addAssetNames(at: archiveURL)
        precondition(detected == valid.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending },
                     "Expected only base Art/android/h skin asset paths, got \(detected)")

        let invalidURL = FileManager.default.temporaryDirectory.appendingPathComponent("rein-invalid-zip-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: invalidURL) }
        try Data("not a ZIP archive".utf8).write(to: invalidURL)
        do {
            _ = try REINZIPAssetIndex.addAssetNames(at: invalidURL)
            preconditionFailure("Invalid ZIP archive should fail closed.")
        } catch {
            // Expected.
        }
        print("REIN ZIP H-FOLDER INDEX TEST PASSED: base paths only, high/low rejected, invalid ZIP rejected.")
    }
}
