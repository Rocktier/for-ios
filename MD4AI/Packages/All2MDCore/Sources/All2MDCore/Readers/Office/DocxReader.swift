import Foundation

public struct DocxParts: Equatable, Sendable {
    public var documentXml: String
    public var relsXml: String?
    public var numberingXml: String?

    public init(documentXml: String, relsXml: String? = nil, numberingXml: String? = nil) {
        self.documentXml = documentXml
        self.relsXml = relsXml
        self.numberingXml = numberingXml
    }
}

private struct RelEntry {
    var id: String
    var target: String
}

private struct NumberLink {
    var numId: String
    var abstractId: String
}

private struct NumberLvl {
    var abstractId: String
    var ilvl: Double
    var fmt: String
}

private final class DocxContext {
    var rels: [RelEntry]
    var numLinks: [NumberLink] = []
    var numLvls: [NumberLvl] = []
    var sourceIndex: Int = 0
    var headingOffset: Int = 0

    init(rels: [RelEntry]) {
        self.rels = rels
    }
}

private enum ParaKind {
    case empty
    case heading
    case listItem
    case paragraph
}

private struct ParagraphResult {
    var kind: ParaKind
    var inlines: [DocInline]
    var level: Int
    var ordered: Bool
    var images: [DocBlock]
    var originIndex: Int
}

private final class MutableListItem {
    let inlines: [DocInline]
    var children: [MutableListItem] = []
    let task: TaskState

    init(inlines: [DocInline], task: TaskState) {
        self.inlines = inlines
        self.task = task
    }

    func toValue() -> DocListItem {
        DocListItem(inlines: inlines, children: children.map { $0.toValue() }, task: task)
    }
}

private final class ListBuilder {
    var blockIndex: Int = -1
    var ordered: Bool = false
    var stackItems: [MutableListItem] = []
    var rootItems: [MutableListItem] = []
}

private struct RunFormat {
    var bold: Bool
    var italic: Bool
    var code: Bool
}

private struct ListInfo {
    var level: Int
    var ordered: Bool
}

public func readDocx(_ parts: DocxParts, _ sourceName: String) -> DocDocument {
    let ctx = DocxContext(rels: parseRels(parts.relsXml))
    if let numberingXml = parts.numberingXml, !numberingXml.isEmpty {
        parseNumbering(numberingXml, ctx)
    }

    var blocks: [DocBlock] = []
    if let root = parseXml(parts.documentXml) {
        let body = findDescendant(root, "w:body")
        let container = body ?? root
        ctx.headingOffset = hasTitleParagraph(container) ? 1 : 0
        readBlockContainer(container, ctx, &blocks)
    }

    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: "docx",
        structureInferred: false
    )
}

private func hasTitleParagraph(_ container: XmlNode) -> Bool {
    for child in container.children {
        if child.name == "w:p" {
            let pPr = firstChild(child, "w:pPr")
            let rawStyle = attrValue(firstChild(pPr, "w:pStyle"), "w:val")
            let styleId = rawStyle.lowercased().replacingOccurrences(of: " ", with: "")
            if styleId == "title" || styleId == "标题" {
                return true
            }
            continue
        }
        if child.name == "w:sdt" {
            if let content = firstChild(child, "w:sdtContent"), hasTitleParagraph(content) {
                return true
            }
        }
    }
    return false
}

private func readBlockContainer(_ container: XmlNode, _ ctx: DocxContext, _ blocks: inout [DocBlock]) {
    let list = ListBuilder()

    for child in container.children {
        let name = child.name

        if name == "w:p" {
            let result = readParagraph(child, ctx)
            emitParagraph(result, &blocks, list)
            continue
        }

        if name == "w:tbl" {
            closeList(list, &blocks)
            blocks.append(readTable(child, ctx))
            continue
        }

        if name == "w:sdt" {
            if let content = firstChild(child, "w:sdtContent") {
                closeList(list, &blocks)
                readBlockContainer(content, ctx, &blocks)
            }
            continue
        }
    }

    closeList(list, &blocks)
}

private func emitParagraph(_ result: ParagraphResult, _ blocks: inout [DocBlock], _ list: ListBuilder) {
    if result.kind == .empty {
        return
    }

    let origin = BlockOrigin(from: "docx", page: 0, index: result.originIndex)

    if result.kind == .listItem {
        appendListItem(&blocks, list, result.inlines, result.level, result.ordered, origin)
        return
    }

    closeList(list, &blocks)

    if !result.inlines.isEmpty {
        if result.kind == .heading {
            blocks.append(makeHeading(level: result.level, inlines: result.inlines, origin: origin))
        } else {
            blocks.append(makeParagraph(inlines: result.inlines, origin: origin))
        }
    }
    for image in result.images {
        blocks.append(image)
    }
}

