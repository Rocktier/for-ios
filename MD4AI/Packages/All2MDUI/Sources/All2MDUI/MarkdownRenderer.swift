import SwiftUI
import All2MDCore

public struct MarkdownBlocksView: View {
    let blocks: [DocBlock]
    var highlightBlock: Int?
    var onSelectBlock: ((Int) -> Void)?
    @Environment(\.mdTheme) private var theme

    public init(blocks: [DocBlock], highlightBlock: Int? = nil, onSelectBlock: ((Int) -> Void)? = nil) {
        self.blocks = blocks
        self.highlightBlock = highlightBlock
        self.onSelectBlock = onSelectBlock
    }

    public var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                BlockView(block: block, index: index, highlight: highlightBlock == index)
                    .id(index)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelectBlock?(index)
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 源码视图：支持按行高亮（接通 blockStartLines）与轻度 Markdown 语法着色
public struct MarkdownSourceView: View {
    let markdown: String
    var highlightLine: Int?
    @Environment(\.mdTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(markdown: String, highlightLine: Int? = nil) {
        self.markdown = markdown
        self.highlightLine = highlightLine
    }

    public var body: some View {
        if let highlightLine, highlightLine > 0 {
            let lines = markdown.components(separatedBy: "\n")
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { offset, line in
                        let lineNumber = offset + 1
                        let isHighlighted = lineNumber == highlightLine
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(lineNumber)")
                                .font(.system(size: 11, weight: .regular, design: .monospaced))
                                .foregroundStyle(isHighlighted ? theme.amber : theme.tertiary.opacity(0.65))
                                .frame(width: 28, alignment: .trailing)
                            Text(line.isEmpty ? " " : line)
                                .font(.system(size: 13, weight: line.hasPrefix("#") ? .semibold : .regular, design: .monospaced))
                                .foregroundStyle(sourceColor(for: line))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isHighlighted ? theme.amberSoft : Color.clear)
                        )
                        .id(lineNumber)
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.sourceBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.hairline, lineWidth: 1)
                )
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("markdown.source")
                .onAppear {
                    scrollTo(line: highlightLine, proxy: proxy)
                }
                .onChange(of: highlightLine) { _, next in
                    scrollTo(line: next, proxy: proxy)
                }
            }
        } else {
            Text(markdown)
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .foregroundStyle(theme.sourceText)
                .lineSpacing(4)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.sourceBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.hairline, lineWidth: 1)
                )
                .accessibilityIdentifier("markdown.source")
        }
    }

    private func scrollTo(line: Int, proxy: ScrollViewProxy) {
        if reduceMotion {
            proxy.scrollTo(line, anchor: .center)
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(line, anchor: .center)
            }
        }
    }

    private func sourceColor(for line: String) -> Color {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("#") || trimmed.hasPrefix("```") {
            return theme.accent
        }
        if trimmed.hasPrefix("|") {
            return theme.ink
        }
        return theme.sourceText
    }
}

struct InlineText: View {
    let inlines: [DocInline]
    let font: Font
    let color: Color
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text(attributed)
            .font(font)
            .foregroundStyle(color)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var attributed: AttributedString {
        var out = AttributedString()
        for inline in inlines {
            let styled = styledRedactionRuns(in: inline.text, kind: inline.kind, href: inline.href)
            out.append(styled)
        }
        return out
    }

    /// 将脱敏占位符 `[COMPANY_1]` / `[PERSON_1]` 渲染为瑞士印刷黑底反色印章
    private func styledRedactionRuns(in text: String, kind: InlineKind, href: String?) -> AttributedString {
        guard text.contains("[") && text.contains("_") && text.contains("]") else {
            return makePiece(text, kind: kind, href: href)
        }
        let pattern = "\\[(?:PERSON|COMPANY|EMAIL|PHONE|KEY|AMOUNT|TERM)_\\d+\\]"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return makePiece(text, kind: kind, href: href)
        }
        let nsRange = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: nsRange)
        guard !matches.isEmpty else {
            return makePiece(text, kind: kind, href: href)
        }

        var result = AttributedString()
        var cursor = text.startIndex
        for match in matches {
            guard let range = Range(match.range, in: text) else { continue }
            if cursor < range.lowerBound {
                result.append(makePiece(String(text[cursor..<range.lowerBound]), kind: kind, href: href))
            }
            var badge = AttributedString(" \(text[range]) ")
            badge.font = .system(size: 12, weight: .bold, design: .monospaced)
            badge.foregroundColor = theme.elevated
            badge.backgroundColor = theme.ink
            result.append(badge)
            cursor = range.upperBound
        }
        if cursor < text.endIndex {
            result.append(makePiece(String(text[cursor..<text.endIndex]), kind: kind, href: href))
        }
        return result
    }

    private func makePiece(_ text: String, kind: InlineKind, href: String?) -> AttributedString {
        var piece = AttributedString(text)
        switch kind {
        case .bold:
            piece.font = font.bold()
        case .italic:
            piece.font = font.italic()
        case .code:
            piece.font = .system(size: 14, weight: .regular, design: .monospaced)
            piece.foregroundColor = theme.accent
        case .link:
            piece.foregroundColor = theme.accent
            if let href, let url = URL(string: href) {
                piece.link = url
            }
        case .text:
            break
        }
        return piece
    }
}

