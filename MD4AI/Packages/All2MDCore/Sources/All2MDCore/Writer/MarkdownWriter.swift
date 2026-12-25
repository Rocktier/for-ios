import Foundation

public struct WriteOptions: Equatable, Sendable {
    public var alignTableColumns: Bool
    public var trailingNewline: Bool
    public var bullet: String

    public init(alignTableColumns: Bool = false, trailingNewline: Bool = true, bullet: String = "-") {
        self.alignTableColumns = alignTableColumns
        self.trailingNewline = trailingNewline
        self.bullet = bullet
    }
}

public struct WriteWarning: Equatable, Sendable {
    public var blockIndex: Int
    public var message: String

    public init(blockIndex: Int, message: String) {
        self.blockIndex = blockIndex
        self.message = message
    }
}

public struct WriteResult: Equatable, Sendable {
    public var markdown: String
    public var warnings: [WriteWarning]

    public init(markdown: String, warnings: [WriteWarning]) {
        self.markdown = markdown
        self.warnings = warnings
    }
}

public func defaultWriteOptions() -> WriteOptions {
    WriteOptions(alignTableColumns: false, trailingNewline: true, bullet: "-")
}

private func isWordChar(_ ch: Character) -> Bool {
    guard let scalar = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else { return false }
    let v = scalar.value
    return (v >= 48 && v <= 57) || (v >= 65 && v <= 90) || (v >= 97 && v <= 122) || (v >= 0x4E00 && v <= 0x9FFF)
}

private func writerIsCjkChar(_ ch: Character) -> Bool {
    guard let scalar = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else { return false }
    let v = scalar.value
    return (v >= 0x4E00 && v <= 0x9FFF) || (v >= 0x3400 && v <= 0x4DBF) ||
        (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x3040 && v <= 0x30FF) ||
        (v >= 0xAC00 && v <= 0xD7AF) || (v >= 0x3000 && v <= 0x303F)
}

public func escapeInlineText(_ text: String, atLineStart: Bool) -> String {
    let chars = Array(text)
    var out = ""
    var i = 0
    while i < chars.count {
        let ch = chars[i]
        let prev: Character? = i > 0 ? chars[i - 1] : nil

        if ch == "\\" || ch == "`" || ch == "*" {
            out.append("\\")
            out.append(ch)
            i += 1
            continue
        }
        if ch == "[" {
            out.append("\\[")
            i += 1
            continue
        }
        if ch == "_" {
            let prevIsWord = prev.map(isWordChar) ?? false
            let nextIsWord = i + 1 < chars.count && isWordChar(chars[i + 1])
            if prevIsWord && nextIsWord {
                out.append(ch)
            } else {
                out.append("\\_")
            }
            i += 1
            continue
        }
        if ch == "<" {
            let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
            let nextIsTagish: Bool = {
                guard let next else { return false }
                if next == "/" { return true }
                guard let s = next.unicodeScalars.first, next.unicodeScalars.count == 1 else { return false }
                return (s.value >= 65 && s.value <= 90) || (s.value >= 97 && s.value <= 122)
            }()
            out.append(nextIsTagish ? "\\<" : "<")
            i += 1
            continue
        }
        if atLineStart && i == 0 {
            if ch == "#" || ch == ">" || ch == "-" || ch == "+" || ch == "=" {
                out.append("\\")
                out.append(ch)
                i += 1
                continue
            }
            var digitCount = 0
            while digitCount < chars.count, digitCount < 9,
                  let s = chars[digitCount].unicodeScalars.first,
                  chars[digitCount].unicodeScalars.count == 1,
                  s.value >= 48 && s.value <= 57 {
                digitCount += 1
            }
            if digitCount > 0, digitCount < chars.count,
               chars[digitCount] == "." || chars[digitCount] == ")" {
                let after: Character? = digitCount + 1 < chars.count ? chars[digitCount + 1] : nil
                let followedBySpaceOrEnd = after == nil || after!.isWhitespace
                if followedBySpaceOrEnd {
                    for d in 0..<digitCount { out.append(chars[d]) }
                    out.append("\\")
                    out.append(chars[digitCount])
                    i += digitCount + 1
                    continue
                }
            }
        }
        out.append(ch)
        i += 1
    }
    return out
}

public func joinSoftLine(_ left: String, _ right: String) -> String {
    if left.isEmpty { return right }
    if right.isEmpty { return left }
    let last = left.last!
    let first = right.first!
    if isWordChar(last) && isWordChar(first) && writerIsCjkChar(last) && writerIsCjkChar(first) {
        return left + right
    }
    return left + " " + right
}

public func writeInlines(_ inlines: [DocInline], atLineStart: Bool) -> String {
    var out = ""
    for (i, inline) in inlines.enumerated() {
        out += writeInline(inline, atLineStart: atLineStart && i == 0)
    }
    return out
}

