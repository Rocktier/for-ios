import Foundation

public enum AuditSeverity: String, Codable, Sendable {
    case pass = "pass"
    case warn = "warn"
    case fail = "fail"
}

public struct AuditRuleMeta: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var problem: String
    public var why: String

    public init(id: String, title: String, problem: String, why: String) {
        self.id = id
        self.title = title
        self.problem = problem
        self.why = why
    }
}

public let AUDIT_RULES: [AuditRuleMeta] = [
    AuditRuleMeta(id: "A1", title: "标题层级不跳级", problem: "标题跳级", why: "从一级标题直接跳到三级，模型会把层级关系记错，摘要和提纲都会歪。"),
    AuditRuleMeta(id: "A2", title: "表格结构完整", problem: "表格行列不齐", why: "行列错位的表格模型只会读到一串词，不会理解成\"某行某列\"的对应关系。"),
    AuditRuleMeta(id: "A3", title: "代码块标了语言", problem: "代码块没标语言", why: "有语言标记，模型才知道这是代码而不是普通文字，才按缩进和语法去理解。"),
    AuditRuleMeta(id: "A4", title: "图片有替代文字", problem: "图片缺替代文字", why: "纯文本模型看不见图，替代文字是它认识这张图的唯一通路，空的等于这张图不存在。"),
    AuditRuleMeta(id: "A5", title: "没有页眉页脚残留", problem: "页眉页脚混进正文", why: "每页重复的页码和书名会混进正文，长文档里反复出现就成了噪声，还会被当成正文引用。"),
    AuditRuleMeta(id: "A6", title: "没有乱码字符", problem: "有乱码字符", why: "零宽字符和替换字符是确定性的损坏信息，模型会把它当正文的一部分。"),
    AuditRuleMeta(id: "A7", title: "没有空块和连续空行", problem: "有空块或连续空行", why: "空标题会让模型以为下面还有内容，连续空行会打断它对一个章节的连续理解。"),
]

public struct AuditFinding: Codable, Equatable, Sendable {
    public var ruleId: String
    public var severity: AuditSeverity
    public var blockIndex: Int
    public var message: String
    public var hint: String

    public init(ruleId: String, severity: AuditSeverity, blockIndex: Int, message: String, hint: String) {
        self.ruleId = ruleId
        self.severity = severity
        self.blockIndex = blockIndex
        self.message = message
        self.hint = hint
    }
}

public struct AuditRuleResult: Codable, Equatable, Sendable {
    public var meta: AuditRuleMeta
    public var severity: AuditSeverity
    public var count: Int
    public var firstBlockIndex: Int
    public var findings: [AuditFinding]

    public init(meta: AuditRuleMeta, severity: AuditSeverity, count: Int, firstBlockIndex: Int, findings: [AuditFinding]) {
        self.meta = meta
        self.severity = severity
        self.count = count
        self.firstBlockIndex = firstBlockIndex
        self.findings = findings
    }
}

public enum AuditVerdict: String, Codable, Sendable {
    case aiReady = "ai-ready"
    case needsReview = "needs-review"
    case broken = "broken"
}

public struct AuditReport: Codable, Equatable, Sendable {
    public var results: [AuditRuleResult]
    public var overall: AuditSeverity
    public var passedCount: Int
    public var totalCount: Int
    public var summary: String
    public var verdict: AuditVerdict

    public init(results: [AuditRuleResult], overall: AuditSeverity, passedCount: Int, totalCount: Int, summary: String, verdict: AuditVerdict) {
        self.results = results
        self.overall = overall
        self.passedCount = passedCount
        self.totalCount = totalCount
        self.summary = summary
        self.verdict = verdict
    }
}

public func auditDocument(_ blocks: [DocBlock], markdown: String? = nil) -> AuditReport {
    var findings: [AuditFinding] = []
    collectA1(blocks, &findings)
    collectA2(blocks, &findings)
    collectA3(blocks, &findings)
    collectA4(blocks, markdown, &findings)
    collectA5(blocks, &findings)
    collectA6(blocks, &findings)
    collectA7(blocks, markdown, &findings)
    return buildReport(findings)
}

public func auditDoc(_ document: DocDocument, markdown: String? = nil) -> AuditReport {
    auditDocument(document.blocks, markdown: markdown)
}

