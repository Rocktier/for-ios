import Foundation
import All2MDCore

private func kinds(_ blocks: [DocBlock]) -> [BlockKind] {
    blocks.map(\.kind)
}

@MainActor
func runTextMarkdownTests() {
    reflowTests()
    reflowToBlocksTests()
    plainTextTests()
    csvTests()
    markdownTests()
}

// MARK: - ParagraphReflow

@MainActor
private func reflowTests() {
    print("[ParagraphReflow]")

    TestRunner.equal(joinLine("第一行", "第二行"), "第一行第二行", "joinLine: CJK lines join without space")
    TestRunner.equal(joinLine("hello", "world"), "hello world", "joinLine: Latin words get a space")
    TestRunner.equal(joinLine("inter-", "national"), "international", "joinLine: hyphenated break joins")
    TestRunner.equal(joinLine("2026-", "03"), "2026-03", "joinLine: numeric hyphen kept without space")
    TestRunner.equal(joinLine("型号 A-", "B2"), "型号 A- B2", "joinLine: letter after hyphen is not a break")
    TestRunner.equal(joinLine("", "x"), "x", "joinLine: empty left returns right")

    TestRunner.equal(collapseInnerSpaces("中 文 之 间"), "中文之间", "collapseInnerSpaces: drops CJK padding")
    TestRunner.equal(collapseInnerSpaces("Hello World"), "Hello World", "collapseInnerSpaces: keeps Latin spaces")
    TestRunner.equal(collapseInnerSpaces("中文 Hello 中文"), "中文 Hello 中文", "collapseInnerSpaces: mixed text keeps both spaces")
    TestRunner.equal(collapseInnerSpaces("a    b"), "a b", "collapseInnerSpaces: collapses runs")

    TestRunner.equal(isListItemStart("• 项目"), true, "isListItemStart: bullet")
    TestRunner.equal(isListItemStart("- 项目"), true, "isListItemStart: dash")
    TestRunner.equal(isListItemStart("1. 项目"), true, "isListItemStart: arabic dot")
    TestRunner.equal(isListItemStart("1、项目"), true, "isListItemStart: arabic enumeration comma")
    TestRunner.equal(isListItemStart("（1）项目"), true, "isListItemStart: full-width paren")
    TestRunner.equal(isListItemStart("① 项目"), true, "isListItemStart: circled number")
    TestRunner.equal(isListItemStart("-5 度"), false, "isListItemStart: negative number is not a list")
    TestRunner.equal(isListItemStart("—— 这是个破折号"), false, "isListItemStart: em dash is not a list")
    TestRunner.equal(isListItemStart("这是一句话。"), false, "isListItemStart: sentence is not a list")

    TestRunner.equal(stripListMarker("• 项目内容"), "项目内容", "stripListMarker: bullet")
    TestRunner.equal(stripListMarker("1. 第一项"), "第一项", "stripListMarker: arabic dot")

    TestRunner.equal(endsWithSentencePunct("结束了。"), true, "endsWithSentencePunct: period")
    TestRunner.equal(endsWithSentencePunct("一个标题"), false, "endsWithSentencePunct: no punctuation")
    TestRunner.equal(endsWithSentencePunct("他说：“好。”"), true, "endsWithSentencePunct: strips closing quote")

    TestRunner.equal(inferHeadingLevel("第三章 结算"), 1, "inferHeadingLevel: chapter is h1")
    TestRunner.equal(inferHeadingLevel("2.1 字段说明"), 2, "inferHeadingLevel: 2.1 is h2")
    TestRunner.equal(inferHeadingLevel("2.1.3 细节"), 3, "inferHeadingLevel: 2.1.3 is h3")
    TestRunner.equal(inferHeadingLevel("一、总则"), 2, "inferHeadingLevel: Chinese enumeration is h2")

    let headingLines = [rawLine("第一章 总则"), rawLine("为规范公司结算流程，特制定本办法，适用于全部供应商与渠道商。")]
    TestRunner.equal(looksLikeHeading(headingLines, 0), true, "looksLikeHeading: short line before long line")
    let longLines = [rawLine("这一行已经足够长了，超过四十个字符的上限，因此它绝对不可能是一个标题"), rawLine("短")]
    TestRunner.equal(looksLikeHeading(longLines, 0), false, "looksLikeHeading: long line is not heading")
    let punctLines = [rawLine("这是一句很短的话。"), rawLine("后面跟着一段明显更长更长的正文内容，长度差超过八个字符。")]
    TestRunner.equal(looksLikeHeading(punctLines, 0), false, "looksLikeHeading: sentence punctuation rejects heading")
    let listLines = [rawLine("- 一项很短的内容"), rawLine("后面跟着一段明显更长更长的正文内容，长度差超过八个字符。")]
    TestRunner.equal(looksLikeHeading(listLines, 0), false, "looksLikeHeading: list item rejects heading")
    let pageLines = [rawLine("- 12 -"), rawLine("后面跟着一段明显更长更长的正文内容，长度差超过八个字符。")]
    TestRunner.equal(looksLikeHeading(pageLines, 0), false, "looksLikeHeading: page number rejects heading")

    let blankSeg = reflowParagraphs([
        rawLine("第一段第一行"),
        rawLine("第一段第二行"),
        rawLine(""),
        rawLine("第二段")
    ], inferHeadings: false)
    TestRunner.equal(blankSeg.count, 2, "reflow: blank line splits paragraphs")
    TestRunner.equal(blankSeg[0].text, "第一段第一行第一段第二行", "reflow: paragraph joins lines")
    TestRunner.equal(blankSeg[1].text, "第二段", "reflow: second paragraph")

    let merged = reflowParagraphs([
        rawLine("这是第一句。"),
        rawLine("这是第二句。"),
        rawLine("这是第三句。")
    ], inferHeadings: true)
    TestRunner.equal(merged.count, 1, "reflow: no blank line keeps one paragraph")
    TestRunner.equal(merged[0].text, "这是第一句。这是第二句。这是第三句。", "reflow: sentences stay merged")

    let listed = reflowParagraphs([
        rawLine("前置说明"),
        rawLine("- 第一项"),
        rawLine("- 第二项"),
        rawLine("- 第三项")
    ], inferHeadings: false)
    TestRunner.equal(listed.count, 4, "reflow: list items stay separate")
    TestRunner.equal(listed[1].kind, .listItem, "reflow: list kind")
    TestRunner.equal(listed[3].text, "第三项", "reflow: last list item text")

    let continued = reflowParagraphs([
        rawLine("- 第一项被硬换行"),
        rawLine("切成了两行")
    ], inferHeadings: false)
    TestRunner.equal(continued.count, 1, "reflow: continued list item is one block")
    TestRunner.equal(continued[0].kind, .listItem, "reflow: continued item kind")
    TestRunner.equal(continued[0].text, "第一项被硬换行切成了两行", "reflow: continuation is joined")

    let inferred = reflowParagraphs([
        rawLine("第一章 总则"),
        rawLine("为规范公司结算流程，特制定本办法，适用于全部供应商与渠道商。"),
        rawLine(""),
        rawLine("第二条 本办自发布之日起施行。")
    ], inferHeadings: true)
    TestRunner.equal(inferred[0].kind, .heading, "reflow: inferred heading block")
    TestRunner.equal(inferred[0].level, 1, "reflow: inferred heading level")
    TestRunner.equal(inferred[1].kind, .paragraph, "reflow: body stays paragraph")

    let notInferred = reflowParagraphs([
        rawLine("第一章 总则"),
        rawLine("为规范公司结算流程，特制定本办法，适用于全部供应商与渠道商。")
    ], inferHeadings: false)
    TestRunner.equal(notInferred.count, 1, "reflow: inference off merges")
    TestRunner.equal(notInferred[0].kind, .paragraph, "reflow: inference off stays paragraph")

    let paged = reflowParagraphs([
        rawLine("第一页的内容", 1),
        rawLine("", 1),
        rawLine("第二页的内容", 2)
    ], inferHeadings: false)
    TestRunner.equal(paged[0].page, 1, "reflow: first page preserved")
    TestRunner.equal(paged[1].page, 2, "reflow: second page preserved")

    TestRunner.equal(reflowParagraphs([], inferHeadings: true), [], "reflow: empty input")
    TestRunner.equal(reflowParagraphs([rawLine(""), rawLine("   ")], inferHeadings: true), [], "reflow: all blanks")

    TestRunner.equal(splitLines("a\r\nb\rc\nd"), ["a", "b", "c", "d"], "splitLines: CRLF, CR, LF")

    TestRunner.equal(isCjkChar("中"), true, "isCjkChar: Han")
    TestRunner.equal(isCjkChar("あ"), true, "isCjkChar: kana")
    TestRunner.equal(isCjkChar("a"), false, "isCjkChar: Latin")

    TestRunner.equal(isPageNumberLine("- 12 -"), true, "isPageNumberLine: dashed number")
    TestRunner.equal(isPageNumberLine("12"), true, "isPageNumberLine: bare number")
    TestRunner.equal(isPageNumberLine("第 3 页"), true, "isPageNumberLine: Chinese page")
    TestRunner.equal(isPageNumberLine("共 5 页"), true, "isPageNumberLine: Chinese total page")
    TestRunner.equal(isPageNumberLine("第 3 页 / 共 10 页"), true, "isPageNumberLine: Chinese range")
    TestRunner.equal(isPageNumberLine("3/10"), true, "isPageNumberLine: slash page")
    TestRunner.equal(isPageNumberLine("Page 2 of 5"), true, "isPageNumberLine: English page")
    TestRunner.equal(isPageNumberLine("abc"), false, "isPageNumberLine: text is not page")

    TestRunner.equal(normalizeSpaces(" a  \t b "), "a b", "normalizeSpaces: collapses space runs")
    TestRunner.equal(normalizeSpaces("第二条 结算周期"), "第二条 结算周期", "normalizeSpaces: keeps single space")
    TestRunner.equal(isBlankLine("  \t "), true, "isBlankLine: whitespace only")
    TestRunner.equal(isBlankLine("a"), false, "isBlankLine: text")
}

