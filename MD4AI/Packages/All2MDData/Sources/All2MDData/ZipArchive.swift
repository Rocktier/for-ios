import Foundation

/// Errors thrown while reading an OOXML (ZIP) container.
public struct ZipArchiveError: Error, CustomStringConvertible, LocalizedError, Sendable {
    public let description: String

    public init(_ description: String) {
        self.description = description
    }

    public var errorDescription: String? { description }
}

/// Pure Swift ZIP reader for OOXML containers (DOCX / XLSX / PPTX).
///
/// Reads the central directory first so archives written with data descriptors
/// (streamed ZIPs from Word / Excel / PowerPoint) resolve their real sizes and
/// offsets. Only stored and raw-deflate entries are supported; encrypted or
/// ZIP64 archives throw instead of silently returning garbage.
public struct ZipArchive: Sendable {
    private struct Entry: Sendable {
        let name: String
        let method: Int
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    private let bytes: [UInt8]
    private let entries: [String: Entry]

    public init(data: Data) throws {
        let raw = [UInt8](data)
        self.bytes = raw
        self.entries = try Self.readCentralDirectory(raw)
    }

    public init(url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    public func contains(_ name: String) -> Bool {
        entries[name] != nil
    }

    public var entryNames: [String] {
        entries.keys.sorted()
    }

    public func entryData(named name: String) throws -> Data {
        guard let entry = entries[name] else {
            throw ZipArchiveError("zip has no entry \(name)")
        }
        let local = entry.localHeaderOffset
        guard local >= 0, local + 30 <= bytes.count else {
            throw ZipArchiveError("zip local header out of range for \(name)")
        }
        guard Self.u32(bytes, local) == 0x04034b50 else {
            throw ZipArchiveError("zip local header signature mismatch for \(name)")
        }
        let nameLen = Self.u16(bytes, local + 26)
        let extraLen = Self.u16(bytes, local + 28)
        let dataStart = local + 30 + nameLen + extraLen
        let dataEnd = dataStart + entry.compressedSize
        guard dataStart >= 0, dataEnd <= bytes.count, dataStart <= dataEnd else {
            throw ZipArchiveError("zip entry \(name) data out of range")
        }
        if entry.uncompressedSize > 512 * 1024 * 1024 {
            throw ZipArchiveError("zip entry \(name) is too large")
        }
        let raw = Array(bytes[dataStart..<dataEnd])
        switch entry.method {
        case 0:
            return Data(raw)
        case 8:
            return Data(try Inflate.raw(raw))
        default:
            throw ZipArchiveError("zip entry \(name) uses unsupported method \(entry.method)")
        }
    }

    public func entryText(named name: String) throws -> String {
        let data = try entryData(named: name)
        return String(decoding: data, as: UTF8.self)
    }

    public func optionalText(named name: String) -> String? {
        guard let text = try? entryText(named: name), !text.isEmpty else { return nil }
        return text
    }

    // MARK: - Little-endian helpers

    private static func u16(_ bytes: [UInt8], _ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
    }

    private static func u32(_ bytes: [UInt8], _ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
            | (Int(bytes[offset + 2]) << 16) | (Int(bytes[offset + 3]) << 24)
    }

    private static func readCentralDirectory(_ bytes: [UInt8]) throws -> [String: Entry] {
        guard bytes.count >= 22 else {
            throw ZipArchiveError("file is too small to be a zip archive")
        }
        var eocd = -1
        let minOffset = max(0, bytes.count - 22 - 65535)
        var cursor = bytes.count - 22
        while cursor >= minOffset {
            if u32(bytes, cursor) == 0x06054b50 {
                eocd = cursor
                break
            }
            cursor -= 1
        }
        guard eocd >= 0 else {
            throw ZipArchiveError("zip end-of-central-directory record not found")
        }
        let totalEntries = u16(bytes, eocd + 10)
        let cdSize = u32(bytes, eocd + 12)
        let cdOffset = u32(bytes, eocd + 16)
        guard totalEntries != 0xFFFF, cdSize != 0xFFFFFFFF, cdOffset != 0xFFFFFFFF else {
            throw ZipArchiveError("ZIP64 archives are not supported")
        }
        guard cdOffset >= 0, cdSize >= 0, cdOffset + cdSize <= bytes.count else {
            throw ZipArchiveError("zip central directory is out of range")
        }

        var entries: [String: Entry] = [:]
        var offset = cdOffset
        let end = cdOffset + cdSize
        for _ in 0..<totalEntries {
            guard offset + 46 <= end else {
                throw ZipArchiveError("zip central directory ended early")
            }
            guard u32(bytes, offset) == 0x02014b50 else {
                throw ZipArchiveError("zip central directory header signature mismatch")
            }
            let flags = u16(bytes, offset + 8)
            if flags & 0x0001 != 0 {
                throw ZipArchiveError("encrypted zip entries are not supported")
            }
            let method = u16(bytes, offset + 10)
            let compressedSize = u32(bytes, offset + 20)
            let uncompressedSize = u32(bytes, offset + 24)
            let nameLen = u16(bytes, offset + 28)
            let extraLen = u16(bytes, offset + 30)
            let commentLen = u16(bytes, offset + 32)
            let localOffset = u32(bytes, offset + 42)
            let nameStart = offset + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd <= end else {
                throw ZipArchiveError("zip central directory entry name out of range")
            }
            let name = String(decoding: bytes[nameStart..<nameEnd], as: UTF8.self)
            if !name.hasSuffix("/") {
                entries[name] = Entry(
                    name: name,
                    method: method,
                    compressedSize: compressedSize,
                    uncompressedSize: uncompressedSize,
                    localHeaderOffset: localOffset
                )
            }
            offset = nameEnd + extraLen + commentLen
        }
        return entries
    }
}

/// Raw DEFLATE (RFC 1951) decoder used by `ZipArchive`.
enum Inflate {
    private struct BitReader {
        let data: [UInt8]
        var bytePos = 0
        var bitBuf = 0
        var bitCount = 0

