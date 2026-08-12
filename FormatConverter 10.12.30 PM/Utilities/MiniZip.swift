import Foundation
import Compression

/// A minimal, dependency-free ZIP reader/writer — just enough to read and
/// write the handful of XML entries a DOCX file is made of.
///
/// Writing always uses the "stored" (uncompressed) method, which is valid
/// ZIP and produces files Word/Pages/Google Docs can open fine.
///
/// Reading supports both "stored" and "deflate" entries, since real-world
/// DOCX files (from Word/Pages) are deflate-compressed.
enum MiniZip {

    struct Entry {
        let name: String
        let data: Data
    }

    // MARK: Writing

    static func write(entries: [Entry], to url: URL) throws {
        var fileData = Data()
        var centralDirectory = Data()
        var offset: UInt32 = 0

        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)

            // Local file header
            var local = Data()
            local.append(contentsOf: [0x50, 0x4b, 0x03, 0x04])   // signature
            local.appendUInt16LE(20)                              // version needed
            local.appendUInt16LE(0)                                // flags
            local.appendUInt16LE(0)                                // method: stored
            local.appendUInt16LE(0)                                // mod time
            local.appendUInt16LE(0)                                // mod date
            local.appendUInt32LE(crc)
            local.appendUInt32LE(size)                             // compressed size
            local.appendUInt32LE(size)                             // uncompressed size
            local.appendUInt16LE(UInt16(nameData.count))
            local.appendUInt16LE(0)                                // extra field length
            local.append(nameData)
            local.append(entry.data)

            fileData.append(local)

            // Central directory record
            var central = Data()
            central.append(contentsOf: [0x50, 0x4b, 0x01, 0x02])
            central.appendUInt16LE(20)
            central.appendUInt16LE(20)
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt32LE(crc)
            central.appendUInt32LE(size)
            central.appendUInt32LE(size)
            central.appendUInt16LE(UInt16(nameData.count))
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt16LE(0)
            central.appendUInt32LE(0)
            central.appendUInt32LE(offset)
            central.append(nameData)

            centralDirectory.append(central)
            offset += UInt32(local.count)
        }

        var end = Data()
        end.append(contentsOf: [0x50, 0x4b, 0x05, 0x06])
        end.appendUInt16LE(0)
        end.appendUInt16LE(0)
        end.appendUInt16LE(UInt16(entries.count))
        end.appendUInt16LE(UInt16(entries.count))
        end.appendUInt32LE(UInt32(centralDirectory.count))
        end.appendUInt32LE(offset)
        end.appendUInt16LE(0)

        var full = fileData
        full.append(centralDirectory)
        full.append(end)

        try full.write(to: url)
    }

    // MARK: Reading

    static func read(from url: URL) throws -> [Entry] {
        let data = try Data(contentsOf: url)
        var entries: [Entry] = []
        var cursor = 0

        while cursor + 4 <= data.count {
            let sig = data.readUInt32LE(at: cursor)
            guard sig == 0x04034b50 else { break } // stop at first non-local-header (central dir etc.)

            let method = data.readUInt16LE(at: cursor + 8)
            let compressedSize = Int(data.readUInt32LE(at: cursor + 18))
            let uncompressedSize = Int(data.readUInt32LE(at: cursor + 22))
            let nameLen = Int(data.readUInt16LE(at: cursor + 26))
            let extraLen = Int(data.readUInt16LE(at: cursor + 28))

            let nameStart = cursor + 30
            let nameData = data.subdata(in: nameStart..<(nameStart + nameLen))
            let name = String(data: nameData, encoding: .utf8) ?? ""

            let contentStart = nameStart + nameLen + extraLen
            let compressedData = data.subdata(in: contentStart..<(contentStart + compressedSize))

            let content: Data
            if method == 0 {
                content = compressedData
            } else if method == 8 {
                content = try inflate(compressedData, expectedSize: uncompressedSize)
            } else {
                content = Data() // unsupported method, skip content
            }

            entries.append(Entry(name: name, data: content))
            cursor = contentStart + compressedSize
        }

        return entries
    }

    private static func inflate(_ data: Data, expectedSize: Int) throws -> Data {
        guard expectedSize > 0 else { return Data() }
        var output = Data(count: expectedSize)
        let resultSize = output.withUnsafeMutableBytes { destBuffer -> Int in
            data.withUnsafeBytes { srcBuffer -> Int in
                guard let destBase = destBuffer.bindMemory(to: UInt8.self).baseAddress,
                      let srcBase = srcBuffer.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(
                    destBase, expectedSize,
                    srcBase, data.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        guard resultSize == expectedSize else { throw ConversionError.readFailed }
        return output
    }

    // MARK: CRC32

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if crc & 1 != 0 {
                    crc = (crc >> 1) ^ 0xEDB88320
                } else {
                    crc >>= 1
                }
            }
        }
        return crc ^ 0xFFFFFFFF
    }
}

private extension Data {
    mutating func appendUInt16LE(_ v: UInt16) {
        append(UInt8(v & 0xFF))
        append(UInt8((v >> 8) & 0xFF))
    }
    mutating func appendUInt32LE(_ v: UInt32) {
        append(UInt8(v & 0xFF))
        append(UInt8((v >> 8) & 0xFF))
        append(UInt8((v >> 16) & 0xFF))
        append(UInt8((v >> 24) & 0xFF))
    }
    func readUInt16LE(at offset: Int) -> UInt16 {
        UInt16(self[self.startIndex + offset]) |
        (UInt16(self[self.startIndex + offset + 1]) << 8)
    }
    func readUInt32LE(at offset: Int) -> UInt32 {
        UInt32(self[self.startIndex + offset]) |
        (UInt32(self[self.startIndex + offset + 1]) << 8) |
        (UInt32(self[self.startIndex + offset + 2]) << 16) |
        (UInt32(self[self.startIndex + offset + 3]) << 24)
    }
}
