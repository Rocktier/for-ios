import Foundation

/// 按文档大纲切片与 Token 瘦身器（纯 Core 引擎，严格按 AST 块切分不破坏表格/代码围栏）
public struct DocumentSectionSlice: Identifiable, Equatable, Sendable {
    public let id: String
    public let headingTitle: String
    public let level: Int               // 0 = 前言/无标题前置块, 1...6 = H1...H6
    public let blockRange: Range<Int>
    public let estimatedTokens: Int
    public let tableCount: Int

    public init(
        id: String,
        headingTitle: String,
        level: Int,
        blockRange: Range<Int>,
        estimatedTokens: Int,
        tableCount: Int
    ) {
        self.id = id
        self.headingTitle = headingTitle
        self.level = level
        self.blockRange = blockRange
        self.estimatedTokens = estimatedTokens
        self.tableCount = tableCount
    }
}

public struct DistillationOptions: Codable, Equatable, Sendable {
    public var tablesOnly: Bool
    public var stripLinksAndFootnotes: Bool
    public var compactWhitespace: Bool

    public init(
        tablesOnly: Bool = false,
        stripLinksAndFootnotes: Bool = false,
        compactWhitespace: Bool = false
    ) {
        self.tablesOnly = tablesOnly
        self.stripLinksAndFootnotes = stripLinksAndFootnotes
        self.compactWhitespace = compactWhitespace
    }

    public var isActive: Bool {
        tablesOnly || stripLinksAndFootnotes || compactWhitespace
    }
}

public struct DocumentSlicer: Sendable {
    /// 将文档按 H1–H6 标题拆分为互不重叠、覆盖全块的章节切片
    public static func sections(in blocks: [DocBlock]) -> [DocumentSectionSlice] {
        guard !blocks.isEmpty else { return [] }
        var headingIndices: [Int] = []
        for (i, block) in blocks.enumerated() where block.kind == .heading {
            let text = inlineToText(block.inlines ?? []).trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                headingIndices.append(i)
            }
        }

        var slices: [DocumentSectionSlice] = []
        if headingIndices.isEmpty {
            let md = writeMarkdown(blocks)
            slices.append(
                DocumentSectionSlice(
                    id: "sec-0",
                    headingTitle: "Document",
                    level: 0,
                    blockRange: 0..<blocks.count,
                    estimatedTokens: estimateTokens(md).tokens,
                    tableCount: blocks.filter { $0.kind == .table }.count
                )
            )
            return slices
        }

        if let firstHeading = headingIndices.first, firstHeading > 0 {
            let preamble = Array(blocks[0..<firstHeading])
            let md = writeMarkdown(preamble)
            slices.append(
                DocumentSectionSlice(
                    id: "sec-preamble",
                    headingTitle: "Preamble",
                    level: 0,
                    blockRange: 0..<firstHeading,
                    estimatedTokens: estimateTokens(md).tokens,
                    tableCount: preamble.filter { $0.kind == .table }.count
                )
            )
        }