        mutating func readBit() throws -> Int {
            if bitCount == 0 {
                guard bytePos < data.count else {
                    throw ZipArchiveError("deflate: unexpected end of stream")
                }
                bitBuf = Int(data[bytePos])
                bytePos += 1
                bitCount = 8
            }
            let bit = bitBuf & 1
            bitBuf >>= 1
            bitCount -= 1
            return bit
        }

        mutating func readBits(_ count: Int) throws -> Int {
            var value = 0
            for i in 0..<count {
                value |= try readBit() << i
            }
            return value
        }

        mutating func alignToByte() {
            bitBuf = 0
            bitCount = 0
        }
    }

    private struct Huffman {
        private var tables: [[Int: Int]]
        private let maxBits: Int

        init(lengths: [Int], maxBits: Int = 15) throws {
            self.maxBits = maxBits
            var blCount = [Int](repeating: 0, count: maxBits + 1)
            for len in lengths where len > 0 {
                guard len <= maxBits else {
                    throw ZipArchiveError("deflate: code length \(len) exceeds \(maxBits)")
                }
                blCount[len] += 1
            }
            var nextCode = [Int](repeating: 0, count: maxBits + 1)
            var code = 0
            for bits in 1...maxBits {
                code = (code + blCount[bits - 1]) << 1
                nextCode[bits] = code
            }
            var tables = [[Int: Int]](repeating: [:], count: maxBits + 1)
            for (symbol, len) in lengths.enumerated() where len > 0 {
                let assigned = nextCode[len]
                nextCode[len] += 1
                tables[len][assigned] = symbol
            }
            self.tables = tables
        }

        func decode(_ reader: inout BitReader) throws -> Int {
            var code = 0
            for len in 1...maxBits {
                code = (code << 1) | (try reader.readBit())
                if let symbol = tables[len][code] {
                    return symbol
                }
            }
            throw ZipArchiveError("deflate: invalid Huffman code")
        }
    }

    private static let lengthBase = [
        3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
        35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
    ]
    private static let lengthExtra = [
        0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
    ]
    private static let distanceBase = [
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
        257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577
    ]
    private static let distanceExtra = [
        0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
        7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
    ]
    private static let codeLengthOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

