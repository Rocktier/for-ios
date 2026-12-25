import Foundation
import All2MDCore

private func fixtureURL(_ name: String) -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures")
        .appendingPathComponent(name)
}

private func loadDocxParts(_ archive: ZipArchive) throws -> DocxParts {
    var parts = DocxParts(documentXml: try archive.entryText(named: "word/document.xml"))
    let rels = try archive.entryText(named: "word/_rels/document.xml.rels")
    if !rels.isEmpty {
        parts.relsXml = rels
    }
    let numbering = try archive.entryText(named: "word/numbering.xml")
    if !numbering.isEmpty {
        parts.numberingXml = numbering
    }
    return parts
}

@MainActor
func runDocxSampleTests() {
    print("[Real DOCX sample]")
    do {
        let zip = try ZipArchive(contentsOf: fixtureURL("供应商接入须知.docx"))
        let parts = try loadDocxParts(zip)
        let doc = readDocx(parts, "供应商接入须知.docx")
        let markdown = writeMarkdown(doc.blocks)
        let lines = markdown.components(separatedBy: "\n")

        TestRunner.check(doc.blocks.count >= 10, "docx sample reads full document (blocks=\(doc.blocks.count))")
        TestRunner.check(markdown.count > 400, "docx sample markdown longer than 400 chars (len=\(markdown.count))")
        TestRunner.check(markdown.contains("请各供应商在 30 日内完成登记"), "docx sample reaches final sentence")

        let headings = doc.blocks.filter { $0.kind == .heading }
        TestRunner.equal(headings.count, 4, "docx sample has 4 headings")
        TestRunner.equal(doc.structureInferred, false, "docx sample structure not inferred")
        TestRunner.check(lines.contains("# 供应商接入须知"), "docx sample title is h1")
        TestRunner.check(lines.contains("## 一、开通前准备"), "docx sample section is h2")
        TestRunner.check(lines.contains("### 二、字段说明"), "docx sample subsection is h3")

        TestRunner.check(markdown.contains("**加粗**"), "docx sample bold run")
        TestRunner.check(markdown.contains("不该加粗的部分"), "docx sample explicit bold-off run present")
        TestRunner.check(!markdown.contains("**不该加粗的部分**"), "docx sample explicit bold-off run not bold")
        TestRunner.check(markdown.contains("[结算规则](https://example.com/settle)"), "docx sample hyperlink")

        TestRunner.check(lines.contains { $0.hasPrefix("1. 资质材料") }, "docx sample ordered list item")
        TestRunner.check(lines.contains { $0.hasPrefix("  1. 需要身份证与在职证明") }, "docx sample nested ordered item")
        TestRunner.check(lines.contains { $0.hasPrefix("以下这段是普通正文") }, "docx sample paragraph after list")

        TestRunner.check(markdown.contains("| 字段 | 含义 | 是否必填 |"), "docx sample table header")
        TestRunner.check(markdown.contains("| 以上字段均不可为空，缺失将导致对账失败 |  |  |"), "docx sample gridSpan row padded")

        let report = auditDocument(doc.blocks, markdown: markdown)
        let a4 = report.results.first { $0.meta.id == "A4" }
        TestRunner.check(a4 != nil && a4!.severity != .pass, "docx sample image without alt fails A4")
    } catch {
        TestRunner.check(false, "docx sample threw: \(error)")
    }
}

private func loadXlsxSampleParts(_ archive: ZipArchive) throws -> XlsxParts {
    XlsxParts(
        workbookXml: try archive.entryText(named: "xl/workbook.xml"),
        relsXml: try archive.entryText(named: "xl/_rels/workbook.xml.rels"),
        sharedStringsXml: try archive.entryText(named: "xl/sharedStrings.xml"),
        stylesXml: try archive.entryText(named: "xl/styles.xml"),
        sheets: [
            XlsxSheetFile(path: "worksheets/sheet1.xml", xml: try archive.entryText(named: "xl/worksheets/sheet1.xml")),
            XlsxSheetFile(path: "worksheets/sheet2.xml", xml: try archive.entryText(named: "xl/worksheets/sheet2.xml")),
        ]
    )
}