private func rawLine(_ text: String, _ page: Int = 0) -> RawLine {
    RawLine(text: text, page: page)
}

// MARK: - ReflowBlocks

@MainActor
private func reflowToBlocksTests() {
    print("[ReflowBlocks]")

    let reflowed: [ReflowedBlock] = [
        ReflowedBlock(kind: .heading, text: "T", page: 1, level: 2),
        ReflowedBlock(kind: .listItem, text: "a", page: 2),
        ReflowedBlock(kind: .listItem, text: "b", page: 2),
        ReflowedBlock(kind: .paragraph, text: "p", page: 3),
        ReflowedBlock(kind: .table, text: "", page: 4, rows: [["h1", "h2"], ["a", "b"]]),
        ReflowedBlock(kind: .table, text: "", page: 5, rows: []),
        ReflowedBlock(kind: .paragraph, text: "   ", page: 6)
    ]
    let blocks = reflowedToBlocks(reflowed, sourceKind: "pdf")
    TestRunner.equal(kinds(blocks), [.heading, .list, .paragraph, .table], "reflowedToBlocks: kinds and ordering")
    TestRunner.equal(blocks.count, 4, "reflowedToBlocks: blank paragraph and empty table dropped")

    TestRunner.equal(blocks[0].level, 2, "reflowedToBlocks: heading level kept")
    TestRunner.equal(inlineToText(blocks[0].inlines ?? []), "T", "reflowedToBlocks: heading text")
    TestRunner.equal(blocks[0].origin, BlockOrigin(from: "pdf", page: 1, index: 0), "reflowedToBlocks: heading origin")

    TestRunner.equal(blocks[1].ordered, false, "reflowedToBlocks: list is unordered")
    let items = blocks[1].items ?? []
    TestRunner.equal(items.map { inlineToText($0.inlines) }, ["a", "b"], "reflowedToBlocks: list items grouped")
    TestRunner.equal(items.allSatisfy { $0.task == .notTask }, true, "reflowedToBlocks: list items are not tasks")
    TestRunner.equal(blocks[1].origin, BlockOrigin(from: "pdf", page: 2, index: 1), "reflowedToBlocks: list origin from first item")

    TestRunner.equal(inlineToText(blocks[2].inlines ?? []), "p", "reflowedToBlocks: paragraph text")
    TestRunner.equal(blocks[2].origin, BlockOrigin(from: "pdf", page: 3, index: 3), "reflowedToBlocks: paragraph origin index")

    TestRunner.equal(blocks[3].header, ["h1", "h2"], "reflowedToBlocks: table header is first row")
    TestRunner.equal(blocks[3].rows, [["a", "b"]], "reflowedToBlocks: table body is remaining rows")
    TestRunner.equal(blocks[3].aligns, [], "reflowedToBlocks: table aligns empty")
    TestRunner.equal(blocks[3].origin, BlockOrigin(from: "pdf", page: 4, index: 4), "reflowedToBlocks: table origin")

    let tailList = reflowedToBlocks([
        ReflowedBlock(kind: .paragraph, text: "x", page: 3),
        ReflowedBlock(kind: .listItem, text: "i", page: 7)
    ], sourceKind: "txt")
    TestRunner.equal(kinds(tailList), [.paragraph, .list], "reflowedToBlocks: trailing list flushed")
    TestRunner.equal(tailList[1].origin, BlockOrigin(from: "txt", page: 7, index: 1), "reflowedToBlocks: trailing list origin")
}