private func writeInline(_ inline: DocInline, atLineStart: Bool) -> String {
    switch inline.kind {
    case .code:
        let fence = backtickFenceFor(inline.text, minLen: 1)
        let pad = inline.text.hasPrefix("`") || inline.text.hasSuffix("`") ? " " : ""
        return fence + pad + inline.text + pad + fence
    case .bold:
        let body = escapeInlineText(inline.text, atLineStart: atLineStart)
        return body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? body : "**" + body + "**"
    case .italic:
        let body = escapeInlineText(inline.text, atLineStart: atLineStart)
        return body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? body : "*" + body + "*"
    case .link:
        let label = escapeInlineText(inline.text, atLineStart: atLineStart)
        let href = encodeHref(inline.href ?? "")
        if href.isEmpty { return label }
        return "[" + label + "](" + href + ")"
    case .text:
        return escapeInlineText(inline.text, atLineStart: atLineStart)
    }
}

public func encodeHref(_ href: String) -> String {
    var out = href.trimmingCharacters(in: .whitespacesAndNewlines)
    out = out.replacingOccurrences(of: " ", with: "%20")
    out = out.replacingOccurrences(of: "(", with: "%28")
    out = out.replacingOccurrences(of: ")", with: "%29")
    out = out.replacingOccurrences(of: "<", with: "%3C")
    out = out.replacingOccurrences(of: ">", with: "%3E")
    return out
}

public func backtickFenceFor(_ content: String, minLen: Int) -> String {
    var maxRun = 0
    var cur = 0
    for ch in content {
        if ch == "`" {
            cur += 1
            if cur > maxRun { maxRun = cur }
        } else {
            cur = 0
        }
    }
    var len = maxRun + 1
    if len < minLen { len = minLen }
    return String(repeating: "`", count: len)
}

public func writeDocument(_ blocks: [DocBlock], options: WriteOptions? = nil) -> WriteResult {
    let opts = options ?? defaultWriteOptions()
    var warnings: [WriteWarning] = []
    var parts: [String] = []
    for (i, block) in blocks.enumerated() {
        let piece = writeBlock(block, options: opts, index: i, warnings: &warnings)
        if !piece.isEmpty { parts.append(piece) }
    }
    var markdown = parts.joined(separator: "\n\n")
    markdown = collapseBlankLines(markdown)
    markdown = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
    if opts.trailingNewline && !markdown.isEmpty {
        markdown += "\n"
    }
    return WriteResult(markdown: markdown, warnings: warnings)
}

public func writeMarkdown(_ blocks: [DocBlock], options: WriteOptions? = nil) -> String {
    writeDocument(blocks, options: options).markdown
}

public func writeBlockPieces(_ blocks: [DocBlock], options: WriteOptions? = nil) -> [String] {
    let opts = options ?? defaultWriteOptions()
    var warnings: [WriteWarning] = []
    var out: [String] = []
    for (i, block) in blocks.enumerated() {
        out.append(writeBlock(block, options: opts, index: i, warnings: &warnings))
    }
    return out
}

public func collapseBlankLines(_ text: String) -> String {
    var out = text
    var guardCount = 0
    while out.contains("\n\n\n") && guardCount < 1000 {
        out = out.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        guardCount += 1
    }
    return out
}

private func clampLevel(_ level: Int) -> Int {
    var n = level
    if n < 1 { n = 1 }
    if n > 6 { n = 6 }
    return n
}

