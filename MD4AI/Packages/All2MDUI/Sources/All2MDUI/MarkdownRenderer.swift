import SwiftUI
import All2MDCore

public struct MarkdownBlocksView: View {
    let blocks: [DocBlock]
    var highlightBlock: Int?
    @Environment(\.mdTheme) private var theme

    public init(blocks: [DocBlock], highlightBlock: Int? = nil) {
        self.blocks = blocks
        self.highlightBlock = highlightBlock
    }

    public var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                BlockView(block: block, index: index, highlight: highlightBlock == index)
                    .id(index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct MarkdownSourceView: View {
    let markdown: String
    @Environment(\.mdTheme) private var theme

    public init(markdown: String) {
        self.markdown = markdown
    }

    public var body: some View {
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
            var piece = AttributedString(inline.text)
            switch inline.kind {
            case .bold:
                piece.font = font.bold()
            case .italic:
                piece.font = font.italic()
            case .code:
                piece.font = .system(size: 14, weight: .regular, design: .monospaced)
                piece.foregroundColor = theme.accent
            case .link:
                piece.foregroundColor = theme.accent
                if let href = inline.href, let url = URL(string: href) {
                    piece.link = url
                }
            case .text:
                break
            }
            out.append(piece)
        }
        return out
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
                VStack(alignment: .leading, spacing: 0) {
                    if !header.isEmpty {
                        rowView(cells: header, widths: widths, aligns: block.aligns, isHeader: true, effectiveColumns: cols)
                        Rectangle()
                            .fill(theme.hairline)
                            .frame(height: 1)
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        rowView(cells: row, widths: widths, aligns: block.aligns, isHeader: false, effectiveColumns: cols)
                        if index < rows.count - 1 {
                            Rectangle()
                                .fill(theme.hairline.opacity(0.65))
                                .frame(height: 1)
                        }
                    }
                }
                .padding(.vertical, 10)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.sunken.opacity(theme.isDark ? 0.55 : 0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
            .accessibilityIdentifier("table.scroll")
        }
    }

    private func columnWidths(header: [String], rows: [[String]], cols: Int) -> [CGFloat] {
        (0..<cols).map { column in
            var maxChars = 6
            if header.count > column {
                maxChars = max(maxChars, min(header[column].count, 30))
            }
            for row in rows where row.count > column {
                maxChars = max(maxChars, min(row[column].count, 30))
            }
            return max(78, CGFloat(maxChars) * 8.2 + 26)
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

    private func rowView(
        cells: [String],
        widths: [CGFloat],
        aligns: [TableAlign]?,
        isHeader: Bool,
        effectiveColumns: Int
    ) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(0..<effectiveColumns, id: \.self) { column in
                let text = column < cells.count ? cells[column] : ""
                Text(text)
                    .font(
                        isHeader
                            ? .system(size: 12, weight: .semibold, design: .monospaced)
                            : .system(size: 14, weight: .regular)
                    )
                    .foregroundStyle(isHeader ? theme.tertiary : theme.ink)
                    .lineLimit(isHeader ? 1 : 3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: widths[column], alignment: alignment(for: column))
                    .padding(.horizontal, 12)
                    .padding(.vertical, isHeader ? 6 : 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
