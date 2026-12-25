import Foundation

struct ZipError: Error, CustomStringConvertible {
    let description: String
}

/// Minimal ZIP local-header reader for the test fixtures (stored + raw deflate, no data descriptors).
struct ZipArchive {
    private let bytes: [UInt8]

    init(data: Data) {
        self.bytes = [UInt8](data)
    }

    init(contentsOf url: URL) throws {
        self.init(data: try Data(contentsOf: url))
    }

    private func u16(_ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
    }

    private func u32(_ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
            | (Int(bytes[offset + 2]) << 16) | (Int(bytes[offset + 3]) << 24)
    }

    func entry(named want: String) throws -> [UInt8] {
        var offset = 0
        while offset + 30 <= bytes.count {
            if u32(offset) != 0x04034b50 {
                break
            }
            let method = u16(offset + 8)
            let compressed = u32(offset + 18)
            let nameLen = u16(offset + 26)
            let extraLen = u16(offset + 28)
            let nameStart = offset + 30
            let nameEnd = nameStart + nameLen
            guard nameEnd <= bytes.count else {
                throw ZipError(description: "zip local header out of range at \(offset)")
            }
            let name = String(decoding: bytes[nameStart..<nameEnd], as: UTF8.self)
            let dataStart = nameEnd + extraLen
            if name == want {
                guard dataStart + compressed <= bytes.count else {
                    throw ZipError(description: "zip entry \(want) data out of range")
                }
                let raw = Array(bytes[dataStart..<(dataStart + compressed)])
                if method == 0 {
                    return raw
                }
                if method == 8 {
                    return try Inflate.raw(raw)
                }
                throw ZipError(description: "zip entry \(want) uses unsupported method \(method)")
            }
            guard compressed != 0 else {
                throw ZipError(description: "entry \(name) uses data descriptor, unsupported")
            }
            offset = dataStart + compressed
        }
        throw ZipError(description: "zip has no entry \(want)")
    }

    func entryText(named want: String) throws -> String {
        String(decoding: try entry(named: want), as: UTF8.self)
    }
}

enum Inflate {
    private struct BitReader {
        let data: [UInt8]
        var bytePos = 0
        var bitBuf = 0
        var bitCount = 0

        mutating func readBit() throws -> Int {
            if bitCount == 0 {
                guard bytePos < data.count else {
                    throw ZipError(description: "deflate: unexpected end of stream")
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
                    throw ZipError(description: "deflate: code length \(len) exceeds \(maxBits)")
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
            throw ZipError(description: "deflate: invalid Huffman code")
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
                    throw ZipError(description: "deflate: stored block length mismatch")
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
                            throw ZipError(description: "deflate: repeat code with no previous length")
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
                        throw ZipError(description: "deflate: invalid code length symbol \(symbol)")
                    }
                }
                guard lengths.count == hlit + hdist else {
                    throw ZipError(description: "deflate: code length overflow")
                }
                let lit = try Huffman(lengths: Array(lengths[0..<hlit]))
                let dist = try Huffman(lengths: Array(lengths[hlit..<(hlit + hdist)]), maxBits: 15)
                try inflateBlock(&reader, lit: lit, dist: dist, output: &output)
            default:
                throw ZipError(description: "deflate: reserved block type")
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
                    throw ZipError(description: "deflate: invalid length symbol \(symbol)")
                }
                let length = lengthBase[lengthIndex] + (try reader.readBits(lengthExtra[lengthIndex]))
                let distSymbol = try dist.decode(&reader)
                guard distSymbol < distanceBase.count else {
                    throw ZipError(description: "deflate: invalid distance symbol \(distSymbol)")
                }
                let distance = distanceBase[distSymbol] + (try reader.readBits(distanceExtra[distSymbol]))
                guard distance > 0 && distance <= output.count else {
                    throw ZipError(description: "deflate: distance \(distance) exceeds output \(output.count)")
                }
                for _ in 0..<length {
                    output.append(output[output.count - distance])
                }
            }
        }
    }
}
