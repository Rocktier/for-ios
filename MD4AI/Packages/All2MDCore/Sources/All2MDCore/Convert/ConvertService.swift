import Foundation

public func extensionOf(_ fileName: String) -> String {
    guard let dot = fileName.lastIndex(of: "."), dot != fileName.index(before: fileName.endIndex) else {
        return ""
    }
    return String(fileName[fileName.index(after: dot)...]).lowercased()
}

public func detectFormat(_ fileName: String) -> SourceFormat {
    let ext = extensionOf(fileName)
    if ext == "txt" || ext == "text" || ext == "log" || ext == "ini" { return .txt }
    if ext == "md" || ext == "markdown" || ext == "mdx" { return .markdown }
    if ext == "csv" || ext == "tsv" { return .csv }
    if ext == "docx" { return .docx }
    if ext == "xlsx" { return .xlsx }
    if ext == "pptx" { return .pptx }
    if ext == "pdf" { return .pdf }
    return .unknown
}

public func formatLabel(_ format: SourceFormat) -> String {
    switch format {
    case .txt: return "纯文本"
    case .markdown: return "Markdown"
    case .csv: return "CSV / TSV"
    case .docx: return "Word 文档"
    case .xlsx: return "Excel 表格"
    case .pptx: return "PowerPoint 演示文稿"
    case .pdf: return "PDF"
    case .unknown: return "未知格式"
    }
}

public func isSupported(_ format: SourceFormat) -> Bool {
    format != .unknown
}

private func statsOf(_ blocks: [DocBlock], _ markdown: String, _ bytes: Int) -> ConvertStats {
    var stats = emptyStats()
    stats.bytes = bytes
    stats.blocks = blocks.count
    stats.chars = markdown.count
    stats.lines = countLines(markdown)
    for block in blocks {
        switch block.kind {
        case .heading: stats.headings += 1
        case .table: stats.tables += 1
        case .image: stats.images += 1
        case .list: stats.lists += 1
        default: break
        }
    }
    return stats
}

private func formatOfKind(_ kind: String) -> SourceFormat {
    switch kind {
    case "docx": return .docx
    case "xlsx": return .xlsx
    case "pptx": return .pptx
    case "csv": return .csv
    case "pdf": return .pdf
    case "md": return .markdown
    default: return .txt
    }
}

private func finish(_ doc: DocDocument, bytes: Int) -> ConvertOutcome {
    if doc.blocks.isEmpty {
        return failureOutcome(.emptyDocument, "文件读出来了，但里面没有可提取的正文。", formatOfKind(doc.sourceKind), doc.sourceName)
    }
    let markdown = writeMarkdown(doc.blocks)
    let report = auditDocument(doc.blocks, markdown: markdown)
    return ConvertOutcome(
        ok: true, failure: .none, message: report.summary, detail: "",
        format: formatOfKind(doc.sourceKind), sourceName: doc.sourceName,
        markdown: markdown, report: report, blocks: doc.blocks,
        structureInferred: doc.structureInferred, stats: statsOf(doc.blocks, markdown, bytes)
    )
}

public func convertText(_ content: String, fileName: String, bytes: Int) -> ConvertOutcome {
    let format = detectFormat(fileName)
    if content.isEmpty {
        return failureOutcome(.emptyFile, "这个文件是空的。", format, fileName)
    }
    if format == .markdown {
        var stats = emptyStats()
        stats.bytes = bytes
        stats.chars = content.count
        stats.lines = countLines(content)
        return ConvertOutcome(
            ok: true, failure: .none, message: "已经是 Markdown，原样保留，未做改写。", detail: "",
            format: .markdown, sourceName: fileName, markdown: content, report: nil, blocks: [],
            structureInferred: false, stats: stats
        )
    }
    if format == .csv {
        return finish(readCsv(content, sourceName: fileName), bytes: bytes)
    }
    return finish(readPlainText(content, sourceName: fileName), bytes: bytes)
}

public func convertDocx(parts: DocxParts, fileName: String, bytes: Int) -> ConvertOutcome {
    if parts.documentXml.isEmpty {
        return failureOutcome(
            .missingDocument,
            "这个文件里没有正文（word/document.xml）。它可能不是 Word 文档，或者被加密了。",
            .docx, fileName
        )
    }
    return finish(readDocx(parts, fileName), bytes: bytes)
}

public func convertXlsx(parts: XlsxParts, fileName: String, bytes: Int) -> ConvertOutcome {
    if parts.workbookXml.isEmpty || parts.sheets.isEmpty {
        return failureOutcome(
            .missingDocument,
            "这个文件里没有工作表。它可能不是 Excel 文件，或者是旧版 .xls 改了后缀。",
            .xlsx, fileName
        )
    }
    return finish(readXlsx(parts, fileName), bytes: bytes)
}

public func convertPptx(parts: PptxParts, fileName: String, bytes: Int) -> ConvertOutcome {
    if parts.presentationXml.isEmpty || parts.slides.isEmpty {
        return failureOutcome(
            .missingDocument,
            "这个文件里没有幻灯片。它可能不是 PowerPoint 文件，或者是旧版 .ppt 改了后缀。",
            .pptx, fileName
        )
    }
    return finish(readPptx(parts, fileName), bytes: bytes)
}

public func convertPdf(pages: [PdfPageText], fileName: String, bytes: Int) -> ConvertOutcome {
    let read = readPdf(pages, fileName)
    let detail = "channel=\(read.channel) pages=\(read.pageCount) imageOnly=\(read.imageOnlyPages) base=\(read.baseSize)"
    if read.doc.blocks.isEmpty {
        return failureOutcome(.emptyDocument, describePdfRead(read), .pdf, fileName, detail: detail)
    }
    let markdown = writeMarkdown(read.doc.blocks)
    let report = auditDocument(read.doc.blocks, markdown: markdown)
    return ConvertOutcome(
        ok: true, failure: .none, message: describePdfRead(read), detail: detail,
        format: .pdf, sourceName: fileName, markdown: markdown, report: report,
        blocks: read.doc.blocks, structureInferred: true, stats: statsOf(read.doc.blocks, markdown, bytes)
    )
}

public func unsupportedOutcome(_ fileName: String) -> ConvertOutcome {
    let format = detectFormat(fileName)
    let ext = extensionOf(fileName)
    if ext == "doc" || ext == "xls" || ext == "ppt" {
        let target = ext == "doc" ? ".docx" : (ext == "xls" ? ".xlsx" : ".pptx")
        return failureOutcome(
            .unsupportedFormat,
            "这是 2003 旧版 .\(ext) 格式（二进制）。用 Office / WPS 打开后「另存为 \(target)」，再选一次就能转。",
            format, fileName
        )
    }
    return failureOutcome(
        .unsupportedFormat,
        "这个格式还没支持。现在能转的是：Word、Excel、PowerPoint、PDF、TXT、CSV、Markdown。",
        format, fileName
    )
}

public func looksEmpty(_ content: String) -> Bool {
    content.unicodeScalars.allSatisfy { $0.value == 0xFEFF || CharacterSet.whitespacesAndNewlines.contains($0) }
}
