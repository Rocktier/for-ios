import Foundation
import All2MDCore

private func xlsxSheetXml(_ rows: String) -> String {
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?><worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>\(rows)</sheetData></worksheet>"
}

private func xlsxRow(_ r: Int, _ cells: String) -> String {
    "<row r=\"\(r)\">\(cells)</row>"
}

private func xlsxNum(_ ref: String, _ v: String) -> String {
    "<c r=\"\(ref)\"><v>\(v)</v></c>"
}

private func xlsxNumStyled(_ ref: String, _ v: String, _ s: Int) -> String {
    "<c r=\"\(ref)\" s=\"\(s)\"><v>\(v)</v></c>"
}

private func xlsxStr(_ ref: String, _ idx: Int) -> String {
    "<c r=\"\(ref)\" t=\"s\"><v>\(idx)</v></c>"
}

private func xlsxSharedXml(_ items: [String]) -> String {
    var body = ""
    for item in items {
        body += "<si><t>\(item)</t></si>"
    }
    return "<?xml version=\"1.0\"?><sst count=\"\(items.count)\">\(body)</sst>"
}

private func xlsxWorkbookXml(_ names: [String]) -> String {
    var sheets = ""
    for (i, name) in names.enumerated() {
        sheets += "<sheet name=\"\(name)\" sheetId=\"\(i + 1)\" r:id=\"rId\(i + 1)\"/>"
    }
    return "<?xml version=\"1.0\"?><workbook><sheets>\(sheets)</sheets></workbook>"
}

private func xlsxRelsFor(_ count: Int) -> String {
    var rels = ""
    for i in 0..<count {
        rels += "<Relationship Id=\"rId\(i + 1)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\(i + 1).xml\"/>"
    }
    return "<?xml version=\"1.0\"?><Relationships>\(rels)</Relationships>"
}

private func xlsxOneSheet(_ rows: String, shared: [String]? = nil, styles: String? = nil) -> XlsxParts {
    var parts = XlsxParts(
        workbookXml: xlsxWorkbookXml(["Sheet1"]),
        relsXml: xlsxRelsFor(1),
        sheets: [XlsxSheetFile(path: "worksheets/sheet1.xml", xml: xlsxSheetXml(rows))]
    )
    if let shared {
        parts.sharedStringsXml = xlsxSharedXml(shared)
    }
    if let styles {
        parts.stylesXml = styles
    }
    return parts
}

private func xlsxFirstTable(_ doc: DocDocument) -> DocBlock {
    for block in doc.blocks where block.kind == .table {
        return block
    }
    return DocBlock(kind: .table)
}

private let pptxNS = "xmlns:p=\"http://schemas.openxmlformats.org/presentationml/2006/main\" " +
    "xmlns:a=\"http://schemas.openxmlformats.org/drawingml/2006/main\" " +
    "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\""

private func pptxSlideXml(_ body: String) -> String {
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?><p:sld \(pptxNS)><p:cSld><p:spTree><p:nvGrpSpPr/><p:grpSpPr/>\(body)</p:spTree></p:cSld></p:sld>"
}

private func pptxTextShape(_ ph: String, _ paras: String, _ y: Int = 0) -> String {
    "<p:sp><p:nvSpPr><p:cNvPr id=\"2\" name=\"形状 1\"/><p:cNvSpPr/><p:nvPr><p:ph\(ph)/></p:nvPr></p:nvSpPr><p:spPr><a:xfrm><a:off x=\"0\" y=\"\(y)\"/><a:ext cx=\"100\" cy=\"100\"/></a:xfrm></p:spPr><p:txBody><a:bodyPr/>\(paras)</p:txBody></p:sp>"
}

private func pptxPlainShape(_ paras: String, _ y: Int = 0) -> String {
    "<p:sp><p:nvSpPr><p:cNvPr id=\"3\" name=\"文本框 2\"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x=\"0\" y=\"\(y)\"/><a:ext cx=\"100\" cy=\"100\"/></a:xfrm></p:spPr><p:txBody><a:bodyPr/>\(paras)</p:txBody></p:sp>"
}

private func pptxPara(_ text: String, _ pPr: String = "") -> String {
    "<a:p>\(pPr)<a:r><a:t>\(text)</a:t></a:r></a:p>"
}

private func pptxBullet(_ text: String, _ lvl: Int = 0) -> String {
    let lvlAttr = lvl > 0 ? " lvl=\"\(lvl)\"" : ""
    return pptxPara(text, "<a:pPr\(lvlAttr)><a:buFont typeface=\"Arial\"/><a:buChar char=\"•\"/></a:pPr>")
}

private func pptxSlideFile(_ path: String, _ body: String, _ relsXml: String? = nil, _ notesXml: String? = nil) -> PptxSlideFile {
    PptxSlideFile(path: path, xml: pptxSlideXml(body), relsXml: relsXml, notesXml: notesXml)
}

private func pptxSimpleSlide(_ title: String, _ body: String) -> String {
    pptxTextShape(" type=\"title\"", pptxPara(title), 100) + pptxTextShape(" idx=\"1\"", body, 2000)
}

private func pptxBlocksOfKind(_ blocks: [DocBlock], _ kind: BlockKind) -> [DocBlock] {
    blocks.filter { $0.kind == kind }
}

private func pptxRoot(_ xml: String) -> XmlNode {
    parseXml(xml) ?? XmlNode(name: "empty")
}

private func pptxPresentationXml(_ order: [String]) -> String {
    var list = ""
    for (i, rid) in order.enumerated() {
        list += "<p:sldId id=\"\(256 + i)\" r:id=\"\(rid)\"/>"
    }
    return "<p:presentation \(pptxNS)><p:sldIdLst>\(list)</p:sldIdLst><p:sldSz cx=\"12192000\" cy=\"6858000\"/></p:presentation>"
}

