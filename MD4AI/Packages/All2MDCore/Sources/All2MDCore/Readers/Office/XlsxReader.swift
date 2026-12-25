import Foundation

public struct XlsxSheetFile: Equatable, Sendable {
    public var path: String
    public var xml: String

    public init(path: String, xml: String) {
        self.path = path
        self.xml = xml
    }
}

public struct XlsxParts: Equatable, Sendable {
    public var workbookXml: String
    public var relsXml: String?
    public var sharedStringsXml: String?
    public var stylesXml: String?
    public var sheets: [XlsxSheetFile]

    public init(
        workbookXml: String,
        relsXml: String? = nil,
        sharedStringsXml: String? = nil,
        stylesXml: String? = nil,
        sheets: [XlsxSheetFile]
    ) {
        self.workbookXml = workbookXml
        self.relsXml = relsXml
        self.sharedStringsXml = sharedStringsXml
        self.stylesXml = stylesXml
        self.sheets = sheets
    }
}

public let MAX_ROWS_PER_SHEET: Int = 2000

public struct SheetRef: Equatable, Sendable {
    public var name: String
    public var rid: String

    public init(name: String, rid: String) {
        self.name = name
        self.rid = rid
    }
}

public struct RelTarget: Equatable, Sendable {
    public var id: String
    public var target: String

    public init(id: String, target: String) {
        self.id = id
        self.target = target
    }
}

public struct TitleSplit: Equatable, Sendable {
    public var title: String
    public var rest: [[String]]

    public init(title: String, rest: [[String]]) {
        self.title = title
        self.rest = rest
    }
}

private struct CellValue {
    var row: Int
    var col: Int
    let text: String
}

private func xlsxTrim(_ s: String) -> String {
    var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    while t.hasPrefix("\u{FEFF}") { t.removeFirst() }
    while t.hasSuffix("\u{FEFF}") { t.removeLast() }
    return t
}

private func xlsxNumber(_ raw: String) -> Double {
    let t = xlsxTrim(raw)
    if t.isEmpty { return 0 }
    if t == "Infinity" || t == "+Infinity" { return .infinity }
    if t == "-Infinity" { return -.infinity }
    let lower = t.lowercased()
    if lower.hasPrefix("0x") {
        return Double(t) ?? .nan
    }
    for u in t.unicodeScalars {
        let v = u.value
        let isDigit = v >= 48 && v <= 57
        if isDigit || v == 43 || v == 45 || v == 46 || v == 101 || v == 69 { continue }
        return .nan
    }
    return Double(t) ?? .nan
}

private func normalizeExponent(_ s: String) -> String {
    guard let eIdx = s.firstIndex(where: { $0 == "e" || $0 == "E" }) else { return s }
    let mantissa = String(s[..<eIdx])
    var expPart = String(s[s.index(after: eIdx)...])
    var sign = ""
    if expPart.hasPrefix("+") {
        sign = "+"
        expPart.removeFirst()
    } else if expPart.hasPrefix("-") {
        sign = "-"
        expPart.removeFirst()
    }
    while expPart.count > 1 && expPart.first == "0" {
        expPart.removeFirst()
    }
    return mantissa + "e" + sign + expPart
}

private func expandExponentString(_ s: String) -> String {
    let lower = s.lowercased()
    guard let eIdx = lower.firstIndex(of: "e") else { return s }
    let mantissa = String(s[..<eIdx])
    let exp = Int(lower[lower.index(after: eIdx)...]) ?? 0
    var negative = false
    var m = mantissa
    if m.hasPrefix("-") {
        negative = true
        m.removeFirst()
    } else if m.hasPrefix("+") {
        m.removeFirst()
    }
    let parts = m.split(separator: ".", omittingEmptySubsequences: false)
    let intPart = String(parts[0])
    let fracPart = parts.count > 1 ? String(parts[1]) : ""
    let digits = intPart + fracPart
    let pointPos = intPart.count + exp
    var out: String
    if pointPos <= 0 {
        out = "0." + String(repeating: "0", count: -pointPos) + digits
    } else if pointPos >= digits.count {
        out = digits + String(repeating: "0", count: pointPos - digits.count)
    } else {
        let idx = digits.index(digits.startIndex, offsetBy: pointPos)
        out = String(digits[..<idx]) + "." + String(digits[idx...])
    }
    if out.contains(".") {
        while out.hasSuffix("0") { out.removeLast() }
        if out.hasSuffix(".") { out.removeLast() }
    }
    return (negative ? "-" : "") + out
}

