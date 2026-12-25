import Foundation

public let MAX_SLIDES: Int = 200

private let GUESS_TITLE_MAX_CHARS: Int = 120
private let NO_POSITION: Double = 9007199254740991

public struct PptxSlideFile: Equatable, Sendable {
    public var path: String
    public var xml: String
    public var relsXml: String?
    public var notesXml: String?

    public init(path: String, xml: String, relsXml: String? = nil, notesXml: String? = nil) {
        self.path = path
        self.xml = xml
        self.relsXml = relsXml
        self.notesXml = notesXml
    }
}

public struct PptxLayoutFile: Equatable, Sendable {
    public var path: String
    public var xml: String

    public init(path: String, xml: String) {
        self.path = path
        self.xml = xml
    }
}

public struct PptxParts: Equatable, Sendable {
    public var presentationXml: String
    public var relsXml: String?
    public var slides: [PptxSlideFile]
    public var layouts: [PptxLayoutFile]?

    public init(
        presentationXml: String,
        relsXml: String? = nil,
        slides: [PptxSlideFile],
        layouts: [PptxLayoutFile]? = nil
    ) {
        self.presentationXml = presentationXml
        self.relsXml = relsXml
        self.slides = slides
        self.layouts = layouts
    }
}

public struct PptxRel: Equatable, Sendable {
    public var id: String
    public var target: String
    public var kind: String

    public init(id: String, target: String, kind: String) {
        self.id = id
        self.target = target
        self.kind = kind
    }
}

public struct LayoutEntry: Equatable, Sendable {
    public var path: String
    public var idxs: [Int]
    public var types: [String]

    public init(path: String, idxs: [Int], types: [String]) {
        self.path = path
        self.idxs = idxs
        self.types = types
    }
}

public struct LayoutIndex: Equatable, Sendable {
    public var entries: [LayoutEntry]

    public init(entries: [LayoutEntry] = []) {
        self.entries = entries
    }
}

public struct ParaInfo: Equatable, Sendable {
    public var text: String
    public var lvl: Int
    public var bullet: Bool
    public var ordered: Bool

    public init(text: String, lvl: Int, bullet: Bool, ordered: Bool) {
        self.text = text
        self.lvl = lvl
        self.bullet = bullet
        self.ordered = ordered
    }
}

public struct BulletSpec: Equatable, Sendable {
    public var bullet: Bool
    public var ordered: Bool

    public init(bullet: Bool, ordered: Bool) {
        self.bullet = bullet
        self.ordered = ordered
    }
}

public struct ShapeRef {
    public var node: XmlNode
    public var y: Double
    public var order: Int

    public init(node: XmlNode, y: Double, order: Int) {
        self.node = node
        self.y = y
        self.order = order
    }
}

public struct SlideReadResult: Equatable, Sendable {
    public var title: String
    public var titleGuessed: Bool
    public var blocks: [DocBlock]
    public var notes: [String]

    public init(title: String, titleGuessed: Bool, blocks: [DocBlock], notes: [String]) {
        self.title = title
        self.titleGuessed = titleGuessed
        self.blocks = blocks
        self.notes = notes
    }
}

private func pptxTrim(_ s: String) -> String {
    var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    while t.hasPrefix("\u{FEFF}") { t.removeFirst() }
    while t.hasSuffix("\u{FEFF}") { t.removeLast() }
    return t
}

private func pptxNumber(_ raw: String) -> Double {
    let t = pptxTrim(raw)
    if t.isEmpty { return 0 }
    if t == "Infinity" || t == "+Infinity" { return .infinity }
    if t == "-Infinity" { return -.infinity }
    let lower = t.lowercased()
    if lower.hasPrefix("0x") {
        return Double(t) ?? .nan
    }
    for u in t.unicodeScalars {
        let v = u.value
        let isDigit = v >= 48 && v <= 57
        if isDigit || v == 43 || v == 45 || v == 46 || v == 101 || v == 69 { continue }
        return .nan
    }
    return Double(t) ?? .nan
}

