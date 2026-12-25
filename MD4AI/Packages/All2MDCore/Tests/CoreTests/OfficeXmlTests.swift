import Foundation
import All2MDCore

// ── Docx fixtures (ported from test/fixtures/docxfixtures.ts) ────────

private let docxNS = [
    "xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"",
    "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"",
    "xmlns:wp=\"http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing\"",
    "xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\"",
    "xmlns:pic=\"http://schemas.openxmlformats.org/drawingml/2006/picture\"",
    "xmlns:v=\"urn:schemas-microsoft-com:vml\"",
    "xmlns:o=\"urn:schemas-microsoft-com:office:office\""
].joined(separator: " ")

private func wrapDoc(_ bodyXml: String) -> String {
    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" +
        "<w:document " + docxNS + "><w:body>" + bodyXml + "</w:body></w:document>"
}

private func runRaw(_ inner: String, _ rPr: String? = nil) -> String {
    let pr = rPr != nil ? "<w:rPr>" + rPr! + "</w:rPr>" : ""
    return "<w:r>" + pr + inner + "</w:r>"
}

private func run(_ text: String, _ rPr: String? = nil, space: Bool = true) -> String {
    let attr = space ? " xml:space=\"preserve\"" : ""
    return runRaw("<w:t" + attr + ">" + text + "</w:t>", rPr)
}

private func p(_ text: String) -> String {
    "<w:p>" + run(text) + "</w:p>"
}

private func pRaw(_ inner: String, _ pPr: String? = nil) -> String {
    let pr = pPr != nil ? "<w:pPr>" + pPr! + "</w:pPr>" : ""
    return "<w:p>" + pr + inner + "</w:p>"
}

private func pEmpty() -> String {
    "<w:p/>"
}

private func heading(_ text: String, _ level: Int) -> String {
    pRaw(run(text), "<w:pStyle w:val=\"Heading\(level)\"/>")
}

private func headingByOutline(_ text: String, _ zeroBasedLevel: Int) -> String {
    pRaw(run(text), "<w:outlineLvl w:val=\"\(zeroBasedLevel)\"/>")
}

private func headingByChineseStyle(_ text: String, _ level: Int) -> String {
    pRaw(run(text), "<w:pStyle w:val=\"标题 \(level)\"/>")
}

private func bold(_ text: String) -> String {
    run(text, "<w:b/>")
}

private func italic(_ text: String) -> String {
    run(text, "<w:i/>")
}

private func notBold(_ text: String) -> String {
    run(text, "<w:b w:val=\"0\"/>")
}

private func listItem(_ text: String, _ numId: String, _ ilvl: Int = 0) -> String {
    pRaw(run(text), "<w:numPr><w:ilvl w:val=\"\(ilvl)\"/><w:numId w:val=\"\(numId)\"/></w:numPr>")
}

private func hyperlinkPara(_ text: String, _ rId: String) -> String {
    pRaw("<w:hyperlink r:id=\"\(rId)\">" + run(text) + "</w:hyperlink>")
}

private func tc(_ text: String) -> String {
    "<w:tc><w:p>" + run(text) + "</w:p></w:tc>"
}

private func tcSpan(_ text: String, _ span: Int) -> String {
    "<w:tc><w:tcPr><w:gridSpan w:val=\"\(span)\"/></w:tcPr><w:p>" + run(text) + "</w:p></w:tc>"
}

private func tcVMergeStart(_ text: String) -> String {
    "<w:tc><w:tcPr><w:vMerge w:val=\"restart\"/></w:tcPr><w:p>" + run(text) + "</w:p></w:tc>"
}

private func tcVMergeContinue() -> String {
    "<w:tc><w:tcPr><w:vMerge/></w:tcPr><w:p/></w:tc>"
}

private func tr(_ cells: String) -> String {
    "<w:tr>" + cells + "</w:tr>"
}

private func tbl(_ rows: String) -> String {
    "<w:tbl><w:tblPr/>" + rows + "</w:tbl>"
}

private func drawingPara(_ rId: String, _ alt: String, _ name: String = "图片 1") -> String {
    let descr = !alt.isEmpty ? " descr=\"\(alt)\"" : ""
    return pRaw("<w:r><w:drawing><wp:inline>" +
        "<wp:docPr id=\"1\" name=\"\(name)\"\(descr)/>" +
        "<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/picture\">" +
        "<pic:pic><pic:blipFill><a:blip r:embed=\"\(rId)\"/></pic:blipFill></pic:pic>" +
        "</a:graphicData></a:graphic>" +
        "</wp:inline></w:drawing></w:r>")
}

private func pictPara(_ rId: String, _ alt: String) -> String {
    pRaw("<w:r><w:pict><v:shape alt=\"\(alt)\">" +
        "<v:imagedata r:id=\"\(rId)\"/>" +
        "</v:shape></w:pict></w:r>")
}

