import Foundation

public struct PdfTextItem: Codable, Equatable, Sendable {
    public var text: String
    public var x: Double
    public var y: Double
    public var size: Double

    public init(text: String, x: Double, y: Double, size: Double) {
        self.text = text
        self.x = x
        self.y = y
        self.size = size
    }
}

public struct PdfPageText: Codable, Equatable, Sendable {
    public var page: Int
    public var width: Double
    public var height: Double
    public var items: [PdfTextItem]
    public var plain: String?

    public init(page: Int, width: Double, height: Double, items: [PdfTextItem], plain: String? = nil) {
        self.page = page
        self.width = width
        self.height = height
        self.items = items
        self.plain = plain
    }
}

public struct PdfCell: Codable, Equatable, Sendable {
    public var text: String
    public var x: Double

    public init(text: String, x: Double) {
        self.text = text
        self.x = x
    }
}

public struct PdfLine: Codable, Equatable, Sendable {
    public var page: Int
    public var y: Double
    public var x: Double
    public var size: Double
    public var text: String
    public var cells: [PdfCell]
    public var runningHeadFirst: Bool?

    public init(
        page: Int,
        y: Double,
        x: Double,
        size: Double,
        text: String,
        cells: [PdfCell],
        runningHeadFirst: Bool? = nil
    ) {
        self.page = page
        self.y = y
        self.x = x
        self.size = size
        self.text = text
        self.cells = cells
        self.runningHeadFirst = runningHeadFirst
    }
}

public struct PdfLayoutResult {
    public var reflowed: [ReflowedBlock]
    public var baseSize: Double
    public var droppedLines: Int
    public var headingCount: Int
    public var tableCount: Int
    public var columnPages: Int
    public var hasLayout: Bool

    public init(
        reflowed: [ReflowedBlock],
        baseSize: Double,
        droppedLines: Int,
        headingCount: Int,
        tableCount: Int,
        columnPages: Int,
        hasLayout: Bool
    ) {
        self.reflowed = reflowed
        self.baseSize = baseSize
        self.droppedLines = droppedLines
        self.headingCount = headingCount
        self.tableCount = tableCount
        self.columnPages = columnPages
        self.hasLayout = hasLayout
    }
}

public struct RunningHeads: Codable, Equatable, Sendable {
    public var keys: [String]
    public var strong: [String]

    public init(keys: [String], strong: [String]) {
        self.keys = keys
        self.strong = strong
    }
}

public struct SizeHistogram: Codable, Equatable, Sendable {
    public var sizes: [Double]
    public var counts: [Int]
    public var total: Int

    public init(sizes: [Double], counts: [Int], total: Int) {
        self.sizes = sizes
        self.counts = counts
        self.total = total
    }
}

public struct CollectedLines: Codable, Equatable, Sendable {
    public var lines: [PdfLine]
    public var baseSize: Double
    public var dropped: Int
    public var columnPages: Int

    public init(lines: [PdfLine], baseSize: Double, dropped: Int, columnPages: Int) {
        self.lines = lines
        self.baseSize = baseSize
        self.dropped = dropped
        self.columnPages = columnPages
    }
}

public struct PdfSegment: Codable, Equatable, Sendable {
    public var cells: [PdfCell]
    public var x: Double
    public var right: Double
    public var ink: Int

    public init(cells: [PdfCell], x: Double, right: Double, ink: Int) {
        self.cells = cells
        self.x = x
        self.right = right
        self.ink = ink
    }
}

public struct PdfGutter: Codable, Equatable, Sendable {
    public var left: Double
    public var right: Double

    public init(left: Double, right: Double) {
        self.left = left
        self.right = right
    }
}

public struct PdfTableZone: Codable, Equatable, Sendable {
    public var startLine: Int
    public var endLine: Int
    public var rows: [[String]]

    public init(startLine: Int, endLine: Int, rows: [[String]]) {
        self.startLine = startLine
        self.endLine = endLine
        self.rows = rows
    }
}

