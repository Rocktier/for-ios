import Foundation

public enum CsvDelimiter: String, Codable, Sendable, CaseIterable {
    case comma = ","
    case semicolon = ";"
    case tab = "\t"
    case pipe = "|"
}

public struct CsvParseResult: Equatable, Sendable {
    public var rows: [[String]]
    public var delimiter: String
    public var raggedRowNumbers: [Int]
    public var columnCount: Int

    public init(rows: [[String]], delimiter: String, raggedRowNumbers: [Int], columnCount: Int) {
        self.rows = rows
        self.delimiter = delimiter
        self.raggedRowNumbers = raggedRowNumbers
        self.columnCount = columnCount
    }
}

public struct CsvReadOptions: Equatable, Sendable {
    public var delimiter: String?
    public var firstRowIsHeader: Bool

    public init(delimiter: String? = nil, firstRowIsHeader: Bool = true) {
        self.delimiter = delimiter
        self.firstRowIsHeader = firstRowIsHeader
    }
}

private func csvString(_ units: [UInt16]) -> String {
    String(decoding: units, as: UTF16.self)
}

private func csvIsWhitespace(_ unit: UInt16) -> Bool {
    switch unit {
    case 0x0009, 0x000A, 0x000B, 0x000C, 0x000D, 0x0020, 0x00A0, 0x1680,
         0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF:
        return true
    case 0x2000...0x200A:
        return true
    default:
        return false
    }
}

private func csvTrim(_ text: String) -> String {
    let units = Array(text.utf16)
    var start = 0
    var end = units.count
    while start < end && csvIsWhitespace(units[start]) { start += 1 }
    while end > start && csvIsWhitespace(units[end - 1]) { end -= 1 }
    return csvString(Array(units[start..<end]))
}

public func guessDelimiter(_ firstLine: String) -> String {
    let candidates: [String] = [",", ";", "\t", "|"]
    var best = ","
    var bestCount = 0
    for candidate in candidates {
        let count = countOutsideQuotes(firstLine, delimiter: candidate)
        if count > bestCount {
            bestCount = count
            best = candidate
        }
    }
    return best
}

private func countOutsideQuotes(_ line: String, delimiter: String) -> Int {
    let units = Array(line.utf16)
    let delimiterUnit = delimiter.utf16.first
    let isSingleUnit = delimiter.utf16.count == 1
    var inQuotes = false
    var count = 0
    for unit in units {
        if unit == 0x22 {
            inQuotes = !inQuotes
            continue
        }
        if !inQuotes && isSingleUnit && unit == delimiterUnit {
            count += 1
        }
    }
    return count
}

public func parseDelimited(_ text: String, delimiter: String? = nil) -> CsvParseResult {
    var bodyUnits = Array(text.utf16)
    if bodyUnits.first == 0xFEFF {
        bodyUnits.removeFirst()
    }

    var firstLineUnits = bodyUnits
    if let nl = bodyUnits.firstIndex(of: 0x0A) {
        firstLineUnits = Array(bodyUnits[0..<nl])
    }
    let firstLine = csvString(firstLineUnits)

    let delim: String
    if let delimiter, !delimiter.isEmpty {
        delim = delimiter
    } else {
        delim = guessDelimiter(firstLine)
    }
    let delimUnits = Array(delim.utf16)
    let delimUnit: UInt16? = delimUnits.count == 1 ? delimUnits[0] : nil

    var rows: [[String]] = []
    var row: [String] = []
    var cur: [UInt16] = []
    var inQuotes = false
    var i = 0

    while i < bodyUnits.count {
        let ch = bodyUnits[i]

        if inQuotes {
            if ch == 0x22 {
                let next: UInt16? = i + 1 < bodyUnits.count ? bodyUnits[i + 1] : nil
                if next == 0x22 {
                    cur.append(0x22)
                    i += 2
                } else {
                    inQuotes = false
                    i += 1
                }
            } else {
                cur.append(ch)
                i += 1
            }
            continue
        }

        if ch == 0x22 && cur.isEmpty {
            inQuotes = true
            i += 1
            continue
        }
        if let delimUnit, ch == delimUnit {
            row.append(csvString(cur))
            cur = []
            i += 1
            continue
        }
        if ch == 0x0A {
            row.append(csvString(cur))
            rows.append(row)
            row = []
            cur = []
            i += 1
            continue
        }
        if ch == 0x0D {
            i += 1
            continue
        }
        cur.append(ch)
        i += 1
    }

    if !cur.isEmpty || !row.isEmpty {
        row.append(csvString(cur))
        rows.append(row)
    }

    var cleaned: [[String]] = []
    for r in rows {
        if isEmptyRow(r) {
            continue
        }
        cleaned.append(r)
    }

    let columnCount = cleaned.first?.count ?? 0
    var ragged: [Int] = []
    if cleaned.count > 1 {
        for i in 1..<cleaned.count {
            if cleaned[i].count != columnCount {
                ragged.append(i + 1)
            }
        }
    }

    return CsvParseResult(
        rows: cleaned,
        delimiter: delim,
        raggedRowNumbers: ragged,
        columnCount: columnCount
    )
}

private func isEmptyRow(_ row: [String]) -> Bool {
    for cell in row {
        if !csvTrim(cell).isEmpty {
            return false
        }
    }
    return true
}

public func readCsv(_ content: String, sourceName: String, options: CsvReadOptions? = nil) -> DocDocument {
    let opts = options ?? CsvReadOptions(firstRowIsHeader: true)
    let parsed = parseDelimited(content, delimiter: opts.delimiter)
    var blocks: [DocBlock] = []

    if parsed.rows.isEmpty {
        return DocDocument(blocks: [], sourceName: sourceName, sourceKind: "csv", structureInferred: false)
    }

    let header: [String]
    let dataRows: [[String]]
    if opts.firstRowIsHeader {
        header = parsed.rows[0]
        dataRows = Array(parsed.rows.dropFirst())
    } else {
        let width = parsed.rows[0].count
        header = Array(repeating: "", count: width)
        dataRows = parsed.rows
    }

    let aligns = Array(repeating: TableAlign.none, count: header.count)
    blocks.append(makeTable(
        header: header,
        rows: dataRows,
        aligns: aligns,
        origin: BlockOrigin(from: "csv", page: 0, index: 0)
    ))

    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: "csv",
        structureInferred: false
    )
}

public func delimiterLabel(_ delimiter: String) -> String {
    if delimiter == "\t" {
        return "制表符"
    }
    if delimiter == ";" {
        return "分号"
    }
    if delimiter == "|" {
        return "竖线"
    }
    return "逗号"
}
