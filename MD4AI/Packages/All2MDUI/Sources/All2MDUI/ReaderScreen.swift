import SwiftUI
import All2MDCore

enum ReaderViewMode: String, Hashable {
    case rendered
    case split
    case markdown
}

struct ReaderScreen: View {
    @Bindable var model: MDAppModel
    @Environment(\.mdTheme) private var theme
    @State private var viewMode: ReaderViewMode = .rendered
    @State private var showOutline = false
    @State private var showExporter = false

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if let record = model.activeRecord {
                ReaderContent(
                    model: model,
                    record: record,
                    isPad: false,
                    viewMode: $viewMode,
                    showOutline: $showOutline,
                    showExporter: $showExporter
                )
                .mdInlineTitle(record.sourceName)
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        ShareLink(item: record.markdown) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(L10n.t("Share Markdown"))
                        .accessibilityIdentifier("reader.share")
                        Button {
                            showExporter = true
                        } label: {
                            Text(L10n.t("Save .md"))
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .accessibilityIdentifier("reader.save")
                    }
                }
                .fileExporter(
                    isPresented: $showExporter,
                    document: MarkdownFileDocument(text: record.markdown),
                    contentType: MarkdownFileDocument.readableContentTypes.first ?? .plainText,
                    defaultFilename: Self.exportFilename(for: record)
                ) { result in
                    switch result {
                    case .success:
                        model.showToast(L10n.t("Saved .md"))
                    case .failure(let error):
                        if (error as NSError).code == NSUserCancelledError { return }
                        model.showToast(L10n.t("Couldn’t save the file."))
                    }
                }
                .sheet(isPresented: $showOutline) {
                    OutlineSheet(
                        entries: buildOutline(record.blocks),
                        onClose: { showOutline = false },
                        onSelect: { index in
                            viewMode = .rendered
                            model.highlightedBlock = index
                        }
                    )
                    .applyTheme(theme)
                }
            } else {
                MDEmptyState(
                    systemImage: "doc.text",
                    title: L10n.t("No document selected"),
                    message: L10n.t("Convert a file or open the sample report.")
                )
                .mdInlineTitle(L10n.t("Reader"))
            }
        }
    }

    static func exportFilename(for record: ReaderRecord) -> String {
        let base = (record.sourceName as NSString).deletingPathExtension
        let safe = base.isEmpty ? "document" : base
        return "\(safe).md"
    }
}