private let STRONG_END_CHARS: Set<Character> = ["。", "！", "？", "!", "?"]
private let MAX_HEADING_LEN = 40
private let HEADING_MIN_RATIO = 1.2
private let RUNNING_BAND = 0.08
private let RUNNING_MAX_RATIO = 1.1
private let RUNNING_STRONG_MIN_PAGES = 2
private let RUNNING_STRONG_MIN_LEN = 6
private let COL_MIN_SEGMENTS = 8
private let COL_MIN_GUTTER_WIDTH = 8.0
private let COL_MIN_SIDE_SEGMENTS = 4
private let COL_MIN_SIDE_FRAC = 0.25
private let COL_MIN_MEDIAN_INK = 12
private let COL_SEG_GAP_RATIO = 1.5
private let COL_WIDE_FRAC = 0.6
private let MIN_TABLE_ROWS = 3
private let MIN_TABLE_COLS = 3
private let MAX_TABLE_COLS = 12
private let TABLE_REJECT_RATIO = 0.05
private let TABLE_FULL_ROW_RATIO = 0.8

private func trimmed(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
}

private func jsLength(_ text: String) -> Int {
    text.utf16.count
}

private func stableSorted<T>(_ items: [T], by areInIncreasingOrder: (T, T) -> Bool) -> [T] {
    items.enumerated().sorted { lhs, rhs in
        if areInIncreasingOrder(lhs.element, rhs.element) {
            return true
        }
        if areInIncreasingOrder(rhs.element, lhs.element) {
            return false
        }
        return lhs.offset < rhs.offset
    }.map(\.element)
}

private func pdfIsCjkChar(_ ch: Character) -> Bool {
    isCjkChar(String(ch))
}

private func isWordChar(_ ch: Character) -> Bool {
    guard let scalar = ch.unicodeScalars.first else {
        return false
    }
    let code = scalar.value
    let isDigit = code >= 48 && code <= 57
    let isUpper = code >= 65 && code <= 90
    let isLower = code >= 97 && code <= 122
    return isDigit || isUpper || isLower
}

public func endsStrongly(_ text: String) -> Bool {
    var t = trimmed(text)
    let closers: Set<Character> = ["\"", "”", "」", "』", "）", ")", "】", "》"]
    while !t.isEmpty {
        guard let last = t.last else {
            break
        }
        if closers.contains(last) {
            t.removeLast()
            t = trimmed(t)
            continue
        }
        break
    }
    if t.isEmpty {
        return false
    }
    guard let last = t.last else {
        return false
    }
    return STRONG_END_CHARS.contains(last)
}

private func containsNewline(_ text: String) -> Bool {
    text.unicodeScalars.contains { $0.value == 10 || $0.value == 13 }
}

private func splitNewlineParts(_ text: String) -> [String] {
    let scalars = Array(text.unicodeScalars)
    var parts: [String] = []
    var current = ""
    var i = 0
    while i < scalars.count {
        let scalar = scalars[i]
        if scalar.value == 13 {
            if i + 1 < scalars.count && scalars[i + 1].value == 10 {
                i += 1
            }
            parts.append(current)
            current = ""
        } else if scalar.value == 10 {
            parts.append(current)
            current = ""
        } else {
            current.unicodeScalars.append(scalar)
        }
        i += 1
    }
    parts.append(current)
    return parts
}

public func splitMultilineItems(_ items: [PdfTextItem], _ descending: Bool) -> [PdfTextItem] {
    var out: [PdfTextItem] = []
    for item in items {
        let text = item.text
        if !containsNewline(text) {
            out.append(item)
            continue
        }
        let parts = splitNewlineParts(text)
        let lineHeight = (item.size > 0 ? item.size : 10) * 1.2
        var emitted = 0
        for part in parts {
            if part.isEmpty {
                emitted += 1
                continue
            }
            let y = descending ? item.y - Double(emitted) * lineHeight : item.y + Double(emitted) * lineHeight
            out.append(PdfTextItem(text: part, x: item.x, y: y, size: item.size))
            emitted += 1
        }
    }
    return out
}

public func inferDescending(_ items: [PdfTextItem]) -> Bool {
    if items.count < 2 {
        return true
    }
    let head = items[0].y
    let tail = items[items.count - 1].y
    return head >= tail
}

private func sizeOfBucket(_ bucket: [PdfTextItem]) -> Double {
    var m = 0.0
    for item in bucket where item.size > m {
        m = item.size
    }
    return m > 0 ? m : 10
}

