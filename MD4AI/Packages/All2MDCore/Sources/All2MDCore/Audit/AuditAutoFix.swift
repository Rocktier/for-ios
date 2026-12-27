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

/// 单规则精准修复：用于 Audit Diff 逐条隔离展示，以及 A1 标题归正 / A3 代码语言启发式微修
public func autoFixRule(_ ruleId: String, blocks: [DocBlock], markdown: String? = nil, options: WriteOptions? = nil) -> AuditFixResult {
    var actions: [AuditFixAction] = []
    var working = blocks

    switch ruleId {
    case "A1":
        working = fixA1HeadingHierarchy(working, actions: &actions)
    case "A2":
        for i in working.indices {
            working[i] = fixA2(working[i], index: i, actions: &actions)
        }
    case "A3":
        working = fixA3CodeLanguage(working, actions: &actions)
    case "A5":
        working = removeA5Noise(working, actions: &actions)
    case "A6":
        for i in working.indices {
            working[i] = fixA6(working[i], index: i, actions: &actions)
        }
    case "A7":
        working = removeA7Empty(working, actions: &actions)
        if let markdown, markdown.contains("\n\n\n") {
            actions.append(AuditFixAction(ruleId: "A7", blockIndex: -1, message: "Compressed repeated blank lines"))
        }
    default:
        break
    }

    let fixedDoc = working.filter { block in
        if block.kind == .quote {
            return !(block.children ?? []).isEmpty
        }
        return true
    }
    let output = writeMarkdown(fixedDoc, options: options)
    let report = auditDocument(fixedDoc, markdown: output)
    return AuditFixResult(blocks: fixedDoc, markdown: output, actions: actions, report: report)
}

/// 扩展版全量安全修复（在 A2/A5/A6/A7 基础上可选附带 A1 标题层级归正与 A3 启发式代码语言推断）
public func autoFixDocumentExtended(
    _ blocks: [DocBlock],
    markdown: String? = nil,
    includeHeadingNormalize: Bool = true,
    includeCodeLanguageInference: Bool = true,
    options: WriteOptions? = nil
) -> AuditFixResult {
    var actions: [AuditFixAction] = []
    var working = blocks

    if includeHeadingNormalize {
        working = fixA1HeadingHierarchy(working, actions: &actions)
    }
    for i in working.indices {
        working[i] = fixA2(working[i], index: i, actions: &actions)
        working[i] = fixA6(working[i], index: i, actions: &actions)
    }
    if includeCodeLanguageInference {
        working = fixA3CodeLanguage(working, actions: &actions)
    }
    working = removeA5Noise(working, actions: &actions)
    working = removeA7Empty(working, actions: &actions)

    if let markdown, markdown.contains("\n\n\n") {
        actions.append(AuditFixAction(ruleId: "A7", blockIndex: -1, message: "Compressed repeated blank lines"))
    }

    let fixedDoc = working.filter { block in
        if block.kind == .quote {
            return !(block.children ?? []).isEmpty
        }
        return true
    }
    let output = writeMarkdown(fixedDoc, options: options)
    let report = auditDocument(fixedDoc, markdown: output)
    return AuditFixResult(blocks: fixedDoc, markdown: output, actions: actions, report: report)
}

/// A1 标题层级安全归正：消除跳级（如 H1 → H4 压平为 H1 → H2）并保持相对层级关系
public func fixA1HeadingHierarchy(_ blocks: [DocBlock], actions: inout [AuditFixAction]) -> [DocBlock] {
    var out = blocks
    var prevLevel = 0
    var seenFirst = false
    for i in out.indices where out[i].kind == .heading {
        let level = max(1, min(6, out[i].level ?? 1))
        if !seenFirst {
            seenFirst = true
            if level > 1 {
                out[i].level = 1
                actions.append(AuditFixAction(ruleId: "A1", blockIndex: i, message: "Promoted opening heading h\(level) to h1"))
                prevLevel = 1
            } else {
                prevLevel = level
            }
            continue
        }
        if level > prevLevel + 1 {
            let target = min(6, prevLevel + 1)
            out[i].level = target
            actions.append(AuditFixAction(ruleId: "A1", blockIndex: i, message: "Normalized heading h\(level) to h\(target)"))
            prevLevel = target
        } else {
            prevLevel = level
        }
    }
    return out
}

