import Foundation

/// 离线隐私脱敏类别（纯 Core 引擎，零外部依赖）
public enum RedactionCategory: String, Codable, CaseIterable, Sendable {
    case person
    case organization
    case email
    case phone
    case secretKey
    case money
    case custom

    public var prefix: String {
        switch self {
        case .person: return "PERSON"
        case .organization: return "COMPANY"
        case .email: return "EMAIL"
        case .phone: return "PHONE"
        case .secretKey: return "KEY"
        case .money: return "AMOUNT"
        case .custom: return "TERM"
        }
    }
}

public struct RedactionMatch: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let category: RedactionCategory
    public let original: String
    public let placeholder: String
    public let blockIndex: Int

    public init(id: String, category: RedactionCategory, original: String, placeholder: String, blockIndex: Int) {
        self.id = id
        self.category = category
        self.original = original
        self.placeholder = placeholder
        self.blockIndex = blockIndex
    }
}

public struct RedactionSession: Codable, Equatable, Sendable {
    public let documentId: String
    public let createdAt: Date
    public var matches: [RedactionMatch]
    public var allowlistedIds: Set<String>
    public var customTerms: [String]

    public init(
        documentId: String,
        createdAt: Date = Date(),
        matches: [RedactionMatch] = [],
        allowlistedIds: Set<String> = [],
        customTerms: [String] = []
    ) {
        self.documentId = documentId
        self.createdAt = createdAt
        self.matches = matches
        self.allowlistedIds = allowlistedIds
        self.customTerms = customTerms
    }

    public var activeMatches: [RedactionMatch] {
        matches.filter { !allowlistedIds.contains($0.id) }
    }
}

public struct RedactionScanOptions: Equatable, Sendable {
    public var includeMoney: Bool
    public var customTerms: [String]

    public init(includeMoney: Bool = false, customTerms: [String] = []) {
        self.includeMoney = includeMoney
        self.customTerms = customTerms
    }
}

/// 离线隐私脱敏仪与 AI 回复双向无损还原引擎
public struct PrivacyRedactor: Sendable {
    public typealias NERExtractor = @Sendable (String) -> [(text: String, category: RedactionCategory)]

    private struct PatternSpec {
        let category: RedactionCategory
        let pattern: String
    }

    // 确定性正则：密钥/Token、邮箱、电话、可选金额
    private static let defaultPatterns: [PatternSpec] = [
        // API Keys / JWT / Bearer Tokens
        PatternSpec(
            category: .secretKey,
            pattern: "(?:\\bsk-[A-Za-z0-9_-]{16,}\\b|\\bgh[pousr]_[A-Za-z0-9]{20,}\\b|\\bAKIA[0-9A-Z]{16}\\b|\\beyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\b)"
        ),
        // Email addresses
        PatternSpec(
            category: .email,
            pattern: "\\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}\\b"
        ),
        // International / US / CN phone numbers (避免误伤日期与普通4位年份)
        PatternSpec(
            category: .phone,
            pattern: "(?:\\+\\d{1,3}[\\s.-]?)?(?:\\(\\d{2,4}\\)[\\s.-]?|\\b1[3-9]\\d[\\s.-]?\\d{4}[\\s.-]?\\d{4}\\b|\\b\\d{3}[\\s.-]\\d{3}[\\s.-]\\d{4}\\b)"
        ),
    ]

    private static let moneyPattern = "(?:\\$|€|£|¥|USD\\s?|CNY\\s?|EUR\\s?)\\d{1,3}(?:,\\d{3})*(?:\\.\\d{1,2})?(?:[KMBkmb])?"