@MainActor
func runXlsxSampleTests() {
    print("[Real XLSX sample]")
    do {
        let zip = try ZipArchive(contentsOf: fixtureURL("sales-sample.xlsx"))
        let parts = try loadXlsxSampleParts(zip)
        let doc = readXlsx(parts, "sales-sample.xlsx")

        let titles = doc.blocks.compactMap { block -> String? in
            guard block.kind == .heading else { return nil }
            return "\(block.level ?? 0):\(inlineToText(block.inlines ?? []))"
        }
        TestRunner.equal(titles, ["1:销售明细", "2:2026 年第三季度销售明细", "1:库存"], "xlsx sample sheet headings")

        let tables = doc.blocks.filter { $0.kind == .table }
        TestRunner.check(tables.count == 2, "xlsx sample yields two tables (got \(tables.count))")
        if tables.count == 2 {
            TestRunner.equal(tables[0].header, ["日期", "客户", "金额", "备注"], "xlsx sample table header")
            TestRunner.equal(tables[0].rows, [
                ["2026-07-01", "甲公司", "12800", "含税"],
                ["2026-08-01", "乙公司", "9600", "月结 30 天"],
                ["2026-09-01", "丙公司", "15300", ""],
            ], "xlsx sample table rows")
            TestRunner.equal(tables[1].header, ["列1", "列2"], "xlsx sample second sheet placeholder header")
            TestRunner.equal(tables[1].rows, [["螺丝 M4", "120"], ["轴承 6203", "45"]], "xlsx sample second sheet rows")
        }

        let outcome = convertXlsx(parts: parts, fileName: "sales-sample.xlsx", bytes: 3095)
        TestRunner.equal(outcome.ok, true, "xlsx sample converts")
        TestRunner.equal(outcome.format, .xlsx, "xlsx sample format")
        TestRunner.equal(outcome.stats.tables, 2, "xlsx sample stats tables")
        TestRunner.check(outcome.markdown.contains("# 销售明细"), "xlsx sample markdown has sheet title")
        TestRunner.check(outcome.markdown.contains("| 2026-07-01 | 甲公司 | 12800 | 含税 |"), "xlsx sample markdown has data row")
        TestRunner.check(outcome.markdown.contains("## 2026 年第三季度销售明细"), "xlsx sample markdown has split title")
    } catch {
        TestRunner.check(false, "xlsx sample threw: \(error)")
    }
}

private func loadPptxSampleParts(_ archive: ZipArchive) throws -> PptxParts {
    var slides: [PptxSlideFile] = []
    for i in 1...4 {
        var slide = PptxSlideFile(
            path: "slides/slide\(i).xml",
            xml: try archive.entryText(named: "ppt/slides/slide\(i).xml"),
            relsXml: try archive.entryText(named: "ppt/slides/_rels/slide\(i).xml.rels")
        )
        if i == 3 {
            slide.notesXml = try archive.entryText(named: "ppt/notesSlides/notesSlide1.xml")
        }
        slides.append(slide)
    }
    return PptxParts(
        presentationXml: try archive.entryText(named: "ppt/presentation.xml"),
        relsXml: try archive.entryText(named: "ppt/_rels/presentation.xml.rels"),
        slides: slides,
        layouts: [
            PptxLayoutFile(path: "slideLayouts/slideLayout1.xml", xml: try archive.entryText(named: "ppt/slideLayouts/slideLayout1.xml"))
        ]
    )
}

@MainActor
func runPptxSampleTests() {
    print("[Real PPTX sample]")
    do {
        let zip = try ZipArchive(contentsOf: fixtureURL("quarterly-review.pptx"))
        let parts = try loadPptxSampleParts(zip)
        let doc = readPptx(parts, "quarterly-review.pptx")

        let headings = doc.blocks.filter { $0.kind == .heading }
        TestRunner.check(headings.count > 0 && inlineToText(headings[0].inlines ?? []) == "第三季度复盘", "pptx sample slide order follows sldIdLst")

        let markdown = writeMarkdown(doc.blocks)
        TestRunner.check(markdown.contains("# 第三季度复盘"), "pptx sample markdown h1")
        TestRunner.check(markdown.contains("## 收入结构"), "pptx sample markdown h2")
        TestRunner.check(markdown.contains("- "), "pptx sample markdown bullet list")
        TestRunner.check(markdown.contains("| "), "pptx sample markdown table")
        TestRunner.check(markdown.contains("> **备注**"), "pptx sample markdown notes quote")

        let lines = markdown.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        TestRunner.check(!lines.contains("1") && !lines.contains("2"), "pptx sample page-number placeholders dropped")

        let outcome = convertPptx(parts: parts, fileName: "quarterly-review.pptx", bytes: 8000)
        TestRunner.equal(outcome.ok, true, "pptx sample converts")
        let blocking = (outcome.report?.results ?? []).filter { $0.severity == .fail }.map { "\($0.meta.id):\($0.count)" }
        TestRunner.equal(blocking, [], "pptx sample audit has no blocking failures")
    } catch {
        TestRunner.check(false, "pptx sample threw: \(error)")
    }
}
