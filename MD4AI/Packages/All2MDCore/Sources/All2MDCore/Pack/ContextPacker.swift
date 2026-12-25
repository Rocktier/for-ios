import Foundation

public struct PackItem: Equatable, Sendable {
    public var name: String
    public var markdown: String
    public var sourceKind: String

    public init(name: String, markdown: String, sourceKind: String = "") {
        self.name = name
        self.markdown = markdown
        self.sourceKind = sourceKind
    }
}

public struct PackOptions: Equatable, Sendable {
    public var title: String
    public var includeFrontmatter: Bool
    public var includeToc: Bool
    public var tokenBudget: Int?

    public init(title: String = "AI Context Pack", includeFrontmatter: Bool = true, includeToc: Bool = true, tokenBudget: Int? = nil) {
        self.title = title
        self.includeFrontmatter = includeFrontmatter
        self.includeToc = includeToc
        self.tokenBudget = tokenBudget
    }
}

public struct PackItemSummary: Codable, Equatable, Sendable {
    public var index: Int
    public var name: String
    public var tokens: TokenEstimate

    public init(index: Int, name: String, tokens: TokenEstimate) {
        self.index = index
        self.name = name
        self.tokens = tokens
    }
}

public struct PackResult: Equatable, Sendable {
    public var markdown: String
    public var items: [PackItemSummary]
    public var totalTokens: TokenEstimate
    public var overBudget: Bool

    public init(markdown: String, items: [PackItemSummary], totalTokens: TokenEstimate, overBudget: Bool) {
        self.markdown = markdown
        self.items = items
        self.totalTokens = totalTokens
        self.overBudget = overBudget
    }
}

private func yamlQuoted(_ value: String) -> String {
    var escaped = ""
    for ch in value {
        switch ch {
        case "\\": escaped += "\\\\"
        case "\"": escaped += "\\\""
        case "\n": escaped += "\\n"
        case "\r": escaped += "\\r"
        case "\t": escaped += "\\t"
        default: escaped.append(ch)
        }
    }
    return "\"\(escaped)\""
}

private func slugFor(_ name: String) -> String {
    var out = ""
    var lastDash = false
    for ch in name.lowercased() {
        if ch.isLetter || ch.isNumber {
            out.append(ch)
            lastDash = false
        } else if !out.isEmpty && !lastDash {
            out.append("-")
            lastDash = true
        }
    }
    while out.hasSuffix("-") { out.removeLast() }
    return out.isEmpty ? "document" : out
}

public func packDocuments(_ items: [PackItem], options: PackOptions = PackOptions()) -> PackResult {
    var summaries: [PackItemSummary] = []
    var slugs: [String: Int] = [:]
    var sections: [String] = []
    var tocLines: [String] = []

    for (offset, item) in items.enumerated() {
        let index = offset + 1
        let baseSlug = slugFor(item.name)
        let seen = slugs[baseSlug, default: 0]
        slugs[baseSlug] = seen + 1
        let anchor = seen == 0 ? baseSlug : "\(baseSlug)-\(seen + 1)"

        let body = item.markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        let itemEstimate = estimateTokens(body)
        summaries.append(PackItemSummary(index: index, name: item.name, tokens: itemEstimate))

        let safeTitle = item.name.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        var section = "<!-- md4ai:document \(index) of \(items.count) source=\(yamlQuoted(item.sourceKind)) -->\n"
        section += "## \(index). \(safeTitle)\n\n"
        section += "\(itemEstimate.display):\n\n" 
        section += "<!-- md4ai:begin \(index) -->\n"
        section += body
        section += "\n<!-- md4ai:end \(index) -->"
        sections.append(section)

        let link = "[\(safeTitle)](#\(anchor)) — \(itemEstimate.display)"
        tocLines.append("\(index). \(link)")
    }

    var out = ""
    if options.includeFrontmatter {
        out += "---\n"
        out += "title: \(yamlQuoted(options.title))\n"
        out += "documents: \(items.count)\n"
        out += "approx_tokens: \(estimateTokens(items.map(\.markdown).joined(separator: "\n")).tokens)\n"
        out += "token_label: \"~approx tokens\"\n"
        out += "generator: \"md4ai\"\n"
        out += "---\n\n"
    }
    out += "# \(options.title)\n\n"
    if options.includeToc && !tocLines.isEmpty {
        out += "## Contents\n\n"
        out += tocLines.joined(separator: "\n")
        out += "\n\n"
    }
    out += sections.joined(separator: "\n\n---\n\n")
    out += "\n"

    let total = estimateTokens(out)
    let overBudget = options.tokenBudget.map { total.tokens > $0 } ?? false
    return PackResult(markdown: out, items: summaries, totalTokens: total, overBudget: overBudget)
}