// MARK: - PlainTextReader

@MainActor
private func plainTextTests() {
    print("[PlainTextReader]")

    TestRunner.equal(defaultPlainTextOptions(), PlainTextReadOptions(inferHeadings: false, sourceKind: "txt"), "defaultPlainTextOptions")
    TestRunner.equal(
        toRawLines("a\r\nb\rc"),
        [RawLine(text: "a"), RawLine(text: "b"), RawLine(text: "c")],
        "toRawLines: splits newlines with page 0"
    )

    let txt = [
        "为规范公司结算流程，特制定本办法，",
        "本办法适用于全部供应商与渠道商，",
        "自发布之日起施行。",
        "",
        "第二条 结算周期为每月一次。"
    ].joined(separator: "\n")
    let doc = readPlainText(txt, sourceName: "a.txt")
    TestRunner.equal(doc.blocks.count, 2, "readPlainText: hard-wrapped paragraph becomes 2 blocks")
    TestRunner.equal(
        inlineToText(doc.blocks[0].inlines ?? []),
        "为规范公司结算流程，特制定本办法，本办法适用于全部供应商与渠道商，自发布之日起施行。",
        "readPlainText: hard-wrapped CJK lines merge without spaces"
    )
    TestRunner.equal(inlineToText(doc.blocks[1].inlines ?? []), "第二条 结算周期为每月一次。", "readPlainText: second paragraph")

    let sentences = readPlainText("第一句。\n第二句。\n第三句。", sourceName: "a.txt")
    TestRunner.equal(sentences.blocks.count, 1, "readPlainText: does not split on sentence punctuation")
    TestRunner.equal(
        inlineToText(sentences.blocks[0].inlines ?? []),
        "第一句。第二句。第三句。",
        "readPlainText: sentences merge into one paragraph"
    )

    let paged: [String] = [
        "第一章 总则",
        "为规范公司结算流程，特制定本办法。",
        "- 12 -",
        "第二章 结算",
        "更多内容。"
    ]
    let pageDoc = readPlainText(paged.joined(separator: "\n"), sourceName: "a.txt")
    TestRunner.equal(pageDoc.blocks.count, 3, "readPlainText: page number separated from paragraphs")
    TestRunner.equal(inlineToText(pageDoc.blocks[1].inlines ?? []), "- 12 -", "readPlainText: page number preserved")

    let listed = readPlainText("- 甲\n- 乙\n- 丙", sourceName: "a.txt")
    TestRunner.equal(listed.blocks.count, 1, "readPlainText: list aggregated into one block")
    TestRunner.equal(listed.blocks[0].kind, .list, "readPlainText: aggregated kind is list")
    TestRunner.equal(listed.blocks[0].ordered ?? true, false, "readPlainText: list is unordered")
    let items = listed.blocks[0].items ?? []
    TestRunner.equal(items.count, 3, "readPlainText: list has three items")
    TestRunner.equal(items.map { inlineToText($0.inlines) }, ["甲", "乙", "丙"], "readPlainText: list item texts")

    let single = readPlainText("内容。", sourceName: "a.txt")
    TestRunner.equal(single.blocks.count, 1, "readPlainText: single paragraph")
    TestRunner.equal(single.blocks[0].origin, BlockOrigin(from: "txt", page: 0, index: 0), "readPlainText: block origin")
    TestRunner.equal(single.structureInferred, true, "readPlainText: structure inferred flag")
    TestRunner.equal(single.sourceKind, "txt", "readPlainText: source kind")
    TestRunner.equal(single.sourceName, "a.txt", "readPlainText: source name")

    let empty = readPlainText("", sourceName: "empty.txt")
    TestRunner.equal(empty.blocks, [], "readPlainText: empty content yields no blocks")

    let inferred = readPlainText(
        "第一章 总则\n为规范公司结算流程，特制定本办法，适用于全部供应商与渠道商。",
        sourceName: "a.pdf",
        options: PlainTextReadOptions(inferHeadings: true, sourceKind: "pdf")
    )
    TestRunner.equal(kinds(inferred.blocks), [.heading, .paragraph], "readPlainText: inferred heading")
    TestRunner.equal(inferred.blocks[0].level, 1, "readPlainText: inferred heading level")
    TestRunner.equal(inferred.blocks[0].origin?.from, "pdf", "readPlainText: origin source kind override")
    TestRunner.equal(inferred.sourceKind, "pdf", "readPlainText: sourceKind override")
    TestRunner.equal(inferred.structureInferred, true, "readPlainText: inferred structure flag")
}

