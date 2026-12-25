import Foundation

public func parseMarkdown(_ text: String, sourceName: String) -> DocDocument {
    let lines = normalizeLines(text)
    let blocks = parseRange(lines)
    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: "md",
        structureInferred: false
    )
}

private func normalizeLines(_ text: String) -> [String] {
    splitLines(text)
}

private func mdString(_ units: [UInt16]) -> String {
    String(decoding: units, as: UTF16.self)
}

private func mdUnits(_ text: String) -> [UInt16] {
    Array(text.utf16)
}

private func mdIsWhitespace(_ unit: UInt16) -> Bool {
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

private func mdTrim(_ text: String) -> String {
    let units = mdUnits(text)
    var start = 0
    var end = units.count
    while start < end && mdIsWhitespace(units[start]) { start += 1 }
    while end > start && mdIsWhitespace(units[end - 1]) { end -= 1 }
    return mdString(Array(units[start..<end]))
}

private func mdSubstring(_ units: [UInt16], _ start: Int, _ end: Int) -> String {
    let s = max(0, min(start, units.count))
    let e = max(s, min(end, units.count))
    return mdString(Array(units[s..<e]))
}

private func mdSubstringFrom(_ units: [UInt16], _ start: Int) -> String {
    let s = max(0, min(start, units.count))
    return mdString(Array(units[s..<units.count]))
}

private func mdIndexOfUnit(_ units: [UInt16], _ target: UInt16, from: Int) -> Int {
    var j = max(0, from)
    while j < units.count {
        if units[j] == target {
            return j
        }
        j += 1
    }
    return -1
}

private func mdLastIndexOfUnit(_ units: [UInt16], _ target: UInt16) -> Int {
    var j = units.count - 1
    while j >= 0 {
        if units[j] == target {
            return j
        }
        j -= 1
    }
    return -1
}

private func mdIndexOfPair(_ units: [UInt16], _ a: UInt16, _ b: UInt16, from: Int) -> Int {
    var j = max(0, from)
    while j + 1 < units.count {
        if units[j] == a && units[j + 1] == b {
            return j
        }
        j += 1
    }
    return -1
}

// MARK: - Block parsing

private func parseRange(_ lines: [String]) -> [DocBlock] {
    var blocks: [DocBlock] = []
    var i = 0

    while i < lines.count {
        let raw = lines[i]
        let line = mdTrim(raw)

        if line.isEmpty {
            i += 1
            continue
        }

        let fence = fenceMarker(line)
        if !fence.isEmpty {
            let f = readFence(lines, start: i, fence: fence)
            blocks.append(makeCode(lang: f.lang, code: f.code))
            i = f.next
            continue
        }

        if isRule(line) {
            blocks.append(makeRule())
            i += 1
            continue
        }

        if let head = headingAt(line) {
            blocks.append(makeHeading(level: head.level, inlines: parseInlines(head.text)))
            i += 1
            continue
        }

        if mdUnits(line).first == 0x3E {
            let q = readQuote(lines, start: i)
            blocks.append(makeQuote(children: parseRange(q.inner)))
            i = q.next
            continue
        }

        if mdUnits(line).contains(0x7C) && i + 1 < lines.count && isTableSeparator(lines[i + 1]) {
            let t = readTable(lines, start: i)
            blocks.append(t.block)
            i = t.next
            continue
        }

        if let item = listItemAt(raw: raw) {
            let l = readList(lines, start: i, first: item)
            blocks.append(l.block)
            i = l.next
            continue
        }

        if let img = imageOnly(line) {
            blocks.append(makeImage(src: img.src, alt: img.alt))
            i += 1
            continue
        }

        let p = readParagraph(lines, start: i)
        blocks.append(makeParagraph(inlines: parseInlines(p.text)))
        i = p.next
    }

    return blocks
}

private struct FenceRead {
    var lang: String
    var code: String
    var next: Int
}

private func fenceMarker(_ line: String) -> String {
    let units = mdUnits(line)
    if units.count < 3 {
        return ""
    }
    let c = units[0]
    if c != 0x60 && c != 0x7E {
        return ""
    }
    var n = 0
    while n < units.count && units[n] == c {
        n += 1
    }
    return n >= 3 ? mdString(Array(repeating: c, count: n)) : ""
}

private func readFence(_ lines: [String], start: Int, fence: String) -> FenceRead {
    let opener = mdTrim(lines[start])
    let fenceUnits = mdUnits(fence)
    let lang = mdTrim(mdSubstringFrom(mdUnits(opener), fenceUnits.count))
    var body: [String] = []
    var i = start + 1

    while i < lines.count {
        let line = lines[i]
        let t = mdTrim(line)
        let tUnits = mdUnits(t)
        if tUnits.count >= fenceUnits.count && Array(tUnits[0..<fenceUnits.count]) == fenceUnits {
            i += 1
            break
        }
        body.append(line)
        i += 1
    }

    return FenceRead(lang: lang, code: body.joined(separator: "\n"), next: i)
}

private func isRule(_ line: String) -> Bool {
    let units = mdUnits(line)
    if units.count < 3 {
        return false
    }
    let c = units[0]
    if c != 0x2D && c != 0x2A && c != 0x5F {
        return false
    }
    var n = 0
    for unit in units {
        if unit == c {
            n += 1
        } else if unit != 0x20 && unit != 0x09 {
            return false
        }
    }
    return n >= 3
}

private struct HeadingHead {
    var level: Int
    var text: String
}

private func headingAt(_ line: String) -> HeadingHead? {
    let units = mdUnits(line)
    if units.first != 0x23 {
        return nil
    }
    var level = 0
    while level < units.count && units[level] == 0x23 {
        level += 1
    }
    if level > 6 {
        return nil
    }
    let rest = Array(units[level..<units.count])
    if let first = rest.first, first != 0x20 && first != 0x09 {
        if first != 0x23 {
            return nil
        }
    }
    var text = mdTrim(mdString(rest))
    var textUnits = mdUnits(text)
    while textUnits.last == 0x23 {
        text = mdTrim(mdString(Array(textUnits.dropLast())))
        textUnits = mdUnits(text)
    }
    return HeadingHead(level: level, text: text)
}

private struct QuoteRead {
    var inner: [String]
    var next: Int
}

private func readQuote(_ lines: [String], start: Int) -> QuoteRead {
    var inner: [String] = []
    var i = start
    while i < lines.count {
        let line = lines[i]
        let t = mdTrim(line)
        let tUnits = mdUnits(t)
        if tUnits.first == 0x3E {
            var bodyUnits = Array(tUnits.dropFirst())
            if bodyUnits.first == 0x20 {
                bodyUnits.removeFirst()
            }
            inner.append(mdString(bodyUnits))
            i += 1
            continue
        }
        if t.isEmpty {
            var j = i + 1
            while j < lines.count && mdTrim(lines[j]).isEmpty {
                j += 1
            }
            if j < lines.count && mdUnits(mdTrim(lines[j])).first == 0x3E {
                inner.append("")
                i += 1
                continue
            }
        }
        break
    }
    return QuoteRead(inner: inner, next: i)
}

private struct TableRead {
    var block: DocBlock
    var next: Int
}

private func isTableSeparator(_ line: String) -> Bool {
    let t = mdTrim(line)
    let tUnits = mdUnits(t)
    if !tUnits.contains(0x2D) {
        return false
    }
    let cells = splitRow(t)
    if cells.isEmpty {
        return false
    }
    for cell in cells {
        let cUnits = mdUnits(mdTrim(cell))
        if cUnits.count < 3 {
            return false
        }
        var body = cUnits
        if body.first == 0x3A {
            body.removeFirst()
        }
        if body.last == 0x3A {
            body.removeLast()
        }
        if body.count < 3 {
            return false
        }
        for unit in body {
            if unit != 0x2D {
                return false
            }
        }
    }
    return true
}

private func splitRow(_ line: String) -> [String] {
    let s = mdTrim(line)
    let units = mdUnits(s)
    var cells: [String] = []
    var cur: [UInt16] = []
    var i = 0
    if units.first == 0x7C {
        i = 1
    }
    let endsWithPipe = !units.isEmpty && units[units.count - 1] == 0x7C && units.count > 1

    while i < units.count {
        let ch = units[i]
        if ch == 0x5C && i + 1 < units.count {
            cur.append(units[i + 1])
            i += 2
            continue
        }
        if ch == 0x7C {
            cells.append(mdTrim(mdString(cur)))
            cur = []
            i += 1
            continue
        }
        cur.append(ch)
        i += 1
    }
    if !endsWithPipe {
        cells.append(mdTrim(mdString(cur)))
    }
    return cells
}

private func alignOf(_ cell: String) -> TableAlign {
    let units = mdUnits(mdTrim(cell))
    let left = units.first == 0x3A
    let right = !units.isEmpty && units[units.count - 1] == 0x3A
    if left && right {
        return .center
    }
    if left {
        return .left
    }
    if right {
        return .right
    }
    return .none
}

private func readTable(_ lines: [String], start: Int) -> TableRead {
    let header = splitRow(lines[start])
    var aligns: [TableAlign] = []
    let sepCells = splitRow(lines[start + 1])
    for i in 0..<header.count {
        aligns.append(i < sepCells.count ? alignOf(sepCells[i]) : .none)
    }

    var rows: [[String]] = []
    var i = start + 2
    while i < lines.count {
        let t = mdTrim(lines[i])
        if t.isEmpty || !mdUnits(t).contains(0x7C) {
            break
        }
        rows.append(splitRow(t))
        i += 1
    }

    return TableRead(block: makeTable(header: header, rows: rows, aligns: aligns), next: i)
}

private struct ListHead {
    var indent: Int
    var ordered: Bool
    var content: String
    var task: TaskState
}

private struct ListRead {
    var block: DocBlock
    var next: Int
}

private func listItemAt(raw: String) -> ListHead? {
    let units = mdUnits(raw)
    var indent = 0
    var i = 0
    while i < units.count && (units[i] == 0x20 || units[i] == 0x09) {
        indent += units[i] == 0x09 ? 4 : 1
        i += 1
    }
    if i >= units.count {
        return nil
    }

    let ch = units[i]
    if ch == 0x2D || ch == 0x2A || ch == 0x2B {
        let after: UInt16 = i + 1 < units.count ? units[i + 1] : 0x20
        if after != 0x20 && after != 0x09 && i + 1 < units.count {
            return nil
        }
        var body = mdTrim(mdSubstringFrom(units, i + 1))
        let task = taskOf(body)
        if task != .notTask {
            body = mdTrim(mdSubstringFrom(mdUnits(body), 3))
        }
        return ListHead(indent: indent, ordered: false, content: body, task: task)
    }

    var d = i
    while d < units.count && units[d] >= 0x30 && units[d] <= 0x39 {
        d += 1
    }
    if d == i || d >= units.count {
        return nil
    }
    let sep = units[d]
    if sep != 0x2E && sep != 0x29 {
        return nil
    }
    let afterSep: UInt16 = d + 1 < units.count ? units[d + 1] : 0x20
    if afterSep != 0x20 && afterSep != 0x09 && d + 1 < units.count {
        return nil
    }
    let body = mdTrim(mdSubstringFrom(units, d + 1))
    return ListHead(indent: indent, ordered: true, content: body, task: .notTask)
}

private func taskOf(_ body: String) -> TaskState {
    let units = mdUnits(body)
    if units.count < 3 {
        return .notTask
    }
    if units[0] != 0x5B || units[2] != 0x5D {
        return .notTask
    }
    let mark = units[1]
    if mark == 0x20 {
        return .unchecked
    }
    if mark == 0x78 || mark == 0x58 {
        return .checked
    }
    return .notTask
}

private final class ListItemBuilder {
    var inlines: [DocInline]
    var children: [ListItemBuilder] = []
    let task: TaskState

    init(inlines: [DocInline], task: TaskState) {
        self.inlines = inlines
        self.task = task
    }

    func build() -> DocListItem {
        DocListItem(inlines: inlines, children: children.map { $0.build() }, task: task)
    }
}

private struct IndentItem {
    var indent: Int
    var item: ListItemBuilder
}

private func readList(_ lines: [String], start: Int, first: ListHead) -> ListRead {
    let ordered = first.ordered
    var root: [ListItemBuilder] = []
    var stack: [IndentItem] = []
    var i = start

    while i < lines.count {
        let raw = lines[i]
        if let head = listItemAt(raw: raw) {
            if head.ordered != ordered {
                break
            }
            let item = ListItemBuilder(inlines: parseInlines(head.content), task: head.task)
            while let top = stack.last, top.indent >= head.indent {
                stack.removeLast()
            }
            if let parent = stack.last {
                parent.item.children.append(item)
            } else {
                root.append(item)
            }
            stack.append(IndentItem(indent: head.indent, item: item))
            i += 1
            continue
        }

        let t = mdTrim(raw)
        if t.isEmpty {
            var j = i + 1
            while j < lines.count && mdTrim(lines[j]).isEmpty {
                j += 1
            }
            let peek: ListHead? = j < lines.count ? listItemAt(raw: lines[j]) : nil
            if let peek, peek.ordered == ordered {
                i = j
                continue
            }
            break
        }

        let pad = leadingSpaces(raw)
        if pad > 0, let owner = stack.last {
            owner.item.inlines.append(contentsOf: parseInlines(t))
            i += 1
            continue
        }
        break
    }

    return ListRead(block: makeList(ordered: ordered, items: root.map { $0.build() }), next: i)
}

private func leadingSpaces(_ raw: String) -> Int {
    let units = mdUnits(raw)
    var n = 0
    while n < units.count && (units[n] == 0x20 || units[n] == 0x09) {
        n += 1
    }
    return n
}

private struct ImageRef {
    var alt: String
    var src: String
}

private func imageOnly(_ line: String) -> ImageRef? {
    let units = mdUnits(line)
    if units.count < 5 || units[0] != 0x21 || units[1] != 0x5B {
        return nil
    }
    let closeBracket = mdIndexOfUnit(units, 0x5D, from: 2)
    if closeBracket < 0 || closeBracket + 1 >= units.count {
        return nil
    }
    if units[closeBracket + 1] != 0x28 {
        return nil
    }
    let closeParen = mdLastIndexOfUnit(units, 0x29)
    if closeParen <= closeBracket + 1 {
        return nil
    }
    if closeParen != units.count - 1 {
        return nil
    }
    return ImageRef(
        alt: unescapePlain(mdSubstring(units, 2, closeBracket)),
        src: mdTrim(mdSubstring(units, closeBracket + 2, closeParen))
    )
}

private struct ParagraphRead {
    var text: String
    var next: Int
}

private func readParagraph(_ lines: [String], start: Int) -> ParagraphRead {
    var out = mdTrim(lines[start])
    var i = start + 1
    while i < lines.count {
        let t = mdTrim(lines[i])
        if t.isEmpty {
            break
        }
        if startsBlock(lines, i) {
            break
        }
        out = joinSoft(out, t)
        i += 1
    }
    return ParagraphRead(text: out, next: i)
}

private func startsBlock(_ lines: [String], _ i: Int) -> Bool {
    let t = mdTrim(lines[i])
    if !fenceMarker(t).isEmpty || isRule(t) {
        return true
    }
    if headingAt(t) != nil {
        return true
    }
    if mdUnits(t).first == 0x3E {
        return true
    }
    if listItemAt(raw: lines[i]) != nil {
        return true
    }
    if mdUnits(t).contains(0x7C) && i + 1 < lines.count && isTableSeparator(lines[i + 1]) {
        return true
    }
    if imageOnly(t) != nil {
        return true
    }
    return false
}

private func joinSoft(_ left: String, _ right: String) -> String {
    if left.isEmpty {
        return right
    }
    let leftUnits = mdUnits(left)
    let last = leftUnits[leftUnits.count - 1]
    if last == 0x2D {
        return mdString(Array(leftUnits.dropLast())) + right
    }
    let first = mdUnits(right).first
    if isWide(first) || isWide(last) {
        return left + right
    }
    return left + " " + right
}

private func isWide(_ unit: UInt16?) -> Bool {
    guard let unit else {
        return false
    }
    return (unit >= 0x4E00 && unit <= 0x9FFF) ||
        (unit >= 0x3000 && unit <= 0x303F) ||
        (unit >= 0xFF00 && unit <= 0xFFEF) ||
        (unit >= 0x3400 && unit <= 0x4DBF)
}

// MARK: - Inline parsing

public func parseInlines(_ text: String) -> [DocInline] {
    let units = mdUnits(text)
    let n = units.count
    var out: [DocInline] = []
    var buf: [UInt16] = []
    var i = 0

    while i < n {
        let ch = units[i]

        if ch == 0x5C && i + 1 < n {
            buf.append(units[i + 1])
            i += 2
            continue
        }

        if ch == 0x60 {
            let end = mdIndexOfUnit(units, 0x60, from: i + 1)
            if end > i + 1 {
                if !buf.isEmpty {
                    out.append(textInline(mdString(buf)))
                    buf = []
                }
                out.append(DocInline(kind: .code, text: mdSubstring(units, i + 1, end)))
                i = end + 1
                continue
            }
        }

        if ch == 0x2A && i + 1 < n && units[i + 1] == 0x2A {
            let end = mdIndexOfPair(units, 0x2A, 0x2A, from: i + 2)
            if end > i + 2 {
                if !buf.isEmpty {
                    out.append(textInline(mdString(buf)))
                    buf = []
                }
                out.append(DocInline(kind: .bold, text: unescapePlain(mdSubstring(units, i + 2, end))))
                i = end + 2
                continue
            }
        }

        if ch == 0x2A || ch == 0x5F {
            let end = mdIndexOfUnit(units, ch, from: i + 1)
            if end > i + 1 {
                if !buf.isEmpty {
                    out.append(textInline(mdString(buf)))
                    buf = []
                }
                out.append(DocInline(kind: .italic, text: unescapePlain(mdSubstring(units, i + 1, end))))
                i = end + 1
                continue
            }
        }

        if ch == 0x5B {
            let closeBracket = mdIndexOfUnit(units, 0x5D, from: i + 1)
            if closeBracket > i && closeBracket + 1 < n && units[closeBracket + 1] == 0x28 {
                let closeParen = mdIndexOfUnit(units, 0x29, from: closeBracket + 2)
                if closeParen > closeBracket + 1 {
                    if !buf.isEmpty {
                        out.append(textInline(mdString(buf)))
                        buf = []
                    }
                    out.append(DocInline(
                        kind: .link,
                        text: unescapePlain(mdSubstring(units, i + 1, closeBracket)),
                        href: mdTrim(mdSubstring(units, closeBracket + 2, closeParen))
                    ))
                    i = closeParen + 1
                    continue
                }
            }
        }

        buf.append(ch)
        i += 1
    }

    if !buf.isEmpty {
        out.append(textInline(mdString(buf)))
    }
    return out
}

public func unescapePlain(_ text: String) -> String {
    let units = mdUnits(text)
    if !units.contains(0x5C) {
        return text
    }
    var out: [UInt16] = []
    var i = 0
    while i < units.count {
        let ch = units[i]
        if ch == 0x5C && i + 1 < units.count {
            out.append(units[i + 1])
            i += 2
            continue
        }
        out.append(ch)
        i += 1
    }
    return mdString(out)
}

// MARK: - Line locators

public func blockStartLines(_ blocks: [DocBlock], _ blockTexts: [String]) -> [Int] {
    var starts: [Int] = []
    var line = 1
    for i in 0..<blocks.count {
        let piece = i < blockTexts.count ? blockTexts[i] : ""
        if piece.isEmpty {
            starts.append(-1)
            continue
        }
        starts.append(line)
        line += markdownCountLines(piece) + 1
    }
    return starts
}

private func markdownCountLines(_ text: String) -> Int {
    var n = 0
    for unit in text.utf16 where unit == 0x0A {
        n += 1
    }
    return n + 1
}

public func isImageBlock(_ block: DocBlock) -> Bool {
    block.kind == .image
}