private func collectA1(_ blocks: [DocBlock], _ findings: inout [AuditFinding]) {
    var prevLevel = 0
    var seenFirst = false
    for (i, block) in blocks.enumerated() where block.kind == .heading {
        let level = block.level ?? 1
        let text = blockText(block)
        if !seenFirst {
            seenFirst = true
            if level > 1 {
                findings.append(AuditFinding(
                    ruleId: "A1", severity: .warn, blockIndex: i,
                    message: "文档第一个标题是 h\(level)「\(clip(text))」，没有总标题",
                    hint: "如果这是整份文档，建议把最上层的标题提到 h1；如果是节选，可以忽略。"
                ))
            }
            prevLevel = level
            continue
        }
        if level > prevLevel + 1 {
            findings.append(AuditFinding(
                ruleId: "A1", severity: .fail, blockIndex: i,
                message: "从 h\(prevLevel) 直接跳到 h\(level)「\(clip(text))」",
                hint: "中间补一层标题，或把这个标题降级到 h\(prevLevel + 1)。"
            ))
        }
        prevLevel = level
    }
}

private func collectA2(_ blocks: [DocBlock], _ findings: inout [AuditFinding]) {
    for (i, block) in blocks.enumerated() where block.kind == .table {
        let header = block.header ?? []
        let rows = block.rows ?? []
        if header.isEmpty {
            findings.append(AuditFinding(
                ruleId: "A2", severity: .warn, blockIndex: i,
                message: "这张表没有表头",
                hint: "GFM 表格必须有表头行。已补一行空表头，建议手动填上列名。"
            ))
        } else {
            var headerBlank = true
            for cell in header where !cell.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                headerBlank = false
            }
            if headerBlank {
                findings.append(AuditFinding(
                    ruleId: "A2", severity: .warn, blockIndex: i,
                    message: "这张表的表头是空的",
                    hint: "空表头等于没有列名，模型不知道每列是什么。建议填上。"
                ))
            }
        }
        var expected = header.count
        for row in rows where row.count > expected { expected = row.count }
        for (r, row) in rows.enumerated() where row.count != expected {
            findings.append(AuditFinding(
                ruleId: "A2", severity: .fail, blockIndex: i,
                message: "第 \(r + 1) 行有 \(row.count) 列，整张表是 \(expected) 列",
                hint: "已自动补齐空格子。如果原表有合并单元格，这里补出来的位置可能不对，建议核对。"
            ))
        }
        if rows.isEmpty {
            findings.append(AuditFinding(
                ruleId: "A2", severity: .warn, blockIndex: i,
                message: "这张表只有表头没有数据行",
                hint: "可能是把普通文字误判成了表格，也可能是原表确实为空。"
            ))
        }
    }
}