private func sdt(_ inner: String) -> String {
    "<w:sdt><w:sdtPr/><w:sdtContent>" + inner + "</w:sdtContent></w:sdt>"
}

private func revisionInsert(_ text: String) -> String {
    pRaw("<w:ins w:id=\"1\" w:author=\"a\"><w:r><w:t>\(text)</w:t></w:r></w:ins>")
}

private func revisionDelete(_ text: String) -> String {
    pRaw("<w:del w:id=\"2\" w:author=\"a\"><w:r><w:delText>\(text)</w:delText></w:r></w:del>" +
        run("保留的文字"))
}

private func fieldPara(_ visibleText: String) -> String {
    pRaw("<w:r><w:fldChar w:fldCharType=\"begin\"/></w:r>" +
        "<w:r><w:instrText xml:space=\"preserve\"> PAGE \\* MERGEFORMAT </w:instrText></w:r>" +
        "<w:r><w:fldChar w:fldCharType=\"separate\"/></w:r>" +
        run(visibleText) +
        "<w:r><w:fldChar w:fldCharType=\"end\"/></w:r>")
}

private func relsXml(_ entries: [String]) -> String {
    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" +
        "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">" +
        entries.joined() + "</Relationships>"
}

private func rel(_ id: String, _ target: String) -> String {
    "<Relationship Id=\"\(id)\" Type=\"x\" Target=\"\(target)\"/>"
}

private func numberingXml(_ bullets: [Bool]) -> String {
    var abstracts: [String] = []
    var nums: [String] = []
    for (i, isBullet) in bullets.enumerated() {
        let fmt = isBullet ? "bullet" : "decimal"
        abstracts.append("<w:abstractNum w:abstractNumId=\"\(i)\">" +
            "<w:lvl w:ilvl=\"0\"><w:numFmt w:val=\"\(fmt)\"/></w:lvl>" +
            "<w:lvl w:ilvl=\"1\"><w:numFmt w:val=\"\(fmt)\"/></w:lvl>" +
            "<w:lvl w:ilvl=\"2\"><w:numFmt w:val=\"\(fmt)\"/></w:lvl>" +
            "</w:abstractNum>")
        nums.append("<w:num w:numId=\"\(i + 1)\">" +
            "<w:abstractNumId w:val=\"\(i)\"/></w:num>")
    }
    return "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>" +
        "<w:numbering " + docxNS + ">" + abstracts.joined() + nums.joined() + "</w:numbering>"
}

// ── Docx test helpers ───────────────────────────────────────────────

private func docxParts(_ body: String) -> DocxParts {
    DocxParts(documentXml: wrapDoc(body))
}

@MainActor
private func docxFirstBlock(_ doc: DocDocument, _ testName: String) -> DocBlock? {
    if doc.blocks.isEmpty {
        TestRunner.check(false, "\(testName): 期望至少产出一个块")
        return nil
    }
    return doc.blocks[0]
}

private func docxHeadings(_ doc: DocDocument) -> [String] {
    var out: [String] = []
    for block in doc.blocks where block.kind == .heading {
        let level = block.level ?? 0
        let text = inlineToText(block.inlines ?? [])
        out.append("h\(level):\(text)")
    }
    return out
}

private func collectAllInlineText(_ doc: DocDocument) -> String {
    var all = ""
    for block in doc.blocks {
        for inline in block.inlines ?? [] {
            all += inline.text
        }
    }
    return all
}

// ── Tests ───────────────────────────────────────────────────────────