struct ReaderContent: View {
    @Bindable var model: MDAppModel
    let record: ReaderRecord
    let isPad: Bool
    @Binding var viewMode: ReaderViewMode
    @Binding var showOutline: Bool
    @Binding var showExporter: Bool
    @Environment(\.mdTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var outlineEntries: [OutlineEntry] {
        buildOutline(record.blocks)
    }

    private var modeOptions: [MDSegmentedOption<ReaderViewMode>] {
        if isPad {
            return [
                MDSegmentedOption(value: .rendered, title: L10n.t("Rendered")),
                MDSegmentedOption(value: .split, title: L10n.t("Split")),
                MDSegmentedOption(value: .markdown, title: L10n.t("Markdown")),
            ]
        }
        return [
            MDSegmentedOption(value: .rendered, title: L10n.t("Rendered")),
            MDSegmentedOption(value: .markdown, title: L10n.t("Markdown")),
        ]
    }

    private var effectiveMode: ReaderViewMode {
        if !isPad && viewMode == .split { return .rendered }
        return viewMode
    }

    var body: some View {
        Group {
            if isPad && effectiveMode == .split {
                splitLayout
            } else {
                scrollLayout
            }
        }
        .background(theme.background)
    }

    private var scrollLayout: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if record.truncatedForFreeTier {
                        truncatedBanner
                    }
                    if isPad {
                        padHeader
                    } else {
                        statsRow
                    }
                    MDSegmentedControl(
                        selection: $viewMode,
                        options: modeOptions,
                        identifier: "reader.mode"
                    )
                    if effectiveMode == .markdown {
                        MarkdownSourceView(markdown: record.markdown)
                    } else {
                        RenderedCardView(record: record, highlightBlock: model.highlightedBlock)
                    }
                }
                .padding(.horizontal, isPad ? 24 : 20)
                .padding(.top, isPad ? 18 : 8)
                .padding(.bottom, isPad ? 24 : 96)
            }
            .onChange(of: model.highlightedBlock) { _, newValue in
                scroll(proxy, to: newValue)
            }
            .safeAreaInset(edge: .bottom) {
                if !isPad {
                    bottomBar
                }
            }
        }
    }

    private var splitLayout: some View {
        VStack(alignment: .leading, spacing: 14) {
            if record.truncatedForFreeTier {
                truncatedBanner
            }
            padHeader
            MDSegmentedControl(
                selection: $viewMode,
                options: modeOptions,
                identifier: "reader.mode"
            )
            HStack(alignment: .top, spacing: 14) {
                ScrollViewReader { proxy in
                    ScrollView {
                        RenderedCardView(record: record, highlightBlock: model.highlightedBlock)
                            .padding(.bottom, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .onChange(of: model.highlightedBlock) { _, newValue in
                        scroll(proxy, to: newValue)
                    }
                }
                ScrollView {
                    MarkdownSourceView(markdown: record.markdown)
                        .padding(.bottom, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 24)
        .padding(.top, 18)
    }

    private func scroll(_ proxy: ScrollViewProxy, to index: Int?) {
        guard let index else { return }
        if reduceMotion {
            proxy.scrollTo(index, anchor: .center)
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(index, anchor: .center)
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 8) {
            Text(record.statsLine)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if !outlineEntries.isEmpty {
                Button {
                    showOutline = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L10n.t("Outline"))
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 6)
                    .frame(minHeight: 44)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("reader.outline")
            }
        }
    }

    private var padHeader: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(record.sourceName)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text("\(MDFormat.label(for: record.formatTag)) · \(record.statsLine)")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if !outlineEntries.isEmpty {
                MDIconButton(
                    systemImage: "list.bullet",
                    label: L10n.t("Outline"),
                    identifier: "reader.outline"
                ) {
                    showOutline = true
                }
            }
            ShareLink(item: record.markdown) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.sunken)
                    )
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel(L10n.t("Share Markdown"))
            .accessibilityIdentifier("reader.share")
            MDIconButton(
                systemImage: "square.and.arrow.down",
                label: L10n.t("Save .md"),
                identifier: "reader.save"
            ) {
                showExporter = true
            }
        }
    }

    private var truncatedBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.accent)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("%lld of %lld pages converted on the free plan.", record.ocrPagesProcessed, record.ocrPagesTotal))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L10n.t("Unlock Pro to OCR every page in one pass."))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    model.showPaywall(.ocrPageLimit(
                        processed: record.ocrPagesProcessed,
                        total: record.ocrPagesTotal,
                        fileName: record.sourceName
                    ))
                } label: {
                    Text(L10n.t("Unlock all pages"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("reader.unlockPages")
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.sunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
        .accessibilityIdentifier("reader.truncated")
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("EST. TOKENS"))
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(theme.tertiary)
                    Text(MDTokenFormat.compact(record.approxTokens))
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                Button {
                    model.openAudit()
                } label: {
                    HStack(spacing: 5) {
                        if record.hasIssues {
                            Text(L10n.t("%lld to fix", record.issueCount))
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                            Text("\(record.report.passedCount)/\(record.report.totalCount)")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                    }
                    .foregroundStyle(record.hasIssues ? theme.amber : theme.success)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .background(
                        Capsule(style: .continuous)
                            .fill(record.hasIssues ? theme.amberSoft : theme.successSoft)
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(record.hasIssues ? L10n.t("Open audit report, %lld to fix", record.issueCount) : L10n.t("Open audit report, all checks passed"))
                .accessibilityIdentifier("reader.audit")

                Button {
                    primaryAction()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: record.hasIssues && model.store.isUnlocked ? "wand.and.stars" : "doc.on.doc")
                            .font(.system(size: 13, weight: .semibold))
                        Text(record.hasIssues && model.store.isUnlocked ? L10n.t("Fix & Copy") : L10n.t("Copy MD"))
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(theme.accentText)
                    .frame(minWidth: 96, minHeight: 48)
                    .padding(.horizontal, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(theme.accent)
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("reader.copy")
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(theme.elevated)
        }
    }

    private func primaryAction() {
        if record.hasIssues && model.store.isUnlocked {
            _ = model.applyAutoFix(copyAfter: true)
        } else {
            model.copyMarkdown(for: record)
        }
    }
}

private struct RenderedCardView: View {
    let record: ReaderRecord
    let highlightBlock: Int?
    @Environment(\.mdTheme) private var theme

    var body: some View {
        MDCard(padding: 16) {
            if record.blocks.isEmpty {
                Text(record.markdown)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(theme.secondary)
            } else {
                MarkdownBlocksView(blocks: record.blocks, highlightBlock: highlightBlock)
            }
        }
    }
}

struct OutlineSheet: View {
    let entries: [OutlineEntry]
    let onClose: () -> Void
    let onSelect: (Int) -> Void
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.t("Outline"))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.ink)
                Spacer()
                MDIconButton(
                    systemImage: "xmark",
                    label: L10n.t("Close"),
                    identifier: "outline.close",
                    action: onClose
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
            if entries.isEmpty {
                MDEmptyState(
                    systemImage: "list.bullet",
                    title: L10n.t("No headings"),
                    message: L10n.t("This document has no headings to jump to.")
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(entries, id: \.index) { entry in
                            Button {
                                onSelect(entry.index)
                            } label: {
                                HStack(spacing: 8) {
                                    Text("H\(entry.level)")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(theme.tertiary)
                                        .frame(width: 24, alignment: .leading)
                                    Text(entry.text)
                                        .font(.system(size: 15, weight: entry.level <= 2 ? .semibold : .regular))
                                        .foregroundStyle(theme.ink)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                                .padding(.leading, CGFloat(max(0, entry.level - 1)) * 14)
                                .frame(minHeight: 48)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .applyTheme(theme)
        .accessibilityIdentifier("outline.sheet")
    }
}
