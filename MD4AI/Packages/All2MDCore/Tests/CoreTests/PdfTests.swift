import Foundation
import All2MDCore

private func pdfItem(_ text: String, _ x: Double, _ y: Double, _ size: Double) -> PdfTextItem {
    PdfTextItem(text: text, x: x, y: y, size: size)
}

private func pdfPage(_ no: Int, _ items: [PdfTextItem], _ height: Double = 842) -> PdfPageText {
    PdfPageText(page: no, width: 595, height: height, items: items, plain: "")
}

private func pdfSamplePage(_ no: Int) -> PdfPageText {
    var items: [PdfTextItem] = [
        pdfItem("内部资料 · 请勿外传", 72, 820, 9)
    ]
    if no == 1 {
        items.append(pdfItem("供应商接入须知", 200, 760, 22))
    }
    items.append(pdfItem("一、开通前准备", 72, 700, 16))
    items.append(pdfItem("接入前需要准备以下材料，包括营业执照、开户许可证与", 72, 670, 10.5))
    items.append(pdfItem("法人身份证明。缺少任何一项都会导致审核不通过。", 72, 656, 10.5))
    items.append(pdfItem("二、字段说明", 72, 600, 16))
    items.append(pdfItem("以上字段均不可为空，否则结算会被打回。", 72, 570, 10.5))
    items.append(pdfItem("第 \(no) 页 / 共 3 页", 280, 40, 9))
    return pdfPage(no, items)
}

private func pdfTwoColumnPage() -> PdfPageText {
    var items: [PdfTextItem] = []
    let ys: [Double] = [700, 686, 672, 658]
    for (i, y) in ys.enumerated() {
        items.append(pdfItem("左栏第\(i + 1)行的正文内容测试文字", 72, y, 10))
        items.append(pdfItem("右栏第\(i + 1)行的正文内容测试文字", 320, y, 10))
    }
    return pdfPage(1, items)
}

