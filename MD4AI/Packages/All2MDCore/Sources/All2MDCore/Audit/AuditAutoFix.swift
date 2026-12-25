import Foundation

public struct AuditFixAction: Codable, Equatable, Sendable {
    public var ruleId: String
    public var blockIndex: Int
    public var message: String

    public init(ruleId: String, blockIndex: Int, message: String) {
        self.ruleId = ruleId
        self.blockIndex = blockIndex
        self.message = message
    }
}

public struct AuditFixResult: Equatable, Sendable {
    public var blocks: [DocBlock]
    public var markdown: String
    public var actions: [AuditFixAction]
    public var report: AuditReport

    public init(blocks: [DocBlock], markdown: String, actions: [AuditFixAction], report: AuditReport) {
        self.blocks = blocks
        self.markdown = markdown
        self.actions = actions
        self.report = report
    }
}

public func isInvisibleOrControl(_ scalar: UnicodeScalar) -> Bool {
    let code = scalar.value
    return code == 0x200B || code == 0x200C || code == 0x200D || code == 0xFEFF ||
        code == 0x00AD || (code < 0x20 && code != 0x09 && code != 0x0A && code != 0x0D)
}

private func stripInvisible(_ text: String) -> String {
    guard text.unicodeScalars.contains(where: isInvisibleOrControl) else { return text }
    var view = String.UnicodeScalarView()
    for scalar in text.unicodeScalars where !isInvisibleOrControl(scalar) {
        view.append(scalar)
    }
    return String(view)
}

public func autoFixDocument(_ blocks: [DocBlock], markdown: String? = nil, options: WriteOptions? = nil) -> AuditFixResult {
    var actions: [AuditFixAction] = []
    var working = blocks

    for i in working.indices {
        working[i] = fixA2(working[i], index: i, actions: &actions)
        working[i] = fixA6(working[i], index: i, actions: &actions)
    }

    working = removeA5Noise(working, actions: &actions)
    working = removeA7Empty(working, actions: &actions)

    if let markdown {
        let textLevelEmpty = markdown.contains("\n\n\n")
        if textLevelEmpty {
            actions.append(AuditFixAction(ruleId: "A7", blockIndex: -1, message: "已压缩连续空行"))
        }
    }

    var fixedDoc = working
    fixedDoc = fixedDoc.filter { block in
        if block.kind == .quote {
            let children = block.children ?? []
            return !children.isEmpty
        }
        return true
    }

    let output = writeMarkdown(fixedDoc, options: options)
    let report = auditDocument(fixedDoc, markdown: output)
    return AuditFixResult(blocks: fixedDoc, markdown: output, actions: actions, report: report)
}

private func fixA2(_ block: DocBlock, index: Int, actions: inout [AuditFixAction]) -> DocBlock {
    guard block.kind == .table else { return block }
    var b = block
    let header = b.header ?? []
    let rows = b.rows ?? []
    var cols = header.count
    for row in rows where row.count > cols { cols = row.count }
    guard cols > 0 else { return b }

    var changed = false
    if !header.isEmpty && header.count < cols {
        b.header = header + Array(repeating: "", count: cols - header.count)
        changed = true
    }
    if rows.contains(where: { $0.count != cols }) {
        b.rows = rows.map { row in
            if row.count >= cols { return Array(row.prefix(cols)) }
            return row + Array(repeating: "", count: cols - row.count)
        }
        changed = true
    }
    if changed {
        actions.append(AuditFixAction(ruleId: "A2", blockIndex: index, message: "已把表格各行补齐到 \(cols) 列"))
    }
    return b
}