private func localNameOf(_ node: XmlNode) -> String {
    guard let idx = node.name.firstIndex(of: ":") else { return node.name }
    return String(node.name[node.name.index(after: idx)...])
}

private func childrenLocal(_ node: XmlNode?, _ local: String) -> [XmlNode] {
    var out: [XmlNode] = []
    guard let node else { return out }
    for child in node.children where localNameOf(child) == local {
        out.append(child)
    }
    return out
}

private func firstLocal(_ node: XmlNode?, _ local: String) -> XmlNode? {
    guard let node else { return nil }
    for child in node.children where localNameOf(child) == local {
        return child
    }
    return nil
}

private func findLocal(_ node: XmlNode?, _ local: String) -> XmlNode? {
    guard let node else { return nil }
    for child in node.children {
        if localNameOf(child) == local {
            return child
        }
        if let deep = findLocal(child, local) {
            return deep
        }
    }
    return nil
}

public func normalizePptxTarget(_ raw: String) -> String {
    var t = pptxTrim(raw)
    if t.isEmpty { return "" }
    let lower = t.lowercased()
    if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("mailto:") {
        return ""
    }
    if t.hasPrefix("/") {
        t = String(t.dropFirst())
        if t.hasPrefix("ppt/") {
            t = String(t.dropFirst(4))
        }
    }
    while t.hasPrefix("../") {
        t = String(t.dropFirst(3))
    }
    return t
}

public func parsePptxRels(_ xml: String? = nil) -> [PptxRel] {
    var out: [PptxRel] = []
    guard let xml, !xml.isEmpty else { return out }
    guard let root = parseXml(xml) else { return out }
    let nodes = childrenLocal(root, "Relationship")
    for node in nodes {
        let id = attrValue(node, "Id")
        if id.isEmpty { continue }
        let typeRaw = attrValue(node, "Type")
        let kind: String
        if let slash = typeRaw.range(of: "/", options: .backwards) {
            kind = String(typeRaw[slash.upperBound...])
        } else {
            kind = typeRaw
        }
        let target = normalizePptxTarget(attrValue(node, "Target"))
        if target.isEmpty { continue }
        out.append(PptxRel(id: id, target: target, kind: kind))
    }
    return out
}

private func targetOfRel(_ rels: [PptxRel], _ id: String) -> String {
    if id.isEmpty { return "" }
    for rel in rels where rel.id == id {
        return rel.target
    }
    return ""
}

private func targetOfKind(_ rels: [PptxRel], _ kind: String) -> String {
    for rel in rels where rel.kind == kind {
        return rel.target
    }
    return ""
}

public func parseSlideRefs(_ presentationXml: String) -> [String] {
    var out: [String] = []
    guard let root = parseXml(presentationXml) else { return out }
    guard let list = findLocal(root, "sldIdLst") else { return out }
    let nodes = childrenLocal(list, "sldId")
    for node in nodes {
        let rid = attrValue(node, "r:id")
        if !rid.isEmpty {
            out.append(rid)
        }
    }
    return out
}

public func parseSlideHeight(_ presentationXml: String) -> Double {
    guard let root = parseXml(presentationXml) else { return 0 }
    guard let sz = findLocal(root, "sldSz") else { return 0 }
    let cy = pptxNumber(attrValue(sz, "cy"))
    return cy.isNaN ? 0 : cy
}

public func buildLayoutIndex(_ layouts: [PptxLayoutFile]? = nil) -> LayoutIndex {
    var entries: [LayoutEntry] = []
    if let layouts {
        for layout in layouts {
            guard let root = parseXml(layout.xml) else { continue }
            var idxs: [Int] = []
            var types: [String] = []
            collectPlaceholders(root, &idxs, &types)
            if !idxs.isEmpty {
                entries.append(LayoutEntry(
                    path: normalizePptxTarget(layout.path),
                    idxs: idxs,
                    types: types
                ))
            }
        }
    }
    return LayoutIndex(entries: entries)
}