private func normalizeParagraphBody(_ body: String) -> String {
    if !body.contains("\n") {
        return body.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let lines = body.components(separatedBy: "\n")
    var out = ""
    for line in lines {
        var trimmed = line
        while let last = trimmed.last, last.isWhitespace {
            trimmed.removeLast()
        }
        out = joinSoftLine(out, trimmed)
    }
    return out.trimmingCharacters(in: .whitespacesAndNewlines)
}

private func writeBlock(_ block: DocBlock, options: WriteOptions, index: Int, warnings: inout [WriteWarning]) -> String {
    switch block.kind {
    case .heading:
        let body = writeInlines(block.inlines ?? [], atLineStart: true)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if body.isEmpty { return "" }
        let level = clampLevel(block.level ?? 1)
        return String(repeating: "#", count: level) + " " + body
    case .paragraph:
        let body = writeInlines(block.inlines ?? [], atLineStart: true)
        let merged = normalizeParagraphBody(body)
        return merged.isEmpty ? "" : merged
    case .list:
        return writeList(block.items ?? [], ordered: block.ordered == true, options: options, depth: 0)
    case .table:
        return writeTable(block, options: options, index: index, warnings: &warnings)
    case .code:
        return writeCode(block)
    case .quote:
        let children = block.children ?? []
        var inner: [String] = []
        for child in children {
            let piece = writeBlock(child, options: options, index: index, warnings: &warnings)
            if !piece.isEmpty { inner.append(piece) }
        }
        let body = inner.joined(separator: "\n\n")
        if body.isEmpty { return "" }
        return prefixQuote(body)
    case .image:
        let src = encodeHref(block.src ?? "")
        if src.isEmpty { return "" }
        let alt = escapeInlineText(block.alt ?? "", atLineStart: false)
        return "![" + alt + "](" + src + ")"
    case .rule:
        return "---"
    }
}

private func writeList(_ items: [DocListItem], ordered: Bool, options: WriteOptions, depth: Int) -> String {
    var lines: [String] = []
    let indent = String(repeating: "  ", count: depth)
    var autoNo = 1
    for item in items {
        let body = writeInlines(item.inlines, atLineStart: false).trimmingCharacters(in: .whitespacesAndNewlines)
        var marker = options.bullet + " "
        if ordered {
            marker = "\(autoNo). "
            autoNo += 1
        }
        if item.task == .checked {
            marker += "[x] "
        } else if item.task == .unchecked {
            marker += "[ ] "
        }
        if body.isEmpty {
            var line = indent + marker
            while let last = line.last, last.isWhitespace { line.removeLast() }
            lines.append(line)
        } else {
            lines.append(indent + marker + body)
        }
        if !item.children.isEmpty {
            lines.append(writeList(item.children, ordered: ordered, options: options, depth: depth + 1))
        }
    }
    return lines.joined(separator: "\n")
}

private func writeTable(_ block: DocBlock, options: WriteOptions, index: Int, warnings: inout [WriteWarning]) -> String {
    let header = block.header ?? []
    let rows = block.rows ?? []
    let aligns = block.aligns ?? []

    var cols = header.count
    for row in rows where row.count > cols { cols = row.count }
    if cols == 0 { return "" }
    if header.isEmpty {
        warnings.append(WriteWarning(blockIndex: index, message: "表格没有表头，已补一行空表头"))
    }

    let headerCells = padCells(header, cols: cols)
    var bodyRows: [[String]] = []
    for (i, row) in rows.enumerated() {
        if row.count != cols {
            warnings.append(WriteWarning(blockIndex: index, message: "第 \(i + 1) 行有 \(row.count) 列，表头 \(cols) 列，已补齐"))
        }
        bodyRows.append(padCells(row, cols: cols))
    }

    let escapedHeader = headerCells.map(escapeCell)
    let escapedBody = bodyRows.map { $0.map(escapeCell) }
    let widths = options.alignTableColumns ? measureCells(escapedHeader, escapedBody, cols: cols) : []

    var out: [String] = []
    out.append(renderRow(escapedHeader, widths: widths))
    out.append(renderAlignRow(cols: cols, aligns: aligns, widths: widths))
    for row in escapedBody {
        out.append(renderRow(row, widths: widths))
    }
    return out.joined(separator: "\n")
}

private func padCells(_ cells: [String], cols: Int) -> [String] {
    var out: [String] = []
    for i in 0..<cols {
        out.append(i < cells.count ? cells[i] : "")
    }
    return out
}

public func escapeCell(_ cell: String) -> String {
    var out = cell.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    out = out.trimmingCharacters(in: .whitespacesAndNewlines)
    out = out.replacingOccurrences(of: "|", with: "\\|")
    return out
}

private func measureCells(_ header: [String], _ rows: [[String]], cols: Int) -> [Int] {
    var widths = header.map { max($0.count, 3) }
    for row in rows {
        for c in 0..<min(cols, row.count) where row[c].count > widths[c] {
            widths[c] = row[c].count
        }
    }
    return widths
}

private func renderRow(_ cells: [String], widths: [Int]) -> String {
    var parts: [String] = []
    for (c, cell) in cells.enumerated() {
        var cell = cell
        if widths.count > c {
            while cell.count < widths[c] { cell += " " }
        }
        parts.append(" " + cell + " ")
    }
    return "|" + parts.joined(separator: "|") + "|"
}

private func renderAlignRow(cols: Int, aligns: [TableAlign], widths: [Int]) -> String {
    var parts: [String] = []
    for c in 0..<cols {
        let align: TableAlign = c < aligns.count ? aligns[c] : .none
        var width = widths.count > c ? widths[c] : 3
        if width < 3 { width = 3 }
        let dashes = String(repeating: "-", count: width)
        switch align {
        case .left:
            parts.append(" :" + String(dashes.dropFirst()) + " ")
        case .right:
            parts.append(" " + String(dashes.dropLast()) + ": ")
        case .center:
            parts.append(" :" + String(dashes.dropFirst().dropLast()) + ": ")
        case .none:
            parts.append(" " + dashes + " ")
        }
    }
    return "|" + parts.joined(separator: "|") + "|"
}

private func writeCode(_ block: DocBlock) -> String {
    let code = block.code ?? ""
    if code.isEmpty { return "" }
    let fence = backtickFenceFor(code, minLen: 3)
    let lang = (block.lang ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    var body = code
    if body.hasSuffix("\n") { body.removeLast() }
    return fence + lang + "\n" + body + "\n" + fence
}

private func prefixQuote(_ body: String) -> String {
    let lines = body.components(separatedBy: "\n")
    return lines.map { $0.isEmpty ? ">" : "> " + $0 }.joined(separator: "\n")
}