private func fixA6(_ block: DocBlock, index: Int, actions: inout [AuditFixAction]) -> DocBlock {
    var b = block
    var changed = false

    func cleanInlines(_ inlines: [DocInline]) -> [DocInline] {
        inlines.map { inline in
            let text = stripInvisible(inline.text)
            if text != inline.text { changed = true }
            var copy = inline
            copy.text = text
            if let href = copy.href {
                let cleaned = stripInvisible(href)
                if cleaned != href { changed = true; copy.href = cleaned }
            }
            return copy
        }
    }

    func cleanItems(_ items: [DocListItem]) -> [DocListItem] {
        items.map { item in
            var copy = item
            copy.inlines = cleanInlines(item.inlines)
            copy.children = cleanItems(item.children)
            return copy
        }
    }

    switch b.kind {
    case .heading, .paragraph:
        b.inlines = cleanInlines(b.inlines ?? [])
    case .code:
        let code = stripInvisible(b.code ?? "")
        if code != (b.code ?? "") { changed = true; b.code = code }
        if let lang = b.lang {
            let cleaned = stripInvisible(lang)
            if cleaned != lang { changed = true; b.lang = cleaned }
        }
    case .image:
        let alt = stripInvisible(b.alt ?? "")
        if alt != (b.alt ?? "") { changed = true; b.alt = alt }
        if let src = b.src {
            let cleaned = stripInvisible(src)
            if cleaned != src { changed = true; b.src = cleaned }
        }
    case .table:
        if let header = b.header {
            let cleaned = header.map(stripInvisible)
            if cleaned != header { changed = true; b.header = cleaned }
        }
        if let rows = b.rows {
            let cleaned = rows.map { $0.map(stripInvisible) }
            if cleaned != rows { changed = true; b.rows = cleaned }
        }
    case .list:
        b.items = cleanItems(b.items ?? [])
    case .quote:
        b.children = (b.children ?? []).map { child in
            fixA6(child, index: index, actions: &actions)
        }
    case .rule:
        break
    }

    if changed {
        actions.append(AuditFixAction(ruleId: "A6", blockIndex: index, message: "已清除不可见控制字符"))
    }
    return b
}

private func removeA5Noise(_ blocks: [DocBlock], actions: inout [AuditFixAction]) -> [DocBlock] {
    var counts: [String: Int] = [:]
    for block in blocks where block.kind == .paragraph || block.kind == .heading {
        let raw = blockText(block).trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.count > 0 && raw.count <= 40 && !matchesPageNumber(raw) {
            counts[raw, default: 0] += 1
        }
    }

    var out: [DocBlock] = []
    for (i, block) in blocks.enumerated() {
        if block.kind == .list {
            let items = block.items ?? []
            if items.count == 1 {
                let text = inlineToText(items[0].inlines).trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty && text.count <= 24 && matchesPageNumber(text) {
                    actions.append(AuditFixAction(ruleId: "A5", blockIndex: i, message: "已删除疑似页码的列表项"))
                    continue
                }
            }
            out.append(block)
            continue
        }
        if block.kind == .paragraph || block.kind == .heading {
            let raw = blockText(block).trimmingCharacters(in: .whitespacesAndNewlines)
            if !raw.isEmpty && raw.count <= 24 && matchesPageNumber(raw) {
                actions.append(AuditFixAction(ruleId: "A5", blockIndex: i, message: "已删除疑似页码"))
                continue
            }
            if raw.count > 0 && raw.count <= 40 && counts[raw, default: 0] >= 3 {
                actions.append(AuditFixAction(ruleId: "A5", blockIndex: i, message: "已删除重复出现的页眉/页脚短句"))
                continue
            }
        }
        out.append(block)
    }
    return out
}

private func removeA7Empty(_ blocks: [DocBlock], actions: inout [AuditFixAction]) -> [DocBlock] {
    var out: [DocBlock] = []
    for (i, block) in blocks.enumerated() {
        if block.kind == .heading || block.kind == .paragraph {
            let text = blockText(block).trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                actions.append(AuditFixAction(
                    ruleId: "A7", blockIndex: i,
                    message: block.kind == .heading ? "已删除空标题" : "已删除空段落"
                ))
                continue
            }
            out.append(block)
            continue
        }
        if block.kind == .quote {
            var q = block
            let children = q.children ?? []
            let fixedChildren = removeA7Empty(children, actions: &actions)
            if fixedChildren.count != children.count {
                q.children = fixedChildren
            }
            if fixedChildren.isEmpty {
                actions.append(AuditFixAction(ruleId: "A7", blockIndex: i, message: "已删除空引用块"))
                continue
            }
            out.append(q)
            continue
        }
        out.append(block)
    }
    return out
}