public func groupIntoLines(_ items: [PdfTextItem], _ page: Int, _ descending: Bool) -> [PdfLine] {
    if items.isEmpty {
        return []
    }
    let sorted = stableSorted(items) { a, b in
        let dy = a.y - b.y
        if abs(dy) > 0.5 {
            return (descending ? dy * -1 : dy) < 0
        }
        return (a.x - b.x) < 0
    }

    var lines: [PdfLine] = []
    var bucket: [PdfTextItem] = []
    var baseline = sorted[0].y

    func flush() {
        if bucket.isEmpty {
            return
        }
        let line = composeLine(bucket, page: page)
        if !line.text.isEmpty {
            lines.append(line)
        }
        bucket = []
    }

    for item in sorted {
        if bucket.isEmpty {
            bucket.append(item)
            baseline = item.y
            continue
        }
        let tol = max(2, min(item.size > 0 ? item.size : 10, sizeOfBucket(bucket)) * 0.5)
        if abs(item.y - baseline) <= tol {
            bucket.append(item)
            continue
        }
        flush()
        bucket.append(item)
        baseline = item.y
    }
    flush()
    return lines
}

private func composeLine(_ bucket: [PdfTextItem], page: Int) -> PdfLine {
    let parts = stableSorted(bucket) { ($0.x - $1.x) < 0 }

    var text = ""
    var prevEnd = -1.0
    var prevSize = 0.0
    var left = 0.0
    var maxSize = 0.0
    var cells: [PdfCell] = []

    for (i, p) in parts.enumerated() {
        let piece = !trimmed(p.text).isEmpty ? p.text : " "
        if i == 0 {
            left = p.x
            text = piece
        } else {
            let gap = p.x - prevEnd
            let needSpace = shouldInsertSpace(leftText: text, rightText: piece, gap: gap, prevSize: prevSize)
            text = needSpace ? "\(text) \(piece)" : "\(text)\(piece)"
        }
        let cellText = trimmed(p.text)
        if !cellText.isEmpty {
            cells.append(PdfCell(text: cellText, x: p.x))
        }
        prevEnd = p.x + estimateWidth(p.text, p.size)
        prevSize = p.size > 0 ? p.size : 10
        if p.size > maxSize {
            maxSize = p.size
        }
    }

    return PdfLine(
        page: page,
        y: parts[0].y,
        x: left,
        size: maxSize,
        text: normalizeSpaces(text),
        cells: cells
    )
}

private func estimateWidth(_ text: String, _ size: Double) -> Double {
    let s = size > 0 ? size : 10
    var width = 0.0
    for ch in text {
        width += pdfIsCjkChar(ch) ? s : s * 0.5
    }
    return width
}

private func shouldInsertSpace(leftText: String, rightText: String, gap: Double, prevSize: Double) -> Bool {
    if leftText.isEmpty || rightText.isEmpty {
        return false
    }
    let size = prevSize > 0 ? prevSize : 10
    let wideGap = gap > size * 0.9
    guard let a = leftText.last, let b = rightText.first else {
        return false
    }
    if pdfIsCjkChar(a) || pdfIsCjkChar(b) {
        return wideGap
    }
    if wideGap {
        return true
    }
    return isWordChar(a) && isWordChar(b)
}

private func isJsWhitespace(_ scalar: Unicode.Scalar) -> Bool {
    scalar.properties.isWhitespace || scalar.value == 0xFEFF
}

public func normalizeForRepeat(_ text: String) -> String {
    var mapped = ""
    var inDigits = false
    for scalar in text.unicodeScalars {
        let v = scalar.value
        if (v >= 48 && v <= 57) || (v >= 0xFF10 && v <= 0xFF19) {
            if !inDigits {
                mapped.unicodeScalars.append("#")
            }
            inDigits = true
        } else {
            inDigits = false
            mapped.unicodeScalars.append(scalar)
        }
    }
    var parts: [String] = []
    var current = ""
    for ch in mapped {
        if ch.unicodeScalars.allSatisfy(isJsWhitespace) && !ch.unicodeScalars.isEmpty {
            if !current.isEmpty {
                parts.append(current)
                current = ""
            }
        } else {
            current.append(ch)
        }
    }
    if !current.isEmpty {
        parts.append(current)
    }
    return parts.joined(separator: " ")
}