private func collectPlaceholders(_ node: XmlNode, _ idxs: inout [Int], _ types: inout [String]) {
    for child in node.children {
        if localNameOf(child) == "ph" {
            let type = attrValue(child, "type")
            let idxRaw = attrValue(child, "idx")
            if !type.isEmpty && !idxRaw.isEmpty {
                let idx = pptxNumber(idxRaw)
                if !idx.isNaN && idx.isFinite && idx == idx.rounded(.towardZero)
                    && idx >= Double(Int.min) && idx <= Double(Int.max) {
                    idxs.append(Int(idx))
                    types.append(type)
                }
            }
            continue
        }
        collectPlaceholders(child, &idxs, &types)
    }
}

public func layoutTypeOf(_ index: LayoutIndex, _ layoutPath: String, _ idx: Int) -> String {
    for entry in index.entries {
        if entry.path != layoutPath { continue }
        for k in 0..<entry.idxs.count where entry.idxs[k] == idx {
            return entry.types[k]
        }
    }
    return ""
}

public func bulletSpecOf(_ pPr: XmlNode?, _ defaultBullet: Bool) -> BulletSpec {
    guard let pPr else {
        return BulletSpec(bullet: defaultBullet, ordered: false)
    }
    if firstLocal(pPr, "buNone") != nil {
        return BulletSpec(bullet: false, ordered: false)
    }
    if firstLocal(pPr, "buAutoNum") != nil {
        return BulletSpec(bullet: true, ordered: true)
    }
    if firstLocal(pPr, "buChar") != nil {
        return BulletSpec(bullet: true, ordered: false)
    }
    if firstLocal(pPr, "buBlip") != nil {
        return BulletSpec(bullet: true, ordered: false)
    }
    return BulletSpec(bullet: defaultBullet, ordered: false)
}

public func paragraphText(_ p: XmlNode) -> String {
    var out = ""
    for child in p.children {
        let name = localNameOf(child)
        if name == "r" {
            let ts = childrenLocal(child, "t")
            for t in ts {
                out += t.text
            }
        } else if name == "br" {
            out += " "
        }
    }
    return cleanText(out)
}

public func cleanText(_ text: String) -> String {
    var out = text
    out = out.replacingOccurrences(of: "\u{3000}", with: " ")
    out = out.replacingOccurrences(of: "\r\n", with: " ")
    out = out.replacingOccurrences(of: "\r", with: " ")
    out = out.replacingOccurrences(of: "\n", with: " ")
    out = out.replacingOccurrences(of: "\t", with: " ")
    var collapsed = ""
    var lastWasSpace = false
    for ch in out {
        if ch == " " {
            if !lastWasSpace {
                collapsed.append(" ")
            }
            lastWasSpace = true
        } else {
            collapsed.append(ch)
            lastWasSpace = false
        }
    }
    return pptxTrim(collapsed)
}

public func readParagraphs(_ txBody: XmlNode, _ defaultBullet: Bool) -> [ParaInfo] {
    var out: [ParaInfo] = []
    let paras = childrenLocal(txBody, "p")
    for para in paras {
        let text = paragraphText(para)
        if text.isEmpty { continue }
        let pPr = firstLocal(para, "pPr")
        var lvl = 0
        if let pPr {
            let raw = attrValue(pPr, "lvl")
            if !raw.isEmpty {
                let n = pptxNumber(raw)
                if !n.isNaN && n >= 0 {
                    if n >= 1_000_000_000 {
                        lvl = 1_000_000_000
                    } else {
                        lvl = Int(floor(n))
                    }
                }
            }
        }
        let spec = bulletSpecOf(pPr, defaultBullet)
        out.append(ParaInfo(text: text, lvl: lvl, bullet: spec.bullet, ordered: spec.ordered))
    }
    return out
}