private struct BlockView: View {
    let block: DocBlock
    let index: Int
    let highlight: Bool
    @Environment(\.mdTheme) private var theme

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(highlight ? 10 : 0)
            .background {
                if highlight {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.amberSoft)
                }
            }
            .overlay {
                if highlight {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(theme.amber.opacity(0.55), lineWidth: 1)
                }
            }
            .accessibilityIdentifier("block.\(index)")
    }

    @ViewBuilder
    private var content: some View {
        switch block.kind {
        case .heading:
            InlineText(
                inlines: block.inlines ?? [],
                font: headingFont(block.level ?? 1),
                color: theme.ink
            )
            .padding(.top, (block.level ?? 1) <= 2 ? 4 : 0)
        case .paragraph:
            InlineText(
                inlines: block.inlines ?? [],
                font: .system(size: 15, weight: .regular),
                color: theme.ink
            )
        case .list:
            ListBlockView(block: block, depth: 0)
        case .table:
            TableBlockView(block: block)
        case .code:
            CodeBlockView(block: block)
        case .quote:
            QuoteBlockView(block: block)
        case .image:
            ImageBlockView(block: block)
        case .rule:
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
                .padding(.vertical, 4)
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .system(size: 26, weight: .bold)
        case 2: return .system(size: 20, weight: .semibold)
        case 3: return .system(size: 17, weight: .semibold)
        default: return .system(size: 15, weight: .semibold)
        }
    }
}

private struct ListBlockView: View {
    let block: DocBlock
    let depth: Int
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array((block.items ?? []).enumerated()), id: \.offset) { index, item in
                row(item: item, index: index, ordered: block.ordered ?? false, depth: depth)
            }
        }
    }

    private func row(item: DocListItem, index: Int, ordered: Bool, depth: Int) -> AnyView {
        AnyView(
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                marker(task: item.task, ordered: ordered, index: index)
                VStack(alignment: .leading, spacing: 6) {
                    InlineText(
                        inlines: item.inlines,
                        font: .system(size: 15, weight: .regular),
                        color: theme.ink
                    )
                    if !item.children.isEmpty {
                        children(items: item.children, ordered: ordered, depth: depth + 1)
                    }
                }
            }
            .padding(.leading, depth == 0 ? 0 : 4)
        )
    }

    private func children(items: [DocListItem], ordered: Bool, depth: Int) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    row(item: item, index: index, ordered: ordered, depth: depth)
                }
            }
        )
    }

    @ViewBuilder
    private func marker(task: TaskState, ordered: Bool, index: Int) -> some View {
        if task != .notTask {
            Image(systemName: task == .checked ? "checkmark.square.fill" : "square")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(task == .checked ? theme.accent : theme.tertiary)
                .frame(width: 16)
        } else if ordered {
            Text("\(index + 1).")
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.secondary)
                .frame(width: 20, alignment: .trailing)
        } else {
            Text("\u{2022}")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(theme.secondary)
                .frame(width: 16)
        }
    }
}

/// 出版级无框排印表格（对齐原型 02）：使用 SwiftUI Grid、CJK 双倍字符宽度考量、支持行内样式、无 lineLimit 静默截断
private struct TableBlockView: View {
    let block: DocBlock
    @Environment(\.mdTheme) private var theme