private func pptxTwoSlideParts() -> PptxParts {
    let rels = "<Relationships>" +
        "<Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide1.xml\"/>" +
        "<Relationship Id=\"rId3\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide2.xml\"/>" +
        "</Relationships>"
    return PptxParts(
        presentationXml: pptxPresentationXml(["rId3", "rId2"]),
        relsXml: rels,
        slides: [
            pptxSlideFile("slides/slide1.xml", pptxSimpleSlide("第二页的真实标题", pptxBullet("乙一") + pptxBullet("乙二"))),
            pptxSlideFile("slides/slide2.xml", pptxSimpleSlide("封面标题", pptxPara("副标题一句话")))
        ]
    )
}

@MainActor
func runOfficeSheetsSlidesTests() {
    print("[OfficeSheets]")

    TestRunner.equal(columnIndexOf("A1"), 0, "columnIndexOf A1 = 0")
    TestRunner.equal(columnIndexOf("B2"), 1, "columnIndexOf B2 = 1")
    TestRunner.equal(columnIndexOf("Z1"), 25, "columnIndexOf Z1 = 25")
    TestRunner.equal(columnIndexOf("AA1"), 26, "columnIndexOf AA1 = 26")
    TestRunner.equal(columnIndexOf("AB7"), 27, "columnIndexOf AB7 = 27")
    TestRunner.equal(columnIndexOf("BA10"), 52, "columnIndexOf BA10 = 52")
    TestRunner.equal(columnIndexOf("1"), -1, "columnIndexOf no letter returns -1")
    TestRunner.equal(columnIndexOf(""), -1, "columnIndexOf empty returns -1")

    TestRunner.equal(parseSharedStrings(xlsxSharedXml(["姓名", "年龄"])), ["姓名", "年龄"], "shared strings single t")
    TestRunner.equal(
        parseSharedStrings("<sst><si><r><t>张</t></r><r><t>三</t></r></si></sst>"),
        ["张三"],
        "shared strings rich text joined"
    )
    TestRunner.equal(parseSharedStrings(""), [], "shared strings empty xml")
    let malformedShared = parseSharedStrings("<sst><si")
    TestRunner.check(malformedShared.isEmpty || malformedShared == [""], "shared strings malformed xml returns array")

    TestRunner.equal(cleanCellText("第一行\n第二行"), "第一行 第二行", "cleanCellText newline to space")
    TestRunner.equal(cleanCellText("a\r\nb"), "a b", "cleanCellText crlf to space")
    TestRunner.equal(cleanCellText("  x  "), "x", "cleanCellText trims")

    TestRunner.equal(normalizeNumberText("42"), "42", "normalizeNumberText keeps integer")
    TestRunner.equal(normalizeNumberText("42.0"), "42", "normalizeNumberText strips .0")
    TestRunner.equal(normalizeNumberText("3.50"), "3.50", "normalizeNumberText keeps 3.50")
    TestRunner.equal(normalizeNumberText("1.234E-5"), "1.234E-5", "normalizeNumberText keeps exponent")

    TestRunner.equal(excelSerialToDateText(45292), "2024-01-01", "serial 45292 -> 2024-01-01")
    TestRunner.equal(excelSerialToDateText(45567), "2024-10-02", "serial 45567 -> 2024-10-02")
    TestRunner.equal(excelSerialToDateText(45567.5), "2024-10-02 12:00", "serial 45567.5 -> noon")
    TestRunner.equal(excelSerialToDateText(45567.25), "2024-10-02 06:00", "serial 45567.25 -> 06:00")
    TestRunner.equal(excelSerialToDateText(45292).contains(":"), false, "whole-day serial has no time")

    TestRunner.equal(isDateFormatCode("yyyy-mm-dd"), true, "format yyyy-mm-dd is date")
    TestRunner.equal(isDateFormatCode("hh:mm"), true, "format hh:mm is date")
    TestRunner.equal(isDateFormatCode("0.00"), false, "format 0.00 is not date")
    TestRunner.equal(isDateFormatCode("#,##0"), false, "format #,##0 is not date")
    TestRunner.equal(isDateFormatCode("[Red]0.00"), false, "format [Red]0.00 is not date")
    TestRunner.equal(isDateFormatCode("\"第\"0\"页\""), false, "quoted literals not date")

    let styles = "<?xml version=\"1.0\"?><styleSheet>" +
        "<numFmts><numFmt numFmtId=\"164\" formatCode=\"yyyy&quot;年&quot;m&quot;月&quot;\"/></numFmts>" +
        "<cellXfs>" +
        "<xf numFmtId=\"0\"/>" +
        "<xf numFmtId=\"14\"/>" +
        "<xf numFmtId=\"164\"/>" +
        "</cellXfs></styleSheet>"
    TestRunner.equal(parseDateFormatStyles(styles), [false, true, true], "date styles map to cellXfs indices")

    TestRunner.equal(looksNumeric("42"), true, "looksNumeric 42")
    TestRunner.equal(looksNumeric("-3.5"), true, "looksNumeric -3.5")
    TestRunner.equal(looksNumeric("1,234.5"), true, "looksNumeric 1,234.5")
    TestRunner.equal(looksNumeric("12%"), true, "looksNumeric 12%")
    TestRunner.equal(looksNumeric("2026-11-05"), true, "looksNumeric date")
    TestRunner.equal(looksNumeric("2026-11-05 09:30"), true, "looksNumeric datetime")
    TestRunner.equal(looksNumeric("张三"), false, "looksNumeric chinese")
    TestRunner.equal(looksNumeric(""), false, "looksNumeric empty")
    TestRunner.equal(looksNumeric("A-1"), false, "looksNumeric A-1")

    TestRunner.equal(looksLikeHeader([["姓名", "年龄"], ["张三", "30"]]), true, "header: text first row + numeric data")
    TestRunner.equal(looksLikeHeader([["张三", "30"], ["李四", "25"]]), false, "header: first row data")
    TestRunner.equal(looksLikeHeader([["姓名", "年龄"]]), false, "header: single row")
    TestRunner.equal(looksLikeHeader([["姓名", "", "备注"], ["张三", "30", "a"]]), false, "header: missing middle cell")
    TestRunner.equal(looksLikeHeader([["姓名", "", "", ""], ["张三", "30", "", ""]]), true, "header: trailing empties ignored")
    TestRunner.equal(trimTrailingEmpty(["姓名", "", ""]), ["姓名"], "trimTrailingEmpty")

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) +
            xlsxRow(2, xlsxStr("A2", 2) + xlsxNum("B2", "30")) +
            xlsxRow(3, xlsxStr("A3", 3) + xlsxNum("B3", "25"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["姓名", "年龄", "张三", "李四"]), "通讯录.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["姓名", "年龄"], "basic table header")
        TestRunner.equal(table.rows ?? [], [["张三", "30"], ["李四", "25"]], "basic table rows")
        TestRunner.equal(doc.structureInferred, false, "real header not inferred")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxNum("B1", "30")) +
            xlsxRow(2, xlsxStr("A2", 1) + xlsxNum("B2", "25"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["张三", "李四"]), "名单.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["列1", "列2"], "placeholder header")
        TestRunner.equal(table.rows ?? [], [["张三", "30"], ["李四", "25"]], "first data row kept")
        TestRunner.equal(doc.structureInferred, true, "placeholder header marks inferred")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) +
            xlsxRow(2, xlsxStr("A2", 2) + xlsxNumStyled("B2", "45567", 1))
        let styles = "<styleSheet><cellXfs><xf numFmtId=\"0\"/><xf numFmtId=\"14\"/></cellXfs></styleSheet>"
        let withStyles = xlsxFirstTable(readXlsx(xlsxOneSheet(rows, shared: ["下单日", "日期", "2024"], styles: styles), "a.xlsx"))
        TestRunner.equal(withStyles.rows ?? [], [["2024", "2024-10-02"]], "date cell restored with styles")
        let noStyles = xlsxFirstTable(readXlsx(xlsxOneSheet(rows, shared: ["下单日", "日期", "2024"]), "a.xlsx"))
        TestRunner.equal(noStyles.rows ?? [], [["2024", "45567"]], "date cell stays serial without styles")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1) + xlsxStr("C1", 2)) +
            xlsxRow(2, xlsxStr("A2", 3) + "<c r=\"B2\" t=\"b\"><v>1</v></c>" + xlsxNum("C2", "100")) +
            xlsxRow(3, xlsxStr("A3", 4) + "<c r=\"B3\" t=\"e\"><v>#DIV/0!</v></c>" + xlsxNum("C3", "0.5"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["项", "值", "金额", "完成", "错误率"]), "x.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.rows ?? [], [["完成", "TRUE", "100"], ["错误率", "#DIV/0!", "0.5"]], "boolean and error cells")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) +
            xlsxRow(2, "<c r=\"A2\" t=\"inlineStr\"><is><t>内联文字</t></is></c>" + xlsxNum("B2", "3"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["标题", "数量"]), "x.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["标题", "数量"], "inlineStr header")
        TestRunner.equal(table.rows ?? [], [["内联文字", "3"]], "inlineStr body")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) +
            xlsxRow(2, xlsxStr("A2", 2) + xlsxNum("B2", "1")) +
            xlsxRow(3, "") +
            xlsxRow(4, "") +
            xlsxRow(5, xlsxNum("E5", "9"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["名称", "数量", "甲"]), "x.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["名称", "数量"], "header trims padded tail")
        let body = table.rows ?? []
        TestRunner.equal(body.count, 2, "empty rows dropped")
        TestRunner.equal(body.count > 1 ? body[1].count : -1, 5, "row padded to E")
        TestRunner.equal(body.count > 1 && body[1].count > 4 ? body[1][4] : "", "9", "E column value kept")
    }

    do {
        let parts = XlsxParts(
            workbookXml: xlsxWorkbookXml(["销售", "库存"]),
            relsXml: xlsxRelsFor(2),
            sharedStringsXml: xlsxSharedXml(["名称", "数量", "A", "B"]),
            sheets: [
                XlsxSheetFile(path: "worksheets/sheet1.xml", xml: xlsxSheetXml(xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) + xlsxRow(2, xlsxStr("A2", 2) + xlsxNum("B2", "1")))),
                XlsxSheetFile(path: "worksheets/sheet2.xml", xml: xlsxSheetXml(xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) + xlsxRow(2, xlsxStr("A2", 3) + xlsxNum("B2", "2"))))
            ]
        )
        let doc = readXlsx(parts, "x.xlsx")
        let titles = pptxBlocksOfKind(doc.blocks, .heading).map { inlineToText($0.inlines ?? []) }
        TestRunner.equal(titles, ["销售", "库存"], "multi-sheet headings in order")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0)) + xlsxRow(2, xlsxNum("A2", "7"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["数量"]), "x.xlsx")
        TestRunner.equal(doc.blocks.first?.kind ?? .paragraph, .table, "default Sheet1 has no heading")
    }

    do {
        let parts = XlsxParts(
            workbookXml: xlsxWorkbookXml(["销售明细"]),
            relsXml: xlsxRelsFor(1),
            sharedStringsXml: xlsxSharedXml(["金额"]),
            sheets: [XlsxSheetFile(path: "worksheets/sheet1.xml", xml: xlsxSheetXml(xlsxRow(1, xlsxStr("A1", 0)) + xlsxRow(2, xlsxNum("A2", "9"))))]
        )
        let doc = readXlsx(parts, "x.xlsx")
        TestRunner.equal(doc.blocks.first?.kind ?? .paragraph, .heading, "meaningful single sheet gets heading")
        TestRunner.equal(inlineToText(doc.blocks.first?.inlines ?? []), "销售明细", "sheet heading text")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1) + xlsxStr("C1", 2)) +
            xlsxRow(2, xlsxStr("A2", 3) + xlsxNum("C2", "100"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["合计", "单位", "金额", "备注"]), "x.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.rows ?? [], [["备注", "", "100"]], "merged cell keeps blank")
    }

    do {
        var rows = xlsxRow(1, xlsxStr("A1", 0))
        let total = MAX_ROWS_PER_SHEET + 5
        for r in 2...total {
            rows += xlsxRow(r, xlsxNum("A\(r)", String(r)))
        }
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["序号"]), "big.xlsx")
        var note = ""
        for block in doc.blocks where block.kind == .paragraph {
            note = inlineToText(block.inlines ?? [])
        }
        TestRunner.check(note.contains(String(total)), "truncation note has total rows")
        TestRunner.check(note.contains(String(MAX_ROWS_PER_SHEET)), "truncation note has kept rows")
    }

    do {
        let parts = XlsxParts(
            workbookXml: xlsxWorkbookXml(["Sheet1"]),
            relsXml: xlsxRelsFor(1),
            sheets: [XlsxSheetFile(path: "worksheets/sheet1.xml", xml: xlsxSheetXml(""))]
        )
        let doc = readXlsx(parts, "empty.xlsx")
        TestRunner.equal(doc.blocks.count, 0, "empty worksheet -> no blocks")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0)) + xlsxRow(2, xlsxNum("A2", "5"))
        let doc = readXlsx(xlsxOneSheet(rows), "x.xlsx")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["列1"], "missing sharedStrings falls back to placeholder")
        TestRunner.equal(table.rows ?? [], [["5"]], "missing sharedStrings keeps numbers")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0)) +
            xlsxRow(2, xlsxStr("A2", 1) + xlsxStr("B2", 2)) +
            xlsxRow(3, xlsxStr("A3", 3) + xlsxNum("B3", "5"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["2026 年第三季度销售明细", "日期", "金额", "2026-07-01"]), "报表.xlsx")
        TestRunner.equal(doc.blocks.first?.kind ?? .paragraph, .heading, "merged title row becomes heading")
        TestRunner.equal(inlineToText(doc.blocks.first?.inlines ?? []), "2026 年第三季度销售明细", "merged title heading text")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["日期", "金额"], "merged title row keeps real header")
        TestRunner.equal(table.rows ?? [], [["2026-07-01", "5"]], "merged title row keeps data")
    }

    TestRunner.equal(splitTitleRow([["只有一格"], ["5"], ["6"]]).title, "", "single column title not split")
    TestRunner.equal(splitTitleRow([["标题", ""], ["日期", "金额"]]).title, "", "two rows title not split")
    TestRunner.equal(splitTitleRow([["标题", ""], ["日期", "金额"], ["x", "5"]]).title, "标题", "title row split")

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0) + xlsxStr("B1", 1)) +
            xlsxRow(2, xlsxStr("A2", 2) + xlsxNum("B2", "30"))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["姓名", "年龄", "张三"]), "通讯录.xlsx")
        TestRunner.equal(doc.sourceKind, "xlsx", "xlsx sourceKind")
        TestRunner.equal(doc.blocks.filter { $0.kind == .table }.count, 1, "xlsx e2e yields one table")
        let table = xlsxFirstTable(doc)
        TestRunner.equal(table.header ?? [], ["姓名", "年龄"], "xlsx e2e header")
        TestRunner.equal(table.rows ?? [], [["张三", "30"]], "xlsx e2e rows")
    }

    do {
        let doc = readXlsx(XlsxParts(workbookXml: "", sheets: []), "x.xlsx")
        TestRunner.equal(doc.blocks.count, 0, "no worksheets -> empty blocks")
    }

    do {
        let rows = xlsxRow(1, xlsxStr("A1", 0)) + xlsxRow(2, xlsxStr("A2", 1))
        let doc = readXlsx(xlsxOneSheet(rows, shared: ["符号", "a|b"]), "x.xlsx")
        let table = xlsxFirstTable(doc)
        let body = table.rows ?? []
        TestRunner.equal(body.count > 1 ? body[1][0] : "", "a|b", "pipe preserved in cell text")
    }

    print("[OfficeSlides]")

    do {
        let xml = "<Relationships>" +
            "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide1.xml\"/>" +
            "<Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide\" Target=\"../notesSlides/notesSlide1.xml\"/>" +
            "</Relationships>"
        let rels = parsePptxRels(xml)
        TestRunner.equal(rels.count, 2, "rels count")
        TestRunner.equal(rels.first?.kind ?? "", "slide", "rels kind tail slide")
        TestRunner.equal(rels.first?.target ?? "", "slides/slide1.xml", "rels target slide")
        TestRunner.equal(rels.count > 1 ? rels[1].kind : "", "notesSlide", "rels kind notesSlide")
        TestRunner.equal(rels.count > 1 ? rels[1].target : "", "notesSlides/notesSlide1.xml", "rels strips ../")
    }

    do {
        let xml = "<Relationships>" +
            "<Relationship Id=\"rId9\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image\" Target=\"https://example.com/a.png\"/>" +
            "</Relationships>"
        TestRunner.equal(parsePptxRels(xml), [], "external image rel skipped")
    }

    TestRunner.equal(normalizePptxTarget("../media/image1.png"), "media/image1.png", "normalize ../")
    TestRunner.equal(normalizePptxTarget("/ppt/media/image1.png"), "media/image1.png", "normalize /ppt/")
    TestRunner.equal(normalizePptxTarget("slideLayouts/slideLayout1.xml"), "slideLayouts/slideLayout1.xml", "normalize relative")
    TestRunner.equal(normalizePptxTarget("  "), "", "normalize blank")
    TestRunner.equal(normalizePptxTarget("mailto:a@b.c"), "", "normalize mailto")

    do {
        let xml = "<p:presentation \(pptxNS)><p:sldIdLst>" +
            "<p:sldId id=\"256\" r:id=\"rId3\"/>" +
            "<p:sldId id=\"257\" r:id=\"rId2\"/>" +
            "</p:sldIdLst><p:sldSz cx=\"12192000\" cy=\"6858000\"/></p:presentation>"
        TestRunner.equal(parseSlideRefs(xml), ["rId3", "rId2"], "slide order follows sldIdLst")
        TestRunner.equal(parseSlideHeight(xml), 6858000, "slide height")
    }

    TestRunner.equal(parseSlideRefs("<p:presentation><p:sldIdLst"), [], "malformed presentation refs empty")
    TestRunner.equal(parseSlideRefs(""), [], "empty presentation refs empty")
    TestRunner.equal(parseSlideHeight(""), 0, "empty presentation height 0")

    do {
        let body = "<a:bodyPr/>" +
            pptxBullet("第一点") +
            pptxBullet("第二点") +
            pptxPara("这一句是连续的正文", "<a:pPr><a:buNone/></a:pPr>")
        let txBody = pptxRoot("<a:txBody>\(body)</a:txBody>")
        let paras = readParagraphs(txBody, true)
        TestRunner.equal(paras.count, 3, "body default list paragraphs count")
        TestRunner.equal(paras.first?.bullet ?? false, true, "buChar bullet true")
        TestRunner.equal(paras.count > 1 ? paras[1].bullet : false, true, "second bullet true")
        TestRunner.equal(paras.count > 2 ? paras[2].bullet : true, false, "buNone paragraph false")
    }

    do {
        let txBody = pptxRoot("<a:txBody><a:bodyPr/>\(pptxPara("甲"))\(pptxPara("乙"))</a:txBody>")
        let withDefault = readParagraphs(txBody, true)
        TestRunner.equal(withDefault.count, 2, "defaultBullet gives two paras")
        TestRunner.equal(withDefault.first?.bullet ?? false, true, "defaultBullet true -> bullet")
        let withoutDefault = readParagraphs(txBody, false)
        TestRunner.equal(withoutDefault.first?.bullet ?? true, false, "defaultBullet false -> paragraph")
    }

    do {
        let txBody = pptxRoot("<a:txBody><a:bodyPr/>" +
            pptxPara("第一步", "<a:pPr><a:buAutoNum type=\"arabicPeriod\"/></a:pPr>") +
            pptxPara("第二步", "<a:pPr><a:buAutoNum type=\"arabicPeriod\"/></a:pPr>") +
            "</a:txBody>")
        let paras = readParagraphs(txBody, true)
        TestRunner.equal(paras.first?.ordered ?? false, true, "buAutoNum ordered")
        let blocks = paragraphsToBlocks(paras, BlockOrigin(from: "pptx", page: 1, index: 0))
        let block = blocks.first ?? DocBlock(kind: .paragraph)
        TestRunner.equal(block.kind, .list, "ordered bullets form list")
        TestRunner.equal(block.ordered ?? false, true, "list ordered true")
    }

    do {
        let txBody = pptxRoot("<a:txBody><a:bodyPr/>" + pptxBullet("顶级") + pptxBullet("二级", 1) + "</a:txBody>")
        let paras = readParagraphs(txBody, true)
        TestRunner.equal(paras.first?.lvl ?? -1, 0, "lvl 0")
        TestRunner.equal(paras.count > 1 ? paras[1].lvl : -1, 1, "lvl 1")
    }

    do {
        let txBody = pptxRoot("<a:txBody><a:bodyPr/>" +
            "<a:p><a:r><a:t>前半</a:t></a:r><a:br/><a:r><a:t>后半</a:t></a:r></a:p>" +
            "<a:p><a:fld id=\"{X}\" type=\"slidenum\"><a:t>7</a:t></a:fld></a:p>" +
            "</a:txBody>")
        let paras = readParagraphs(txBody, true)
        TestRunner.equal(paras.count, 1, "fld paragraph dropped")
        TestRunner.equal(paras.first?.text ?? "", "前半 后半", "a:br joined with space")
    }

    do {
        let txBody = pptxRoot("<a:txBody><a:bodyPr/><a:p/><a:p><a:endParaRPr/></a:p>" + pptxPara("只有这句") + "</a:txBody>")
        let paras = readParagraphs(txBody, true)
        TestRunner.equal(paras.count, 1, "empty paragraphs filtered")
        TestRunner.equal(paras.first?.text ?? "", "只有这句", "non-empty paragraph text kept")
    }

    TestRunner.equal(cleanText("  甲\u{3000}\u{3000}乙   丙  "), "甲 乙 丙", "cleanText collapses spaces")
    TestRunner.equal(cleanText("换\n行\t符"), "换 行 符", "cleanText converts newline/tab")

    do {
        let origin = BlockOrigin(from: "pptx", page: 1, index: 0)
        let one = paragraphsToBlocks([ParaInfo(text: "就一句结论", lvl: 0, bullet: true, ordered: false)], origin)
        TestRunner.equal(one.count, 1, "single bullet -> one block")
        TestRunner.equal(one.first?.kind ?? .heading, .paragraph, "single bullet -> paragraph")
        let two = paragraphsToBlocks([
            ParaInfo(text: "甲", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "乙", lvl: 0, bullet: true, ordered: false)
        ], origin)
        TestRunner.equal(two.count, 1, "two bullets -> one block")
        TestRunner.equal(two.first?.kind ?? .paragraph, .list, "two bullets -> list")
        TestRunner.equal(two.first?.items?.count ?? -1, 2, "list has 2 items")
    }

    do {
        let origin = BlockOrigin(from: "pptx", page: 1, index: 0)
        let blocks = paragraphsToBlocks([
            ParaInfo(text: "甲", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "乙", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "一段说明", lvl: 0, bullet: false, ordered: false),
            ParaInfo(text: "丙", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "丁", lvl: 0, bullet: true, ordered: false)
        ], origin)
        TestRunner.equal(blocks.count, 3, "mixed blocks count")
        TestRunner.equal(blocks.first?.kind ?? .paragraph, .list, "mixed first list")
        TestRunner.equal(blocks.count > 1 ? blocks[1].kind : .heading, .paragraph, "mixed second paragraph")
        TestRunner.equal(blocks.count > 2 ? blocks[2].kind : .paragraph, .list, "mixed third list")
    }

    do {
        let block = bulletListOf([
            ParaInfo(text: "一级甲", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "二级", lvl: 1, bullet: true, ordered: false),
            ParaInfo(text: "一级乙", lvl: 0, bullet: true, ordered: false)
        ], BlockOrigin(from: "pptx", page: 1, index: 0))
        let items = block.items ?? []
        TestRunner.equal(items.count, 2, "nested list top items")
        TestRunner.equal(items.first?.children.count ?? -1, 1, "nested first item has child")
        let childText = items.first?.children.first?.inlines.first?.text ?? ""
        TestRunner.equal(childText, "二级", "nested child text")
        TestRunner.equal(items.count > 1 ? items[1].children.count : -1, 0, "second top item no children")
    }

    do {
        let block = bulletListOf([
            ParaInfo(text: "甲", lvl: 0, bullet: true, ordered: false),
            ParaInfo(text: "跳到三级", lvl: 2, bullet: true, ordered: false)
        ], BlockOrigin(from: "pptx", page: 1, index: 0))
        let items = block.items ?? []
        TestRunner.equal(items.count, 1, "level jump top items")
        TestRunner.equal(items.first?.children.count ?? -1, 1, "level jump child count")
        TestRunner.equal(items.first?.children.first?.children.count ?? -1, 0, "level jump no empty intermediary")
    }

    do {
        let block = bulletListOf([
            ParaInfo(text: "甲", lvl: 0, bullet: true, ordered: true),
            ParaInfo(text: "乙", lvl: 0, bullet: true, ordered: false)
        ], BlockOrigin(from: "pptx", page: 1, index: 0))
        TestRunner.equal(block.ordered ?? false, true, "ordered from first item only")
    }

    do {
        let layoutXml = "<p:sldLayout \(pptxNS)><p:cSld><p:spTree>" +
            "<p:sp><p:nvSpPr><p:cNvPr id=\"1\" name=\"标题\"/><p:cNvSpPr/>" +
            "<p:nvPr><p:ph type=\"title\"/></p:nvPr></p:nvSpPr></p:sp>" +
            "<p:sp><p:nvSpPr><p:cNvPr id=\"2\" name=\"内容\"/><p:cNvSpPr/>" +
            "<p:nvPr><p:ph type=\"body\" idx=\"1\"/></p:nvPr></p:nvSpPr></p:sp>" +
            "</p:spTree></p:cSld></p:sldLayout>"
        let index = buildLayoutIndex([PptxLayoutFile(path: "slideLayouts/slideLayout1.xml", xml: layoutXml)])
        TestRunner.equal(layoutTypeOf(index, "slideLayouts/slideLayout1.xml", 1), "body", "layout idx inheritance")
        TestRunner.equal(layoutTypeOf(index, "slideLayouts/slideLayout1.xml", 99), "", "layout idx miss")
        TestRunner.equal(layoutTypeOf(index, "slideLayouts/slideLayout9.xml", 1), "", "layout path miss")
    }

    TestRunner.equal(isNoisePlaceholder("sldNum"), true, "noise sldNum")
    TestRunner.equal(isNoisePlaceholder("dt"), true, "noise dt")
    TestRunner.equal(isNoisePlaceholder("ftr"), true, "noise ftr")
    TestRunner.equal(isNoisePlaceholder("hdr"), true, "noise hdr")
    TestRunner.equal(isNoisePlaceholder("sldImg"), true, "noise sldImg")
    TestRunner.equal(isNoisePlaceholder("title"), false, "title not noise")
    TestRunner.equal(isNoisePlaceholder("body"), false, "body not noise")

    do {
        let body = pptxTextShape(" type=\"title\"", pptxPara("第一页"), 100) +
            pptxTextShape(" type=\"sldNum\"", pptxPara("3"), 5000) +
            pptxTextShape(" idx=\"1\"", pptxBullet("要点甲") + pptxBullet("要点乙"), 2000)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "第一页", "slide title")
        let text = result.blocks.map { blockText($0) }.joined(separator: "\n")
        TestRunner.check(!text.contains("3"), "page number placeholder dropped")
        TestRunner.check(text.contains("要点甲"), "body bullets kept")
    }

    do {
        let body = pptxTextShape(" idx=\"1\"", pptxBullet("正文要点甲") + pptxBullet("正文要点乙"), 2000) +
            pptxTextShape(" type=\"title\"", pptxPara("页标题"), 100)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "页标题", "shape y sort picks title")
    }

    do {
        let group = "<p:grpSp><p:nvGrpSpPr><p:cNvPr id=\"9\" name=\"组合 1\"/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>" +
            "<p:grpSpPr><a:xfrm><a:off x=\"0\" y=\"4000\"/><a:ext cx=\"10\" cy=\"10\"/></a:xfrm></p:grpSpPr>" +
            pptxTextShape(" idx=\"2\"", pptxBullet("组内甲") + pptxBullet("组内乙"), 0) +
            "</p:grpSp>"
        let body = group + pptxTextShape(" type=\"title\"", pptxPara("标题在上"), 100)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        let items = result.blocks.first?.items ?? []
        let texts = items.map { inlineToText($0.inlines) }
        TestRunner.equal(texts, ["组内甲", "组内乙"], "group keeps inner order")
        TestRunner.equal(result.title, "标题在上", "group title above")
    }

    do {
        let body = "<p:sp><p:nvSpPr><p:cNvPr id=\"5\" name=\"无坐标\"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>" +
            "<p:txBody><a:bodyPr/>" + pptxPara("没有位置的一段") + "</p:txBody></p:sp>" +
            pptxTextShape(" type=\"title\"", pptxPara("真标题"), 100)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "真标题", "no-position shape does not steal title")
    }

    do {
        let body = pptxPlainShape(pptxPara("一页只有一段话"), 100)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "", "single shape page not guessed title")
        TestRunner.equal(result.blocks.count, 1, "single shape page yields one block")
    }

    do {
        let body = pptxPlainShape(pptxPara("这是最上面的一句"), 100) +
            pptxPlainShape(pptxBullet("要点甲") + pptxBullet("要点乙"), 3000)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "这是最上面的一句", "top short text guessed title")
        TestRunner.equal(result.titleGuessed, true, "guessed title flagged")
    }

    do {
        let body = pptxPlainShape(pptxPara("页脚附近一句"), 6000000) +
            pptxPlainShape(pptxBullet("要点甲") + pptxBullet("要点乙"), 1000)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "", "lower half text not guessed title")
    }

    do {
        let long = String(repeating: "字", count: 130)
        let longer = String(repeating: "句", count: 200)
        let body = pptxPlainShape(pptxPara(long), 100) + pptxPlainShape(pptxPara(longer), 3000)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "", "too long text not guessed title")
    }

    do {
        let body = pptxPlainShape(pptxBullet("要点甲") + pptxBullet("要点乙"), 100) +
            pptxPlainShape(pptxPara("底下一句"), 5600000)
        let slide = pptxSlideFile("slides/slide1.xml", body)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        TestRunner.equal(result.title, "", "bullet cluster not guessed title")
    }

    do {
        func tableFrame(_ rows: String) -> String {
            "<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id=\"6\" name=\"表格 3\"/><p:cNvGraphicFramePr/><p:nvPr/>" +
                "</p:nvGraphicFramePr><p:xfrm><a:off x=\"0\" y=\"2000\"/><a:ext cx=\"10\" cy=\"10\"/></p:xfrm>" +
                "<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/table\">" +
                "<a:tbl><a:tblPr firstRow=\"1\"/>\(rows)</a:tbl>" +
                "</a:graphicData></a:graphic></p:graphicFrame>"
        }
        func tableRow(_ cells: [String]) -> String {
            var out = "<a:tr>"
            for cell in cells {
                out += "<a:tc><a:txBody><a:bodyPr/>\(pptxPara(cell))</a:txBody></a:tc>"
            }
            return out + "</a:tr>"
        }

        let frame = tableFrame(tableRow(["季度", "金额"]) + tableRow(["Q3", "12800"]))
        let slide = pptxSlideFile("slides/slide1.xml", pptxTextShape(" type=\"title\"", pptxPara("销售"), 100) + frame)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        let tables = pptxBlocksOfKind(result.blocks, .table)
        TestRunner.equal(tables.count, 1, "table frame yields table")
        TestRunner.equal(tables.first?.header ?? [], ["季度", "金额"], "ppt table header first row")
        TestRunner.equal(tables.first?.rows ?? [], [["Q3", "12800"]], "ppt table body")

        let merged = "<a:tr><a:tc gridSpan=\"2\"><a:txBody><a:bodyPr/>" +
            pptxPara("合并标题") + "</a:txBody></a:tc>" +
            "<a:tc><a:txBody><a:bodyPr/>" + pptxPara("第三列") + "</a:txBody></a:tc></a:tr>"
        let mergedSlide = pptxSlideFile("slides/slide1.xml", tableFrame(merged + tableRow(["甲", "乙", "丙"])))
        let mergedResult = readSlideContent(mergedSlide, buildLayoutIndex(nil), 6858000, 1)
        let mergedTables = pptxBlocksOfKind(mergedResult.blocks, .table)
        TestRunner.equal(mergedTables.first?.header ?? [], ["合并标题", "", "第三列"], "gridSpan pads blanks")

        let unevenSlide = pptxSlideFile("slides/slide1.xml", tableFrame(tableRow(["甲", "乙", "丙"]) + tableRow(["一", "二"])))
        let unevenResult = readSlideContent(unevenSlide, buildLayoutIndex(nil), 6858000, 1)
        let unevenTables = pptxBlocksOfKind(unevenResult.blocks, .table)
        let unevenRows = unevenTables.first?.rows ?? []
        TestRunner.equal(unevenRows.first?.count ?? -1, 3, "uneven table row padded to max cols")
        TestRunner.equal(unevenRows.first?[2] ?? "x", "", "uneven table padded cell empty")

        let singleSlide = pptxSlideFile("slides/slide1.xml", tableFrame(tableRow(["唯一一格"])))
        let singleResult = readSlideContent(singleSlide, buildLayoutIndex(nil), 6858000, 1)
        let singleTables = pptxBlocksOfKind(singleResult.blocks, .table)
        TestRunner.equal(singleTables.count, 1, "single-cell table kept")
        TestRunner.equal(singleTables.first?.header ?? [], ["唯一一格"], "single-cell table header")
    }

    do {
        let tc = pptxRoot("<a:tc><a:txBody><a:bodyPr/>\(pptxPara("第一行"))\(pptxPara("第二行"))</a:txBody></a:tc>")
        TestRunner.equal(cellTextOf(tc), "第一行 第二行", "cellTextOf joins paragraphs")
    }

    do {
        let pic = "<p:pic><p:nvPicPr><p:cNvPr id=\"7\" name=\"图片 4\" descr=\"组织架构图\"/>" +
            "<p:cNvPicPr/><p:nvPr/></p:nvPicPr>" +
            "<p:blipFill><a:blip r:embed=\"rId2\"/></p:blipFill>" +
            "<p:spPr><a:xfrm><a:off x=\"0\" y=\"3000\"/><a:ext cx=\"10\" cy=\"10\"/></a:xfrm></p:spPr></p:pic>"
        let rels = "<Relationships><Relationship Id=\"rId2\" " +
            "Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image\" " +
            "Target=\"../media/image1.png\"/></Relationships>"
        let slide = pptxSlideFile("slides/slide1.xml", pic, rels)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        let images = pptxBlocksOfKind(result.blocks, .image)
        TestRunner.equal(images.count, 1, "image block emitted")
        TestRunner.equal(images.first?.src ?? "", "media/image1.png", "image src from rels")
        TestRunner.equal(images.first?.alt ?? "", "组织架构图", "image alt from descr")
    }

    do {
        let chart = "<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id=\"8\" name=\"图表 5\"/>" +
            "<p:cNvGraphicFramePr/><p:nvPr/></p:nvGraphicFramePr>" +
            "<p:xfrm><a:off x=\"0\" y=\"3000\"/><a:ext cx=\"10\" cy=\"10\"/></p:xfrm>" +
            "<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/chart\"/></a:graphic>" +
            "</p:graphicFrame>"
        let slide = pptxSlideFile("slides/slide1.xml", chart)
        let result = readSlideContent(slide, buildLayoutIndex(nil), 6858000, 1)
        let text = result.blocks.map { blockText($0) }.joined(separator: "\n")
        TestRunner.check(text.contains("图表"), "chart placeholder paragraph emitted")
    }

    do {
        let notes = "<p:notes \(pptxNS)><p:cSld><p:spTree><p:nvGrpSpPr/><p:grpSpPr/>" +
            pptxTextShape(" type=\"sldImg\"", pptxPara("缩略图"), 0) +
            pptxTextShape(" type=\"body\"", pptxPara("这里要停顿一下") + pptxPara("然后讲第二个要点"), 1000) +
            pptxTextShape(" type=\"sldNum\"", pptxPara("12"), 5000) +
            "</p:spTree></p:cSld></p:notes>"
        TestRunner.equal(extractNoteParagraphs(notes), ["这里要停顿一下", "然后讲第二个要点"], "notes take body only")
    }

    TestRunner.equal(extractNoteParagraphs(nil), [], "missing notes nil")
    TestRunner.equal(extractNoteParagraphs(""), [], "missing notes empty")
    TestRunner.equal(extractNoteParagraphs("<p:notes"), [], "missing notes malformed")

    do {
        let doc = readPptx(pptxTwoSlideParts(), "demo.pptx")
        let headings = pptxBlocksOfKind(doc.blocks, .heading)
        TestRunner.equal(headings.count, 2, "pptx headings count")
        TestRunner.equal(headings.first?.level ?? 0, 1, "first heading h1")
        TestRunner.equal(inlineToText(headings.first?.inlines ?? []), "封面标题", "first heading text")
        TestRunner.equal(headings.count > 1 ? headings[1].level ?? 0 : 0, 2, "second heading h2")
        TestRunner.equal(headings.count > 1 ? inlineToText(headings[1].inlines ?? []) : "", "第二页的真实标题", "second heading text")
    }

    do {
        let doc = readPptx(pptxTwoSlideParts(), "demo.pptx")
        TestRunner.equal(doc.structureInferred, false, "declared titles not inferred")
    }

    do {
        let doc = readPptx(pptxTwoSlideParts(), "demo.pptx")
        let headings = pptxBlocksOfKind(doc.blocks, .heading)
        TestRunner.equal(headings.count >= 2 ? inlineToText(headings[0].inlines ?? []) : "", "封面标题", "e2e first title")
        TestRunner.equal(headings.count >= 2 ? inlineToText(headings[1].inlines ?? []) : "", "第二页的真实标题", "e2e second title")
        let lists = pptxBlocksOfKind(doc.blocks, .list)
        let itemTexts = (lists.first?.items ?? []).map { inlineToText($0.inlines) }
        TestRunner.equal(itemTexts, ["乙一", "乙二"], "e2e bullet list items")
    }

    do {
        let parts = PptxParts(
            presentationXml: "<p:presentation><p:sldIdLst",
            slides: [pptxSlideFile("slides/slide1.xml", pptxSimpleSlide("甲页", pptxPara("内容甲")))]
        )
        let doc = readPptx(parts, "broken-map.pptx")
        TestRunner.equal(pptxBlocksOfKind(doc.blocks, .heading).count, 1, "malformed presentation falls back to file order")
    }

    do {
        let notes = "<p:notes \(pptxNS)><p:cSld><p:spTree><p:nvGrpSpPr/><p:grpSpPr/>" +
            pptxTextShape(" type=\"body\"", pptxPara("口播稿第一句"), 1000) +
            "</p:spTree></p:cSld></p:notes>"
        let parts = PptxParts(
            presentationXml: pptxPresentationXml(["rId2"]),
            relsXml: "<Relationships><Relationship Id=\"rId2\" " +
                "Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" " +
                "Target=\"slides/slide1.xml\"/></Relationships>",
            slides: [pptxSlideFile("slides/slide1.xml", pptxSimpleSlide("一页", pptxPara("正文")), nil, notes)]
        )
        let doc = readPptx(parts, "notes.pptx")
        let quotes = pptxBlocksOfKind(doc.blocks, .quote)
        TestRunner.equal(quotes.count, 1, "notes rendered as quote")
        let children = quotes.first?.children ?? []
        TestRunner.equal(children.count, 2, "quote has label + note")
        let label = children.first?.inlines?.first
        TestRunner.equal(label?.kind ?? .text, .bold, "quote label bold")
        TestRunner.equal(label?.text ?? "", "备注", "quote label text")
        TestRunner.equal(children.count > 1 ? inlineToText(children[1].inlines ?? []) : "", "口播稿第一句", "note paragraph in quote")
    }

    do {
        let parts = PptxParts(
            presentationXml: pptxPresentationXml(["rId2"]),
            slides: [pptxSlideFile("slides/slide1.xml", pptxSimpleSlide("一页", pptxPara("内容")))]
        )
        TestRunner.check(MAX_SLIDES >= 100, "MAX_SLIDES at least 100")
        let doc = readPptx(parts, "x.pptx")
        TestRunner.check(!doc.blocks.isEmpty, "pptx with one slide yields blocks")
    }

    do {
        let doc = readPptx(pptxTwoSlideParts(), "demo.pptx")
        TestRunner.equal(doc.sourceKind, "pptx", "pptx sourceKind")
        TestRunner.equal(doc.sourceName, "demo.pptx", "pptx sourceName")
        TestRunner.equal(pptxBlocksOfKind(doc.blocks, .heading).count, 2, "pptx e2e headings count")
    }

    do {
        let doc = readPptx(PptxParts(presentationXml: "", slides: []), "empty.pptx")
        TestRunner.equal(doc.blocks.count, 0, "pptx no slides -> empty blocks")
        TestRunner.equal(doc.sourceKind, "pptx", "pptx empty sourceKind")
    }
}