@MainActor
func runOfficeXmlTests() {
    print("[XmlLite]")

    // ── 基本解析 ─────────────────────────────────────────────────────

    do {
        let root = parseXml("<w:p w:val=\"1\"><w:t>你好</w:t></w:p>")
        TestRunner.check(root != nil, "parseXml: 元素、属性、文本 · root not nil")
        TestRunner.equal(root?.name ?? "", "w:p", "parseXml: 元素、属性、文本 · name")
        TestRunner.equal(attrValue(root, "w:val"), "1", "parseXml: 元素、属性、文本 · attr")
        TestRunner.equal(root?.children.count ?? -1, 1, "parseXml: 元素、属性、文本 · children")
        let child = root?.children.first
        TestRunner.equal(child?.name ?? "", "w:t", "parseXml: 元素、属性、文本 · child name")
        TestRunner.equal(child?.text ?? "", "你好", "parseXml: 元素、属性、文本 · child text")
    }

    do {
        let xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?><!-- 这是注释 --><w:body><w:p/></w:body>"
        let root = parseXml(xml)
        TestRunner.equal(root?.name ?? "", "w:body", "parseXml: XML 声明与注释被跳过 · name")
        TestRunner.equal(root?.children.count ?? -1, 1, "parseXml: XML 声明与注释被跳过 · children")
    }

    do {
        let root = parseXml("<w:p><w:br/><w:t>x</w:t></w:p>")
        TestRunner.equal(root?.children.count ?? -1, 2, "parseXml: 自闭合元素挂成子节点但不进栈 · children")
        TestRunner.equal(root?.children.first?.name ?? "", "w:br", "parseXml: 自闭合元素挂成子节点但不进栈 · child0")
        TestRunner.equal(root?.children.last?.text ?? "", "x", "parseXml: 自闭合元素挂成子节点但不进栈 · child1")
    }

    do {
        let root = parseXml("<w:p w:val='abc'/>")
        TestRunner.equal(attrValue(root, "w:val"), "abc", "parseXml: 单引号属性也能读")
    }

    do {
        let root = parseXml("<w:p w:val=\"a>b\"/>")
        TestRunner.equal(attrValue(root, "w:val"), "a>b", "parseXml: 属性值里含 > 不会提前截断")
    }

    do {
        let root = parseXml("<w:p w:val=\"a/b\"><w:t>t</w:t></w:p>")
        TestRunner.equal(attrValue(root, "w:val"), "a/b", "parseXml: 尖括号里的 / 不会当成自闭合 · val")
        TestRunner.equal(root?.children.count ?? -1, 1, "parseXml: 尖括号里的 / 不会当成自闭合 · children")
    }

    do {
        let root = parseXml("<a><b><c>1</c></b><d>2</d></a>")
        TestRunner.equal(root?.children.count ?? -1, 2, "parseXml: 嵌套结构与兄弟顺序 · children")
        TestRunner.equal(root?.children.first?.name ?? "", "b", "parseXml: 嵌套结构与兄弟顺序 · child0")
        TestRunner.equal(root?.children.last?.name ?? "", "d", "parseXml: 嵌套结构与兄弟顺序 · child1")
        TestRunner.equal(findDescendant(root, "c")?.text ?? "", "1", "parseXml: 嵌套结构与兄弟顺序 · descendant")
    }

    do {
        let root = parseXml("<a/><b/>")
        TestRunner.equal(root?.name ?? "", "a", "parseXml: 只取第一个根元素")
    }

    do {
        TestRunner.equal(parseXml("") == nil, true, "parseXml: 空输入返回 null")
    }

    do {
        let root = parseXml("<a><b>text")
        TestRunner.check(root != nil, "parseXml: 畸形标签不崩、不卡死 · root not nil")
        TestRunner.equal(root?.name ?? "", "a", "parseXml: 畸形标签不崩、不卡死 · name")
    }

    do {
        let root = parseXml("<a><![CDATA[<b>&amp;</b>]]></a>")
        TestRunner.equal(root?.text ?? "", "<b>&amp;</b>", "parseXml: CDATA 内容原样保留且不解码实体")
    }

    do {
        let root = parseXml("<!DOCTYPE foo><a>x</a>")
        TestRunner.equal(root?.name ?? "", "a", "parseXml: DOCTYPE 被跳过 · name")
        TestRunner.equal(root?.text ?? "", "x", "parseXml: DOCTYPE 被跳过 · text")
    }

    // ── 文本保留 ─────────────────────────────────────────────────────

    do {
        let root = parseXml("<w:t xml:space=\"preserve\"> 前后都有空格 </w:t>")
        TestRunner.equal(root?.text ?? "", " 前后都有空格 ", "parseXml: 文本里的空格原样保留（不 trim）")
    }

    do {
        let root = parseXml("<a>甲<!-- 注释 -->乙</a>")
        TestRunner.equal(root?.text ?? "", "甲乙", "parseXml: 一个元素的直属文本会累加多个片段")
    }

    // ── 实体 ─────────────────────────────────────────────────────────

    do {
        TestRunner.equal(decodeEntities("&lt;&gt;&amp;&quot;&apos;"), "<>&\"'", "decodeEntities: 五类命名实体")
    }

    do {
        TestRunner.equal(decodeEntities("a&nbsp;b"), "a b", "decodeEntities: nbsp 变成普通空格")
    }

    do {
        TestRunner.equal(decodeEntities("&#65;&#x42;"), "AB", "decodeEntities: 十进制与十六进制数字实体")
    }

    do {
        let s = decodeEntities("&#x1F600;")
        TestRunner.equal(s.utf16.count, 2, "decodeEntities: 辅助平面字符（emoji）走代理对 · utf16 length")
        TestRunner.equal(s, "\u{1F600}", "decodeEntities: 辅助平面字符（emoji）走代理对 · value")
    }

    do {
        TestRunner.equal(decodeEntities("&foo;"), "&foo;", "decodeEntities: 未知实体原样保留")
    }

    do {
        TestRunner.equal(decodeEntities("a & b"), "a & b", "decodeEntities: 裸 & 不被吃掉")
    }

    do {
        TestRunner.equal(decodeEntities("纯文本"), "纯文本", "decodeEntities: 没有 & 时原样返回")
    }

    // ── 查询工具 ─────────────────────────────────────────────────────

    do {
        let root = parseXml("<a><b>1</b><c/><b>2</b></a>")
        TestRunner.equal(firstChild(root, "b")?.text ?? "", "1", "firstChild / allChildren: 按名字取直接子元素 · first")
        TestRunner.equal(allChildren(root, "b").count, 2, "firstChild / allChildren: 按名字取直接子元素 · all")
        TestRunner.equal(allChildren(root, "zzz").count, 0, "firstChild / allChildren: 按名字取直接子元素 · none")
    }

    do {
        TestRunner.check(firstChild(nil, "b") == nil, "firstChild: 传 undefined 返回 null（读入器里到处传可选值）")
    }

    do {
        let root = parseXml("<a x=\"1\"/>")
        TestRunner.equal(attrValue(root, "y"), "", "attrValue: 属性不存在返回空串 · missing")
        TestRunner.equal(attrValue(nil, "x"), "", "attrValue: 属性不存在返回空串 · nil node")
    }

    do {
        let root = parseXml("<a x=\"1\"><b/></a>")
        TestRunner.equal(hasAttr(root, "x"), true, "hasAttr / hasChild · hasAttr x")
        TestRunner.equal(hasAttr(root, "y"), false, "hasAttr / hasChild · hasAttr y")
        TestRunner.equal(hasChild(root, "b"), true, "hasAttr / hasChild · hasChild b")
        TestRunner.equal(hasChild(root, "c"), false, "hasAttr / hasChild · hasChild c")
    }

    do {
        let root = parseXml("<a>1<b>2<c>3</c></b></a>")
        TestRunner.equal(deepText(root), "123", "deepText: 递归拼出全部文本")
    }

    do {
        let root = parseXml("<a><b><c><d>x</d></c></b></a>")
        TestRunner.equal(findDescendant(root, "d")?.text ?? "", "x", "findDescendant: 找后代，含被其它元素包住的情况 · d")
        TestRunner.check(findDescendant(root, "zzz") == nil, "findDescendant: 找后代，含被其它元素包住的情况 · zzz")
    }

    do {
        let root = parseXml("<a><b/></a>")
        TestRunner.check(findDescendant(root, "a") == nil, "findDescendant: 不含自己")
    }

    // ── 畸形闭合标签 ─────────────────────────────────────────────────

    do {
        let xml = "<w:body><w:p><w:r><w:rPr><w:b/><w:t>A</w:t></w:r></w:p>" +
            "<w:p><w:r><w:t>B</w:t></w:r></w:p></w:body>"
        let root = parseXml(xml)
        TestRunner.check(root != nil, "parseXml: 漏一个闭合只影响自己那层 · root not nil")
        TestRunner.equal(root?.children.count ?? -1, 2, "parseXml: 漏一个闭合只影响自己那层 · children")
        TestRunner.equal(root?.children.first?.name ?? "", "w:p", "parseXml: 漏一个闭合只影响自己那层 · child0")
        TestRunner.equal(root?.children.last?.name ?? "", "w:p", "parseXml: 漏一个闭合只影响自己那层 · child1")
    }

    do {
        let xml = "<w:body><w:p><w:r><w:t>A</w:t></w:r></w:r></w:p><w:p/></w:body>"
        let root = parseXml(xml)
        TestRunner.check(root != nil, "parseXml: 多余的闭合标签被忽略 · root not nil")
        TestRunner.equal(root?.children.count ?? -1, 2, "parseXml: 多余的闭合标签被忽略 · children")
        TestRunner.equal(root?.children.last?.name ?? "", "w:p", "parseXml: 多余的闭合标签被忽略 · child1")
    }

    print("[DocxReader]")

    // ── 段落 ─────────────────────────────────────────────────────────

    do {
        let name = "readDocx: 一个普通段落"
        let doc = readDocx(docxParts(p("这是正文。")), "a.docx")
        TestRunner.equal(doc.blocks.count, 1, "\(name) · blocks")
        let b = docxFirstBlock(doc, name)
        TestRunner.check(b?.kind == .paragraph, "\(name) · kind")
        let inlines = b?.inlines ?? []
        TestRunner.equal(inlines.count, 1, "\(name) · inlines count")
        TestRunner.check(inlines.first?.kind == .text, "\(name) · inline kind")
        TestRunner.equal(inlines.first?.text ?? "", "这是正文。", "\(name) · inline text")
    }

    do {
        let doc = readDocx(docxParts(pEmpty() + p("甲") + pEmpty() + pEmpty() + p("乙")), "a.docx")
        TestRunner.equal(doc.blocks.count, 2, "readDocx: 空段落被丢掉（Word 靠它调间距）")
    }

    do {
        let name = "readDocx: 段落内的多个 run 合并成一个 Text"
        let doc = readDocx(docxParts(pRaw(run("前半") + run("后半"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.equal(inlines.count, 1, "\(name) · count")
        TestRunner.equal(inlines.first?.text ?? "", "前半后半", "\(name) · text")
    }

    do {
        let name = "readDocx: 段落内空格不被 trim"
        let doc = readDocx(docxParts(pRaw(run("粗体") + run(" ") + run("正常"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.equal(inlines.first?.text ?? "", "粗体 正常", name)
    }

    do {
        let name = "readDocx: 换行变成 \\n（软换行）"
        let doc = readDocx(docxParts(pRaw(run("第一行") + "<w:r><w:br/></w:r>" + run("第二行"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.equal(inlines.first?.text ?? "", "第一行\n第二行", name)
    }

    do {
        let name = "readDocx: 制表符变成空格"
        let doc = readDocx(docxParts(pRaw(run("甲") + "<w:r><w:tab/></w:r>" + run("乙"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.equal(inlines.first?.text ?? "", "甲 乙", name)
    }

    // ── 标题 ─────────────────────────────────────────────────────────

    do {
        let doc = readDocx(docxParts(heading("一级", 1) + p("正文") + heading("二级", 2) +
            heading("三级", 3)), "a.docx")
        TestRunner.equal(docxHeadings(doc), ["h1:一级", "h2:二级", "h3:三级"],
                         "readDocx: pStyle Heading1/2/3 转成 h1/h2/h3")
    }

    do {
        let doc = readDocx(docxParts(headingByChineseStyle("章", 2)), "a.docx")
        TestRunner.equal(docxHeadings(doc), ["h2:章"], "readDocx: 中文版 Word 的「标题 1」样式也认")
    }

    do {
        let doc = readDocx(docxParts(headingByOutline("被改名的模板标题", 1)), "a.docx")
        TestRunner.equal(docxHeadings(doc), ["h2:被改名的模板标题"], "readDocx: pStyle 认不出时用 outlineLvl 兜底")
    }

    do {
        let doc = readDocx(docxParts(pRaw(run("正文而已"), "<w:outlineLvl w:val=\"9\"/>")), "a.docx")
        TestRunner.equal(doc.blocks.count, 1, "readDocx: outlineLvl=9 是正文，不是标题 · blocks")
        TestRunner.check(docxFirstBlock(doc, "readDocx: outlineLvl=9 是正文，不是标题")?.kind == .paragraph,
                         "readDocx: outlineLvl=9 是正文，不是标题 · kind")
    }

    do {
        let doc = readDocx(docxParts(headingByOutline("深", 8)), "a.docx")
        TestRunner.equal(docxFirstBlock(doc, "readDocx: 标题层级被钳到 1..6")?.level ?? -1, 6,
                         "readDocx: 标题层级被钳到 1..6")
    }

    // ── 字符格式 ─────────────────────────────────────────────────────

    do {
        let name = "readDocx: 加粗与斜体分得开"
        let doc = readDocx(docxParts(pRaw(run("普通") + bold("粗") + italic("斜"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.equal(inlines.count, 3, "\(name) · count")
        TestRunner.check(inlines.count > 1 && inlines[1].kind == .bold, "\(name) · bold")
        TestRunner.check(inlines.count > 2 && inlines[2].kind == .italic, "\(name) · italic")
    }

    do {
        let name = "readDocx: <w:b w:val=\"0\"/> 是显式取消加粗，不能当加粗"
        let doc = readDocx(docxParts(pRaw(notBold("不该粗"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.check(inlines.first?.kind == .text, name)
    }

    do {
        let name = "readDocx: 代码样式转成行内代码"
        let doc = readDocx(docxParts(pRaw(run("npm i", "<w:rStyle w:val=\"CodeChar\"/>"))), "a.docx")
        let inlines = docxFirstBlock(doc, name)?.inlines ?? []
        TestRunner.check(inlines.first?.kind == .code, name)
    }

    // ── 超链接 ───────────────────────────────────────────────────────

    do {
        let name = "readDocx: 超链接从 rels 取地址"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(hyperlinkPara("点这里", "rId9")),
            relsXml: relsXml([rel("rId9", "https://example.com/a")])
        ), "a.docx")
        let inline = docxFirstBlock(doc, name)?.inlines?.first
        TestRunner.check(inline?.kind == .link, "\(name) · kind")
        TestRunner.equal(inline?.text ?? "", "点这里", "\(name) · text")
        TestRunner.equal(inline?.href, Optional("https://example.com/a"), "\(name) · href")
    }

    do {
        let name = "readDocx: 没有 rels 时链接退化成文字，不丢内容"
        let doc = readDocx(docxParts(hyperlinkPara("点这里", "rId9")), "a.docx")
        let inline = docxFirstBlock(doc, name)?.inlines?.first
        TestRunner.check(inline?.kind == .link, "\(name) · kind")
        TestRunner.equal(inline?.text ?? "", "点这里", "\(name) · text")
        TestRunner.equal(inline?.href, Optional(""), "\(name) · href")
    }

    // ── 列表 ─────────────────────────────────────────────────────────

    do {
        let name = "readDocx: numFmt=bullet 的列表转成无序列表"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("甲", "1") + listItem("乙", "1")),
            numberingXml: numberingXml([true])
        ), "a.docx")
        TestRunner.equal(doc.blocks.count, 1, "\(name) · blocks")
        let list = docxFirstBlock(doc, name)
        TestRunner.check(list?.kind == .list, "\(name) · kind")
        TestRunner.equal(list?.ordered ?? true, false, "\(name) · ordered")
        TestRunner.equal(list?.items?.count ?? -1, 2, "\(name) · items")
    }

    do {
        let name = "readDocx: numFmt=decimal 的列表转成有序列表"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("第一步", "1") + listItem("第二步", "1")),
            numberingXml: numberingXml([false])
        ), "a.docx")
        TestRunner.equal(docxFirstBlock(doc, name)?.ordered ?? false, true, name)
    }

    do {
        let name = "readDocx: 没有 numbering.xml 时默认无序（丢顺序比编顺序安全）"
        let doc = readDocx(docxParts(listItem("甲", "1") + listItem("乙", "1")), "a.docx")
        TestRunner.equal(docxFirstBlock(doc, name)?.ordered ?? true, false, name)
    }

    do {
        let name = "readDocx: ilvl=1 的子项挂到上一项的 children 里"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("一", "1", 0) + listItem("一之一", "1", 1) +
                listItem("一之二", "1", 1) + listItem("二", "1", 0)),
            numberingXml: numberingXml([true])
        ), "a.docx")
        let list = docxFirstBlock(doc, name)
        let items = list?.items ?? []
        TestRunner.equal(items.count, 2, "\(name) · items")
        TestRunner.equal(items.first?.children.count ?? -1, 2, "\(name) · first children")
        TestRunner.equal(items.count > 1 ? items[1].children.count : -1, 0, "\(name) · second children")
    }

    do {
        let name = "readDocx: 层级跳级（0 → 2）也能挂住，不崩"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("一", "1", 0) + listItem("深两级", "1", 2)),
            numberingXml: numberingXml([true])
        ), "a.docx")
        let list = docxFirstBlock(doc, name)
        let items = list?.items ?? []
        TestRunner.equal(items.count, 1, "\(name) · items")
        TestRunner.equal(items.first?.children.count ?? -1, 1, "\(name) · children")
    }

    do {
        let name = "readDocx: 中间插一个普通段落会断开成两个列表"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("甲", "1") + p("中间的正文") + listItem("乙", "1")),
            numberingXml: numberingXml([true])
        ), "a.docx")
        TestRunner.equal(doc.blocks.count, 3, "\(name) · blocks")
        TestRunner.check(doc.blocks.count > 2 && doc.blocks[0].kind == .list, "\(name) · block0")
        TestRunner.check(doc.blocks.count > 2 && doc.blocks[1].kind == .paragraph, "\(name) · block1")
        TestRunner.check(doc.blocks.count > 2 && doc.blocks[2].kind == .list, "\(name) · block2")
    }

    do {
        let name = "readDocx: 顶层编号格式变了要断开成两个列表"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("甲", "1") + listItem("乙", "2")),
            numberingXml: numberingXml([true, false])
        ), "a.docx")
        TestRunner.equal(doc.blocks.count, 2, "\(name) · blocks")
        TestRunner.equal(doc.blocks.count > 0 ? (doc.blocks[0].ordered ?? true) : true, false, "\(name) · block0 ordered")
        TestRunner.equal(doc.blocks.count > 1 ? (doc.blocks[1].ordered ?? false) : false, true, "\(name) · block1 ordered")
    }

    do {
        let name = "readDocx: w:numId=\"0\" 是显式取消编号，不算列表项"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(listItem("不是列表", "0")),
            numberingXml: numberingXml([true])
        ), "a.docx")
        TestRunner.check(docxFirstBlock(doc, name)?.kind == .paragraph, name)
    }

    // ── 表格 ─────────────────────────────────────────────────────────

    do {
        let name = "readDocx: 基本表格，第一行当表头"
        let doc = readDocx(docxParts(tbl(
            tr(tc("列A") + tc("列B")) +
                tr(tc("1") + tc("2")) +
                tr(tc("3") + tc("4"))
        )), "a.docx")
        let table = docxFirstBlock(doc, name)
        TestRunner.check(table?.kind == .table, "\(name) · kind")
        TestRunner.equal(table?.header ?? [], ["列A", "列B"], "\(name) · header")
        TestRunner.equal(table?.rows ?? [], [["1", "2"], ["3", "4"]], "\(name) · rows")
    }

    do {
        let name = "readDocx: gridSpan 横向合并 —— 内容只在第一格，其余补空"
        let doc = readDocx(docxParts(tbl(
            tr(tcSpan("横跨两列", 2) + tc("C") + tc("D")) +
                tr(tc("1") + tc("2") + tc("3") + tc("4"))
        )), "a.docx")
        let table = docxFirstBlock(doc, name)
        TestRunner.equal(table?.header ?? [], ["横跨两列", "", "C", "D"], "\(name) · header")
        TestRunner.equal(table?.rows?.first ?? [], ["1", "2", "3", "4"], "\(name) · row0")
    }

    do {
        let name = "readDocx: vMerge 纵向合并 —— 延续格留空"
        let doc = readDocx(docxParts(tbl(
            tr(tcVMergeStart("合并") + tc("B")) +
                tr(tcVMergeContinue() + tc("D"))
        )), "a.docx")
        let table = docxFirstBlock(doc, name)
        TestRunner.equal(table?.header ?? [], ["合并", "B"], "\(name) · header")
        TestRunner.equal(table?.rows?.first ?? [], ["", "D"], "\(name) · row0")
    }

    do {
        let name = "readDocx: 单元格里的竖线被转义，不会切坏表格"
        let doc = readDocx(docxParts(tbl(tr(tc("a|b") + tc("c")))), "a.docx")
        TestRunner.equal(docxFirstBlock(doc, name)?.header?.first ?? "", "a\\|b", name)
    }

    do {
        let name = "readDocx: 单元格里多段合成一行（GFM 单元格不能换行）"
        let doc = readDocx(docxParts(tbl(
            tr("<w:tc><w:p>" + run("第一段") + "</w:p><w:p>" + run("第二段") + "</w:p></w:tc>" + tc("x"))
        )), "a.docx")
        TestRunner.equal(docxFirstBlock(doc, name)?.header?.first ?? "", "第一段 第二段", name)
    }

    do {
        let name = "readDocx: 只有一行的表格补一行空数据（避免 A2 误报）"
        let doc = readDocx(docxParts(tbl(tr(tc("键") + tc("值")))), "a.docx")
        let table = docxFirstBlock(doc, name)
        TestRunner.equal(table?.header ?? [], ["键", "值"], "\(name) · header")
        TestRunner.equal(table?.rows?.count ?? -1, 1, "\(name) · rows")
    }

    do {
        let name = "readDocx: 畸形 gridSpan（几千列）被钳住，不会撑爆"
        let doc = readDocx(docxParts(tbl(tr(tcSpan("x", 4000)))), "a.docx")
        let header = docxFirstBlock(doc, name)?.header ?? []
        TestRunner.check(header.count <= 64, "\(name): 列数应该被钳到 64 以内，实得 \(header.count)")
    }

    // ── 图片 ─────────────────────────────────────────────────────────

    do {
        let name = "readDocx: DrawingML 图片取 descr 当 alt，rels 当 src"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(drawingPara("rId5", "一张架构图")),
            relsXml: relsXml([rel("rId5", "media/image1.png")])
        ), "a.docx")
        let img = docxFirstBlock(doc, name)
        TestRunner.check(img?.kind == .image, "\(name) · kind")
        TestRunner.equal(img?.src ?? "", "media/image1.png", "\(name) · src")
        TestRunner.equal(img?.alt ?? "", "一张架构图", "\(name) · alt")
    }

    do {
        let name = "readDocx: 图片没有 alt 时留空（交给体检 A4 报，不编假描述）"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(drawingPara("rId5", "")),
            relsXml: relsXml([rel("rId5", "media/image2.png")])
        ), "a.docx")
        let img = docxFirstBlock(doc, name)
        TestRunner.check(img?.kind == .image, "\(name) · kind")
        TestRunner.equal(img?.alt ?? "", "", "\(name) · alt")
    }

    do {
        let name = "readDocx: 旧式 VML 图片（w:pict）也能读"
        let doc = readDocx(DocxParts(
            documentXml: wrapDoc(pictPara("rId7", "老格式图")),
            relsXml: relsXml([rel("rId7", "media/old.jpg")])
        ), "a.docx")
        let img = docxFirstBlock(doc, name)
        TestRunner.check(img?.kind == .image, "\(name) · kind")
        TestRunner.equal(img?.src ?? "", "media/old.jpg", "\(name) · src")
        TestRunner.equal(img?.alt ?? "", "老格式图", "\(name) · alt")
    }

    do {
        let name = "readDocx: 图文同段 —— 文字在前、图片在后"
        let doc = readDocx(docxParts(pRaw(run("图注：") +
            "<w:r><w:drawing><wp:inline><wp:docPr id=\"1\" name=\"n\" descr=\"示意图\"/>" +
            "<a:graphic><a:graphicData><pic:pic><pic:blipFill><a:blip r:embed=\"rId1\"/>" +
            "</pic:blipFill></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>")), "a.docx")
        TestRunner.equal(doc.blocks.count, 2, "\(name) · blocks")
        TestRunner.check(doc.blocks.count > 1 && doc.blocks[0].kind == .paragraph, "\(name) · block0")
        TestRunner.check(doc.blocks.count > 1 && doc.blocks[1].kind == .image, "\(name) · block1")
    }

    // ── 结构和噪声 ───────────────────────────────────────────────────

    do {
        let name = "readDocx: 内容控件 sdt 里的段落不会被丢掉"
        let doc = readDocx(docxParts(sdt(p("封面里的标题"))), "a.docx")
        TestRunner.equal(doc.blocks.count, 1, "\(name) · blocks")
        TestRunner.check(doc.blocks.first?.kind == .paragraph, "\(name) · kind")
    }

    do {
        let name = "readDocx: 修订插入保留、修订删除丢弃"
        let doc = readDocx(docxParts(revisionInsert("新加的话") + revisionDelete("已经删掉的话")), "a.docx")
        let all = collectAllInlineText(doc)
        TestRunner.check(all.contains("新加的话"), "\(name) · 修订插入应保留")
        TestRunner.check(!all.contains("已经删掉的话"), "\(name) · 修订删除应丢弃")
        TestRunner.check(all.contains("保留的文字"), "\(name) · 正常文字应保留")
    }

    do {
        let name = "readDocx: 域代码指令（PAGE 等）不会混进正文"
        let doc = readDocx(docxParts(fieldPara("12")), "a.docx")
        let all = collectAllInlineText(doc)
        TestRunner.check(!all.contains("MERGEFORMAT"), "\(name) · 域指令不能进正文")
        TestRunner.equal(all, "12", "\(name) · visible text")
    }

    do {
        let name = "readDocx: structureInferred 是 false（DOCX 的结构来自作者声明）"
        let doc = readDocx(docxParts(p("x")), "a.docx")
        TestRunner.equal(doc.structureInferred, false, "\(name) · structureInferred")
        TestRunner.equal(doc.sourceKind, "docx", "\(name) · sourceKind")
        TestRunner.equal(doc.sourceName, "a.docx", "\(name) · sourceName")
    }

    do {
        let name = "readDocx: 空文档产出空块序列，不崩"
        let doc = readDocx(docxParts(""), "a.docx")
        TestRunner.equal(doc.blocks.count, 0, name)
    }

    do {
        let name = "readDocx: 完全不是 XML 也不崩"
        let doc = readDocx(DocxParts(documentXml: "这不是 xml"), "a.docx")
        TestRunner.equal(doc.blocks.count, 0, name)
    }

    do {
        let name = "readDocx: 段落带溯源序号"
        let doc = readDocx(docxParts(pEmpty() + p("甲") + pEmpty() + p("乙")), "a.docx")
        TestRunner.equal(doc.blocks.first?.origin?.from ?? "", "docx", "\(name) · from")
        TestRunner.equal(doc.blocks.first?.origin?.index ?? -1, 2, "\(name) · 甲 index")
        TestRunner.equal(doc.blocks.count > 1 ? (doc.blocks[1].origin?.index ?? -1) : -1, 4, "\(name) · 乙 index")
    }

    // ── 端到端 ───────────────────────────────────────────────────────

    do {
        let name = "端到端: 一份小合同 docx → markdown"
        let body =
            heading("供应商接入须知", 1) +
            p("本文说明接入流程。") +
            heading("一、开通前准备", 2) +
            listItem("资质材料", "1", 0) +
            listItem("对接人登记", "1", 0) +
            heading("二、字段说明", 2) +
            tbl(tr(tc("字段") + tc("含义")) + tr(tc("amount") + tc("金额，单位分")))

        let markdown = writeMarkdown(readDocx(DocxParts(
            documentXml: wrapDoc(body),
            numberingXml: numberingXml([true])
        ), "合同.docx").blocks)

        TestRunner.check(markdown.contains("# 供应商接入须知"), "\(name) · h1")
        TestRunner.check(markdown.contains("## 一、开通前准备"), "\(name) · h2")
        TestRunner.check(markdown.contains("- 资质材料"), "\(name) · list")
        TestRunner.check(markdown.contains("| 字段 | 含义 |"), "\(name) · table header")
        TestRunner.check(markdown.contains("| amount | 金额，单位分 |"), "\(name) · table row")
    }
}