    var body: some View {
        let header = block.header ?? []
        let rows = block.rows ?? []
        let cols = max(header.count, rows.map(\.count).max() ?? 0)
        if cols == 0 {
            EmptyView()
        } else {
            let widths = columnWidths(header: header, rows: rows, cols: cols)
            ScrollView(.horizontal, showsIndicators: true) {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
                    if !header.isEmpty {
                        GridRow {
                            ForEach(0..<cols, id: \.self) { column in
                                let text = column < header.count ? header[column] : ""
                                Text(text.uppercased())
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .tracking(0.6)
                                    .foregroundStyle(theme.tertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minWidth: widths[column], alignment: alignment(for: column))
                                    .padding(.vertical, 8)
                            }
                        }
                        Rectangle()
                            .fill(theme.hairline)
                            .frame(height: 1)
                            .gridCellUnsizedAxes(.horizontal)
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                        GridRow {
                            ForEach(0..<cols, id: \.self) { column in
                                let text = column < row.count ? row[column] : ""
                                cellText(text, isNumeric: looksNumeric(text))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minWidth: widths[column], maxWidth: 260, alignment: alignment(for: column))
                                    .padding(.vertical, 9)
                            }
                        }
                        if rowIndex < rows.count - 1 {
                            Rectangle()
                                .fill(theme.hairline.opacity(0.6))
                                .frame(height: 1)
                                .gridCellUnsizedAxes(.horizontal)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("table.scroll")
        }
    }

    @ViewBuilder
    private func cellText(_ raw: String, isNumeric: Bool) -> some View {
        let parsed = (try? AttributedString(markdown: raw)) ?? AttributedString(raw)
        Text(parsed)
            .font(
                isNumeric
                    ? .system(size: 14, weight: .medium, design: .monospaced)
                    : .system(size: 14, weight: .regular)
            )
            .monospacedDigit()
            .foregroundStyle(raw.hasPrefix("+") ? theme.success : theme.ink)
    }

    private func looksNumeric(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        let allowed = CharacterSet(charactersIn: "0123456789.,+-%$€£¥KMBkmb ")
        return trimmed.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private func displayUnits(_ text: String) -> CGFloat {
        var units: CGFloat = 0
        for scalar in text.unicodeScalars {
            // CJK 全角字符按 ~1.8 宽估算，避免中文列截断
            units += scalar.value >= 0x2E80 ? 1.85 : 1.0
        }
        return min(units, 28)
    }

    private func columnWidths(header: [String], rows: [[String]], cols: Int) -> [CGFloat] {
        (0..<cols).map { column in
            var maxUnits: CGFloat = 6
            if header.count > column {
                maxUnits = max(maxUnits, displayUnits(header[column]))
            }
            for row in rows where row.count > column {
                maxUnits = max(maxUnits, displayUnits(row[column]))
            }
            return max(62, maxUnits * 8.2 + 14)
        }
    }

    private func alignment(for column: Int) -> Alignment {
        let aligns = block.aligns ?? []
        let align: TableAlign = column < aligns.count ? aligns[column] : .left
        switch align {
        case .right: return .trailing
        case .center: return .center
        case .left, .none: return .leading
        }
    }
}

private struct CodeBlockView: View {
    let block: DocBlock
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let lang = block.lang?.trimmingCharacters(in: .whitespacesAndNewlines), !lang.isEmpty {
                Text(lang)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.tertiary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(block.code ?? "")
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundStyle(theme.codeText)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.codeBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
    }
}

private struct QuoteBlockView: View {
    let block: DocBlock
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(theme.accent.opacity(0.7))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array((block.children ?? []).enumerated()), id: \.offset) { _, child in
                    quoteChild(child)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func quoteChild(_ child: DocBlock) -> AnyView {
        switch child.kind {
        case .heading:
            return AnyView(InlineText(inlines: child.inlines ?? [], font: .system(size: 15, weight: .semibold), color: theme.ink))
        case .paragraph:
            return AnyView(InlineText(inlines: child.inlines ?? [], font: .system(size: 15, weight: .regular), color: theme.secondary))
        case .list:
            return AnyView(ForEach(Array((child.items ?? []).enumerated()), id: \.offset) { _, item in
                InlineText(inlines: item.inlines, font: .system(size: 15, weight: .regular), color: theme.secondary)
            })
        case .code:
            return AnyView(Text(child.code ?? "")
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .foregroundStyle(theme.codeText))
        case .image:
            return AnyView(Text((child.alt ?? "").isEmpty ? L10n.t("Image without alt text") : (child.alt ?? ""))
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(theme.secondary))
        case .table:
            return AnyView(Text(blockText(child))
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(theme.secondary))
        case .quote:
            return AnyView(ForEach(Array((child.children ?? []).enumerated()), id: \.offset) { _, nested in
                quoteChild(nested)
            })
        case .rule:
            return AnyView(Rectangle().fill(theme.hairline).frame(height: 1))
        }
    }
}

private struct ImageBlockView: View {
    let block: DocBlock
    @Environment(\.mdTheme) private var theme

    var body: some View {
        let alt = (block.alt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let src = block.src ?? ""
        if alt.isEmpty {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.amber)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("Image without alt text"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    if !src.isEmpty {
                        Text(src)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                            .lineLimit(2)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.amberSoft)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.amber.opacity(0.45), lineWidth: 1)
            )
        } else {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "photo")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(alt)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.ink)
                    if !src.isEmpty {
                        Text(src)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                            .lineLimit(2)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.sunken)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
        }
    }
}