public func paragraphsToBlocks(_ paras: [ParaInfo], _ origin: BlockOrigin) -> [DocBlock] {
    var out: [DocBlock] = []
    var i = 0
    while i < paras.count {
        if !paras[i].bullet {
            out.append(makeParagraph(inlines: plainToInlines(paras[i].text), origin: origin))
            i += 1
            continue
        }
        var j = i
        while j < paras.count && paras[j].bullet {
            j += 1
        }
        let group = Array(paras[i..<j])
        if group.count == 1 {
            out.append(makeParagraph(inlines: plainToInlines(group[0].text), origin: origin))
        } else {
            out.append(bulletListOf(group, origin))
        }
        i = j
    }
    return out
}

private final class ListItemBuilder {
    var inlines: [DocInline]
    var children: [ListItemBuilder] = []

    init(inlines: [DocInline]) {
        self.inlines = inlines
    }

    func build() -> DocListItem {
        DocListItem(inlines: inlines, children: children.map { $0.build() }, task: .notTask)
    }
}

public func bulletListOf(_ group: [ParaInfo], _ origin: BlockOrigin) -> DocBlock {
    var items: [ListItemBuilder] = []
    var lastAtLevel: [ListItemBuilder] = []
    let ordered = group.isEmpty ? false : group[0].ordered

    for para in group {
        var lvl = para.lvl
        if lvl < 0 { lvl = 0 }
        if lvl > lastAtLevel.count {
            lvl = lastAtLevel.count
        }
        let item = ListItemBuilder(inlines: plainToInlines(para.text))
        if lvl == 0 {
            items.append(item)
            lastAtLevel = [item]
        } else {
            let parent = lastAtLevel[lvl - 1]
            parent.children.append(item)
            lastAtLevel = Array(lastAtLevel.prefix(lvl)) + [item]
        }
    }
    return makeList(ordered: ordered, items: items.map { $0.build() }, origin: origin)
}

public func offsetYOf(_ node: XmlNode) -> Double {
    guard let xfrm = findLocal(node, "xfrm") else { return NO_POSITION }
    guard let off = firstLocal(xfrm, "off") else { return NO_POSITION }
    let raw = attrValue(off, "y")
    if raw.isEmpty { return NO_POSITION }
    let y = pptxNumber(raw)
    return y.isNaN ? NO_POSITION : y
}

@discardableResult
public func collectShapes(_ container: XmlNode, _ out: inout [ShapeRef], _ startOrder: Int) -> Int {
    var order = startOrder
    for child in container.children {
        let name = localNameOf(child)
        if name == "sp" || name == "graphicFrame" || name == "pic" {
            out.append(ShapeRef(node: child, y: offsetYOf(child), order: order))
            order += 1
            continue
        }
        if name == "grpSp" {
            let groupY = offsetYOf(child)
            var inner: [ShapeRef] = []
            collectShapes(child, &inner, 0)
            for k in 0..<inner.count {
                out.append(ShapeRef(node: inner[k].node, y: groupY, order: order))
                order += 1
            }
        }
    }
    return order
}

private func sortShapes(_ shapes: inout [ShapeRef]) {
    shapes.sort { a, b in
        if a.y != b.y {
            return a.y < b.y
        }
        return a.order < b.order
    }
}

private func placeholderOf(_ node: XmlNode) -> XmlNode? {
    findLocal(node, "ph")
}

private func resolvePhType(_ ph: XmlNode, _ index: LayoutIndex, _ layoutPath: String) -> String {
    let direct = attrValue(ph, "type")
    if !direct.isEmpty { return direct }
    let idxRaw = attrValue(ph, "idx")
    if idxRaw.isEmpty { return "" }
    let idx = pptxNumber(idxRaw)
    if idx.isNaN || !idx.isFinite || idx != idx.rounded(.towardZero)
        || idx < Double(Int.min) || idx > Double(Int.max) {
        return ""
    }
    return layoutTypeOf(index, layoutPath, Int(idx))
}