private func inRunningBand(_ line: PdfLine, pageHeight: Double, descending: Bool) -> Bool {
    if pageHeight <= 0 {
        return false
    }
    let band = pageHeight * RUNNING_BAND
    if descending {
        return line.y >= pageHeight - band || line.y <= band
    }
    return line.y <= band || line.y >= pageHeight - band
}

public func findRunningHeadKeys(_ pages: [PdfPageText], _ linesPerPage: [[PdfLine]], _ baseSize: Double) -> RunningHeads {
    let total = pages.count
    if total < 2 {
        return RunningHeads(keys: [], strong: [])
    }
    let need = max(2, Int((Double(total) * 0.5).rounded(.up)))
    let strongNeed = max(2, RUNNING_STRONG_MIN_PAGES)
    let sizeCap = baseSize > 0 ? baseSize * RUNNING_MAX_RATIO : 0

    var keyArr: [String] = []
    var countsArr: [Int] = []
    var lastPageArr: [Int] = []
    var largeArr: [Bool] = []

    for p in 0..<total {
        let page = pages[p]
        let lines = linesPerPage[p]
        let descending = inferDescending(page.items)
        var seenHere: [String] = []
        for line in lines {
            if !inRunningBand(line, pageHeight: page.height, descending: descending) {
                continue
            }
            let key = normalizeForRepeat(line.text)
            if key.isEmpty {
                continue
            }
            let isLarge = sizeCap > 0 && line.size > sizeCap
            if seenHere.contains(key) {
                if let dup = keyArr.firstIndex(of: key), isLarge {
                    largeArr[dup] = true
                }
                continue
            }
            seenHere.append(key)

            if let at = keyArr.firstIndex(of: key) {
                if lastPageArr[at] != p {
                    countsArr[at] += 1
                    lastPageArr[at] = p
                    if isLarge {
                        largeArr[at] = true
                    }
                }
            } else {
                keyArr.append(key)
                countsArr.append(1)
                lastPageArr.append(p)
                largeArr.append(isLarge)
            }
        }
    }

    var keys: [String] = []
    var strong: [String] = []
    for i in 0..<keyArr.count {
        if countsArr[i] >= need && !largeArr[i] {
            keys.append(keyArr[i])
        }
        if countsArr[i] >= strongNeed && jsLength(keyArr[i]) >= RUNNING_STRONG_MIN_LEN && largeArr[i] {
            strong.append(keyArr[i])
        }
    }
    return RunningHeads(keys: keys, strong: strong)
}

public func bodySizeOf(_ lines: [PdfLine]) -> Double {
    var sizes: [Double] = []
    var weights: [Int] = []
    for line in lines {
        let raw = line.size
        if !(raw > 0) {
            continue
        }
        let key = (raw * 2).rounded() / 2
        let w = jsLength(line.text)
        if let at = sizes.firstIndex(of: key) {
            weights[at] += w
        } else {
            sizes.append(key)
            weights.append(w)
        }
    }
    if sizes.isEmpty {
        return 0
    }
    var best = 0
    for i in 0..<sizes.count {
        if weights[i] > weights[best] {
            best = i
        }
    }
    return sizes[best]
}

public func histogramOf(_ lines: [PdfLine]) -> SizeHistogram {
    var sizes: [Double] = []
    var counts: [Int] = []
    var total = 0
    for line in lines {
        let raw = line.size
        if !(raw > 0) {
            continue
        }
        total += 1
        let key = (raw * 2).rounded() / 2
        if let at = sizes.firstIndex(of: key) {
            counts[at] += 1
        } else {
            sizes.append(key)
            counts.append(1)
        }
    }
    return SizeHistogram(sizes: sizes, counts: counts, total: total)
}

public func sizeShareOf(_ hist: SizeHistogram, _ size: Double) -> Double {
    if hist.total <= 0 {
        return 1
    }
    let key = (size * 2).rounded() / 2
    guard let at = hist.sizes.firstIndex(of: key) else {
        return 1
    }
    return Double(hist.counts[at]) / Double(hist.total)
}