private func xlsxNumberString(_ d: Double) -> String {
    if d.isNaN { return "NaN" }
    if d == .infinity { return "Infinity" }
    if d == -.infinity { return "-Infinity" }
    if d == 0 { return "0" }
    let a = abs(d)
    if a >= 1e21 || a < 1e-6 {
        return normalizeExponent(String(d))
    }
    if a < 1e-4 {
        let s = String(d)
        if s.contains("e") || s.contains("E") {
            return expandExponentString(s)
        }
    }
    if d == d.rounded(.towardZero) && a < 9007199254740992.0 {
        return String(Int64(d))
    }
    var s = String(d)
    if s.hasSuffix(".0") { s.removeLast(2) }
    return s
}

private func isBuiltinDateFormat(_ id: Double) -> Bool {
    (id >= 14 && id <= 22) || (id >= 45 && id <= 47)
}

private func isDefaultSheetName(_ name: String) -> Bool {
    name == "Sheet1" || name == "Sheet" || name == "工作表1"
}

public func parseSharedStrings(_ xml: String) -> [String] {
    var out: [String] = []
    guard let root = parseXml(xml) else { return out }
    let items = allChildren(root, "si")
    for item in items {
        out.append(cleanCellText(deepText(item)))
    }
    return out
}

public func parseDateFormatStyles(_ xml: String) -> [Bool] {
    var out: [Bool] = []
    guard let root = parseXml(xml) else { return out }
    var customIds: [Double] = []
    var customCodes: [String] = []
    if let numFmts = findDescendant(root, "numFmts") {
        let fmts = allChildren(numFmts, "numFmt")
        for fmt in fmts {
            let id = xlsxNumber(attrValue(fmt, "numFmtId"))
            if id.isFinite {
                customIds.append(id)
                customCodes.append(attrValue(fmt, "formatCode"))
            }
        }
    }
    guard let cellXfs = findDescendant(root, "cellXfs") else { return out }
    let xfs = allChildren(cellXfs, "xf")
    for xf in xfs {
        let id = xlsxNumber(attrValue(xf, "numFmtId"))
        if !id.isFinite {
            out.append(false)
            continue
        }
        if isBuiltinDateFormat(id) {
            out.append(true)
            continue
        }
        out.append(isDateFormatCode(codeOfId(customIds, customCodes, id)))
    }
    return out
}

private func codeOfId(_ ids: [Double], _ codes: [String], _ id: Double) -> String {
    for i in 0..<ids.count where ids[i] == id {
        return codes[i]
    }
    return ""
}

public func isDateFormatCode(_ code: String) -> Bool {
    if code.isEmpty { return false }
    var stripped = ""
    var inQuote = false
    var inBracket = false
    for ch in code {
        if ch == "\"" {
            inQuote.toggle()
            continue
        }
        if ch == "[" {
            inBracket = true
            continue
        }
        if ch == "]" {
            inBracket = false
            continue
        }
        if !inQuote && !inBracket {
            stripped.append(ch)
        }
    }
    let lower = stripped.lowercased()
    return lower.contains("y") || lower.contains("d") || lower.contains("h") || lower.contains("s")
}

public func parseWorkbookSheets(_ xml: String) -> [SheetRef] {
    var out: [SheetRef] = []
    guard let root = parseXml(xml) else { return out }
    guard let sheetsNode = findDescendant(root, "sheets") else { return out }
    let list = allChildren(sheetsNode, "sheet")
    for (i, node) in list.enumerated() {
        let name = attrValue(node, "name")
        let rid = attrValue(node, "r:id")
        out.append(SheetRef(name: name.isEmpty ? "工作表\(i + 1)" : name, rid: rid))
    }
    return out
}

public func parseRelTargets(_ xml: String) -> [RelTarget] {
    var out: [RelTarget] = []
    guard let root = parseXml(xml) else { return out }
    let list = allChildren(root, "Relationship")
    for node in list {
        out.append(RelTarget(id: attrValue(node, "Id"), target: attrValue(node, "Target")))
    }
    return out
}

private func normalizeTarget(_ target: String) -> String {
    var t = target
    if t.hasPrefix("/xl/") {
        t = String(t.dropFirst(4))
    } else if t.hasPrefix("/") {
        t = String(t.dropFirst(1))
    }
    if t.hasPrefix("./") {
        t = String(t.dropFirst(2))
    }
    if let r = t.range(of: "xl/", options: .backwards) {
        let idx = t.distance(from: t.startIndex, to: r.lowerBound)
        if idx > 0 {
            let start = t.index(r.lowerBound, offsetBy: 3)
            t = String(t[start...])
        }
    }
    return t
}

