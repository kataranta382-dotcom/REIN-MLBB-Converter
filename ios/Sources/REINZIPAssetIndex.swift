import Foundation

/// Reads ZIP central-directory filenames without extracting or modifying entries.
/// Only *_add / .add member names are returned for the Skin Browser metadata.
enum REINZIPAssetIndex {
    enum IndexError: Error {
        case notZIP
        case missingEndRecord
        case invalidDirectory
        case unsupportedZIP64
        case oversizedDirectory
    }

    static func addAssetNames(at url: URL) throws -> [String] {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let fileSize = try handle.seekToEnd()
        guard fileSize >= 22 else { throw IndexError.notZIP }
        let tailLength = Int(min(fileSize, 65_557))
        try handle.seek(toOffset: fileSize - UInt64(tailLength))
        let tail = try handle.read(upToCount: tailLength) ?? Data()
        guard tail.count >= 22 else { throw IndexError.missingEndRecord }

        var endRecord: Int?
        for offset in stride(from: tail.count - 22, through: 0, by: -1) {
            if u32(tail, offset) == 0x06054b50 {
                endRecord = offset
                break
            }
        }
        guard let end = endRecord else { throw IndexError.missingEndRecord }
        let commentLength = Int(u16(tail, end + 20))
        guard end + 22 + commentLength <= tail.count else { throw IndexError.invalidDirectory }

        var entryCount = UInt64(u16(tail, end + 10))
        var directorySize = UInt64(u32(tail, end + 12))
        var directoryOffset = UInt64(u32(tail, end + 16))

        if entryCount == 0xffff || directorySize == 0xffff_ffff || directoryOffset == 0xffff_ffff {
            guard end >= 20, u32(tail, end - 20) == 0x07064b50 else {
                throw IndexError.unsupportedZIP64
            }
            let zip64Offset = u64(tail, end - 20 + 8)
            try handle.seek(toOffset: zip64Offset)
            let zip64 = try handle.read(upToCount: 56) ?? Data()
            guard zip64.count >= 56, u32(zip64, 0) == 0x06064b50 else {
                throw IndexError.unsupportedZIP64
            }
            entryCount = u64(zip64, 32)
            directorySize = u64(zip64, 40)
            directoryOffset = u64(zip64, 48)
        }

        guard entryCount <= 100_000,
              directorySize <= 32 * 1024 * 1024,
              directoryOffset <= fileSize,
              directorySize <= fileSize - directoryOffset else {
            throw IndexError.oversizedDirectory
        }
        guard directorySize > 0 || entryCount == 0 else { throw IndexError.invalidDirectory }

        try handle.seek(toOffset: directoryOffset)
        let directory = try handle.read(upToCount: Int(directorySize)) ?? Data()
        guard directory.count == Int(directorySize) else { throw IndexError.invalidDirectory }

        var names: Set<String> = []
        var cursor = 0
        var parsedEntries: UInt64 = 0
        while parsedEntries < entryCount {
            guard cursor + 46 <= directory.count,
                  u32(directory, cursor) == 0x02014b50 else {
                throw IndexError.invalidDirectory
            }
            let nameLength = Int(u16(directory, cursor + 28))
            let extraLength = Int(u16(directory, cursor + 30))
            let entryCommentLength = Int(u16(directory, cursor + 32))
            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLength
            let next = nameEnd + extraLength + entryCommentLength
            guard nameEnd <= directory.count, next <= directory.count else {
                throw IndexError.invalidDirectory
            }

            let nameData = directory.subdata(in: nameStart..<nameEnd)
            let name = String(data: nameData, encoding: .utf8)
                ?? String(data: nameData, encoding: .isoLatin1)
                ?? ""
            let basename = URL(fileURLWithPath: name).lastPathComponent
            let stem = URL(fileURLWithPath: basename).deletingPathExtension().lastPathComponent
            let lowerName = basename.lowercased()
            if lowerName.hasSuffix(".add") || stem.lowercased().hasSuffix("_add") {
                names.insert(name)
            }

            cursor = next
            parsedEntries += 1
        }

        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private static func u16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func u32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(u16(data, offset)) | (UInt32(u16(data, offset + 2)) << 16)
    }

    private static func u64(_ data: Data, _ offset: Int) -> UInt64 {
        UInt64(u32(data, offset)) | (UInt64(u32(data, offset + 4)) << 32)
    }
}