public func isNoisePlaceholder(_ phType: String) -> Bool {
    phType == "sldNum" || phType == "dt" || phType == "ftr" || phType == "hdr" || phType == "sldImg"
}

private func paragraphsJoined(_ txBody: XmlNode?) -> String {
    guard let txBody else { return "" }
    let paras = childrenLocal(txBody, "p")
    var out = ""
    for para in paras {
        let t = paragraphText(para)
        if t.isEmpty { continue }
        out = out.isEmpty ? t : out + " " + t
    }
    return out
}

private func shapeText(_ node: XmlNode) -> String {
    let txBody = firstLocal(node, "txBody")
    return paragraphsJoined(txBody)
}

private func imageOf(_ node: XmlNode, _ rels: [PptxRel], _ origin: BlockOrigin) -> DocBlock {
    let cNvPr = findLocal(node, "cNvPr")
    var alt = pptxTrim(attrValue(cNvPr, "descr"))
    if alt.isEmpty {
        alt = pptxTrim(attrValue(cNvPr, "title"))
    }
    let blip = findLocal(node, "blip")
    let rid = blip != nil ? attrValue(blip, "r:embed") : ""
    var src = targetOfRel(rels, rid)
    if src.isEmpty {
        let name = pptxTrim(attrValue(cNvPr, "name"))
        src = name.isEmpty ? "media/image" : "media/" + name
    }
    return makeImage(src: src, alt: alt, origin: origin)
}

public func cellTextOf(_ tc: XmlNode) -> String {
    paragraphsJoined(firstLocal(tc, "txBody"))
}

public func tableOf(_ tbl: XmlNode, _ origin: BlockOrigin) -> DocBlock? {
    let trs = childrenLocal(tbl, "tr")
    var rows: [[String]] = []
    for tr in trs {
        let tcs = childrenLocal(tr, "tc")
        var cells: [String] = []
        for tc in tcs {
            let text = cellTextOf(tc)
            var span = 1
            let raw = attrValue(tc, "gridSpan")
            if !raw.isEmpty {
                let n = pptxNumber(raw)
                if !n.isNaN && n > 1 && n.isFinite && n < 1_000_000 {
                    span = Int(floor(n))
                }
            }
            cells.append(text)
            if span > 1 {
                for _ in 1..<span {
                    cells.append("")
                }
            }
        }
        rows.append(cells)
    }
    if rows.isEmpty { return nil }

    var cols = 0
    for row in rows where row.count > cols {
        cols = row.count
    }
    if cols == 0 { return nil }
    for r in 0..<rows.count {
        while rows[r].count < cols {
            rows[r].append("")
        }
    }

    let header = rows[0]
    let body = rows.count > 1 ? Array(rows.dropFirst()) : []
    return makeTable(header: header, rows: body, aligns: [], origin: origin)
}

private func emptySlideResult() -> SlideReadResult {
    SlideReadResult(title: "", titleGuessed: false, blocks: [], notes: [])
}

private func looksLikeParagraphCluster(_ node: XmlNode) -> Bool {
    guard let txBody = firstLocal(node, "txBody") else { return true }
    let paras = childrenLocal(txBody, "p")
    var nonEmpty = 0
    for para in paras {
        if paragraphText(para).isEmpty { continue }
        nonEmpty += 1
        let pPr = firstLocal(para, "pPr")
        if pPr == nil { continue }
        if firstLocal(pPr, "buChar") != nil || firstLocal(pPr, "buAutoNum") != nil {
            return true
        }
    }
    return nonEmpty > 2
}