private func appendListItem(_ blocks: inout [DocBlock], _ list: ListBuilder, _ inlines: [DocInline],
                            _ level: Int, _ ordered: Bool, _ origin: BlockOrigin) {
    let safeLevel = level < 0 ? 0 : level

    if list.blockIndex < 0 {
        list.blockIndex = blocks.count
        list.ordered = ordered
        list.stackItems = []
        list.rootItems = []
        blocks.append(makeList(ordered: ordered, items: [], origin: origin))
    } else if safeLevel == 0 && list.ordered != ordered {
        closeList(list, &blocks)
        list.blockIndex = blocks.count
        list.ordered = ordered
        list.stackItems = []
        list.rootItems = []
        blocks.append(makeList(ordered: ordered, items: [], origin: origin))
    }

    let item = MutableListItem(inlines: inlines, task: .notTask)

    while list.stackItems.count > safeLevel {
        list.stackItems.removeLast()
    }

    if list.stackItems.isEmpty {
        list.rootItems.append(item)
    } else {
        list.stackItems[list.stackItems.count - 1].children.append(item)
    }
    list.stackItems.append(item)
}

private func closeList(_ list: ListBuilder, _ blocks: inout [DocBlock]) {
    if list.blockIndex >= 0 && list.blockIndex < blocks.count {
        blocks[list.blockIndex].items = list.rootItems.map { $0.toValue() }
    }
    list.blockIndex = -1
    list.ordered = false
    list.stackItems = []
    list.rootItems = []
}

private func readParagraph(_ node: XmlNode, _ ctx: DocxContext) -> ParagraphResult {
    let pPr = firstChild(node, "w:pPr")
    var inlines: [DocInline] = []
    var images: [DocBlock] = []

    ctx.sourceIndex += 1
    let sourceIndex = ctx.sourceIndex

    collectInlines(node, ctx, RunFormat(bold: false, italic: false, code: false), &inlines, &images)

    let hasText = !inlines.isEmpty
    if !hasText && images.isEmpty {
        return ParagraphResult(kind: .empty, inlines: [], level: 0, ordered: false, images: [], originIndex: sourceIndex)
    }

    let headingLevel = shiftedHeadingLevel(pPr, ctx)
    if headingLevel > 0 && hasText {
        return ParagraphResult(kind: .heading, inlines: inlines, level: headingLevel,
                               ordered: false, images: images, originIndex: sourceIndex)
    }

    if let listInfo = listInfoOf(pPr, ctx), listInfo.level >= 0 {
        return ParagraphResult(kind: .listItem, inlines: inlines, level: listInfo.level,
                               ordered: listInfo.ordered, images: images, originIndex: sourceIndex)
    }

    return ParagraphResult(kind: .paragraph, inlines: inlines, level: 0,
                           ordered: false, images: images, originIndex: sourceIndex)
}

private func shiftedHeadingLevel(_ pPr: XmlNode?, _ ctx: DocxContext) -> Int {
    let level = headingLevelOf(pPr)
    if level <= 0 || ctx.headingOffset == 0 {
        return level
    }
    let rawStyle = attrValue(firstChild(pPr, "w:pStyle"), "w:val")
    let styleId = rawStyle.lowercased().replacingOccurrences(of: " ", with: "")
    if styleId == "title" || styleId == "标题" {
        return 1
    }
    let shifted = level + ctx.headingOffset
    return shifted > 6 ? 6 : shifted
}

private func headingLevelOf(_ pPr: XmlNode?) -> Int {
    guard let pPr else {
        return 0
    }
    let styleId = attrValue(firstChild(pPr, "w:pStyle"), "w:val")
    let fromStyle = levelFromStyleId(styleId)
    if fromStyle > 0 {
        return fromStyle
    }

    if let outline = firstChild(pPr, "w:outlineLvl") {
        let raw = attrValue(outline, "w:val")
        if let n = xmlLiteJSParseInt(raw, radix: 10), n >= 0 && n <= 8 {
            return Int(n) + 1
        }
    }
    return 0
}