public func headingLevelOf(_ line: PdfLine, _ baseSize: Double, _ sizeShare: Double = 0) -> Int {
    if !(baseSize > 0) {
        return 0
    }
    let text = trimmed(line.text)
    if text.isEmpty || jsLength(text) > MAX_HEADING_LEN {
        return 0
    }
    let ratio = line.size / baseSize
    if ratio < HEADING_MIN_RATIO {
        return 0
    }
    if ratio < 1.5 && sizeShare > 0.08 {
        return 0
    }
    if endsStrongly(text) {
        return 0
    }
    if isListItemStart(text) || isPageNumberLine(text) {
        return 0
    }
    if ratio >= 1.9 {
        return 1
    }
    if ratio >= 1.5 {
        return 2
    }
    return 3
}

public func collectLines(_ pages: [PdfPageText]) -> CollectedLines {
    var linesPerPage: [[PdfLine]] = []
    var allLines: [PdfLine] = []

    for page in pages {
        let descending = inferDescending(page.items)
        let items = splitMultilineItems(page.items, descending)
        let lines = groupIntoLines(items, page.page, descending)
        linesPerPage.append(lines)
        allLines.append(contentsOf: lines)
    }

    let baseSize = bodySizeOf(allLines)
    let heads = findRunningHeadKeys(pages, linesPerPage, baseSize)
    let droppedKeys = heads.keys
    let strongKeys = heads.strong
    let sizeCap = baseSize > 0 ? baseSize * RUNNING_MAX_RATIO : 0
    var out: [PdfLine] = []
    var dropped = 0
    var columnPages = 0
    var strongSeen: [String] = []

    for p in 0..<pages.count {
        let page = pages[p]
        let descending = inferDescending(page.items)
        let lines = linesPerPage[p]
        var kept: [PdfLine] = []
        for var line in lines {
            if trimmed(line.text).isEmpty {
                continue
            }
            let inBand = inRunningBand(line, pageHeight: page.height, descending: descending)
            let notHeadingSized = !(sizeCap > 0 && line.size > sizeCap)
            let key = normalizeForRepeat(line.text)

            var dropIt = false
            if inBand {
                if strongKeys.contains(key) {
                    if strongSeen.contains(key) {
                        dropIt = true
                    } else {
                        strongSeen.append(key)
                        line.runningHeadFirst = true
                    }
                } else if notHeadingSized && droppedKeys.contains(key) {
                    dropIt = true
                }
            }
            if dropIt {
                dropped += 1
                continue
            }
            if inBand && notHeadingSized && isPageNumberLine(line.text) {
                dropped += 1
                continue
            }
            kept.append(line)
        }

        if !kept.isEmpty && findColumnGutter(kept) != nil {
            columnPages += 1
        }
        let ordered = orderColumns(kept, descending)
        out.append(contentsOf: ordered)
    }

    return CollectedLines(lines: out, baseSize: baseSize, dropped: dropped, columnPages: columnPages)
}

private func inkOfCells(_ cells: [PdfCell]) -> Int {
    var n = 0
    for cell in cells {
        for unit in cell.text.utf16 where unit != 0x20 && unit != 0x3000 && unit != 0x09 {
            n += 1
        }
    }
    return n
}

private func makeSegment(_ cells: [PdfCell], right: Double) -> PdfSegment {
    PdfSegment(cells: cells, x: cells[0].x, right: right, ink: inkOfCells(cells))
}

public func segmentsOfLine(_ line: PdfLine) -> [PdfSegment] {
    var out: [PdfSegment] = []
    if line.cells.isEmpty {
        return out
    }
    let size = line.size > 0 ? line.size : 10
    var cur: [PdfCell] = []
    var right = 0.0

    for c in line.cells {
        let w = estimateWidth(c.text, size)
        if cur.isEmpty {
            cur.append(c)
            right = c.x + w
            continue
        }
        let gap = c.x - right
        if gap > size * COL_SEG_GAP_RATIO {
            out.append(makeSegment(cur, right: right))
            cur = [c]
            right = c.x + w
        } else {
            cur.append(c)
            right = c.x + w
        }
    }
    if !cur.isEmpty {
        out.append(makeSegment(cur, right: right))
    }
    return out
}

private func medianInk(_ segs: [PdfSegment], _ take: [Bool]) -> Int {
    var v: [Int] = []
    for i in 0..<segs.count where take[i] {
        v.append(segs[i].ink)
    }
    if v.isEmpty {
        return 0
    }
    v.sort()
    return v[v.count / 2]
}

