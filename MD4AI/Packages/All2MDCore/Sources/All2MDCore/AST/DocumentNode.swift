import Foundation

public enum BlockKind: String, Codable, Sendable, CaseIterable {
    case heading, paragraph, list, table, code, quote, image, rule
}

public enum InlineKind: String, Codable, Sendable, CaseIterable {
    case text, bold, italic, code, link
}

public enum TableAlign: String, Codable, Sendable, CaseIterable {
    case none, left, center, right
}

public enum TaskState: Int, Codable, Sendable {
    case notTask = -1
    case unchecked = 0
    case checked = 1
}

public struct BlockOrigin: Codable, Equatable, Sendable {
    public var from: String
    public var page: Int
    public var index: Int

    public init(from: String, page: Int = 0, index: Int = 0) {
        self.from = from
        self.page = page
        self.index = index
    }
}

public struct DocInline: Codable, Equatable, Sendable {
    public var kind: InlineKind
    public var text: String
    public var href: String?

    public init(kind: InlineKind = .text, text: String, href: String? = nil) {
        self.kind = kind
        self.text = text
        self.href = href
    }
}

public struct DocListItem: Codable, Equatable, Sendable {
    public var inlines: [DocInline]
    public var children: [DocListItem]
    public var task: TaskState

    public init(inlines: [DocInline], children: [DocListItem] = [], task: TaskState = .notTask) {
        self.inlines = inlines
        self.children = children
        self.task = task
    }
}

public struct DocBlock: Codable, Equatable, Sendable {
    public var kind: BlockKind
    public var level: Int?
    public var inlines: [DocInline]?
    public var ordered: Bool?
    public var items: [DocListItem]?
    public var header: [String]?
    public var rows: [[String]]?
    public var aligns: [TableAlign]?
    public var lang: String?
    public var code: String?
    public var children: [DocBlock]?
    public var src: String?
    public var alt: String?
    public var origin: BlockOrigin?

    public init(
        kind: BlockKind,
        level: Int? = nil,
        inlines: [DocInline]? = nil,
        ordered: Bool? = nil,
        items: [DocListItem]? = nil,
        header: [String]? = nil,
        rows: [[String]]? = nil,
        aligns: [TableAlign]? = nil,
        lang: String? = nil,
        code: String? = nil,
        children: [DocBlock]? = nil,
        src: String? = nil,
        alt: String? = nil,
        origin: BlockOrigin? = nil
    ) {
        self.kind = kind
        self.level = level
        self.inlines = inlines
        self.ordered = ordered
        self.items = items
        self.header = header
        self.rows = rows
        self.aligns = aligns
        self.lang = lang
        self.code = code
        self.children = children
        self.src = src
        self.alt = alt
        self.origin = origin
    }
}

public struct DocDocument: Codable, Equatable, Sendable {
    public var blocks: [DocBlock]
    public var sourceName: String
    public var sourceKind: String
    public var structureInferred: Bool

    public init(blocks: [DocBlock], sourceName: String, sourceKind: String, structureInferred: Bool = false) {
        self.blocks = blocks
        self.sourceName = sourceName
        self.sourceKind = sourceKind
        self.structureInferred = structureInferred
    }
}

public func textInline(_ text: String) -> DocInline {
    DocInline(kind: .text, text: text)
}

public func plainToInlines(_ text: String) -> [DocInline] {
    text.isEmpty ? [] : [textInline(text)]
}

public func makeHeading(level: Int, inlines: [DocInline], origin: BlockOrigin? = nil) -> DocBlock {
    var safeLevel = level
    if safeLevel < 1 { safeLevel = 1 }
    if safeLevel > 6 { safeLevel = 6 }
    return DocBlock(kind: .heading, level: safeLevel, inlines: inlines, origin: origin)
}

public func makeParagraph(inlines: [DocInline], origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .paragraph, inlines: inlines, origin: origin)
}

public func makeListItem(inlines: [DocInline], task: TaskState = .notTask) -> DocListItem {
    DocListItem(inlines: inlines, children: [], task: task)
}

public func makeList(ordered: Bool, items: [DocListItem], origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .list, ordered: ordered, items: items, origin: origin)
}

public func makeTable(header: [String], rows: [[String]], aligns: [TableAlign] = [], origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .table, header: header, rows: rows, aligns: aligns, origin: origin)
}

public func makeCode(lang: String, code: String, origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .code, lang: lang, code: code, origin: origin)
}

public func makeQuote(children: [DocBlock], origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .quote, children: children, origin: origin)
}

public func makeImage(src: String, alt: String, origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .image, src: src, alt: alt, origin: origin)
}

public func makeRule(origin: BlockOrigin? = nil) -> DocBlock {
    DocBlock(kind: .rule, origin: origin)
}

public func inlineToText(_ inlines: [DocInline]) -> String {
    inlines.map(\.text).joined()
}

public func blockText(_ block: DocBlock) -> String {
    switch block.kind {
    case .heading, .paragraph:
        return inlineToText(block.inlines ?? [])
    case .code:
        return block.code ?? ""
    case .image:
        return block.alt ?? ""
    case .table:
        return (block.header ?? []).joined(separator: " | ")
    case .list:
        return (block.items ?? []).map { inlineToText($0.inlines) }.joined(separator: " ")
    default:
        return ""
    }
}

public func isEmptyTextBlock(_ block: DocBlock) -> Bool {
    guard block.kind == .heading || block.kind == .paragraph else { return false }
    return blockText(block).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

public func walkBlocks(_ blocks: [DocBlock], _ visit: (DocBlock, Int) -> Void) {
    for (i, block) in blocks.enumerated() {
        walkBlockRecursive(block, topIndex: i, visit)
    }
}

private func walkBlockRecursive(_ block: DocBlock, topIndex: Int, _ visit: (DocBlock, Int) -> Void) {
    visit(block, topIndex)
    if block.kind == .quote {
        for child in block.children ?? [] {
            walkBlockRecursive(child, topIndex: topIndex, visit)
        }
    }
}

public func countBlocks(_ blocks: [DocBlock]) -> Int {
    var n = 0
    walkBlocks(blocks) { _, _ in n += 1 }
    return n
}