        for (offset, start) in headingIndices.enumerated() {
            let end = offset + 1 < headingIndices.count ? headingIndices[offset + 1] : blocks.count
            let sub = Array(blocks[start..<end])
            let heading = blocks[start]
            let title = inlineToText(heading.inlines ?? []).trimmingCharacters(in: .whitespacesAndNewlines)
            let level = max(1, min(6, heading.level ?? 1))
            let md = writeMarkdown(sub)
            slices.append(
                DocumentSectionSlice(
                    id: "sec-\(start)",
                    headingTitle: title,
                    level: level,
                    blockRange: start..<end,
                    estimatedTokens: estimateTokens(md).tokens,
                    tableCount: sub.filter { $0.kind == .table }.count
                )
            )
        }
        return slices
    }

    public static func sections(in document: DocDocument) -> [DocumentSectionSlice] {
        sections(in: document.blocks)
    }

    /// 按勾选章节与瘦身选项产出新块列表。`tablesOnly` 开启时自动保留每张表上方最近父标题，避免裸表失上下文。
    public static func slice(
        blocks: [DocBlock],
        includedSectionIds: Set<String>?,
        options: DistillationOptions = DistillationOptions()
    ) -> [DocBlock] {
        let allSections = sections(in: blocks)
        var selected: [DocBlock] = []

        if let includedSectionIds {
            for section in allSections where includedSectionIds.contains(section.id) {
                selected.append(contentsOf: blocks[section.blockRange])
            }
        } else {
            selected = blocks
        }

        if options.tablesOnly {
            selected = filterTablesWithParentHeadings(selected)
        }

        if options.stripLinksAndFootnotes {
            selected = selected.compactMap(stripLinksAndFootnotesBlock)
        }

        if options.compactWhitespace {
            selected = selected.map(compactBlockWhitespace)
        }

        return selected
    }

    public static func slice(
        document: DocDocument,
        includedSectionIds: Set<String>,
        options: DistillationOptions = DistillationOptions()
    ) -> DocDocument {
        var copy = document
        copy.blocks = slice(blocks: document.blocks, includedSectionIds: includedSectionIds, options: options)
        return copy
    }

    // MARK: - Helpers

    private static func filterTablesWithParentHeadings(_ blocks: [DocBlock]) -> [DocBlock] {
        var out: [DocBlock] = []
        var pendingHeading: DocBlock?
        var lastEmittedHeadingText: String?

        for block in blocks {
            if block.kind == .heading {
                pendingHeading = block
            } else if block.kind == .table {
                if let heading = pendingHeading {
                    let text = blockText(heading)
                    if text != lastEmittedHeadingText {
                        out.append(heading)
                        lastEmittedHeadingText = text
                    }
                    pendingHeading = nil
                }
                out.append(block)
            }
        }
        return out
    }

    private static func stripLinksAndFootnotesBlock(_ block: DocBlock) -> DocBlock? {
        var b = block
        func cleanInlines(_ inlines: [DocInline]) -> [DocInline] {
            inlines.map { inline in
                var copy = inline
                if copy.kind == .link {
                    copy.kind = .text
                    copy.href = nil
                }
                // 去除脚注标记如 [1]、[^2]
                copy.text = stripFootnoteMarkers(copy.text)
                return copy
            }
        }
        func cleanItems(_ items: [DocListItem]) -> [DocListItem] {
            items.map { item in
                var copy = item
                copy.inlines = cleanInlines(copy.inlines)
                copy.children = cleanItems(copy.children)
                return copy
            }
        }

        switch b.kind {
        case .paragraph:
            let raw = blockText(b).trimmingCharacters(in: .whitespacesAndNewlines)
            // 丢弃文末脚注定义行（如 `[^1]: ...` 或 `[1] https://...`）
            if isFootnoteDefinition(raw) { return nil }
            b.inlines = cleanInlines(b.inlines ?? [])
        case .heading:
            b.inlines = cleanInlines(b.inlines ?? [])
        case .list:
            b.items = cleanItems(b.items ?? [])
        case .quote:
            b.children = (b.children ?? []).compactMap(stripLinksAndFootnotesBlock)
            if (b.children ?? []).isEmpty { return nil }
        default:
            break
        }
        return b
    }

    private static func compactBlockWhitespace(_ block: DocBlock) -> DocBlock {
        var b = block
        func compact(_ text: String) -> String {
            text.split(whereSeparator: { $0 == " " || $0 == "\t" }).joined(separator: " ")
        }
        func compactInlines(_ inlines: [DocInline]) -> [DocInline] {
            inlines.map { inline in
                var copy = inline
                copy.text = compact(copy.text)
                return copy
            }
        }
        func compactItems(_ items: [DocListItem]) -> [DocListItem] {
            items.map { item in
                var copy = item
                copy.inlines = compactInlines(copy.inlines)
                copy.children = compactItems(copy.children)
                return copy
            }
        }

        switch b.kind {
        case .heading, .paragraph:
            b.inlines = compactInlines(b.inlines ?? [])
        case .list:
            b.items = compactItems(b.items ?? [])
        case .table:
            b.header = b.header?.map { compact($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            b.rows = b.rows?.map { row in row.map { compact($0).trimmingCharacters(in: .whitespacesAndNewlines) } }
        case .quote:
            b.children = b.children?.map(compactBlockWhitespace)
        default:
            break
        }
        return b
    }

    private static func stripFootnoteMarkers(_ text: String) -> String {
        guard text.contains("[") else { return text }
        guard let regex = try? NSRegularExpression(pattern: "\\[\\^?\\d+\\]", options: []) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
    }

    private static func isFootnoteDefinition(_ text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: "^\\[\\^?\\d+\\]:?\\s+", options: []) else { return false }
        let range = NSRange(text.startIndex..., in: text)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }
}