// MARK: - CsvReader

@MainActor
private func csvTests() {
    print("[CsvReader]")

    let basic = parseDelimited("a,b\n1,2")
    TestRunner.equal(basic.rows, [["a", "b"], ["1", "2"]], "parseDelimited: basic rows")
    TestRunner.equal(basic.delimiter, ",", "parseDelimited: detected comma")
    TestRunner.equal(basic.columnCount, 2, "parseDelimited: column count")

    let quotedComma = parseDelimited("地址,备注\n\"北京, 朝阳\",无")
    TestRunner.equal(quotedComma.rows[1], ["北京, 朝阳", "无"], "parseDelimited: quoted comma")

    let quotedNewline = parseDelimited("a,b\n\"第一行\n第二行\",x")
    TestRunner.equal(quotedNewline.rows.count, 2, "parseDelimited: quoted newline does not split row")
    TestRunner.equal(quotedNewline.rows[1][0], "第一行\n第二行", "parseDelimited: quoted newline preserved")
    TestRunner.equal(quotedNewline.rows[1][1], "x", "parseDelimited: second cell after quoted newline")

    let escapedQuote = parseDelimited("a\n\"他说\"\"好\"\"\"")
    TestRunner.equal(escapedQuote.rows[1][0], "他说\"好\"", "parseDelimited: doubled quote becomes one")

    let noTrailingNewline = parseDelimited("a,b\n1,2")
    TestRunner.equal(noTrailingNewline.rows.count, 2, "parseDelimited: final line without newline")

    let blankRows = parseDelimited("a,b\n\n1,2\n,\n")
    TestRunner.equal(blankRows.rows, [["a", "b"], ["1", "2"]], "parseDelimited: blank rows dropped")

    let crlf = parseDelimited("a,b\r\n1,2\r\n")
    TestRunner.equal(crlf.rows, [["a", "b"], ["1", "2"]], "parseDelimited: CRLF stripped")

    let bom = parseDelimited("\u{FEFF}姓名,年龄\n张三,20")
    TestRunner.equal(bom.rows[0][0], "姓名", "parseDelimited: BOM removed")

    TestRunner.equal(guessDelimiter("a,b,c"), ",", "guessDelimiter: comma")
    TestRunner.equal(guessDelimiter("a;b;c"), ";", "guessDelimiter: semicolon")
    TestRunner.equal(guessDelimiter("a\tb\tc"), "\t", "guessDelimiter: tab")
    TestRunner.equal(guessDelimiter("\"a,b,c,d\";x"), ";", "guessDelimiter: quoted commas ignored")

    let semi = parseDelimited("姓名;年龄\n张三;20")
    TestRunner.equal(semi.rows[1], ["张三", "20"], "parseDelimited: auto semicolon")
    TestRunner.equal(semi.delimiter, ";", "parseDelimited: reported semicolon")

    TestRunner.equal(delimiterLabel("\t"), "制表符", "delimiterLabel: tab")
    TestRunner.equal(delimiterLabel(";"), "分号", "delimiterLabel: semicolon")
    TestRunner.equal(delimiterLabel(","), "逗号", "delimiterLabel: comma")

    let ragged = parseDelimited("a,b,c\n1,2,3\n4,5")
    TestRunner.equal(ragged.raggedRowNumbers, [3], "parseDelimited: ragged row number")
    TestRunner.equal(ragged.columnCount, 3, "parseDelimited: ragged column count")

    let people = readCsv("姓名,年龄\n张三,20\n李四,21", sourceName: "people.csv")
    TestRunner.equal(people.blocks.count, 1, "readCsv: one table block")
    let table = people.blocks[0]
    TestRunner.equal(table.kind, .table, "readCsv: block kind table")
    TestRunner.equal(table.header, ["姓名", "年龄"], "readCsv: header from first row")
    TestRunner.equal(table.rows, [["张三", "20"], ["李四", "21"]], "readCsv: data rows")

    let csvDoc = readCsv("a,b\n1,2", sourceName: "x.csv")
    TestRunner.equal(csvDoc.structureInferred, false, "readCsv: structure not inferred")
    TestRunner.equal(csvDoc.sourceKind, "csv", "readCsv: source kind csv")

    let noHeader = readCsv("1,2\n3,4", sourceName: "x.csv", options: CsvReadOptions(firstRowIsHeader: false))
    TestRunner.equal(noHeader.blocks[0].header, ["", ""], "readCsv: placeholder header")
    TestRunner.equal(noHeader.blocks[0].rows, [["1", "2"], ["3", "4"]], "readCsv: all rows kept when no header")

    let emptyCsv = readCsv("", sourceName: "x.csv")
    TestRunner.equal(emptyCsv.blocks.count, 0, "readCsv: empty content yields no blocks")
    TestRunner.equal(readCsv("a\n1", sourceName: "报表.csv").sourceName, "报表.csv", "readCsv: source name kept")
}