private func pickTitle(
    _ shapes: [ShapeRef],
    _ index: LayoutIndex,
    _ layoutPath: String,
    _ pageHeight: Double
) -> Int {
    for i in 0..<shapes.count {
        guard let ph = placeholderOf(shapes[i].node) else { continue }
        let t = resolvePhType(ph, index, layoutPath)
        if t != "title" && t != "ctrTitle" { continue }
        if !shapeText(shapes[i].node).isEmpty {
            return i
        }
    }

    if shapes.count < 2 { return -1 }
    var best = -1
    var bestY = NO_POSITION
    for i in 0..<shapes.count {
        if placeholderOf(shapes[i].node) != nil { continue }
        if localNameOf(shapes[i].node) != "sp" { continue }
        let txt = shapeText(shapes[i].node)
        let txtLen = txt.utf16.count
        if txtLen == 0 || txtLen > GUESS_TITLE_MAX_CHARS { continue }
        if looksLikeParagraphCluster(shapes[i].node) { continue }
        if pageHeight > 0 && shapes[i].y > pageHeight * 0.4 { continue }
        if shapes[i].y < bestY {
            bestY = shapes[i].y
            best = i
        }
    }
    return best
}

private func shapeToBlocks(_ node: XmlNode, _ rels: [PptxRel], _ origin: BlockOrigin) -> [DocBlock] {
    let name = localNameOf(node)
    if name == "pic" {
        return [imageOf(node, rels, origin)]
    }
    if name == "graphicFrame" {
        if let tbl = findLocal(node, "tbl") {
            if let block = tableOf(tbl, origin) {
                return [block]
            }
            return []
        }
        let data = findLocal(node, "graphicData")
        let uri = data != nil ? attrValue(data, "uri").lowercased() : ""
        if uri.contains("chart") {
            return [makeParagraph(inlines: plainToInlines("（本页有一张图表，没能转成文字）"), origin: origin)]
        }
        if uri.contains("diagram") {
            return [makeParagraph(inlines: plainToInlines("（本页有一张 SmartArt 图示，没能转成文字）"), origin: origin)]
        }
        return []
    }
    if name == "sp" {
        guard let txBody = firstLocal(node, "txBody") else { return [] }
        return paragraphsToBlocks(readParagraphs(txBody, true), origin)
    }
    return []
}

public func readSlideContent(
    _ slide: PptxSlideFile,
    _ layoutIndex: LayoutIndex,
    _ pageHeight: Double,
    _ page: Int
) -> SlideReadResult {
    guard let root = parseXml(slide.xml) else { return emptySlideResult() }
    let tree: XmlNode?
    if let cSld = findLocal(root, "cSld") {
        tree = firstLocal(cSld, "spTree")
    } else {
        tree = findLocal(root, "spTree")
    }
    guard let tree else { return emptySlideResult() }

    var shapes: [ShapeRef] = []
    collectShapes(tree, &shapes, 0)
    sortShapes(&shapes)

    let rels = parsePptxRels(slide.relsXml)
    let layoutPath = targetOfKind(rels, "slideLayout")

    let origin = BlockOrigin(from: "pptx", page: page, index: page - 1)
    let titleAt = pickTitle(shapes, layoutIndex, layoutPath, pageHeight)

    var title = ""
    if titleAt >= 0 {
        title = shapeText(shapes[titleAt].node)
    }
    let guessed = titleAt >= 0 && placeholderOf(shapes[titleAt].node) == nil

    var blocks: [DocBlock] = []
    for i in 0..<shapes.count {
        if i == titleAt { continue }
        if let ph = placeholderOf(shapes[i].node),
           isNoisePlaceholder(resolvePhType(ph, layoutIndex, layoutPath)) {
            continue
        }
        let produced = shapeToBlocks(shapes[i].node, rels, origin)
        blocks.append(contentsOf: produced)
    }

    return SlideReadResult(
        title: title,
        titleGuessed: guessed,
        blocks: blocks,
        notes: extractNoteParagraphs(slide.notesXml)
    )
}