private func sheetXmlOf(_ files: [XlsxSheetFile], _ path: String) -> String {
    for file in files where file.path == path {
        return file.xml
    }
    return ""
}

public func columnIndexOf(_ ref: String) -> Int {
    var n = 0
    var seen = false
    for unit in ref.utf16 {
        if unit >= 65 && unit <= 90 {
            n = n * 26 + Int(unit) - 64
            seen = true
        } else if unit >= 97 && unit <= 122 {
            n = n * 26 + Int(unit) - 96
            seen = true
        } else {
            break
        }
    }
    return seen ? n - 1 : -1
}

public func cleanCellText(_ text: String) -> String {
    var out = text
    out = out.replacingOccurrences(of: "\r\n", with: " ")
    out = out.replacingOccurrences(of: "\n", with: " ")
    out = out.replacingOccurrences(of: "\r", with: " ")
    out = out.replacingOccurrences(of: "\t", with: " ")
    return xlsxTrim(out)
}

private func civilFromDays(_ days: Int) -> (Int, Int, Int) {
    let z = days + 719468
    let era = (z >= 0 ? z : z - 146096) / 146097
    let doe = z - era * 146097
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    let y = yoe + era * 400
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let d = doy - (153 * mp + 2) / 5 + 1
    let m = mp < 10 ? mp + 3 : mp - 9
    let year = y + (m <= 2 ? 1 : 0)
    return (year, m, d)
}

private func pad2(_ n: Int) -> String {
    n < 10 ? "0\(n)" : String(n)
}

public func excelSerialToDateText(_ serial: Double) -> String {
    if !serial.isFinite || serial < 0 {
        return xlsxNumberString(serial)
    }
    let whole = floor(serial)
    let frac = serial - whole
    let ms = -2209161600.0 + whole * 86400.0
    var out: String
    if ms.isFinite && abs(ms) <= 8.64e15 {
        let days = Int(whole) - 25569
        let civil = civilFromDays(days)
        out = "\(civil.0)-\(pad2(civil.1))-\(pad2(civil.2))"
    } else {
        out = "NaN-NaN-NaN"
    }
    let minutes = Int((frac * 1440.0).rounded())
    if minutes > 0 && minutes < 1440 {
        let hh = minutes / 60
        let mm = minutes % 60
        out = "\(out) \(pad2(hh)):\(pad2(mm))"
    }
    return out
}

public func normalizeNumberText(_ raw: String) -> String {
    let t = xlsxTrim(raw)
    if t.isEmpty { return "" }
    if t.hasSuffix(".0") && !t.contains("E") && !t.contains("e") {
        return String(t.dropLast(2))
    }
    return t
}

private func cellsOfRow(_ rowNode: XmlNode, _ shared: [String], _ dateStyles: [Bool]) -> [CellValue] {
    var out: [CellValue] = []
    let cells = allChildren(rowNode, "c")
    for (i, c) in cells.enumerated() {
        let ref = attrValue(c, "r")
        var col = columnIndexOf(ref)
        if col < 0 {
            col = i
        }
        let type = attrValue(c, "t")
        let styleIndex = xlsxNumber(attrValue(c, "s"))
        let vNode = firstChild(c, "v")
        let rawV = vNode == nil ? "" : deepText(vNode)

        var text = ""
        if type == "s" {
            let idx = xlsxNumber(rawV)
            if idx.isFinite && idx >= 0 && idx < Double(shared.count) && idx == idx.rounded(.towardZero) {
                text = shared[Int(idx)]
            } else {
                text = ""
            }
        } else if type == "inlineStr" {
            if let isNode = firstChild(c, "is") {
                text = cleanCellText(deepText(isNode))
            } else {
                text = ""
            }
        } else if type == "str" {
            text = cleanCellText(rawV)
        } else if type == "b" {
            text = rawV == "1" ? "TRUE" : "FALSE"
        } else if type == "e" {
            text = rawV
        } else {
            let num = xlsxNumber(rawV)
            let isDate = styleIndex.isFinite && styleIndex >= 0
                && styleIndex < Double(dateStyles.count)
                && styleIndex == styleIndex.rounded(.towardZero)
                && dateStyles[Int(styleIndex)]
            if isDate && num.isFinite {
                text = excelSerialToDateText(num)
            } else {
                text = normalizeNumberText(rawV)
            }
        }
        if !text.isEmpty {
            out.append(CellValue(row: 0, col: col, text: text))
        }
    }
    return out
}

