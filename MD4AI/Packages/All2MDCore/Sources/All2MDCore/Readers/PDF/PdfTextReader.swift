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
        return "All \(result.pageCount) pages are image-only with no text layer. OCR is required."
    }
    var parts: [String] = []
    if result.channel == PDF_CHANNEL_LAYOUT {
        parts.append("Restored \(result.pageCount) pages from layout")
        if result.headingCount > 0 {
            parts.append("\(result.headingCount) headings")
        }
        if result.tableCount > 0 {
            parts.append("\(result.tableCount) tables")
        }
        if result.columnPages > 0 {
            parts.append("\(result.columnPages) multi-column pages")
        }
        if result.droppedLines > 0 {
            parts.append("\(result.droppedLines) header/footer lines removed")
        }
    } else {
        parts.append("Reflowed \(result.pageCount) plain-text pages")
    }
    if result.imageOnlyPages > 0 {
        parts.append("\(result.imageOnlyPages) image-only pages")
    }
    return parts.joined(separator: ", ")
}