public func findColumnGutter(_ lines: [PdfLine]) -> PdfGutter? {
    var all: [PdfSegment] = []
    for line in lines {
        all.append(contentsOf: segmentsOfLine(line))
    }
    if all.count < COL_MIN_SEGMENTS {
        return nil
    }

    var lo = all[0].x
    var hi = all[0].right
    for i in 1..<all.count {
        if all[i].x < lo {
            lo = all[i].x
        }
        if all[i].right > hi {
            hi = all[i].right
        }
    }
    let totalW = hi - lo
    if totalW <= 0 {
        return nil
    }

    let narrow = all.filter { $0.right - $0.x < totalW * COL_WIDE_FRAC }
    if narrow.count < COL_MIN_SEGMENTS {
        return nil
    }

    let ivs = stableSorted(narrow) { ($0.x - $1.x) < 0 }
    var gaps: [PdfGutter] = []
    var curRight = ivs[0].right
    for i in 1..<ivs.count {
        if ivs[i].x <= curRight {
            if ivs[i].right > curRight {
                curRight = ivs[i].right
            }
            continue
        }
        gaps.append(PdfGutter(left: curRight, right: ivs[i].x))
        curRight = ivs[i].right
    }

    let need = max(COL_MIN_SIDE_SEGMENTS, Int((Double(narrow.count) * COL_MIN_SIDE_FRAC).rounded(.up)))
    var candidates: [PdfGutter] = []

    for g in gaps {
        let a = g.left
        let b = g.right
        if b - a < COL_MIN_GUTTER_WIDTH {
            continue
        }
        let leftTake = narrow.map { $0.right <= a }
        let rightTake = narrow.map { $0.x >= b }
        let leftCount = leftTake.filter { $0 }.count
        let rightCount = rightTake.filter { $0 }.count
        if leftCount < need || rightCount < need {
            continue
        }
        if medianInk(narrow, leftTake) < COL_MIN_MEDIAN_INK || medianInk(narrow, rightTake) < COL_MIN_MEDIAN_INK {
            continue
        }
        candidates.append(PdfGutter(left: a, right: b))
    }

    return candidates.count == 1 ? candidates[0] : nil
}

private func lineOfSegment(_ seg: PdfSegment, _ base: PdfLine) -> PdfLine {
    let size = base.size > 0 ? base.size : 10
    var text = ""
    var prevEnd = -1.0
    for (i, c) in seg.cells.enumerated() {
        let piece = c.text
        if i == 0 {
            text = piece
        } else {
            let needSpace = shouldInsertSpace(leftText: text, rightText: piece, gap: c.x - prevEnd, prevSize: size)
            text = needSpace ? "\(text) \(piece)" : "\(text)\(piece)"
        }
        prevEnd = c.x + estimateWidth(c.text, size)
    }
    return PdfLine(
        page: base.page,
        y: base.y,
        x: seg.x,
        size: base.size,
        text: normalizeSpaces(text),
        cells: seg.cells
    )
}

private func isBefore(_ a: PdfLine, _ b: PdfLine, _ descending: Bool) -> Double {
    let dy = descending ? b.y - a.y : a.y - b.y
    if abs(dy) > 0.5 {
        return dy
    }
    return a.x - b.x
}

public func orderColumns(_ lines: [PdfLine], _ descending: Bool) -> [PdfLine] {
    if lines.isEmpty {
        return lines
    }
    guard let gap = findColumnGutter(lines) else {
        return lines
    }

    var wide: [PdfLine] = []
    var left: [PdfLine] = []
    var right: [PdfLine] = []

    for line in lines {
        let segs = segmentsOfLine(line)
        if segs.isEmpty {
            wide.append(line)
            continue
        }
        for seg in segs {
            if seg.right <= gap.left {
                left.append(lineOfSegment(seg, line))
            } else if seg.x >= gap.right {
                right.append(lineOfSegment(seg, line))
            } else {
                wide.append(lineOfSegment(seg, line))
            }
        }
    }

    wide = stableSorted(wide) { isBefore($0, $1, descending) < 0 }
    left = stableSorted(left) { isBefore($0, $1, descending) < 0 }
    right = stableSorted(right) { isBefore($0, $1, descending) < 0 }

    return wide + left + right
}

