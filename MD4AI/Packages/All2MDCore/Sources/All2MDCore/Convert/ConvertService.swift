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
        return failureOutcome(.emptyDocument, "The file was read, but no extractable text was found.", formatOfKind(doc.sourceKind), doc.sourceName)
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
        return failureOutcome(.emptyFile, "This file is empty.", format, fileName)
    }
    if format == .markdown {
        var stats = emptyStats()
        stats.bytes = bytes
        stats.chars = content.count
        stats.lines = countLines(content)
        return ConvertOutcome(
            ok: true, failure: .none, message: "Already Markdown; preserved as-is.", detail: "",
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
            "Document body (word/document.xml) is missing. The file may not be a valid DOCX or may be encrypted.",
            .docx, fileName
        )
    }
    return finish(readDocx(parts, fileName), bytes: bytes)
}

public func convertXlsx(parts: XlsxParts, fileName: String, bytes: Int) -> ConvertOutcome {
    if parts.workbookXml.isEmpty || parts.sheets.isEmpty {
        return failureOutcome(
            .missingDocument,
            "No worksheets found. The file may not be a valid XLSX workbook or may be a renamed legacy .xls file.",
            .xlsx, fileName
        )
    }
    return finish(readXlsx(parts, fileName), bytes: bytes)
}

public func convertPptx(parts: PptxParts, fileName: String, bytes: Int) -> ConvertOutcome {
    if parts.presentationXml.isEmpty || parts.slides.isEmpty {
        return failureOutcome(
            .missingDocument,
            "No slides found. The file may not be a valid PPTX deck or may be a renamed legacy .ppt file.",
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
            "Legacy binary .\(ext) format is not supported. Re-save as \(target) and convert again.",
            format, fileName
        )
    }
    return failureOutcome(
        .unsupportedFormat,
        "Unsupported file type. Supported formats: PDF, DOCX, XLSX, PPTX, CSV, TXT, and Markdown.",
        format, fileName
    )
}

public func looksEmpty(_ content: String) -> Bool {
    content.unicodeScalars.allSatisfy { $0.value == 0xFEFF || CharacterSet.whitespacesAndNewlines.contains($0) }
}