    public static func scan(
        blocks: [DocBlock],
        ner: NERExtractor? = nil,
        options: RedactionScanOptions = RedactionScanOptions()
    ) -> [RedactionMatch] {
        var placeholderByOriginal: [String: String] = [:]
        var categoryCounters: [RedactionCategory: Int] = [:]
        var matches: [RedactionMatch] = []
        var seenPairs: Set<String> = []

        func register(_ raw: String, category: RedactionCategory, blockIndex: Int) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else { return }
            let placeholder: String
            if let existing = placeholderByOriginal[trimmed] {
                placeholder = existing
            } else {
                let next = (categoryCounters[category] ?? 0) + 1
                categoryCounters[category] = next
                placeholder = "[\(category.prefix)_\(next)]"
                placeholderByOriginal[trimmed] = placeholder
            }
            let dedupKey = "\(trimmed)|\(blockIndex)"
            guard seenPairs.insert(dedupKey).inserted else { return }
            let stableID = "\(category.rawValue):\(trimmed)"
            matches.append(
                RedactionMatch(
                    id: stableID,
                    category: category,
                    original: trimmed,
                    placeholder: placeholder,
                    blockIndex: blockIndex
                )
            )
        }

        let cleanCustomTerms = options.customTerms
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 2 }

        walkBlocks(blocks) { block, topIndex in
            let segments = extractScannableText(from: block)
            for text in segments where !text.isEmpty {
                // 1. 用户自定义脱敏词优先（高优先级确定性替换）
                for term in cleanCustomTerms where text.contains(term) {
                    register(term, category: .custom, blockIndex: topIndex)
                }

                // 2. 内置正则：密钥 / 邮箱 / 电话
                for spec in defaultPatterns {
                    for found in regexMatches(in: text, pattern: spec.pattern) {
                        register(found, category: spec.category, blockIndex: topIndex)
                    }
                }

                // 3. 可选金额
                if options.includeMoney {
                    for found in regexMatches(in: text, pattern: moneyPattern) {
                        register(found, category: .money, blockIndex: topIndex)
                    }
                }

                // 4. 平台注入 NER（如 Apple NaturalLanguage NLTagger）
                if let ner {
                    for (entity, category) in ner(text) {
                        // 不覆盖已识别为密钥/邮箱/自定义词的片段
                        if placeholderByOriginal[entity] == nil {
                            register(entity, category: category, blockIndex: topIndex)
                        }
                    }
                }
            }
        }

        // 按匹配 ID 去重，保留首次出现的 blockIndex（保证每项唯一且可单独放行）
        var uniqueByID: [String: RedactionMatch] = [:]
        var ordered: [RedactionMatch] = []
        for match in matches {
            if uniqueByID[match.id] == nil {
                uniqueByID[match.id] = match
                ordered.append(match)
            }
        }
        return ordered
    }

    public static func scan(
        document: DocDocument,
        ner: NERExtractor? = nil,
        customTerms: [String] = []
    ) -> [RedactionMatch] {
        scan(blocks: document.blocks, ner: ner, options: RedactionScanOptions(customTerms: customTerms))
    }

    /// AST 安全脱敏：仅替换文本节点与单元格，绝不破坏 Markdown 语法、表格竖线、代码围栏与链接结构
    public static func apply(to blocks: [DocBlock], session: RedactionSession) -> [DocBlock] {
        let pairs = sortedReplacementPairs(from: session)
        guard !pairs.isEmpty else { return blocks }
        return blocks.map { redactBlock($0, pairs: pairs) }
    }

    public static func apply(to document: DocDocument, session: RedactionSession) -> DocDocument {
        var copy = document
        copy.blocks = apply(to: document.blocks, session: session)
        return copy
    }

    /// 对 AI 回复执行双向无损还原：严格按占位符长度降序替换，防止 `[PERSON_1]` 误切 `[PERSON_10]`
    public static func unmask(aiReply: String, session: RedactionSession) -> (restored: String, replacedCount: Int) {
        let active = session.activeMatches
        guard !active.isEmpty, !aiReply.isEmpty else { return (aiReply, 0) }
        var seen: Set<String> = []
        let ordered = active
            .filter { seen.insert($0.placeholder).inserted }
            .sorted { lhs, rhs in
                if lhs.placeholder.count != rhs.placeholder.count {
                    return lhs.placeholder.count > rhs.placeholder.count
                }
                return lhs.placeholder < rhs.placeholder
            }

        var output = aiReply
        var count = 0
        for match in ordered {
            let occurrences = output.components(separatedBy: match.placeholder).count - 1
            if occurrences > 0 {
                output = output.replacingOccurrences(of: match.placeholder, with: match.original)
                count += occurrences
            }
        }
        return (output, count)
    }

    /// 跨多文档共享统一占位符映射，供 PackForAI 批量打包使用
    public static func applyToMarkdown(_ markdown: String, session: RedactionSession) -> String {
        let pairs = sortedReplacementPairs(from: session)
        guard !pairs.isEmpty else { return markdown }
        return replaceAll(in: markdown, pairs: pairs)
    }

    // MARK: - Private helpers

    private static func sortedReplacementPairs(from session: RedactionSession) -> [(original: String, placeholder: String)] {
        var seen: Set<String> = []
        return session.activeMatches
            .filter { seen.insert($0.original).inserted }
            .sorted { lhs, rhs in
                if lhs.original.count != rhs.original.count {
                    return lhs.original.count > rhs.original.count
                }
                return lhs.original < rhs.original
            }
            .map { ($0.original, $0.placeholder) }
    }

    private static func replaceAll(in text: String, pairs: [(original: String, placeholder: String)]) -> String {
        var out = text
        for (original, placeholder) in pairs where out.contains(original) {
            out = out.replacingOccurrences(of: original, with: placeholder)
        }
        return out
    }

    private static func redactBlock(_ block: DocBlock, pairs: [(original: String, placeholder: String)]) -> DocBlock {
        var b = block
        func redactInlines(_ inlines: [DocInline]) -> [DocInline] {
            inlines.map { inline in
                var copy = inline
                copy.text = replaceAll(in: copy.text, pairs: pairs)
                // 仅当 href 本身包含邮箱/密钥等敏感值时替换，保持普通链接结构有效
                if let href = copy.href, pairs.contains(where: { href.contains($0.original) }) {
                    copy.href = replaceAll(in: href, pairs: pairs)
                }
                return copy
            }
        }
        func redactItems(_ items: [DocListItem]) -> [DocListItem] {
            items.map { item in
                var copy = item
                copy.inlines = redactInlines(copy.inlines)
                copy.children = redactItems(copy.children)
                return copy
            }
        }

        switch b.kind {
        case .heading, .paragraph:
            b.inlines = redactInlines(b.inlines ?? [])
        case .list:
            b.items = redactItems(b.items ?? [])
        case .table:
            if let header = b.header {
                b.header = header.map { replaceAll(in: $0, pairs: pairs) }
            }
            if let rows = b.rows {
                b.rows = rows.map { row in row.map { replaceAll(in: $0, pairs: pairs) } }
            }
        case .code:
            if let code = b.code {
                b.code = replaceAll(in: code, pairs: pairs)
            }
        case .quote:
            if let children = b.children {
                b.children = children.map { redactBlock($0, pairs: pairs) }
            }
        case .image:
            if let alt = b.alt {
                b.alt = replaceAll(in: alt, pairs: pairs)
            }
        case .rule:
            break
        }
        return b
    }

    private static func extractScannableText(from block: DocBlock) -> [String] {
        switch block.kind {
        case .heading, .paragraph:
            return [inlineToText(block.inlines ?? [])]
        case .code:
            return [block.code ?? ""]
        case .image:
            return [block.alt ?? ""]
        case .table:
            var out = block.header ?? []
            for row in block.rows ?? [] { out.append(contentsOf: row) }
            return out
        case .list:
            var out: [String] = []
            collectListText(block.items ?? [], into: &out)
            return out
        case .quote, .rule:
            return []
        }
    }

    private static func collectListText(_ items: [DocListItem], into out: inout [String]) {
        for item in items {
            out.append(inlineToText(item.inlines))
            collectListText(item.children, into: &out)
        }
    }

    private static func regexMatches(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let nsRange = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, options: [], range: nsRange).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            let value = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            // 过滤纯数字短串误报
            if value.count < 4 { return nil }
            return value
        }
    }
}
