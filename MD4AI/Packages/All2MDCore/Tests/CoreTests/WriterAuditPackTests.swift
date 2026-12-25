import Foundation
import All2MDCore

@MainActor
func runWriterTests() {
    print("[MarkdownWriter]")
    TestRunner.equal(escapeInlineText("a*b", atLineStart: false), "a\\*b", "star escaped")
    TestRunner.equal(escapeInlineText("a\\b", atLineStart: false), "a\\\\b", "backslash escaped")
    TestRunner.equal(escapeInlineText("a`b", atLineStart: false), "a\\`b", "backtick escaped")
    TestRunner.equal(escapeInlineText("[注]", atLineStart: false), "\\[注]", "open bracket escaped")
    TestRunner.equal(escapeInlineText("snake_case", atLineStart: false), "snake_case", "intra-word underscore kept")
    TestRunner.equal(escapeInlineText("__init__", atLineStart: false), "\\_\\_init\\_\\_", "dunder escaped")
    TestRunner.equal(escapeInlineText("_强调_", atLineStart: false), "\\_强调\\_", "emphasis underscores escaped")
    TestRunner.equal(escapeInlineText("# 不是标题", atLineStart: true), "\\# 不是标题", "line-start hash escaped")
    TestRunner.equal(escapeInlineText("第 #3 条", atLineStart: false), "第 #3 条", "mid-line hash kept")
    TestRunner.equal(escapeInlineText("- 不是列表", atLineStart: true), "\\- 不是列表", "line-start dash escaped")
    TestRunner.equal(escapeInlineText("1. 不是有序列表", atLineStart: true), "1\\. 不是有序列表", "line-start ordered marker escaped")
    TestRunner.equal(escapeInlineText("12) 也不是", atLineStart: true), "12\\) 也不是", "line-start paren marker escaped")
    TestRunner.equal(escapeInlineText("共 1. 项", atLineStart: false), "共 1. 项", "mid-line ordered marker kept")
    TestRunner.equal(escapeInlineText("<div>", atLineStart: false), "\\<div>", "tag-like angle escaped")
    TestRunner.equal(escapeInlineText("1 < 2", atLineStart: false), "1 < 2", "plain angle kept")
    let plain = "这是一段普通中文，含 12% 与 3.5 元。"
    TestRunner.equal(escapeInlineText(plain, atLineStart: false), plain, "plain Chinese untouched")

    TestRunner.equal(joinSoftLine("第一行", "第二行"), "第一行第二行", "CJK soft line no space")
    TestRunner.equal(joinSoftLine("hello", "world"), "hello world", "Latin soft line gets space")
    TestRunner.equal(joinSoftLine("", "x"), "x", "empty left")
    TestRunner.equal(joinSoftLine("x", ""), "x", "empty right")

    TestRunner.equal(encodeHref("a b.png"), "a%20b.png", "space in href")
    TestRunner.equal(encodeHref("x(1).png"), "x%281%29.png", "parens in href")
    TestRunner.equal(backtickFenceFor("code", minLen: 3), "```", "3 backtick fence")
    TestRunner.equal(backtickFenceFor("a ``` b", minLen: 3), "````", "longer fence for embedded triple")
    TestRunner.equal(backtickFenceFor("a`b", minLen: 1), "``", "inline code fence")

    TestRunner.equal(escapeCell("a|b"), "a\\|b", "cell pipe escaped")
    TestRunner.equal(escapeCell("第一行\n第二行"), "第一行 第二行", "cell newline collapsed")

    TestRunner.equal(writeMarkdown([makeHeading(level: 2, inlines: plainToInlines("小节"))]), "## 小节\n", "heading markdown")
    TestRunner.equal(writeMarkdown([makeHeading(level: 2, inlines: [])]), "", "empty heading skipped")
    TestRunner.equal(writeMarkdown([makeParagraph(inlines: plainToInlines("第一行\n第二行"))]), "第一行第二行\n", "CJK soft wrap merged")
    TestRunner.equal(writeMarkdown([makeParagraph(inlines: plainToInlines("一")), makeParagraph(inlines: plainToInlines("二"))]), "一\n\n二\n", "one blank line between blocks")
    TestRunner.equal(writeMarkdown([makeList(ordered: false, items: [makeListItem(inlines: plainToInlines("甲")), makeListItem(inlines: plainToInlines("乙"))])]), "- 甲\n- 乙\n", "unordered list")
    TestRunner.equal(writeMarkdown([makeList(ordered: true, items: [makeListItem(inlines: plainToInlines("一")), makeListItem(inlines: plainToInlines("二"))])]), "1. 一\n2. 二\n", "ordered list numbering")
    TestRunner.equal(writeMarkdown([makeList(ordered: false, items: [makeListItem(inlines: plainToInlines("做完的"), task: .checked), makeListItem(inlines: plainToInlines("没做的"), task: .unchecked)])]), "- [x] 做完的\n- [ ] 没做的\n", "task list")

    let child = makeListItem(inlines: plainToInlines("子项"))
    var parent = makeListItem(inlines: plainToInlines("父项"))
    parent.children = [child]
    TestRunner.equal(writeMarkdown([makeList(ordered: false, items: [parent])]), "- 父项\n  - 子项\n", "nested list indent")
    TestRunner.equal(writeMarkdown([makeTable(header: ["姓名", "年龄"], rows: [["张三", "20"]])]), "| 姓名 | 年龄 |\n| --- | --- |\n| 张三 | 20 |\n", "table with delimiter row")

    let ragged = writeDocument([makeTable(header: ["a", "b", "c"], rows: [["1", "2"]])])
    TestRunner.equal(ragged.markdown, "| a | b | c |\n| --- | --- | --- |\n| 1 | 2 |  |\n", "table padded columns")
    TestRunner.equal(ragged.warnings.count, 1, "ragged table warning")
    TestRunner.check(ragged.warnings[0].message.contains("已补齐"), "ragged table warning mentions padding")

    let aligned = writeMarkdown([makeTable(header: ["左", "中", "右"], rows: [["1", "2", "3"]], aligns: [.left, .center, .right])])
    TestRunner.equal(aligned.components(separatedBy: "\n")[1], "| :-- | :-: | --: |", "align row")
    TestRunner.check(writeMarkdown([makeTable(header: ["a"], rows: [["x|y"]])]).contains("x\\|y"), "table cell pipe escaped")

    let alignedWidths = writeMarkdown([makeTable(header: ["姓名", "年龄"], rows: [["张三丰", "20"]])], options: WriteOptions(alignTableColumns: true, trailingNewline: true, bullet: "-"))
    let lines = alignedWidths.components(separatedBy: "\n")
    TestRunner.equal(lines[0].count, lines[2].count, "aligned table rows equal width")

    TestRunner.equal(writeMarkdown([makeCode(lang: "ts", code: "const a = 1;")]), "```ts\nconst a = 1;\n```\n", "code block with lang")
    let nestedFence = writeMarkdown([makeCode(lang: "md", code: "示例：\n```\ncode\n```")])
    TestRunner.check(nestedFence.hasPrefix("````md") && nestedFence.hasSuffix("````\n"), "code fence grows for embedded triple")
    TestRunner.equal(writeMarkdown([makeQuote(children: [makeParagraph(inlines: plainToInlines("第一段")), makeParagraph(inlines: plainToInlines("第二段"))])]), "> 第一段\n>\n> 第二段\n", "quote prefixes")
    TestRunner.equal(writeMarkdown([makeImage(src: "a.png", alt: "一张图")]), "![一张图](a.png)\n", "image markdown")
    TestRunner.equal(writeMarkdown([makeImage(src: "", alt: "图")]), "", "image without src skipped")
    TestRunner.equal(writeMarkdown([makeRule()]), "---\n", "rule markdown")

    TestRunner.equal(collapseBlankLines("a\n\n\n\nb"), "a\n\nb", "collapse blank lines")
    TestRunner.equal(collapseBlankLines("a\n\nb"), "a\n\nb", "single blank line preserved")
    let messy = writeMarkdown([
        makeParagraph(inlines: plainToInlines("")),
        makeParagraph(inlines: plainToInlines("有内容")),
        makeHeading(level: 1, inlines: []),
        makeParagraph(inlines: plainToInlines("")),
        makeCode(lang: "", code: "")
    ])
    TestRunner.check(!messy.contains("\n\n\n"), "never emits triple newline")

    let inlineMix: [DocInline] = [
        textInline("前"),
        DocInline(kind: .bold, text: "粗"),
        DocInline(kind: .italic, text: "斜"),
        DocInline(kind: .code, text: "code"),
    ]
    TestRunner.equal(writeInlines(inlineMix, atLineStart: false), "前**粗***斜*`code`", "bold italic code inlines")
    TestRunner.equal(writeInlines([DocInline(kind: .link, text: "官网", href: "https://a.com")], atLineStart: false), "[官网](https://a.com)", "link inline")
    TestRunner.equal(writeInlines([DocInline(kind: .link, text: "文字", href: "")], atLineStart: false), "文字", "empty href degrades to text")
    TestRunner.equal(writeInlines([DocInline(kind: .bold, text: "   ")], atLineStart: false).trimmingCharacters(in: .whitespacesAndNewlines), "", "whitespace bold emits no markers")
}