public func detectTables(_ lines: [PdfLine]) -> [PdfTableZone] {
    var zones: [PdfTableZone] = []
    var i = 0
    while i < lines.count {
        if lines[i].cells.count < 2 {
            i += 1
            continue
        }
        let start = i
        var end = i
        while end + 1 < lines.count && lines[end + 1].page == lines[start].page && lines[end + 1].cells.count >= 2 {
            end += 1
        }
        if end - start + 1 >= MIN_TABLE_ROWS {
            if let rows = buildTableRows(lines, start, end) {
                zones.append(PdfTableZone(startLine: start, endLine: end, rows: rows))
                i = end + 1
                continue
            }
        }
        i = end + 1
    }
    return zones
}

private func buildTableRows(_ lines: [PdfLine], _ start: Int, _ end: Int) -> [[String]]? {
    var xs: [Double] = []
    var sizeSum = 0.0
    var lineCount = 0
    for i in start...end {
        lineCount += 1
        sizeSum += lines[i].size
        for cell in lines[i].cells {
            xs.append(cell.x)
        }
    }
    let avgSize = lineCount > 0 ? sizeSum / Double(lineCount) : 10
    let tol = max(3, avgSize * 1.2)
    let centers = clusterPositions(xs, tol)
    if centers.count < MIN_TABLE_COLS || centers.count > MAX_TABLE_COLS {
        return nil
    }

    var rows: [[String]] = []
    var rejected = 0
    var total = 0
    var fullRows = 0

    for i in start...end {
        var row = Array(repeating: "", count: centers.count)
        var lastX = Array(repeating: -1.0, count: centers.count)
        var hit = 0
        for cell in lines[i].cells {
            total += 1
            let x = cell.x
            let col = nearestCenter(centers, x, tol)
            if col < 0 {
                rejected += 1
                continue
            }
            if lastX[col] >= 0 {
                if abs(x - lastX[col]) <= tol {
                    row[col] = joinLine(row[col], cell.text)
                    lastX[col] = x
                    continue
                }
                rejected += 1
                continue
            }
            row[col] = cell.text
            lastX[col] = x
            hit += 1
        }
        if hit == centers.count {
            fullRows += 1
        }
        rows.append(row)
    }

    if total == 0 || rows.isEmpty {
        return nil
    }
    if Double(rejected) / Double(total) > TABLE_REJECT_RATIO {
        return nil
    }
    if Double(fullRows) / Double(rows.count) < TABLE_FULL_ROW_RATIO {
        return nil
    }
    return rows
}

private func clusterPositions(_ xs: [Double], _ tol: Double) -> [Double] {
    let sorted = stableSorted(xs) { ($0 - $1) < 0 }
    var centers: [Double] = []
    var group: [Double] = []

    func flush() {
        if group.isEmpty {
            return
        }
        var sum = 0.0
        for v in group {
            sum += v
        }
        centers.append(sum / Double(group.count))
        group = []
    }

    for v in sorted {
        if group.isEmpty {
            group.append(v)
            continue
        }
        if v - group[0] <= tol {
            group.append(v)
            continue
        }
        flush()
        group.append(v)
    }
    flush()
    return centers
}

private func nearestCenter(_ centers: [Double], _ x: Double, _ tol: Double) -> Int {
    var best = -1
    var bestD = tol
    for i in 0..<centers.count {
        let d = abs(centers[i] - x)
        if d <= bestD {
            bestD = d
            best = i
        }
    }
    return best
}

private func inAnyZone(_ zones: [PdfTableZone], _ i: Int) -> Bool {
    for zone in zones where i >= zone.startLine && i <= zone.endLine {
        return true
    }
    return false
}

private func flushCurrent(_ current: inout ReflowedBlock?, into reflowed: inout [ReflowedBlock]) {
    if let block = current {
        reflowed.append(block)
        current = nil
    }
}