public func parseSheetGrid(_ xml: String, _ shared: [String], _ dateStyles: [Bool]) -> [[String]] {
    guard let root = parseXml(xml) else { return [] }
    guard let dataNode = findDescendant(root, "sheetData") else { return [] }
    let rowNodes = allChildren(dataNode, "row")

    var values: [CellValue] = []
    var maxRow = -1
    var maxCol = -1
    for (i, rowNode) in rowNodes.enumerated() {
        let rowNum = xlsxNumber(attrValue(rowNode, "r"))
        let r: Int
        if rowNum.isFinite && rowNum > 0 {
            r = Int(floor(rowNum - 1))
        } else {
            r = i
        }
        var rowCells = cellsOfRow(rowNode, shared, dateStyles)
        for k in 0..<rowCells.count {
            rowCells[k].row = r
            let cv = rowCells[k]
            values.append(cv)
            if r > maxRow { maxRow = r }
            if cv.col > maxCol { maxCol = cv.col }
        }
    }
    if maxRow < 0 || maxCol < 0 {
        return []
    }

    var grid: [[String]] = []
    for _ in 0...maxRow {
        grid.append(Array(repeating: "", count: maxCol + 1))
    }
    for cv in values {
        grid[cv.row][cv.col] = cv.text
    }

    var kept: [[String]] = []
    for row in grid {
        var hasText = false
        for cell in row where !cell.isEmpty {
            hasText = true
            break
        }
        if hasText {
            kept.append(row)
        }
    }
    if kept.isEmpty {
        return []
    }

    var lastColWithText = -1
    for c in 0...maxCol {
        for row in kept {
            if c < row.count && !row[c].isEmpty {
                lastColWithText = c
                break
            }
        }
    }
    if lastColWithText < 0 {
        return []
    }
    var out: [[String]] = []
    for row in kept {
        out.append(Array(row[0...lastColWithText]))
    }
    return out
}

private func isASCIIDigit(_ unit: UInt16) -> Bool {
    unit >= 48 && unit <= 57
}

private func readDigits(_ units: [UInt16], _ index: inout Int, min: Int, max: Int) -> Bool {
    var n = 0
    while index < units.count && isASCIIDigit(units[index]) && n < max {
        index += 1
        n += 1
    }
    return n >= min
}

private func isDateShape(_ s: String) -> Bool {
    let u = Array(s.utf16)
    var i = 0
    if !readDigits(u, &i, min: 4, max: 4) { return false }
    if i >= u.count || u[i] != 45 { return false }
    i += 1
    if !readDigits(u, &i, min: 1, max: 2) { return false }
    if i >= u.count || u[i] != 45 { return false }
    i += 1
    if !readDigits(u, &i, min: 1, max: 2) { return false }
    if i == u.count { return true }
    if u[i] != 32 && u[i] != 84 { return false }
    i += 1
    if !readDigits(u, &i, min: 1, max: 2) { return false }
    if i >= u.count || u[i] != 58 { return false }
    i += 1
    if !readDigits(u, &i, min: 2, max: 2) { return false }
    if i < u.count && u[i] == 58 {
        i += 1
        if !readDigits(u, &i, min: 2, max: 2) { return false }
    }
    return i == u.count
}

private func isNumberShape(_ s: String) -> Bool {
    let u = Array(s.utf16)
    var i = 0
    if i < u.count && (u[i] == 43 || u[i] == 45) { i += 1 }
    var intDigits = 0
    while i < u.count && isASCIIDigit(u[i]) {
        i += 1
        intDigits += 1
    }
    if intDigits > 0 {
        if i < u.count && u[i] == 46 {
            let dotPos = i
            i += 1
            var frac = 0
            while i < u.count && isASCIIDigit(u[i]) {
                i += 1
                frac += 1
            }
            if frac == 0 { i = dotPos }
        }
    } else {
        if i < u.count && u[i] == 46 {
            i += 1
            var frac = 0
            while i < u.count && isASCIIDigit(u[i]) {
                i += 1
                frac += 1
            }
            if frac == 0 { return false }
        } else {
            return false
        }
    }
    if i < u.count && (u[i] == 101 || u[i] == 69) {
        let ePos = i
        i += 1
        if i < u.count && (u[i] == 43 || u[i] == 45) { i += 1 }
        var expDigits = 0
        while i < u.count && isASCIIDigit(u[i]) {
            i += 1
            expDigits += 1
        }
        if expDigits == 0 { i = ePos }
    }
    if i < u.count && u[i] == 37 { i += 1 }
    return i == u.count
}

public func looksNumeric(_ text: String) -> Bool {
    let t = xlsxTrim(text)
    if t.isEmpty { return false }
    if isDateShape(t) { return true }
    let cleaned = t.replacingOccurrences(of: ",", with: "")
    return isNumberShape(cleaned)
}