    private static func fixedTrees() throws -> (Huffman, Huffman) {
        var litLengths = [Int](repeating: 8, count: 288)
        for i in 144..<256 { litLengths[i] = 9 }
        for i in 256..<280 { litLengths[i] = 7 }
        for i in 280..<288 { litLengths[i] = 8 }
        let lit = try Huffman(lengths: litLengths)
        let dist = try Huffman(lengths: [Int](repeating: 5, count: 32), maxBits: 5)
        return (lit, dist)
    }

    static func raw(_ compressed: [UInt8]) throws -> [UInt8] {
        var reader = BitReader(data: compressed)
        var output: [UInt8] = []
        output.reserveCapacity(compressed.count * 3)

        while true {
            let isFinal = try reader.readBit()
            let blockType = try reader.readBits(2)
            switch blockType {
            case 0:
                reader.alignToByte()
                let len = try reader.readBits(16)
                let nlen = try reader.readBits(16)
                guard (len ^ 0xFFFF) == nlen else {
                    throw ZipArchiveError("deflate: stored block length mismatch")
                }
                for _ in 0..<len {
                    output.append(UInt8(try reader.readBits(8)))
                }
            case 1:
                let (lit, dist) = try fixedTrees()
                try inflateBlock(&reader, lit: lit, dist: dist, output: &output)
            case 2:
                let hlit = try reader.readBits(5) + 257
                let hdist = try reader.readBits(5) + 1
                let hclen = try reader.readBits(4) + 4
                var codeLengths = [Int](repeating: 0, count: 19)
                for i in 0..<hclen {
                    codeLengths[codeLengthOrder[i]] = try reader.readBits(3)
                }
                let codeTree = try Huffman(lengths: codeLengths, maxBits: 7)
                var lengths: [Int] = []
                lengths.reserveCapacity(hlit + hdist)
                while lengths.count < hlit + hdist {
                    let symbol = try codeTree.decode(&reader)
                    if symbol < 16 {
                        lengths.append(symbol)
                    } else if symbol == 16 {
                        guard let previous = lengths.last else {
                            throw ZipArchiveError("deflate: repeat code with no previous length")
                        }
                        let repeatCount = try reader.readBits(2) + 3
                        lengths.append(contentsOf: repeatElement(previous, count: repeatCount))
                    } else if symbol == 17 {
                        let repeatCount = try reader.readBits(3) + 3
                        lengths.append(contentsOf: repeatElement(0, count: repeatCount))
                    } else if symbol == 18 {
                        let repeatCount = try reader.readBits(7) + 11
                        lengths.append(contentsOf: repeatElement(0, count: repeatCount))
                    } else {
                        throw ZipArchiveError("deflate: invalid code length symbol \(symbol)")
                    }
                }
                guard lengths.count == hlit + hdist else {
                    throw ZipArchiveError("deflate: code length overflow")
                }
                let lit = try Huffman(lengths: Array(lengths[0..<hlit]))
                let dist = try Huffman(lengths: Array(lengths[hlit..<(hlit + hdist)]), maxBits: 15)
                try inflateBlock(&reader, lit: lit, dist: dist, output: &output)
            default:
                throw ZipArchiveError("deflate: reserved block type")
            }
            if isFinal == 1 {
                break
            }
        }
        return output
    }

    private static func inflateBlock(_ reader: inout BitReader, lit: Huffman, dist: Huffman, output: inout [UInt8]) throws {
        while true {
            let symbol = try lit.decode(&reader)
            if symbol < 256 {
                output.append(UInt8(symbol))
            } else if symbol == 256 {
                return
            } else {
                let lengthIndex = symbol - 257
                guard lengthIndex < lengthBase.count else {
                    throw ZipArchiveError("deflate: invalid length symbol \(symbol)")
                }
                let length = lengthBase[lengthIndex] + (try reader.readBits(lengthExtra[lengthIndex]))
                let distSymbol = try dist.decode(&reader)
                guard distSymbol < distanceBase.count else {
                    throw ZipArchiveError("deflate: invalid distance symbol \(distSymbol)")
                }
                let distance = distanceBase[distSymbol] + (try reader.readBits(distanceExtra[distSymbol]))
                guard distance > 0 && distance <= output.count else {
                    throw ZipArchiveError("deflate: distance \(distance) exceeds output \(output.count)")
                }
                for _ in 0..<length {
                    output.append(output[output.count - distance])
                }
            }
        }
    }
}