public func layoutPages(_ pages: [PdfPageText], linesOverride: [PdfLine]? = nil) -> PdfLayoutResult {
    let collected = collectLines(pages)
    let overridden = linesOverride != nil
    let lines = linesOverride ?? collected.lines
    let baseSize = overridden ? bodySizeOf(lines) : collected.baseSize
    let hist = histogramOf(lines)
    let zones = detectTables(lines)
    var reflowed: [ReflowedBlock] = []
    var headingCount = 0
    var tableCount = 0

    var bodyLeft = -1.0
    for line in lines {
        if headingLevelOf(line, baseSize, sizeShareOf(hist, line.size)) > 0 {
            continue
        }
        if bodyLeft < 0 || line.x < bodyLeft {
            bodyLeft = line.x
        }
    }
    if bodyLeft < 0 {
        bodyLeft = 0
    }

    var current: ReflowedBlock? = nil
    var zoneCursor = 0
    var i = 0

    while i < lines.count {
        while zoneCursor < zones.count && zones[zoneCursor].endLine < i {
            zoneCursor += 1
        }
        if zoneCursor < zones.count && zones[zoneCursor].startLine == i {
            let zone = zones[zoneCursor]
            flushCurrent(&current, into: &reflowed)
            reflowed.append(
                ReflowedBlock(kind: .table, text: "", page: lines[i].page, level: 0, rows: zone.rows)
            )
            tableCount += 1
            i = zone.endLine + 1
            zoneCursor += 1
            continue
        }

        let line = lines[i]
        let text = trimmed(line.text)
        if text.isEmpty {
            flushCurrent(&current, into: &reflowed)
            i += 1
            continue
        }

        let level = headingLevelOf(line, baseSize, sizeShareOf(hist, line.size))
        if line.runningHeadFirst == true && !isPageNumberLine(text) && !isListItemStart(text) {
            flushCurrent(&current, into: &reflowed)
            reflowed.append(ReflowedBlock(kind: .heading, text: text, page: line.page, level: 2))
            headingCount += 1
            i += 1
            continue
        }
        if level > 0 {
            flushCurrent(&current, into: &reflowed)
            reflowed.append(ReflowedBlock(kind: .heading, text: text, page: line.page, level: level))
            headingCount += 1
            i += 1
            continue
        }

        if isListItemStart(text) {
            flushCurrent(&current, into: &reflowed)
            var body = text
            var k = i + 1
            while k < lines.count {
                let next = lines[k]
                if trimmed(next.text).isEmpty || isListItemStart(next.text) ||
                    headingLevelOf(next, baseSize, sizeShareOf(hist, next.size)) > 0 ||
                    endsStrongly(body) || inAnyZone(zones, k) {
                    break
                }
                if abs(next.size - line.size) > 1 {
                    break
                }
                let gap = lineGap(line, next, true)
                if gap > max(line.size * 1.6, 4) {
                    break
                }
                body = joinLine(body, next.text)
                k += 1
            }
            reflowed.append(ReflowedBlock(kind: .listItem, text: normalizeSpaces(body), page: line.page, level: 0))
            i = k
            continue
        }

        if current == nil {
            current = ReflowedBlock(kind: .paragraph, text: text, page: line.page, level: 0)
            i += 1
            continue
        }

        let prev = lines[i - 1]
        var newParagraph = false

        if inAnyZone(zones, i - 1) {
            newParagraph = true
        } else if abs(prev.size - line.size) > 1 {
            newParagraph = true
        } else if endsStrongly(prev.text) {
            newParagraph = true
        } else if line.x - bodyLeft > line.size * 1.2 {
            newParagraph = true
        } else if prev.page == line.page {
            let gap = lineGap(prev, line, true)
            if gap > max(line.size * 1.6, 4) {
                newParagraph = true
            }
        }

        if newParagraph {
            flushCurrent(&current, into: &reflowed)
            current = ReflowedBlock(kind: .paragraph, text: text, page: line.page, level: 0)
        } else if var block = current {
            block.text = joinLine(block.text, text)
            current = block
        }
        i += 1
    }

    flushCurrent(&current, into: &reflowed)

    for idx in reflowed.indices {
        reflowed[idx].text = normalizeSpaces(reflowed[idx].text)
    }

    return PdfLayoutResult(
        reflowed: reflowed,
        baseSize: baseSize,
        droppedLines: collected.dropped,
        headingCount: headingCount,
        tableCount: tableCount,
        columnPages: overridden ? 0 : collected.columnPages,
        hasLayout: baseSize > 0
    )
}

public func lineGap(_ upper: PdfLine, _ lower: PdfLine, _ descending: Bool) -> Double {
    if upper.page != lower.page {
        return 0
    }
    let delta = descending ? upper.y - lower.y : lower.y - upper.y
    return delta > 0 ? delta : 0
}