private func collectA3(_ blocks: [DocBlock], _ findings: inout [AuditFinding]) {
    for (i, block) in blocks.enumerated() where block.kind == .code {
        let lang = (block.lang ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if lang.isEmpty {
            let preview = clip((block.code ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
            findings.append(AuditFinding(
                ruleId: "A3", severity: .warn, blockIndex: i,
                message: "代码块没有标语言：「\(preview)」",
                hint: "在围栏后面补上语言名（如 ```ts），模型才知道按代码来理解。"
            ))
        }
    }
}

private func collectA4(_ blocks: [DocBlock], _ markdown: String?, _ findings: inout [AuditFinding]) {
    for (i, block) in blocks.enumerated() where block.kind == .image {
        let alt = (block.alt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if alt.isEmpty {
            findings.append(AuditFinding(
                ruleId: "A4", severity: .fail, blockIndex: i,
                message: "图片没有替代文字：" + (block.src.map(clip) ?? "(无地址)"),
                hint: "用图片识别（OCR）把图里的文字填进来，或手写一句「这张图讲什么」。"
            ))
        }
    }
    if let markdown, markdown.contains("![](") {
        findings.append(AuditFinding(
            ruleId: "A4", severity: .fail, blockIndex: -1,
            message: "产物里有空替代文字的图片引用（![](...)）",
            hint: "同 A4。空 alt 的图片对纯文本模型等于不存在。"
        ))
    }
}

private let PAGE_NUMBER_PATTERNS: [String] = [
    "^[-\u{2013}\u{2014}]?\\s*\\d{1,4}\\s*[-\u{2013}\u{2014}]?$",
    "^(第\\s*\\d+\\s*页(\\s*/\\s*共?\\s*\\d+\\s*页)?|共\\s*\\d+\\s*页)$",
    "^\\d{1,4}\\s*/\\s*\\d{1,4}$",
    "^(page|p\\.)\\s*\\d{1,4}(\\s*(of|/)\\s*\\d{1,4})?$",
]

public func matchesPageNumber(_ text: String) -> Bool {
    let range = NSRange(text.startIndex..., in: text)
    for (idx, pattern) in PAGE_NUMBER_PATTERNS.enumerated() {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: idx == 3 ? [.caseInsensitive] : []) else { continue }
        if regex.firstMatch(in: text, options: [], range: range) != nil { return true }
    }
    return false
}

private func collectA5(_ blocks: [DocBlock], _ findings: inout [AuditFinding]) {
    var seenTexts: [String] = []
    var seenCounts: [Int] = []
    for (i, block) in blocks.enumerated() {
        if block.kind == .list {
            let items = block.items ?? []
            if items.count == 1 {
                let itemText = inlineToText(items[0].inlines).trimmingCharacters(in: .whitespacesAndNewlines)
                if !itemText.isEmpty && itemText.count <= 24 && matchesPageNumber(itemText) {
                    findings.append(AuditFinding(
                        ruleId: "A5", severity: .warn, blockIndex: i,
                        message: "疑似页码：「\(clip(itemText))」（被识别成了列表项）",
                        hint: "这是每页重复的排版噪声，删掉更干净 —— 模型不需要知道它在第几页。"
                    ))
                }
            }
            continue
        }
        guard block.kind == .paragraph || block.kind == .heading else { continue }
        let raw = blockText(block).trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { continue }
        if raw.count <= 24 && matchesPageNumber(raw) {
            findings.append(AuditFinding(
                ruleId: "A5", severity: .warn, blockIndex: i,
                message: "疑似页码：「\(clip(raw))」",
                hint: "这是每页重复的排版噪声，删掉更干净 —— 模型不需要知道它在第几页。"
            ))
            continue
        }
        if raw.count <= 40 {
            if let idx = seenTexts.firstIndex(of: raw) {
                seenCounts[idx] += 1
            } else {
                seenTexts.append(raw)
                seenCounts.append(1)
            }
        }
    }
    for (k, text) in seenTexts.enumerated() where seenCounts[k] >= 3 {
        findings.append(AuditFinding(
            ruleId: "A5", severity: .warn, blockIndex: -1,
            message: "「\(clip(text))」重复出现了 \(seenCounts[k]) 次",
            hint: "大概率是每页都印的页眉或页脚。逐条删掉，或转换成时勾选\"去掉重复行\"。"
        ))
    }
}

private struct StringScanResult {
    var replacementCount: Int
    var invisibleCount: Int
}

private func scanBadChars(_ text: String) -> StringScanResult {
    var replacementCount = 0
    var invisibleCount = 0
    for scalar in text.unicodeScalars {
        let code = scalar.value
        if code == 0xFFFD {
            replacementCount += 1
        } else if code == 0x200B || code == 0x200C || code == 0x200D || code == 0xFEFF ||
                    code == 0x00AD || (code < 0x20 && code != 0x09 && code != 0x0A && code != 0x0D) {
            invisibleCount += 1
        }
    }
    return StringScanResult(replacementCount: replacementCount, invisibleCount: invisibleCount)
}

private func collectA6(_ blocks: [DocBlock], _ findings: inout [AuditFinding]) {
    walkBlocks(blocks) { block, topIndex in
        for text in collectBlockStrings(block) {
            let hit = scanBadChars(text)
            if hit.replacementCount > 0 {
                findings.append(AuditFinding(
                    ruleId: "A6", severity: .fail, blockIndex: topIndex,
                    message: "有 \(hit.replacementCount) 个替换字符（U+FFFD）",
                    hint: "这是确定的乱码 —— 原文件的编码没解对。换个编码重转一次，不要喂给 AI。"
                ))
            }
            if hit.invisibleCount > 0 {
                findings.append(AuditFinding(
                    ruleId: "A6", severity: .warn, blockIndex: topIndex,
                    message: "有 \(hit.invisibleCount) 个零宽字符或控制字符",
                    hint: "看不见但存在，会混进正文。通常来自 PDF 的排版信息，可以清掉。"
                ))
            }
        }
    }
}

private func collectBlockStrings(_ block: DocBlock) -> [String] {
    var out: [String] = []
    switch block.kind {
    case .heading, .paragraph:
        out.append(inlineToText(block.inlines ?? []))
    case .code:
        out.append(block.code ?? "")
    case .image:
        out.append(block.alt ?? "")
    case .table:
        out.append(contentsOf: block.header ?? [])
        for row in block.rows ?? [] { out.append(contentsOf: row) }
    case .list:
        collectListStrings(block.items ?? [], &out)
    default:
        break
    }
    return out
}

private func collectListStrings(_ items: [DocListItem], _ out: inout [String]) {
    for item in items {
        out.append(inlineToText(item.inlines))
        collectListStrings(item.children, &out)
    }
}

private func collectA7(_ blocks: [DocBlock], _ markdown: String?, _ findings: inout [AuditFinding]) {
    for (i, block) in blocks.enumerated() where block.kind == .heading || block.kind == .paragraph {
        let text = blockText(block).trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            let isHeading = block.kind == .heading
            findings.append(AuditFinding(
                ruleId: "A7", severity: .fail, blockIndex: i,
                message: isHeading ? "有一个空标题" : "有一个空段落",
                hint: "写出时会跳过它。如果原文这里本来有内容，说明那段没抽出来。"
            ))
        }
    }
    if let markdown, !markdown.isEmpty, markdown.contains("\n\n\n") {
        findings.append(AuditFinding(
            ruleId: "A7", severity: .fail, blockIndex: -1,
            message: "产物里有连续 3 个以上空行",
            hint: "写出器本应保证不会出现。若真出现，说明某个块自己带了尾部空行。"
        ))
    }
}

private func buildReport(_ findings: [AuditFinding]) -> AuditReport {
    var results: [AuditRuleResult] = []
    var passedCount = 0
    var hasFail = false
    var hasWarn = false
    for meta in AUDIT_RULES {
        let mine = findings.filter { $0.ruleId == meta.id }
        var severity: AuditSeverity = .pass
        for f in mine {
            if f.severity == .fail {
                severity = .fail
            } else if f.severity == .warn && severity == .pass {
                severity = .warn
            }
        }
        if severity == .pass {
            passedCount += 1
        } else if severity == .fail {
            hasFail = true
        } else {
            hasWarn = true
        }
        results.append(AuditRuleResult(
            meta: meta, severity: severity, count: mine.count,
            firstBlockIndex: mine.first?.blockIndex ?? -1, findings: mine
        ))
    }
    var overall: AuditSeverity = .pass
    var verdict: AuditVerdict = .aiReady
    if hasFail {
        overall = .fail
        verdict = .broken
    } else if hasWarn {
        overall = .warn
        verdict = .needsReview
    }
    return AuditReport(
        results: results, overall: overall, passedCount: passedCount,
        totalCount: AUDIT_RULES.count, summary: buildSummary(results, passedCount, verdict), verdict: verdict
    )
}

private func buildSummary(_ results: [AuditRuleResult], _ passedCount: Int, _ verdict: AuditVerdict) -> String {
    if verdict == .aiReady {
        return "七项全过，可以放心投喂给 AI。"
    }
    let broken = results.filter { $0.severity == .fail }.map { $0.meta.problem }
    let warned = results.filter { $0.severity == .warn }.map { $0.meta.problem }
    if verdict == .broken {
        return "有 \(broken.count) 项会让 AI 读错：" + broken.joined(separator: "、") + "。建议修完再投喂。"
    }
    return "七项里过了 \(passedCount) 项，" + "\(warned.count) 项值得看一眼：" + warned.joined(separator: "、") + "。"
}

private func clip(_ text: String) -> String {
    let oneLine = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    if oneLine.count <= 16 { return oneLine }
    return String(oneLine.prefix(16)) + "…"
}