public func looksLikeHeader(_ grid: [[String]]) -> Bool {
    if grid.count < 2 { return false }
    let first = grid[0]
    if first.isEmpty { return false }
    var last = first.count - 1
    while last >= 0 && xlsxTrim(first[last]).isEmpty {
        last -= 1
    }
    if last < 0 { return false }
    for c in 0...last {
        if xlsxTrim(first[c]).isEmpty { return false }
        if looksNumeric(first[c]) { return false }
    }
    for r in 1..<grid.count {
        let row = grid[r]
        for cell in row {
            if looksNumeric(cell) { return true }
        }
    }
    return false
}

public func trimTrailingEmpty(_ cells: [String]) -> [String] {
    var last = cells.count - 1
    while last >= 0 && xlsxTrim(cells[last]).isEmpty {
        last -= 1
    }
    return last < 0 ? [] : Array(cells[0...last])
}

public func placeholderHeader(_ cols: Int) -> [String] {
    var out: [String] = []
    if cols <= 0 { return out }
    for i in 1...cols {
        out.append("列\(i)")
    }
    return out
}

public func splitTitleRow(_ grid: [[String]]) -> TitleSplit {
    if grid.count < 3 {
        return TitleSplit(title: "", rest: grid)
    }
    let first = grid[0]
    var nonEmpty = 0
    var text = ""
    for cell in first {
        let t = xlsxTrim(cell)
        if !t.isEmpty {
            nonEmpty += 1
            text = t
        }
    }
    let cols = grid[0].count
    if nonEmpty != 1 || cols < 2 {
        return TitleSplit(title: "", rest: grid)
    }
    var nextNonEmpty = 0
    for cell in grid[1] {
        if !xlsxTrim(cell).isEmpty {
            nextNonEmpty += 1
        }
    }
    if nextNonEmpty < 2 {
        return TitleSplit(title: "", rest: grid)
    }
    return TitleSplit(title: text, rest: Array(grid.dropFirst()))
}

public func readXlsx(_ parts: XlsxParts, _ sourceName: String) -> DocDocument {
    let shared = parts.sharedStringsXml.map { parseSharedStrings($0) } ?? []
    let dateStyles = parts.stylesXml.map { parseDateFormatStyles($0) } ?? []
    let refs = parseWorkbookSheets(parts.workbookXml)
    let rels = parts.relsXml.map { parseRelTargets($0) } ?? []

    var blocks: [DocBlock] = []
    var inferred = false
    let multi = refs.count > 1
    let sheetCount = refs.count

    for i in 0..<sheetCount {
        let ref = refs[i]
        var xml = ""
        if !ref.rid.isEmpty {
            for rel in rels where rel.id == ref.rid {
                xml = sheetXmlOf(parts.sheets, normalizeTarget(rel.target))
                break
            }
        }
        if xml.isEmpty {
            xml = sheetXmlOf(parts.sheets, "worksheets/sheet\(i + 1).xml")
        }
        if xml.isEmpty && i < parts.sheets.count {
            xml = parts.sheets[i].xml
        }
        if xml.isEmpty { continue }

        let grid = parseSheetGrid(xml, shared, dateStyles)
        if grid.isEmpty { continue }

        if multi || !isDefaultSheetName(ref.name) {
            blocks.append(makeHeading(level: 1, inlines: plainToInlines(ref.name)))
        }

        let truncated = grid.count > MAX_ROWS_PER_SHEET
        let rowsRaw = truncated ? Array(grid.prefix(MAX_ROWS_PER_SHEET)) : grid

        let titled = splitTitleRow(rowsRaw)
        if !titled.title.isEmpty {
            blocks.append(makeHeading(level: 2, inlines: plainToInlines(titled.title)))
        }
        let tableRows = titled.rest
        if tableRows.isEmpty { continue }
        let cols = tableRows[0].count

        var header: [String] = []
        var body: [[String]] = []
        if looksLikeHeader(tableRows) {
            header = trimTrailingEmpty(tableRows[0])
            body = Array(tableRows.dropFirst())
        } else {
            header = placeholderHeader(cols)
            body = tableRows
            inferred = true
        }
        blocks.append(makeTable(
            header: header,
            rows: body,
            aligns: [],
            origin: BlockOrigin(from: "xlsx", page: 0, index: i)
        ))

        if truncated {
            blocks.append(makeParagraph(inlines: plainToInlines(
                "（本表共 \(grid.count) 行，只转了前 \(MAX_ROWS_PER_SHEET) 行）"
            )))
        }
    }

    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: "xlsx",
        structureInferred: inferred
    )
}