private func levelFromStyleId(_ styleId: String) -> Int {
    if styleId.isEmpty {
        return 0
    }
    let id = styleId.lowercased().replacingOccurrences(of: " ", with: "")

    if id == "title" || id == "标题" {
        return 1
    }
    if id == "subtitle" || id == "副标题" {
        return 2
    }

    if let level = headingDigitAfter(id, "heading") {
        return level
    }
    if let level = headingDigitAfter(id, "标题") {
        return level
    }
    if let level = headingDigitAfter(id, "h") {
        return level
    }
    if id.utf16.count == 1, let unit = id.utf16.first, unit >= 49 && unit <= 57 {
        return Int(unit - 48)
    }
    return 0
}

private func headingDigitAfter(_ id: String, _ prefix: String) -> Int? {
    guard id.hasPrefix(prefix) else {
        return nil
    }
    let rest = id.dropFirst(prefix.count)
    guard rest.utf16.count == 1, let unit = rest.utf16.first, unit >= 49 && unit <= 57 else {
        return nil
    }
    return Int(unit - 48)
}

private func listInfoOf(_ pPr: XmlNode?, _ ctx: DocxContext) -> ListInfo? {
    guard let pPr else {
        return nil
    }
    guard let numPr = firstChild(pPr, "w:numPr") else {
        return nil
    }

    let ilvlRaw = attrValue(firstChild(numPr, "w:ilvl"), "w:val")
    var level = 0
    if let parsed = xmlLiteJSParseInt(ilvlRaw, radix: 10), parsed >= 0 {
        level = parsed > 8 ? 8 : Int(parsed)
    }

    let numId = attrValue(firstChild(numPr, "w:numId"), "w:val")
    if numId == "0" {
        return nil
    }

    return ListInfo(level: level, ordered: isOrderedNumbering(numId, level, ctx))
}

private func isOrderedNumbering(_ numId: String, _ level: Int, _ ctx: DocxContext) -> Bool {
    var abstractId = ""
    for link in ctx.numLinks where link.numId == numId {
        abstractId = link.abstractId
        break
    }
    if abstractId.isEmpty {
        return false
    }
    for lvl in ctx.numLvls {
        if lvl.abstractId == abstractId && lvl.ilvl == Double(level) {
            return lvl.fmt != "bullet" && lvl.fmt != "none"
        }
    }
    return false
}

private func collectInlines(_ container: XmlNode, _ ctx: DocxContext, _ fmt: RunFormat,
                            _ out: inout [DocInline], _ images: inout [DocBlock]) {
    for child in container.children {
        let name = child.name

        if name == "w:r" {
            let rPr = firstChild(child, "w:rPr")
            let runFmt = readRunFormat(rPr, fmt)
            collectRunChildren(child, ctx, runFmt, &out, &images)
            continue
        }

        if name == "w:hyperlink" {
            let rId = attrValue(child, "r:id")
            let href = targetForRel(ctx, rId)
            var inner: [DocInline] = []
            var innerImages: [DocBlock] = []
            collectInlines(child, ctx, RunFormat(bold: false, italic: false, code: false), &inner, &innerImages)
            let linkText = inner.map(\.text).joined()
            if !linkText.isEmpty {
                out.append(DocInline(kind: .link, text: linkText, href: href))
            }
            images.append(contentsOf: innerImages)
            continue
        }

        if name == "w:ins" || name == "w:smartTag" || name == "w:fldSimple" ||
            name == "w:sdt" || name == "w:sdtContent" {
            collectInlines(child, ctx, fmt, &out, &images)
            continue
        }
    }
}

private func collectRunChildren(_ run: XmlNode, _ ctx: DocxContext, _ fmt: RunFormat,
                                _ out: inout [DocInline], _ images: inout [DocBlock]) {
    for child in run.children {
        let name = child.name

        if name == "w:t" {
            appendInline(&out, fmt, child.text)
            continue
        }
        if name == "w:tab" {
            appendInline(&out, fmt, " ")
            continue
        }
        if name == "w:br" || name == "w:cr" {
            appendInline(&out, fmt, "\n")
            continue
        }
        if name == "w:noBreakHyphen" {
            appendInline(&out, fmt, "-")
            continue
        }
        if name == "w:softHyphen" {
            continue
        }
        if name == "w:drawing" {
            if let img = imageFromDrawing(child, ctx) {
                images.append(img)
            }
            continue
        }
        if name == "w:pict" {
            if let img = imageFromPict(child, ctx) {
                images.append(img)
            }
            continue
        }
    }
}