public func extractNoteParagraphs(_ notesXml: String? = nil) -> [String] {
    var out: [String] = []
    guard let notesXml, !notesXml.isEmpty else { return out }
    guard let root = parseXml(notesXml) else { return out }
    guard let tree = findLocal(root, "spTree") else { return out }
    var shapes: [ShapeRef] = []
    collectShapes(tree, &shapes, 0)
    for shape in shapes {
        guard let ph = placeholderOf(shape.node), attrValue(ph, "type") == "body" else { continue }
        guard let txBody = firstLocal(shape.node, "txBody") else { continue }
        let paras = readParagraphs(txBody, false)
        for para in paras {
            if isNoisyNote(para.text) { continue }
            out.append(para.text)
        }
    }
    return out
}

private func isNoisyNote(_ text: String) -> Bool {
    let t = pptxTrim(text)
    if t.utf16.count < 2 { return true }
    for scalar in t.unicodeScalars {
        let v = scalar.value
        if v >= 48 && v <= 57 { continue }
        if v == 47 || v == 45 || v == 46 || v == 58 { continue }
        if scalar == "\u{FEFF}" || scalar == "\u{00A0}" || scalar == "\u{3000}" { continue }
        if CharacterSet.whitespacesAndNewlines.contains(scalar) { continue }
        return false
    }
    return true
}

private func orderSlides(_ refs: [String], _ rels: [PptxRel], _ slides: [PptxSlideFile]) -> [PptxSlideFile] {
    if refs.isEmpty { return slides }
    var used = Array(repeating: false, count: slides.count)
    var out: [PptxSlideFile] = []

    for i in 0..<refs.count {
        let target = targetOfRel(rels, refs[i])
        var found = -1
        if !target.isEmpty {
            for k in 0..<slides.count where !used[k] && normalizePptxTarget(slides[k].path) == target {
                found = k
                break
            }
        }
        if found < 0 && i < slides.count && !used[i] {
            found = i
        }
        if found < 0 { continue }
        used[found] = true
        out.append(slides[found])
    }

    if out.isEmpty { return slides }
    for k in 0..<slides.count where !used[k] {
        out.append(slides[k])
    }
    return out
}

public func readPptx(_ parts: PptxParts, _ sourceName: String) -> DocDocument {
    let rels = parsePptxRels(parts.relsXml)
    let refs = parseSlideRefs(parts.presentationXml)
    let pageHeight = parseSlideHeight(parts.presentationXml)
    let layoutIndex = buildLayoutIndex(parts.layouts)
    let ordered = orderSlides(refs, rels, parts.slides)

    var blocks: [DocBlock] = []
    var inferred = false
    var h1Used = false

    let total = ordered.count
    for i in 0..<total {
        if i >= MAX_SLIDES {
            blocks.append(makeParagraph(inlines: plainToInlines(
                "（这份演示文稿共 \(total) 页，只转了前 \(MAX_SLIDES) 页）"
            )))
            break
        }
        let page = i + 1
        let result = readSlideContent(ordered[i], layoutIndex, pageHeight, page)
        if result.titleGuessed {
            inferred = true
        }
        let origin = BlockOrigin(from: "pptx", page: page, index: i)

        if !result.title.isEmpty {
            let level = h1Used ? 2 : 1
            h1Used = true
            blocks.append(makeHeading(level: level, inlines: plainToInlines(result.title), origin: origin))
        }
        blocks.append(contentsOf: result.blocks)
        if !result.notes.isEmpty {
            let label: [DocInline] = [DocInline(kind: .bold, text: "备注")]
            var inner: [DocBlock] = [makeParagraph(inlines: label)]
            for note in result.notes {
                inner.append(makeParagraph(inlines: plainToInlines(note)))
            }
            blocks.append(makeQuote(children: inner, origin: origin))
        }
    }

    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: "pptx",
        structureInferred: inferred
    )
}
