import Foundation
import All2MDCore

public enum PackWrapperFormat: String, CaseIterable, Codable, Sendable {
    case xmlDocument = "xml"
    case markdownHeadings = "md"
    case plainDivider = "plain"
}

/// Builds a single context.md from multiple documents with token estimates.
/// The Markdown heading format delegates to `All2MDCore.ContextPacker`; the XML and
/// plain-divider formats keep the same index, per-document estimates, and budget check.
public func buildContextPack(
    items: [PackItem],
    title: String = "AI Context Pack",
    format: PackWrapperFormat = .markdownHeadings,
    tokenBudget: Int? = nil
) -> PackResult {
    // 取消全选 / 空列表时返回空字符串，保证 UI 复制与导出按钮正确禁用
    guard !items.isEmpty else {
        return PackResult(
            markdown: "",
            items: [],
            totalTokens: estimateTokens(""),
            overBudget: false
        )
    }
    switch format {
    case .markdownHeadings:
        return packDocuments(
            items,
            options: PackOptions(title: title, includeFrontmatter: true, includeToc: true, tokenBudget: tokenBudget)
        )
    case .xmlDocument:
        return buildXMLPack(items: items, title: title, tokenBudget: tokenBudget)
    case .plainDivider:
        return buildPlainPack(items: items, title: title, tokenBudget: tokenBudget)
    }
}

private func summarize(_ items: [PackItem]) -> [PackItemSummary] {
    items.enumerated().map { offset, item in
        PackItemSummary(
            index: offset + 1,
            name: item.name,
            tokens: estimateTokens(item.markdown.trimmingCharacters(in: .whitespacesAndNewlines))
        )
    }
}

private func finishPack(_ markdown: String, items: [PackItem], tokenBudget: Int?) -> PackResult {
    let total = estimateTokens(markdown)
    return PackResult(
        markdown: markdown,
        items: summarize(items),
        totalTokens: total,
        overBudget: tokenBudget.map { total.tokens > $0 } ?? false
    )
}

private func xmlAttr(_ value: String) -> String {
    var out = ""
    for ch in value {
        switch ch {
        case "&": out += "&amp;"
        case "<": out += "&lt;"
        case ">": out += "&gt;"
        case "\"": out += "&quot;"
        case "'": out += "&apos;"
        default: out.append(ch)
        }
    }
    return out
}

/// 保护 Markdown 正文原样不被 XML 实体转义破坏，仅转义会提前闭合容器的字面 `</document>`
private func safeXMLDocumentBody(_ value: String) -> String {
    value.replacingOccurrences(of: "</document>", with: "<\\/document>")
}

private func buildXMLPack(items: [PackItem], title: String, tokenBudget: Int?) -> PackResult {
    let summaries = summarize(items)
    var out = "<md4ai_context title=\"\(xmlAttr(title))\" documents=\"\(items.count)\" token_label=\"~approx tokens\">\n"
    for (offset, item) in items.enumerated() {
        let estimate = summaries[offset].tokens
        let safeName = item.name.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        let body = item.markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        out += "  <document index=\"\(offset + 1)\" source=\"\(xmlAttr(safeName))\" kind=\"\(xmlAttr(item.sourceKind))\" tokens=\"\(estimate.tokens)\">\n"
        out += safeXMLDocumentBody(body)
        out += "\n  </document>\n"
    }
    out += "</md4ai_context>\n"
    return finishPack(out, items: items, tokenBudget: tokenBudget)
}

private func buildPlainPack(items: [PackItem], title: String, tokenBudget: Int?) -> PackResult {
    let summaries = summarize(items)
    var sections: [String] = []
    for (offset, item) in items.enumerated() {
        let estimate = summaries[offset].tokens
        let safeName = item.name.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        let body = item.markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        let header = "<<< DOCUMENT \(offset + 1) / \(items.count): \(safeName) | \(estimate.display) >>>"
        sections.append("\(header)\n\n\(body)")
    }
    var out = "\(title)\n"
    out += String(repeating: "=", count: min(72, max(8, title.count))) + "\n\n"
    out += sections.joined(separator: "\n\n---\n\n")
    out += "\n"
    return finishPack(out, items: items, tokenBudget: tokenBudget)
}