private func readRunFormat(_ rPr: XmlNode?, _ inherited: RunFormat) -> RunFormat {
    guard let rPr else {
        return inherited
    }
    var fmt = RunFormat(
        bold: readToggle(rPr, "w:b", inherited.bold),
        italic: readToggle(rPr, "w:i", inherited.italic),
        code: inherited.code
    )

    let styleId = attrValue(firstChild(rPr, "w:rStyle"), "w:val").lowercased()
    if styleId.contains("code") || styleId.contains("代码") || styleId == "htmlpreformatted" {
        fmt.code = true
    }
    return fmt
}

private func readToggle(_ parent: XmlNode, _ name: String, _ inherited: Bool) -> Bool {
    guard let node = firstChild(parent, name) else {
        return inherited
    }
    let val = attrValue(node, "w:val").lowercased()
    if val == "0" || val == "false" || val == "off" {
        return false
    }
    return true
}

private func appendInline(_ out: inout [DocInline], _ fmt: RunFormat, _ text: String) {
    if text.isEmpty {
        return
    }
    var kind: InlineKind = .text
    if fmt.code {
        kind = .code
    } else if fmt.bold && fmt.italic {
        kind = .bold
    } else if fmt.bold {
        kind = .bold
    } else if fmt.italic {
        kind = .italic
    }

    if let last = out.last {
        let hrefEmpty = last.href == nil || last.href!.isEmpty
        if last.kind == kind && hrefEmpty {
            out[out.count - 1].text += text
            return
        }
    }
    out.append(DocInline(kind: kind, text: text))
}

private func imageFromDrawing(_ drawing: XmlNode, _ ctx: DocxContext) -> DocBlock? {
    let docPr = findDescendant(drawing, "wp:docPr")
    let blip = findDescendant(drawing, "a:blip")

    var alt = ""
    var fallbackName = ""
    if docPr != nil {
        alt = xmlLiteJSTrim(attrValue(docPr, "descr"))
        fallbackName = xmlLiteJSTrim(attrValue(docPr, "name"))
    }

    let rId = blip != nil ? attrValue(blip, "r:embed") : ""
    let src = imageSrcOf(ctx, rId, fallbackName)
    if src.isEmpty && alt.isEmpty {
        return nil
    }

    let origin = BlockOrigin(from: "docx", page: 0, index: ctx.sourceIndex)
    return makeImage(src: src, alt: alt, origin: origin)
}

private func imageFromPict(_ pict: XmlNode, _ ctx: DocxContext) -> DocBlock? {
    let shape = findDescendant(pict, "v:shape")
    let imageData = findDescendant(pict, "v:imagedata")

    var alt = ""
    if shape != nil {
        alt = xmlLiteJSTrim(attrValue(shape, "alt"))
        if alt.isEmpty {
            alt = xmlLiteJSTrim(attrValue(shape, "o:title"))
        }
    }
    let rId = imageData != nil ? attrValue(imageData, "r:id") : ""
    let src = imageSrcOf(ctx, rId, "")
    if src.isEmpty && alt.isEmpty {
        return nil
    }

    let origin = BlockOrigin(from: "docx", page: 0, index: ctx.sourceIndex)
    return makeImage(src: src, alt: alt, origin: origin)
}

private func imageSrcOf(_ ctx: DocxContext, _ rId: String, _ fallbackName: String) -> String {
    let target = targetForRel(ctx, rId)
    if !target.isEmpty {
        return target
    }
    if !fallbackName.isEmpty {
        return "media/" + fallbackName
    }
    return "media/image"
}

private func readTable(_ table: XmlNode, _ ctx: DocxContext) -> DocBlock {
    let rowNodes = allChildren(table, "w:tr")
    var header: [String] = []
    var rows: [[String]] = []
    ctx.sourceIndex += 1

    for (r, row) in rowNodes.enumerated() {
        let cells = readTableRow(row, ctx)
        if r == 0 {
            header.append(contentsOf: cells)
        } else {
            rows.append(cells)
        }
    }

    if rows.isEmpty && !header.isEmpty {
        rows.append(Array(repeating: "", count: header.count))
    }

    let origin = BlockOrigin(from: "docx", page: 0, index: ctx.sourceIndex)
    return makeTable(header: header, rows: rows, aligns: [], origin: origin)
}