@MainActor
func runPdfTests() {
    do {
        print("[PdfLayout]")
        TestRunner.equal(endsStrongly("这句话结束了。"), true, "pdf: strong end full stop")
        TestRunner.equal(endsStrongly("这是问句吗？"), true, "pdf: strong end question mark")
        TestRunner.equal(endsStrongly("这里只是逗号，"), false, "pdf: comma is not strong end")
        TestRunner.equal(endsStrongly("分号也不算；"), false, "pdf: semicolon is not strong end")
        TestRunner.equal(endsStrongly("他说：“可以。”"), true, "pdf: strong end strips closing quote")

        TestRunner.equal(inferDescending([pdfItem("a", 0, 800, 10), pdfItem("b", 0, 100, 10)]), true, "pdf: descending y inferred")
        TestRunner.equal(inferDescending([pdfItem("a", 0, 100, 10), pdfItem("b", 0, 800, 10)]), false, "pdf: ascending y inferred")
        TestRunner.equal(inferDescending([pdfItem("a", 0, 500, 10)]), true, "pdf: single item assumes descending")

        let lineItems: [PdfTextItem] = [
            pdfItem("第二条", 72, 700, 10.5),
            pdfItem("结算周期", 110, 700, 10.5),
            pdfItem("Hello", 72, 680, 10.5),
            pdfItem("world", 105, 680, 10.5)
        ]
        let composed = groupIntoLines(lineItems, 1, true)
        TestRunner.equal(composed.count, 2, "pdf: two lines grouped")
        TestRunner.equal(composed[0].text, "第二条结算周期", "pdf: CJK pieces join without space")
        TestRunner.equal(composed[1].text, "Hello world", "pdf: latin pieces join with space")

        let single: [PdfTextItem] = [pdfItem("第一行\n第二行\n第三行", 72, 700, 10.5)]
        let split = splitMultilineItems(single, true)
        TestRunner.equal(split.count, 3, "pdf: multiline item split into three")
        let splitLinesResult = groupIntoLines(split, 1, true)
        TestRunner.equal(splitLinesResult.count, 3, "pdf: split items become three lines")
        TestRunner.equal(splitLinesResult[0].text, "第一行", "pdf: first split line text")
        TestRunner.equal(splitLinesResult[2].text, "第三行", "pdf: third split line text")

        let sampleLines = groupIntoLines(pdfSamplePage(1).items, 1, true)
        TestRunner.equal(bodySizeOf(sampleLines), 10.5, "pdf: body size weighted by chars")

        TestRunner.equal(normalizeForRepeat("第 3 页 / 共 3 页"), "第 # 页 / 共 # 页", "pdf: repeat key hides page 3")
        TestRunner.equal(normalizeForRepeat("第 12 页 / 共 30 页"), "第 # 页 / 共 # 页", "pdf: repeat key hides page 12")

        let pages: [PdfPageText] = [pdfSamplePage(1), pdfSamplePage(2), pdfSamplePage(3)]
        let result = layoutPages(pages)
        for block in result.reflowed {
            TestRunner.check(!block.text.contains("内部资料"), "pdf: running header dropped (\(block.text))")
            TestRunner.check(block.text.range(of: "第\\s*\\d+\\s*页", options: .regularExpression) == nil, "pdf: page number dropped (\(block.text))")
        }
        TestRunner.equal(result.droppedLines, 6, "pdf: six running lines dropped across three pages")
        TestRunner.check(result.baseSize > 0, "pdf: base size detected")

        let headingResult = layoutPages([pdfSamplePage(1), pdfSamplePage(2), pdfSamplePage(3)])
        var levels: [Int] = []
        for block in headingResult.reflowed where block.kind == .heading {
            levels.append(block.level)
        }
        TestRunner.check(levels.contains(1), "pdf: h1 detected")
        TestRunner.check(levels.contains(2), "pdf: h2 detected")
        TestRunner.check(headingResult.headingCount >= 3, "pdf: enough headings inferred")

        let paragraphItems: [PdfTextItem] = [
            pdfItem("第一段的第一行，这一行还没说完，", 72, 700, 10.5),
            pdfItem("接着说完了。", 72, 686, 10.5),
            pdfItem("这是第二段，它独立成段。", 72, 656, 10.5)
        ]
        let paragraphResult = layoutPages([pdfPage(1, paragraphItems)])
        var paragraphs: [String] = []
        for block in paragraphResult.reflowed where block.kind == .paragraph {
            paragraphs.append(block.text)
        }
        TestRunner.equal(paragraphs.count, 2, "pdf: line gap splits paragraphs")
        TestRunner.equal(paragraphs[0], "第一段的第一行，这一行还没说完，接着说完了。", "pdf: wrapped lines merge")
        TestRunner.equal(paragraphs[1], "这是第二段，它独立成段。", "pdf: second paragraph text")

        let sentenceItems: [PdfTextItem] = [
            pdfItem("第一段到此结束。", 72, 700, 10.5),
            pdfItem("第二段从这里开始，行距其实很正常。", 72, 686, 10.5)
        ]
        let sentenceResult = layoutPages([pdfPage(1, sentenceItems)])
        let sentenceParagraphs = sentenceResult.reflowed.filter { $0.kind == .paragraph }
        TestRunner.equal(sentenceParagraphs.count, 2, "pdf: strong ending breaks paragraph")

        let indentItems: [PdfTextItem] = [
            pdfItem("上一段的结尾没有句号", 72, 700, 10.5),
            pdfItem("缩进两格开始新一段，这行看起来像是缩进的。", 96, 686, 10.5)
        ]
        let indentResult = layoutPages([pdfPage(1, indentItems)])
        let indentParagraphs = indentResult.reflowed.filter { $0.kind == .paragraph }
        TestRunner.equal(indentParagraphs.count, 2, "pdf: first-line indent starts paragraph")

        let read = readPdf(pages, "供应商接入须知.pdf")
        TestRunner.equal(read.channel, PDF_CHANNEL_LAYOUT, "pdf: layout channel used")
        TestRunner.equal(read.pageCount, 3, "pdf: page count")
        TestRunner.equal(read.imageOnlyPages, 0, "pdf: no image-only pages")
        TestRunner.equal(read.doc.structureInferred, true, "pdf: structure inferred")
        TestRunner.equal(read.doc.sourceKind, "pdf", "pdf: source kind")
        let markdown = writeMarkdown(read.doc.blocks)
        let markdownLines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        TestRunner.check(markdownLines.contains("# 供应商接入须知"), "pdf: markdown h1")
        TestRunner.check(markdownLines.contains("## 一、开通前准备"), "pdf: markdown h2 one")
        TestRunner.check(markdownLines.contains("## 二、字段说明"), "pdf: markdown h2 two")
        TestRunner.check(!markdown.contains("内部资料"), "pdf: markdown drops header")
        TestRunner.check(!markdown.contains("第 1 页"), "pdf: markdown drops page number")

        let plainPage = PdfPageText(
            page: 1,
            width: 595,
            height: 842,
            items: [],
            plain: "第一段内容在这里。\n\n第二段内容在这里。"
        )
        let plainRead = readPdf([plainPage], "x.pdf")
        TestRunner.equal(plainRead.channel, PDF_CHANNEL_PLAIN, "pdf: plain fallback channel")
        TestRunner.check(plainRead.doc.blocks.count >= 2, "pdf: plain fallback splits blocks")
        TestRunner.equal(plainRead.doc.structureInferred, true, "pdf: plain fallback inferred")

        let scan = PdfPageText(page: 1, width: 595, height: 842, items: [], plain: "")
        let scan2 = PdfPageText(page: 2, width: 595, height: 842, items: [], plain: "")
        let scanRead = readPdf([scan, scan2], "scan.pdf")
        TestRunner.equal(scanRead.channel, PDF_CHANNEL_NONE, "pdf: scan uses none channel")
        TestRunner.equal(scanRead.imageOnlyPages, 2, "pdf: scan image-only page count")
        TestRunner.equal(scanRead.doc.blocks.count, 0, "pdf: scan has no blocks")
        let scanDesc = describePdfRead(scanRead)
        TestRunner.check(scanDesc.contains("OCR"), "pdf: scan description mentions OCR")

        let footerP1 = pdfPage(1, [
            pdfItem("正文第一段，内容足够长，不会被当成页眉。", 72, 700, 10.5),
            pdfItem("（以下无正文）", 72, 60, 10.5)
        ])
        let footerP2 = pdfPage(2, [
            pdfItem("正文第二段，内容也足够长，不会被当成页眉。", 72, 700, 10.5),
            pdfItem("（以下无正文）", 72, 60, 10.5)
        ])
        let footerResult = layoutPages([footerP1, footerP2])
        let bodyKept = footerResult.reflowed.filter { $0.text.contains("正文第") }.count
        TestRunner.equal(bodyKept, 2, "pdf: body lines kept near footer")

        let singlePageResult = layoutPages([pdfSamplePage(1)])
        let hasHeader = singlePageResult.reflowed.contains { $0.text.contains("内部资料") }
        TestRunner.equal(hasHeader, true, "pdf: single page keeps running header")

        let kindsRead = readPdf([pdfSamplePage(1), pdfSamplePage(2), pdfSamplePage(3)], "a.pdf")
        var kinds: [String] = []
        for block in kindsRead.doc.blocks where !kinds.contains(block.kind.rawValue) {
            kinds.append(block.kind.rawValue)
        }
        TestRunner.check(kinds.contains(BlockKind.heading.rawValue), "pdf: heading block present")
        TestRunner.check(kinds.contains(BlockKind.paragraph.rawValue), "pdf: paragraph block present")
        TestRunner.equal(kindsRead.doc.blocks.first?.kind, BlockKind.heading, "pdf: first block is heading")
        TestRunner.equal(
            inlineToText(kindsRead.doc.blocks.first?.inlines ?? []),
            "供应商接入须知",
            "pdf: first heading text"
        )

        let spacedItems: [PdfTextItem] = [
            pdfItem("产品尺寸：", 72, 700, 10.5),
            pdfItem("680×400×453mm", 165, 700, 10.5)
        ]
        let spacedLines = groupIntoLines(spacedItems, 1, true)
        TestRunner.equal(spacedLines.count, 1, "pdf: wide gap stays on one line")
        TestRunner.equal(spacedLines[0].text, "产品尺寸： 680×400×453mm", "pdf: wide gap inserts space")

        let tightItems: [PdfTextItem] = [
            pdfItem("容感", 72, 700, 10),
            pdfItem("应", 92, 700, 10)
        ]
        let tightLines = groupIntoLines(tightItems, 1, true)
        TestRunner.equal(tightLines[0].text, "容感应", "pdf: small CJK gap inserts no space")

        var tableItems: [PdfTextItem] = []
        let tableRows: [[String]] = [
            ["产品", "单价", "数量"],
            ["A 型", "100", "3"],
            ["B 型", "200", "5"],
            ["C 型", "300", "7"]
        ]
        for (r, row) in tableRows.enumerated() {
            let y = 700 - Double(r) * 14
            tableItems.append(pdfItem(row[0], 72, y, 10))
            tableItems.append(pdfItem(row[1], 200, y, 10))
            tableItems.append(pdfItem(row[2], 300, y, 10))
        }
        let tableRead = readPdf([pdfPage(1, tableItems)], "t.pdf")
        var table: DocBlock? = nil
        for block in tableRead.doc.blocks where block.kind == .table {
            table = block
        }
        TestRunner.check(table != nil, "pdf: table detected")
        TestRunner.equal(table?.header ?? [], ["产品", "单价", "数量"], "pdf: table header")
        TestRunner.equal(table?.rows?.count ?? 0, 3, "pdf: table body row count")
        TestRunner.equal(table?.rows?.first ?? [], ["A 型", "100", "3"], "pdf: first table row")
        TestRunner.equal(tableRead.tableCount, 1, "pdf: table count reported")

        let raggedItems: [PdfTextItem] = [
            pdfItem("1. 电容感应", 72, 700, 9),
            pdfItem("脚感冲水2.一键旋钮", 200, 700, 9),
            pdfItem("材质：", 72, 686, 9),
            pdfItem("排污方式：", 72, 672, 9),
            pdfItem("地排污", 400, 672, 9),
            pdfItem("着座感应4.离座冲水5.停电冲水", 72, 658, 9)
        ]
        let raggedRead = readPdf([pdfPage(1, raggedItems)], "t.pdf")
        TestRunner.check(raggedRead.doc.blocks.allSatisfy { $0.kind != .table }, "pdf: ragged rows are not a table")
        TestRunner.equal(raggedRead.tableCount, 0, "pdf: ragged rows table count zero")

        let twoColRead = readPdf([pdfTwoColumnPage()], "two-col.pdf")
        TestRunner.equal(twoColRead.columnPages, 1, "pdf: two-column page detected")
        var twoColTexts: [String] = []
        for block in twoColRead.doc.blocks {
            let t = inlineToText(block.inlines ?? [])
            if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                twoColTexts.append(t)
            }
        }
        let allTwoCol = twoColTexts.joined(separator: "\n")
        let idxLeft1 = allTwoCol.range(of: "左栏第1行")?.lowerBound
        let idxLeft4 = allTwoCol.range(of: "左栏第4行")?.lowerBound
        let idxRight1 = allTwoCol.range(of: "右栏第1行")?.lowerBound
        if let idxLeft1, let idxLeft4, let idxRight1 {
            TestRunner.check(idxLeft4 > idxLeft1, "pdf: left column lines stay together")
            TestRunner.check(idxRight1 > idxLeft4, "pdf: right column follows left")
        } else {
            TestRunner.check(false, "pdf: two-column markers present")
        }
        TestRunner.equal(allTwoCol.contains("左栏第1行的正文内容测试文字 右栏"), false, "pdf: no interleaved left/right line")

        let singleColumnItems: [PdfTextItem] = [
            pdfItem("第一行的正文内容足够长到不像是表格单元格", 72, 700, 10),
            pdfItem("第二行的正文内容足够长到不像是表格单元格", 72, 686, 10),
            pdfItem("第三行的正文内容足够长到不像是表格单元格", 72, 672, 10)
        ]
        let singleColumnLines = groupIntoLines(splitMultilineItems(singleColumnItems, true), 1, true)
        TestRunner.check(findColumnGutter(singleColumnLines) == nil, "pdf: single column has no gutter")
        let singleOrdered = orderColumns(singleColumnLines, true)
        TestRunner.equal(singleOrdered.map(\.text), singleColumnLines.map(\.text), "pdf: single column order unchanged")

        var threeColItems: [PdfTextItem] = []
        let threeColXs: [Double] = [72, 240, 400]
        for r in 0..<4 {
            for c in 0..<threeColXs.count {
                threeColItems.append(pdfItem("第\(c + 1)栏第\(r + 1)行正文内容测试", threeColXs[c], 700 - Double(r) * 14, 10))
            }
        }
        let threeColLines = groupIntoLines(splitMultilineItems(threeColItems, true), 1, true)
        TestRunner.check(findColumnGutter(threeColLines) == nil, "pdf: three columns rejected")

        var tableShapeItems: [PdfTextItem] = []
        for r in 0..<4 {
            tableShapeItems.append(pdfItem("A型", 72, 700 - Double(r) * 14, 9))
            tableShapeItems.append(pdfItem("1280", 200, 700 - Double(r) * 14, 9))
            tableShapeItems.append(pdfItem("3件", 330, 700 - Double(r) * 14, 9))
        }
        let tableShapeLines = groupIntoLines(splitMultilineItems(tableShapeItems, true), 1, true)
        TestRunner.check(findColumnGutter(tableShapeLines) == nil, "pdf: short table cells not two-column")

        var marginItems: [PdfTextItem] = []
        for r in 0..<5 {
            marginItems.append(pdfItem("这是单栏正文的一整行长文字，占满页面宽度", 72, 700 - Double(r) * 14, 10))
        }
        marginItems.append(pdfItem("12", 520, 700, 10))
        let marginLines = groupIntoLines(splitMultilineItems(marginItems, true), 1, true)
        TestRunner.check(findColumnGutter(marginLines) == nil, "pdf: lone page number cannot form right column")

        var bannerItems: [PdfTextItem] = [pdfItem("第一章 总则与适用范围", 72, 740, 16)]
        let bannerYs: [Double] = [700, 686, 672, 658]
        for (i, y) in bannerYs.enumerated() {
            bannerItems.append(pdfItem("左栏第\(i + 1)行的正文内容测试文字", 72, y, 10))
            bannerItems.append(pdfItem("右栏第\(i + 1)行的正文内容测试文字", 320, y, 10))
        }
        let bannerLines = groupIntoLines(splitMultilineItems(bannerItems, true), 1, true)
        TestRunner.check(findColumnGutter(bannerLines) != nil, "pdf: title does not block gutter")
        let bannerOrdered = orderColumns(bannerLines, true)
        TestRunner.check(bannerOrdered.count > 0, "pdf: ordered banner lines present")
        TestRunner.check(bannerOrdered.first?.text.contains("第一章") ?? false, "pdf: title goes to left column first")

        var fullWidthItems: [PdfTextItem] = [
            pdfItem("这是一条横贯整个页面宽度的通栏标题用来测试排除逻辑", 72, 740, 10)
        ]
        for (i, y) in bannerYs.enumerated() {
            fullWidthItems.append(pdfItem("左栏第\(i + 1)行的正文内容测试文字", 72, y, 10))
            fullWidthItems.append(pdfItem("右栏第\(i + 1)行的正文内容测试文字", 320, y, 10))
        }
        let fullWidthLines = groupIntoLines(splitMultilineItems(fullWidthItems, true), 1, true)
        TestRunner.check(findColumnGutter(fullWidthLines) != nil, "pdf: full-width block does not block gutter")
        let fullWidthOrdered = orderColumns(fullWidthLines, true)
        let fullWidthJoined = fullWidthOrdered.map(\.text).joined(separator: "\n")
        let wideIndex = fullWidthJoined.range(of: "横贯整个页面宽度")?.lowerBound
        let firstLeftIndex = fullWidthJoined.range(of: "左栏第1行")?.lowerBound
        TestRunner.check(wideIndex != nil, "pdf: full-width block kept")
        if let wideIndex, let firstLeftIndex {
            TestRunner.check(wideIndex < firstLeftIndex, "pdf: full-width block ordered first")
        } else {
            TestRunner.check(false, "pdf: full-width block ordering")
        }

        let descRead = readPdf([pdfTwoColumnPage()], "two-col.pdf")
        let desc = describePdfRead(descRead)
        TestRunner.check(desc.contains("multi-column"), "pdf: description mentions two-column")
    }
}
