import Foundation
import Compression

enum ZipReaderError: Error, LocalizedError {
    case notAZipArchive
    case corrupted(String)
    case unsupportedCompression(UInt16)

    var errorDescription: String? {
        switch self {
        case .notAZipArchive:
            return "Файл не является архивом .xlsx"
        case .corrupted(let reason):
            return "Файл .xlsx повреждён (\(reason))"
        case .unsupportedCompression(let method):
            return "Неподдерживаемый способ сжатия в .xlsx (\(method))"
        }
    }
}

struct ZipEntry {
    let name: String
    let compressionMethod: UInt16
    let compressedSize: Int
    let uncompressedSize: Int
    let localHeaderOffset: Int
}

/// Минимальный читатель ZIP-архивов: только чтение, методы stored и deflate.
/// Raw-deflate распаковывается через системный Compression framework.
struct ZipReader {
    private let bytes: [UInt8]

    init(data: Data) throws {
        let raw = [UInt8](data)
        guard ZipReader.endOfCentralDirectoryOffset(in: raw) != nil else {
            throw ZipReaderError.notAZipArchive
        }
        self.bytes = raw
    }

    private static func endOfCentralDirectoryOffset(in bytes: [UInt8]) -> Int? {
        guard bytes.count >= 22 else { return nil }
        let minOffset = max(0, bytes.count - 22 - 65535)
        var i = bytes.count - 22
        while i >= minOffset {
            if bytes[i] == 0x50, bytes[i + 1] == 0x4B, bytes[i + 2] == 0x05, bytes[i + 3] == 0x06 {
                return i
            }
            i -= 1
        }
        return nil
    }

    private func u16(_ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
    }

    private func u32(_ offset: Int) -> Int {
        Int(bytes[offset]) |
        (Int(bytes[offset + 1]) << 8) |
        (Int(bytes[offset + 2]) << 16) |
        (Int(bytes[offset + 3]) << 24)
    }

    func entries() throws -> [ZipEntry] {
        guard let eocd = ZipReader.endOfCentralDirectoryOffset(in: bytes) else {
            throw ZipReaderError.notAZipArchive
        }
        let total = u16(eocd + 10)
        let centralDirectoryOffset = u32(eocd + 16)
        var result: [ZipEntry] = []
        var offset = centralDirectoryOffset
        for _ in 0..<total {
            guard offset + 46 <= bytes.count else {
                throw ZipReaderError.corrupted("central directory")
            }
            guard u32(offset) == 0x02014B50 else {
                throw ZipReaderError.corrupted("central directory signature")
            }
            let method = UInt16(u16(offset + 10))
            let compressedSize = u32(offset + 20)
            let uncompressedSize = u32(offset + 24)
            let nameLength = u16(offset + 28)
            let extraLength = u16(offset + 30)
            let commentLength = u16(offset + 32)
            let localHeaderOffset = u32(offset + 42)
            guard offset + 46 + nameLength <= bytes.count else {
                throw ZipReaderError.corrupted("entry name")
            }
            let nameBytes = bytes[(offset + 46)..<(offset + 46 + nameLength)]
            let name = String(bytes: nameBytes, encoding: .utf8) ?? String(bytes: nameBytes, encoding: .isoLatin1) ?? ""
            result.append(ZipEntry(
                name: name,
                compressionMethod: method,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: localHeaderOffset
            ))
            offset += 46 + nameLength + extraLength + commentLength
        }
        return result
    }

    func readEntry(named name: String) throws -> Data? {
        guard let entry = try entries().first(where: { $0.name == name }) else { return nil }
        return try read(entry)
    }

    func read(_ entry: ZipEntry) throws -> Data {
        let offset = entry.localHeaderOffset
        guard offset + 30 <= bytes.count else {
            throw ZipReaderError.corrupted("local header")
        }
        guard u32(offset) == 0x04034B50 else {
            throw ZipReaderError.corrupted("local header signature")
        }
        let nameLength = u16(offset + 26)
        let extraLength = u16(offset + 28)
        let dataStart = offset + 30 + nameLength + extraLength
        let dataEnd = dataStart + entry.compressedSize
        guard dataStart >= 0, dataEnd <= bytes.count else {
            throw ZipReaderError.corrupted("entry data")
        }
        let payload = Array(bytes[dataStart..<dataEnd])
        switch entry.compressionMethod {
        case 0:
            return Data(payload)
        case 8:
            return try ZipReader.inflate(payload, expectedSize: entry.uncompressedSize)
        default:
            throw ZipReaderError.unsupportedCompression(entry.compressionMethod)
        }
    }

    private static func inflate(_ source: [UInt8], expectedSize: Int) throws -> Data {
        guard !source.isEmpty else { return Data() }
        let capacity = max(expectedSize + 1024, source.count * 4, 1024)
        var destination = [UInt8](repeating: 0, count: capacity)
        let written = source.withUnsafeBufferPointer { src -> Int in
            destination.withUnsafeMutableBufferPointer { dst -> Int in
                guard let srcBase = src.baseAddress, let dstBase = dst.baseAddress else { return 0 }
                return compression_decode_buffer(dstBase, dst.count, srcBase, src.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else {
            throw ZipReaderError.corrupted("deflate data")
        }
        return Data(destination[0..<written])
    }
}