private func readTableRow(_ row: XmlNode, _ ctx: DocxContext) -> [String] {
    var cells: [String] = []
    let cellNodes = allChildren(row, "w:tc")

    for tc in cellNodes {
        let tcPr = firstChild(tc, "w:tcPr")

        var spanValue = 1
        if let span = xmlLiteJSParseInt(attrValue(firstChild(tcPr, "w:gridSpan"), "w:val"), radix: 10),
           span >= 1 {
            spanValue = span > 64 ? 64 : Int(span)
        }

        let vMerge = firstChild(tcPr, "w:vMerge")
        let isContinuation = vMerge != nil && attrValue(vMerge, "w:val") != "restart"

        let text = isContinuation ? "" : cellText(tc, ctx)
        cells.append(text)
        if spanValue > 1 {
            for _ in 1..<spanValue {
                cells.append("")
            }
        }
    }

    return cells
}

private func cellText(_ tc: XmlNode, _ ctx: DocxContext) -> String {
    var parts: [String] = []
    let paragraphs = allChildren(tc, "w:p")
    for paragraph in paragraphs {
        var inlines: [DocInline] = []
        var images: [DocBlock] = []
        collectInlines(paragraph, ctx, RunFormat(bold: false, italic: false, code: false), &inlines, &images)
        var line = inlines.map(\.text).joined()
        line = normalizeCellText(line)
        if !line.isEmpty {
            parts.append(line)
        }
        for img in images {
            let alt = img.alt ?? ""
            if !alt.isEmpty {
                parts.append(alt)
            }
        }
    }
    return parts.joined(separator: " ")
}

private func normalizeCellText(_ text: String) -> String {
    let replaced = text.unicodeScalars.map { scalar -> Unicode.Scalar in
        let v = scalar.value
        if v == 0x0D || v == 0x0A || v == 0x09 {
            return Unicode.Scalar(0x20)!
        }
        return scalar
    }
    var collapsed: [Unicode.Scalar] = []
    var i = 0
    while i < replaced.count {
        if xmlLiteIsJSWhitespace(replaced[i]) {
            var j = i + 1
            while j < replaced.count && xmlLiteIsJSWhitespace(replaced[j]) {
                j += 1
            }
            if j - i >= 2 {
                collapsed.append(Unicode.Scalar(0x20)!)
            } else {
                collapsed.append(replaced[i])
            }
            i = j
        } else {
            collapsed.append(replaced[i])
            i += 1
        }
    }
    var out = ""
    for scalar in collapsed {
        out.unicodeScalars.append(scalar)
    }
    out = out.replacingOccurrences(of: "|", with: "\\|")
    return xmlLiteJSTrim(out)
}

private func parseRels(_ xml: String?) -> [RelEntry] {
    var out: [RelEntry] = []
    guard let xml, !xml.isEmpty else {
        return out
    }
    guard let root = parseXml(xml) else {
        return out
    }
    let nodes = allChildren(root, "Relationship")
    for node in nodes {
        let id = attrValue(node, "Id")
        let target = attrValue(node, "Target")
        if !id.isEmpty && !target.isEmpty {
            out.append(RelEntry(id: id, target: target))
        }
    }
    return out
}

private func targetForRel(_ ctx: DocxContext, _ rId: String) -> String {
    if rId.isEmpty {
        return ""
    }
    for rel in ctx.rels where rel.id == rId {
        return rel.target
    }
    return ""
}

private func parseNumbering(_ xml: String, _ ctx: DocxContext) {
    guard let root = parseXml(xml) else {
        return
    }

    let abstractNodes = allChildren(root, "w:abstractNum")
    for abstractNode in abstractNodes {
        let abstractId = attrValue(abstractNode, "w:abstractNumId")
        if abstractId.isEmpty {
            continue
        }
        let lvlNodes = allChildren(abstractNode, "w:lvl")
        for lvlNode in lvlNodes {
            let ilvl = xmlLiteJSParseInt(attrValue(lvlNode, "w:ilvl"), radix: 10)
            let fmt = attrValue(firstChild(lvlNode, "w:numFmt"), "w:val")
            if let ilvl, !fmt.isEmpty {
                ctx.numLvls.append(NumberLvl(abstractId: abstractId, ilvl: ilvl, fmt: fmt))
            }
        }
    }

    let numNodes = allChildren(root, "w:num")
    for numNode in numNodes {
        let numId = attrValue(numNode, "w:numId")
        let abstractId = attrValue(firstChild(numNode, "w:abstractNumId"), "w:val")
        if !numId.isEmpty && !abstractId.isEmpty {
            ctx.numLinks.append(NumberLink(numId: numId, abstractId: abstractId))
        }
    }
}