private func resultOf(_ report: AuditReport, _ id: String) -> AuditRuleResult {
    report.results.first { $0.meta.id == id }!
}

@MainActor
func runAuditTests() {
    print("[AuditRules]")
    let clean = auditDocument([
        makeHeading(level: 1, inlines: plainToInlines("年度总结")),
        makeParagraph(inlines: plainToInlines("这是正文，内容完整。")),
        makeHeading(level: 2, inlines: plainToInlines("第一部分")),
        makeParagraph(inlines: plainToInlines("第一部分的内容。")),
    ])
    TestRunner.equal(clean.passedCount, 7, "clean doc passes all 7")
    TestRunner.equal(clean.totalCount, 7, "total rules 7")
    TestRunner.equal(clean.overall, .pass, "clean overall pass")
    TestRunner.equal(clean.verdict, .aiReady, "clean verdict aiReady")
    TestRunner.check(clean.summary.contains("七项全过"), "clean summary")

    let jump = resultOf(auditDocument([makeHeading(level: 1, inlines: plainToInlines("章")), makeHeading(level: 3, inlines: plainToInlines("节"))]), "A1")
    TestRunner.equal(jump.severity, .fail, "A1 h1->h3 fail")
    TestRunner.check(jump.findings[0].message.contains("h1") && !jump.findings[0].hint.isEmpty, "A1 finding message and hint")
    TestRunner.equal(resultOf(auditDocument([
        makeHeading(level: 1, inlines: plainToInlines("章")),
        makeHeading(level: 2, inlines: plainToInlines("节")),
        makeHeading(level: 3, inlines: plainToInlines("小节")),
        makeHeading(level: 2, inlines: plainToInlines("另一节")),
    ]), "A1").severity, .pass, "A1 incremental levels pass")
    let startsH2 = resultOf(auditDocument([makeHeading(level: 2, inlines: plainToInlines("从节开始"))]), "A1")
    TestRunner.check(startsH2.severity == .warn && startsH2.count == 1, "A1 starting h2 is warn")

    let ragged = resultOf(auditDocument([makeTable(header: ["a", "b", "c"], rows: [["1", "2"]])]), "A2")
    TestRunner.check(ragged.severity == .fail && ragged.findings[0].message.contains("2 列"), "A2 ragged fail")
    TestRunner.equal(resultOf(auditDocument([makeTable(header: [], rows: [["1", "2"]])]), "A2").severity, .warn, "A2 missing header warn")
    TestRunner.equal(resultOf(auditDocument([makeTable(header: ["", ""], rows: [["1", "2"]])]), "A2").severity, .warn, "A2 blank header warn")
    let headerOnly = resultOf(auditDocument([makeTable(header: ["a", "b"], rows: [])]), "A2")
    TestRunner.check(headerOnly.severity == .warn && headerOnly.findings[0].message.contains("没有数据行"), "A2 header only warn")
    TestRunner.equal(resultOf(auditDocument([makeTable(header: ["姓名", "年龄"], rows: [["张三", "20"], ["李四", "21"]])]), "A2").severity, .pass, "A2 complete table passes")

    let noLang = resultOf(auditDocument([makeCode(lang: "", code: "const a = 1;")]), "A3")
    TestRunner.check(noLang.severity == .warn && noLang.findings[0].message.contains("没有标语言"), "A3 missing lang warn")
    TestRunner.equal(resultOf(auditDocument([makeCode(lang: "ts", code: "const a = 1;")]), "A3").severity, .pass, "A3 lang present passes")

    let emptyAlt = resultOf(auditDocument([makeImage(src: "a.png", alt: "")]), "A4")
    TestRunner.check(emptyAlt.severity == .fail && emptyAlt.findings[0].hint.contains("OCR"), "A4 empty alt fail")
    TestRunner.equal(resultOf(auditDocument([makeImage(src: "a.png", alt: "一张组织架构图")]), "A4").severity, .pass, "A4 alt present passes")

    TestRunner.equal(resultOf(auditDocument([makeParagraph(inlines: plainToInlines("- 12 -"))]), "A5").severity, .warn, "A5 dash page number")
    TestRunner.equal(resultOf(auditDocument([makeParagraph(inlines: plainToInlines("第 3 页"))]), "A5").severity, .warn, "A5 Chinese page number")
    TestRunner.equal(resultOf(auditDocument([makeParagraph(inlines: plainToInlines("3 / 20"))]), "A5").severity, .warn, "A5 slash page number")
    TestRunner.equal(resultOf(auditDocument([makeParagraph(inlines: plainToInlines("2026 年第三季度营收增长 12%"))]), "A5").severity, .pass, "A5 normal numbers pass")
    let repeated = resultOf(auditDocument([
        makeParagraph(inlines: plainToInlines("结算管理办法")),
        makeParagraph(inlines: plainToInlines("正文一")),
        makeParagraph(inlines: plainToInlines("结算管理办法")),
        makeParagraph(inlines: plainToInlines("正文二")),
        makeParagraph(inlines: plainToInlines("结算管理办法")),
    ]), "A5")
    TestRunner.check(repeated.severity == .warn && repeated.findings[0].message.contains("重复出现"), "A5 repeated header warn")

    let replacement = resultOf(auditDocument([makeParagraph(inlines: plainToInlines("编码没解对\u{FFFD}"))]), "A6")
    TestRunner.check(replacement.severity == .fail && replacement.findings[0].message.contains("替换字符"), "A6 U+FFFD fail")
    let zeroWidth = resultOf(auditDocument([makeParagraph(inlines: plainToInlines("看不\u{FEFF}见的字符"))]), "A6")
    TestRunner.check(zeroWidth.severity == .warn && zeroWidth.findings[0].message.contains("零宽"), "A6 zero-width warn")
    TestRunner.equal(resultOf(auditDocument([makeTable(header: ["a"], rows: [["x\u{FFFD}"]])]), "A6").severity, .fail, "A6 catches table cells")

    TestRunner.check(resultOf(auditDocument([makeParagraph(inlines: [])]), "A7").findings[0].message.contains("空段落"), "A7 empty paragraph fail")
    TestRunner.check(resultOf(auditDocument([makeHeading(level: 2, inlines: [])]), "A7").findings[0].message.contains("空标题"), "A7 empty heading fail")
    TestRunner.equal(resultOf(auditDocument([makeParagraph(inlines: plainToInlines("a"))], markdown: "a\n\n\nb"), "A7").severity, .fail, "A7 triple newline fail")
    let mdEmptyAlt = auditDocument([makeParagraph(inlines: plainToInlines("a"))], markdown: "![](a.png)")
    TestRunner.equal(resultOf(mdEmptyAlt, "A4").severity, .fail, "markdown empty alt belongs to A4")
    TestRunner.equal(resultOf(mdEmptyAlt, "A7").severity, .pass, "A7 stays pass for empty alt markdown")

    let broken = auditDocument([makeImage(src: "a.png", alt: ""), makeParagraph(inlines: plainToInlines("正文"))])
    TestRunner.equal(broken.verdict, .broken, "broken verdict")
    TestRunner.check(broken.summary.contains("图片缺替代文字") && !broken.summary.contains("图片有替代文字") && broken.summary.contains("建议修完再投喂"), "summary uses problem phrasing")
    let review = auditDocument([makeHeading(level: 2, inlines: plainToInlines("从二级标题开始")), makeParagraph(inlines: plainToInlines("正文"))])
    TestRunner.equal(review.verdict, .needsReview, "needs review verdict")
    TestRunner.check(review.summary.contains("值得看一眼"), "needs review summary")
    let emptyReport = auditDocument([])
    TestRunner.equal(emptyReport.results.map(\.meta.id), ["A1", "A2", "A3", "A4", "A5", "A6", "A7"], "rules order fixed")
    TestRunner.check(emptyReport.results.allSatisfy { $0.meta.why.count > 10 }, "every rule has why")

    print("[AuditAutoFix]")
    let dirty = autoFixDocument([
        makeHeading(level: 1, inlines: plainToInlines("标题")),
        makeParagraph(inlines: plainToInlines("看不\u{FEFF}见")),
        makeParagraph(inlines: plainToInlines("")),
        makeParagraph(inlines: plainToInlines("- 12 -")),
        makeTable(header: ["a", "b"], rows: [["1"]]),
        makeImage(src: "a.png", alt: ""),
    ])
    TestRunner.equal(dirty.blocks.count, 4, "autofix removes empty and page number blocks")
    TestRunner.equal(dirty.blocks[1].inlines?.first?.text, "看不见", "autofix strips invisible char")
    TestRunner.equal(dirty.blocks[2].rows, [["1", ""]], "autofix pads table row")
    TestRunner.check(!dirty.markdown.contains("\n\n\n"), "autofix output has no triple newline")
    TestRunner.check(dirty.actions.contains { $0.ruleId == "A6" } && dirty.actions.contains { $0.ruleId == "A7" } && dirty.actions.contains { $0.ruleId == "A2" }, "autofix records actions")
}

