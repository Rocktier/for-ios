import Foundation

public let PDF_CHANNEL_LAYOUT = "layout"
public let PDF_CHANNEL_PLAIN = "plain"
public let PDF_CHANNEL_NONE = "none"

public struct PdfReadResult {
    public var doc: DocDocument
    public var channel: String
    public var droppedLines: Int
    public var headingCount: Int
    public var tableCount: Int
    public var columnPages: Int
    public var baseSize: Double
    public var imageOnlyPages: Int
    public var pageCount: Int

    public init(
        doc: DocDocument,
        channel: String,
        droppedLines: Int,
        headingCount: Int,
        tableCount: Int,
        columnPages: Int,
        baseSize: Double,
        imageOnlyPages: Int,
        pageCount: Int
    ) {
        self.doc = doc
        self.channel = channel
        self.droppedLines = droppedLines
        self.headingCount = headingCount
        self.tableCount = tableCount
        self.columnPages = columnPages
        self.baseSize = baseSize
        self.imageOnlyPages = imageOnlyPages
        self.pageCount = pageCount
    }
}

public func readPdf(_ pages: [PdfPageText], _ sourceName: String) -> PdfReadResult {
    let pageCount = pages.count
    var withItems = 0
    var imageOnly = 0
    var plainChars = 0

    for page in pages {
        if !page.items.isEmpty {
            withItems += 1
        }
        let plain = page.plain ?? ""
        let trimmedPlain = plain.trimmingCharacters(in: .whitespacesAndNewlines)
        plainChars += trimmedPlain.utf16.count
        if page.items.isEmpty && trimmedPlain.isEmpty {
            imageOnly += 1
        }
    }

    var reflowed: [ReflowedBlock] = []
    var channel = PDF_CHANNEL_NONE
    var dropped = 0
    var headings = 0
    var tables = 0
    var baseSize = 0.0
    var columns = 0

    if withItems > 0 {
        let layout = layoutPages(pages)
        reflowed = layout.reflowed
        dropped = layout.droppedLines
        headings = layout.headingCount
        tables = layout.tableCount
        baseSize = layout.baseSize
        columns = layout.columnPages
        channel = PDF_CHANNEL_LAYOUT
    } else if plainChars > 0 {
        reflowed = plainReflow(pages)
        channel = PDF_CHANNEL_PLAIN
    }

    let doc = DocDocument(
        blocks: reflowedToBlocks(reflowed, sourceKind: "pdf"),
        sourceName: sourceName,
        sourceKind: "pdf",
        structureInferred: true
    )

    return PdfReadResult(
        doc: doc,
        channel: channel,
        droppedLines: dropped,
        headingCount: headings,
        tableCount: tables,
        columnPages: columns,
        baseSize: baseSize,
        imageOnlyPages: imageOnly,
        pageCount: pageCount
    )
}

private func plainReflow(_ pages: [PdfPageText]) -> [ReflowedBlock] {
    var lines: [RawLine] = []
    for page in pages {
        let plain = page.plain ?? ""
        if plain.isEmpty {
            continue
        }
        let raw = splitLines(plain)
        for r in raw {
            lines.append(RawLine(text: r, page: page.page))
        }
    }
    return reflowParagraphs(lines, inferHeadings: true)
}

public func describePdfRead(_ result: PdfReadResult) -> String {
    if result.channel == PDF_CHANNEL_NONE {
        return "\(result.pageCount) 页都是图片，没有文字层。这种 PDF 要先做 OCR 才能转（还没做）。"
    }
    var parts: [String] = []
    if result.channel == PDF_CHANNEL_LAYOUT {
        parts.append("按字号与行距还原了 \(result.pageCount) 页")
        if result.headingCount > 0 {
            parts.append("猜出 \(result.headingCount) 个标题")
        }
        if result.tableCount > 0 {
            parts.append("认出 \(result.tableCount) 张表")
        }
        if result.columnPages > 0 {
            parts.append("其中 \(result.columnPages) 页是双栏，已按栏还原阅读顺序")
        }
        if result.droppedLines > 0 {
            parts.append("剔掉 \(result.droppedLines) 行页眉页脚")
        }
    } else {
        parts.append("按纯文本重排了 \(result.pageCount) 页")
        parts.append("这份 PDF 没给出字号信息，标题只能靠行文特征猜")
    }
    if result.imageOnlyPages > 0 {
        parts.append("其中 \(result.imageOnlyPages) 页是图片，没有文字")
    }
    return parts.joined(separator: "，")
}