// MARK: - MarkdownParser

@MainActor
private func markdownTests() {
    print("[MarkdownParser]")

    let headings = parseMarkdown("# 一\n\n## 二 ##\n\n###### 六\n\n####### 七个井号不是标题", sourceName: "x.md")
    TestRunner.equal(headings.blocks[0].kind, .heading, "parseMarkdown: heading block")
    TestRunner.equal(headings.blocks[0].level, 1, "parseMarkdown: h1")
    TestRunner.equal(headings.blocks[1].level, 2, "parseMarkdown: h2")
    TestRunner.equal(inlineToText(headings.blocks[1].inlines ?? []), "二", "parseMarkdown: closing hashes stripped")
    TestRunner.equal(headings.blocks[2].level, 6, "parseMarkdown: h6")
    TestRunner.equal(headings.blocks[3].kind, .paragraph, "parseMarkdown: seven hashes fall back to paragraph")

    let fenced = parseMarkdown("```ts\nconst a = 1;\n# 不是标题\n| 不是 | 表格 |\n```\n", sourceName: "x.md")
    TestRunner.equal(fenced.blocks.count, 1, "parseMarkdown: fence is one block")
    TestRunner.equal(fenced.blocks[0].kind, .code, "parseMarkdown: code block")
    TestRunner.equal(fenced.blocks[0].lang, "ts", "parseMarkdown: fence language")
    TestRunner.equal((fenced.blocks[0].code ?? "").contains("# 不是标题"), true, "parseMarkdown: fence content intact")

    let nested = parseMarkdown("- 甲\n  - 甲一\n  - 甲二\n- 乙\n", sourceName: "x.md")
    let listBlock = nested.blocks[0]
    TestRunner.equal(listBlock.kind, .list, "parseMarkdown: nested list block")
    let nestedItems = listBlock.items ?? []
    TestRunner.equal(nestedItems.count, 2, "parseMarkdown: two top-level items")
    TestRunner.equal(inlineToText(nestedItems[0].inlines), "甲", "parseMarkdown: first item text")
    TestRunner.equal(nestedItems[0].children.count, 2, "parseMarkdown: nested children count")
    TestRunner.equal(inlineToText(nestedItems[0].children[1].inlines), "甲二", "parseMarkdown: second child text")

    let tasks = parseMarkdown("- [ ] 待办\n- [x] 已办\n", sourceName: "x.md").blocks[0]
    let taskItems = tasks.items ?? []
    TestRunner.equal(taskItems[0].task, .unchecked, "parseMarkdown: unchecked task")
    TestRunner.equal(taskItems[1].task, .checked, "parseMarkdown: checked task")
    TestRunner.equal(inlineToText(taskItems[1].inlines), "已办", "parseMarkdown: task content stripped")

    let mixedLists = parseMarkdown("1. 一\n2. 二\n- 三\n", sourceName: "x.md")
    TestRunner.equal(mixedLists.blocks.count, 2, "parseMarkdown: ordered/unordered split")
    TestRunner.equal(mixedLists.blocks[0].ordered, true, "parseMarkdown: ordered list")
    TestRunner.equal(mixedLists.blocks[1].ordered, false, "parseMarkdown: unordered list")

    let tableDoc = parseMarkdown(
        "| 字段 | 含义 | 必填 |\n| :--- | :---: | ---: |\n| a | 金额 | 是 |\n| b | 日期 | 否 |\n",
        sourceName: "x.md"
    )
    let table = tableDoc.blocks[0]
    TestRunner.equal(table.kind, .table, "parseMarkdown: table block")
    TestRunner.equal(table.header, ["字段", "含义", "必填"], "parseMarkdown: table header")
    let tableRows = table.rows ?? []
    TestRunner.equal(tableRows.count, 2, "parseMarkdown: table row count")
    TestRunner.equal(tableRows[1], ["b", "日期", "否"], "parseMarkdown: table second row")
    let aligns = table.aligns ?? []
    TestRunner.equal(aligns[0], .left, "parseMarkdown: left align")
    TestRunner.equal(aligns[1], .center, "parseMarkdown: center align")
    TestRunner.equal(aligns[2], .right, "parseMarkdown: right align")

    let quoted = parseMarkdown("> ## 引用里的标题\n> 正文一行\n\n外面\n", sourceName: "x.md")
    TestRunner.equal(quoted.blocks[0].kind, .quote, "parseMarkdown: quote block")
    let inner = quoted.blocks[0].children ?? []
    TestRunner.equal(inner.count, 2, "parseMarkdown: quote child count")
    TestRunner.equal(inner[0].kind, .heading, "parseMarkdown: heading inside quote")
    TestRunner.equal(inner[1].kind, .paragraph, "parseMarkdown: paragraph inside quote")

    let image = parseMarkdown("![](media/image1.png)\n", sourceName: "x.md")
    TestRunner.equal(image.blocks[0].kind, .image, "parseMarkdown: image block")
    TestRunner.equal(image.blocks[0].src, "media/image1.png", "parseMarkdown: image src")
    TestRunner.equal(image.blocks[0].alt ?? "missing", "", "parseMarkdown: empty alt stays empty")

    let ruleDoc = parseMarkdown("- 一项\n\n---\n\n- 另一项\n", sourceName: "x.md")
    TestRunner.equal(kinds(ruleDoc.blocks), [.list, .rule, .list], "parseMarkdown: rule and lists coexist")

    let inlines = parseInlines("普通**加粗**与*斜体*和`代码`，还有[链接](https://a.com)。")
    let seenKinds = inlines.map(\.kind)
    TestRunner.equal(seenKinds.contains(.bold), true, "parseInlines: bold")
    TestRunner.equal(seenKinds.contains(.italic), true, "parseInlines: italic")
    TestRunner.equal(seenKinds.contains(.code), true, "parseInlines: code")
    TestRunner.equal(seenKinds.contains(.link), true, "parseInlines: link")
    TestRunner.equal(inlines.first { $0.kind == .link }?.href ?? "", "https://a.com", "parseInlines: href")

    let escaped = parseInlines("\\*不是斜体\\* 与 1\\. 不是列表")
    TestRunner.equal(inlineToText(escaped), "*不是斜体* 与 1. 不是列表", "parseInlines: backslash escapes")

    TestRunner.equal(unescapePlain("a\\*b\\\\c"), "a*b\\c", "unescapePlain: strips one backslash layer")
    TestRunner.equal(isImageBlock(makeImage(src: "a", alt: "b")), true, "isImageBlock: image block")
    TestRunner.equal(isImageBlock(makeParagraph(inlines: plainToInlines("x"))), false, "isImageBlock: paragraph")

    let blockDoc = parseMarkdown("# 标题\n\n正文\n\n| a | b |\n| --- | --- |\n| 1 | 2 |\n", sourceName: "x.md")
    let pieces = ["# 标题", "正文", "| a | b |\n| --- | --- |\n| 1 | 2 |"]
    let starts = blockStartLines(blockDoc.blocks, pieces)
    TestRunner.equal(starts, [1, 3, 5], "blockStartLines: computed starts")
    let outputLines = pieces.joined(separator: "\n\n").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    for i in 0..<blockDoc.blocks.count {
        let firstLine = pieces[i].split(separator: "\n", omittingEmptySubsequences: false).map(String.init)[0]
        TestRunner.equal(outputLines[starts[i] - 1], firstLine, "blockStartLines: block \(i) first line")
    }
    let startsWithEmpty = blockStartLines(
        [makeParagraph(inlines: plainToInlines("a")), makeParagraph(inlines: plainToInlines("b"))],
        ["", "b"]
    )
    TestRunner.equal(startsWithEmpty, [-1, 1], "blockStartLines: empty piece is -1")

    let outlineMd = "# 标题\n\n正文\n\n## 小节一\n\n- 列表\n\n## 小节二\n\n> 引用\n"
    let outlineDoc = parseMarkdown(outlineMd, sourceName: "x.md")
    let outline = buildOutline(outlineDoc.blocks)
    TestRunner.equal(outline.map(\.text), ["标题", "小节一", "小节二"], "parseMarkdown + outline: heading texts")
    TestRunner.equal(outline.map(\.level), [1, 2, 2], "parseMarkdown + outline: heading levels")
    TestRunner.equal(outline.allSatisfy { outlineDoc.blocks[$0.index].kind == .heading }, true, "parseMarkdown + outline: indexes point at headings")
}