/// A3 纯离线启发式代码语言推断（不确定时返回 nil，绝不乱猜）
public func inferCodeLanguage(_ code: String) -> String? {
    let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count >= 4 else { return nil }

    // JSON
    if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) {
        if let data = trimmed.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return "json"
        }
    }

    let lower = trimmed.lowercased()
    let lines = trimmed.components(separatedBy: .newlines)

    // Bash / Shell
    if trimmed.hasPrefix("#!/bin/") || trimmed.hasPrefix("#!/usr/bin/env bash") || trimmed.hasPrefix("#!/usr/bin/env sh") {
        return "bash"
    }
    if lines.contains(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("export ") || $0.trimmingCharacters(in: .whitespaces).hasPrefix("curl ") }) {
        return "bash"
    }

    // SQL
    if (lower.contains("select ") && lower.contains(" from ")) ||
        lower.hasPrefix("create table ") ||
        lower.hasPrefix("insert into ") ||
        lower.hasPrefix("alter table ") {
        return "sql"
    }

    // HTML / XML
    if trimmed.hasPrefix("<!doctype html") || trimmed.hasPrefix("<html") || trimmed.contains("</div>") {
        return "html"
    }
    if trimmed.hasPrefix("<?xml") {
        return "xml"
    }

    // Swift
    if trimmed.contains("import SwiftUI") || trimmed.contains("import Foundation") ||
        (trimmed.contains("func ") && trimmed.contains("->")) ||
        (trimmed.contains("struct ") && trimmed.contains(": View")) ||
        trimmed.contains("@MainActor") {
        return "swift"
    }

    // Python
    if (trimmed.contains("def ") && trimmed.contains("):")) ||
        trimmed.contains("if __name__ == ") ||
        (trimmed.contains("import ") && trimmed.contains("print(") && !trimmed.contains(";")) {
        return "python"
    }

    // TypeScript / JavaScript
    if trimmed.contains("interface ") && (trimmed.contains(": string") || trimmed.contains(": number")) {
        return "typescript"
    }
    if trimmed.contains("const ") || trimmed.contains("console.log(") || trimmed.contains("function ") || trimmed.contains("=> {") {
        return trimmed.contains(": string") || trimmed.contains(": number") ? "typescript" : "javascript"
    }

    // CSS
    if trimmed.contains("{") && trimmed.contains("}") &&
        (trimmed.contains("color:") || trimmed.contains("display:") || trimmed.contains("font-size:")) {
        return "css"
    }

    // YAML（至少 2 行 key: value，且无大括号/分号）
    let yamlLines = lines.filter { line in
        let t = line.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !t.hasPrefix("#"), !t.contains(";") else { return false }
        return t.contains(": ") || t.hasSuffix(":")
    }
    if yamlLines.count >= 2 && !trimmed.contains("{") && !trimmed.contains(";") {
        return "yaml"
    }

    return nil
}

/// A3 代码块语言安全补全（仅在高置信度推断出语言时写入）
public func fixA3CodeLanguage(_ blocks: [DocBlock], actions: inout [AuditFixAction]) -> [DocBlock] {
    var out = blocks
    for i in out.indices where out[i].kind == .code {
        let lang = (out[i].lang ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard lang.isEmpty, let inferred = inferCodeLanguage(out[i].code ?? "") else { continue }
        out[i].lang = inferred
        actions.append(AuditFixAction(ruleId: "A3", blockIndex: i, message: "Tagged code block as \(inferred)"))
    }
    return out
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