@MainActor
func runPackTests() {
    print("[TokenEstimator + ContextPacker]")
    TestRunner.equal(estimateTokens("").tokens, 0, "empty tokens zero")
    TestRunner.equal(estimateTokens("中文").tokens, 2, "CJK one token per char")
    TestRunner.equal(estimateTokens("abcd").tokens, 1, "4 latin chars one token")
    TestRunner.equal(estimateTokens("abcde").tokens, 2, "5 latin chars two tokens")
    TestRunner.equal(estimateTokens("abcd").display, "~1 approx tokens", "token display labels approximate")
    TestRunner.equal(estimateTokens("abcd").isApproximate, true, "token estimate marked approximate")

    let items = [
        PackItem(name: "a.pdf", markdown: "# A\n\nFirst doc.", sourceKind: "pdf"),
        PackItem(name: "a.pdf", markdown: "# B\n\n第二份", sourceKind: "pdf"),
    ]
    let result = packDocuments(items)
    TestRunner.equal(result.items.count, 2, "pack summaries count")
    TestRunner.check(result.markdown.contains("title: \"AI Context Pack\"") && result.markdown.contains("generator: \"md4ai\""), "pack frontmatter")
    TestRunner.check(result.markdown.contains("## Contents"), "pack has TOC")
    TestRunner.check(result.markdown.contains("md4ai:begin 1") && result.markdown.contains("md4ai:end 2"), "pack document separators")
    TestRunner.check(result.markdown.contains("## 1. a.pdf") && result.markdown.contains("## 2. a.pdf"), "pack numbers documents")
    TestRunner.check(result.markdown.contains("~") && result.markdown.contains("approx tokens"), "pack labels approximate tokens")
    TestRunner.check(result.markdown.contains("#\("a.pdf")") == false, "pack title not anchor")
    TestRunner.check(result.markdown.contains("---\n\n# AI Context Pack"), "pack has heading after frontmatter")
    TestRunner.equal(result.overBudget, false, "no budget means not over budget")
    let budgeted = packDocuments(items, options: PackOptions(tokenBudget: 1))
    TestRunner.equal(budgeted.overBudget, true, "budget exceeded flagged")
    let noMeta = packDocuments(items, options: PackOptions(includeFrontmatter: false, includeToc: false))
    TestRunner.check(!noMeta.markdown.contains("approx_tokens:") && !noMeta.markdown.contains("## Contents"), "options disable frontmatter and TOC")
    TestRunner.equal(packDocuments([]).items.count, 0, "empty pack works")
}
