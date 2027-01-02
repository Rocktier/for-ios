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
                let effectiveMD = model.effectiveMarkdown(for: record)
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
                        ShareLink(item: effectiveMD) {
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
                    document: MarkdownFileDocument(text: effectiveMD),
                    contentType: MarkdownFileDocument.readableContentTypes.first ?? .plainText,
                    defaultFilename: Self.exportFilename(for: record)
                ) { result in
                    switch result {
                    case .success:
                        MDHaptics.success()
                        model.showToast(L10n.t("Saved .md"))
                    case .failure(let error):
                        if (error as NSError).code == NSUserCancelledError { return }
                        model.showToast(L10n.t("Couldn’t save the file."))
                    }
                }
                .sheet(isPresented: $showOutline) {
                    OutlineSlicerSheet(
                        model: model,
                        record: record,
                        onClose: { showOutline = false },
                        onJump: { index in
                            viewMode = .rendered
                            model.jump(toBlock: index)
                            showOutline = false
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

    private var sections: [DocumentSectionSlice] {
        model.sections(for: record)
    }

    private var effectiveBlocks: [DocBlock] {
        model.effectiveBlocks(for: record)
    }

    private var effectiveMarkdown: String {
        model.effectiveMarkdown(for: record)
    }

    private var effectiveTokens: Int {
        model.effectiveTokens(for: record)
    }

    private var highlightedSourceLine: Int? {
        guard let blockIndex = model.jumpTarget?.blockIndex else { return nil }
        return model.sourceStartLine(for: blockIndex, in: record)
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
        .onChange(of: model.jumpTarget) { _, target in
            // 审计跳转在 iPhone Markdown 态时自动切回 Rendered，确保高亮可见
            if target != nil && !isPad && viewMode == .markdown {
                viewMode = .rendered
            }
        }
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
                    actionStrip
                    MDSegmentedControl(
                        selection: $viewMode,
                        options: modeOptions,
                        identifier: "reader.mode"
                    )
                    if effectiveMode == .markdown {
                        MarkdownSourceView(markdown: effectiveMarkdown, highlightLine: highlightedSourceLine)
                    } else {
                        RenderedCardView(
                            blocks: effectiveBlocks,
                            fallbackMarkdown: effectiveMarkdown,
                            highlightBlock: model.jumpTarget?.blockIndex,
                            onSelectBlock: { model.jump(toBlock: $0) }
                        )
                    }
                }
                .padding(.horizontal, isPad ? 24 : 20)
                .padding(.top, isPad ? 18 : 8)
                .padding(.bottom, isPad ? 24 : 96)
            }
            .onChange(of: model.jumpTarget) { _, target in
                scroll(proxy, to: target?.blockIndex)
            }
            .safeAreaInset(edge: .bottom) {
                if !isPad {
                    bottomBar
                }
            }
        }
    }

    /// iPad Split 模式：对齐原型 06 栏头（RENDERED / MARKDOWN | UTF-8）与底栏（Read-only | LF / UTF-8）+ 双向联动高亮
    private var splitLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            if record.truncatedForFreeTier {
                truncatedBanner
            }
            padHeader
            actionStrip
            MDSegmentedControl(
                selection: $viewMode,
                options: modeOptions,
                identifier: "reader.mode"
            )
            HStack(alignment: .top, spacing: 14) {
                // 左：Rendered
                VStack(spacing: 0) {
                    HStack {
                        MDKicker(text: L10n.t("RENDERED"))
                        Spacer()
                        Text(MDTokenFormat.compact(effectiveTokens))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                    }
                    .padding(.bottom, 8)
                    ScrollViewReader { proxy in
                        ScrollView {
                            RenderedCardView(
                                blocks: effectiveBlocks,
                                fallbackMarkdown: effectiveMarkdown,
                                highlightBlock: model.jumpTarget?.blockIndex,
                                onSelectBlock: { model.jump(toBlock: $0) }
                            )
                            .padding(.bottom, 24)
                        }
                        .onChange(of: model.jumpTarget) { _, target in
                            scroll(proxy, to: target?.blockIndex)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                // 右：Markdown Source
                VStack(spacing: 0) {
                    HStack {
                        MDKicker(text: L10n.t("MARKDOWN"))
                        Spacer()
                        Text("UTF-8")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                    }
                    .padding(.bottom, 8)
                    ScrollView {
                        MarkdownSourceView(
                            markdown: effectiveMarkdown,
                            highlightLine: highlightedSourceLine ?? (effectiveBlocks.isEmpty ? nil : 1)
                        )
                        .padding(.bottom, 16)
                    }
                    HStack {
                        Text(L10n.t("Read-only"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.tertiary)
                        Spacer()
                        Text("LF / UTF-8")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 12)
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

    /// 离线隐私脱敏（A8）+ 切片瘦身控制条
    private var actionStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if isPad {
                // 隐私脱敏拨片
                Button {
                    model.toggleRedaction()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: model.isRedactionEnabled ? "eye.slash.fill" : "eye.slash")
                            .font(.system(size: 12, weight: .semibold))
                        Text(model.isRedactionEnabled ? L10n.t("Redacted") : L10n.t("Redact"))
                            .font(.system(size: 12, weight: .semibold))
                        if !model.redactionMatches.isEmpty {
                            Text("\(model.activeRedactionCount)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule().fill(model.isRedactionEnabled ? theme.accentText.opacity(0.22) : theme.amberSoft)
                                )
                                .foregroundStyle(model.isRedactionEnabled ? theme.accentText : theme.amber)
                        }
                    }
                    .foregroundStyle(model.isRedactionEnabled ? theme.accentText : theme.ink)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(
                        Capsule(style: .continuous)
                            .fill(model.isRedactionEnabled ? theme.accent : theme.elevated)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(model.isRedactionEnabled ? Color.clear : theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("reader.redact")

                if model.store.isUnlocked {
                    Button {
                        model.openRedactionInspector()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 12, weight: .semibold))
                            Text(L10n.t("Shield"))
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(theme.secondary)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 36)
                        .background(Capsule(style: .continuous).fill(theme.sunken))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("reader.shield")

                    if model.isRedactionEnabled || model.redactionSession != nil {
                        Button {
                            model.openUnmaskSheet()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.uturn.backward")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(L10n.t("Unmask"))
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(Capsule(style: .continuous).fill(theme.sunken))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("reader.unmask")
                    }
                }

                }

                // 切片瘦身活跃标记
                if model.store.isUnlocked && model.isSlicerActive {
                    Button {
                        showOutline = true
                    } label: {
                        let saved = max(0, record.approxTokens - effectiveTokens)
                        let pct = record.approxTokens > 0 ? Int((Double(saved) / Double(record.approxTokens) * 100).rounded()) : 0
                        HStack(spacing: 5) {
                            Image(systemName: "scissors")
                                .font(.system(size: 11, weight: .bold))
                            Text("-\(pct)% tok")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        .foregroundStyle(theme.success)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 36)
                        .background(Capsule(style: .continuous).fill(theme.successSoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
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
            if !sections.isEmpty {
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

    /// iPad 顶栏：补显式免费 `Copy MD` 按钮（44pt），解决免费用户在 iPad 找不到直接复制按钮的 P0 硬伤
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
            Button {
                model.copyMarkdown(for: record)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13, weight: .semibold))
                    Text(L10n.t("Copy MD"))
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(theme.accentText)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.accent))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("reader.copy")

            if !sections.isEmpty {
                MDIconButton(
                    systemImage: "list.bullet",
                    label: L10n.t("Outline"),
                    identifier: "reader.outline"
                ) {
                    showOutline = true
                }
            }
            ShareLink(item: effectiveMarkdown) {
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

    private var privacyToolbar: some View {
        HStack(spacing: 8) {
            Button {
                model.toggleRedaction()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: model.isRedactionEnabled ? "eye.slash.fill" : "eye.slash")
                        .font(.system(size: 13, weight: .semibold))
                    Text(model.isRedactionEnabled ? L10n.t("Redacted") : L10n.t("Redact"))
                        .font(.system(size: 13, weight: .semibold))
                    if !model.store.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
                    }
                    if !model.redactionMatches.isEmpty {
                        Text("\(model.activeRedactionCount)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                Capsule().fill(model.isRedactionEnabled ? theme.accentText.opacity(0.22) : theme.amberSoft)
                            )
                            .foregroundStyle(model.isRedactionEnabled ? theme.accentText : theme.amber)
                    }
                }
                .foregroundStyle(model.isRedactionEnabled ? theme.accentText : theme.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(
                    Capsule(style: .continuous)
                        .fill(model.isRedactionEnabled ? theme.accent : theme.elevated)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(model.isRedactionEnabled ? Color.clear : theme.hairline, lineWidth: 1)
                )
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("reader.redact")

            Button {
                model.openUnmaskSheet()
            } label: {
                HStack(spacing: 6) {
                    if !model.store.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
                    }
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 12, weight: .semibold))
                    Text(L10n.t("Unmask"))
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(model.store.isUnlocked ? theme.accent : theme.secondary)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Capsule(style: .continuous).fill(theme.sunken))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("reader.unmask")

            Button {
                model.openRedactionInspector()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.secondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(theme.sunken))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel(L10n.t("Shield"))
            .accessibilityIdentifier("reader.shield")

            Spacer(minLength: 0)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
            privacyToolbar
                .padding(.horizontal, 16)
                .padding(.top, 8)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("EST. TOKENS"))
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(theme.tertiary)
                    Text(MDTokenFormat.compact(effectiveTokens))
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
            .padding(.top, 6)
            .padding(.bottom, 8)
        }
        .background(theme.elevated)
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
    let blocks: [DocBlock]
    let fallbackMarkdown: String
    let highlightBlock: Int?
    var onSelectBlock: ((Int) -> Void)?
    @Environment(\.mdTheme) private var theme

    var body: some View {
        MDCard(padding: 16) {
            if blocks.isEmpty {
                Text(fallbackMarkdown)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(theme.secondary)
            } else {
                MarkdownBlocksView(blocks: blocks, highlightBlock: highlightBlock, onSelectBlock: onSelectBlock)
            }
        }
    }
}

/// 升级版 Outline & Section Slicer（每章 ~tok 账单、勾选剔除无关章节、3 枚 Token 瘦身开关）
struct OutlineSlicerSheet: View {
    @Bindable var model: MDAppModel
    let record: ReaderRecord
    let onClose: () -> Void
    let onJump: (Int) -> Void
    @Environment(\.mdTheme) private var theme

    private var slices: [DocumentSectionSlice] {
        model.sections(for: record)
    }

    private var maxSectionTokens: Int {
        max(1, slices.map(\.estimatedTokens).max() ?? 1)
    }

    private var originalTokens: Int {
        max(1, record.approxTokens)
    }

    private var currentTokens: Int {
        model.effectiveTokens(for: record)
    }

    private var savingsPercent: Int {
        let diff = max(0, originalTokens - currentTokens)
        return Int((Double(diff) / Double(originalTokens) * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("Outline & Slicer"))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.ink)
                    if model.isSlicerActive && model.store.isUnlocked {
                        Text("\(MDTokenFormat.compact(originalTokens)) → \(MDTokenFormat.compact(currentTokens)) (-\(savingsPercent)%)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.success)
                    } else {
                        Text(L10n.t("Tap a heading to jump, or slice sections to trim tokens."))
                            .font(.system(size: 12))
                            .foregroundStyle(theme.secondary)
                    }
                }
                Spacer()
                if model.isSlicerActive {
                    Button(L10n.t("Reset")) {
                        model.resetSlicer()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                }
                MDIconButton(
                    systemImage: "xmark",
                    label: L10n.t("Close"),
                    identifier: "outline.close",
                    action: onClose
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            // 3 枚 Token 瘦身拨片
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    distillPill(
                        title: L10n.t("Tables Only"),
                        isOn: model.distillation.tablesOnly,
                        id: "slicer.tablesOnly"
                    ) {
                        var next = model.distillation
                        next.tablesOnly.toggle()
                        model.setDistillation(next)
                    }
                    distillPill(
                        title: L10n.t("Strip Links"),
                        isOn: model.distillation.stripLinksAndFootnotes,
                        id: "slicer.stripLinks"
                    ) {
                        var next = model.distillation
                        next.stripLinksAndFootnotes.toggle()
                        model.setDistillation(next)
                    }
                    distillPill(
                        title: L10n.t("Compact"),
                        isOn: model.distillation.compactWhitespace,
                        id: "slicer.compact"
                    ) {
                        var next = model.distillation
                        next.compactWhitespace.toggle()
                        model.setDistillation(next)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            if slices.isEmpty {
                MDEmptyState(
                    systemImage: "list.bullet",
                    title: L10n.t("No headings"),
                    message: L10n.t("This document has no headings to jump to.")
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(slices) { section in
                            let included = model.isSectionIncluded(section.id, in: record)
                            HStack(spacing: 10) {
                                Button {
                                    model.toggleSection(section.id, in: record)
                                } label: {
                                    Image(systemName: included ? "checkmark.square.fill" : "square")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(included ? theme.accent : theme.tertiary)
                                        .frame(width: 36, height: 44)
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .accessibilityLabel(included ? L10n.t("Exclude section") : L10n.t("Include section"))

                                Button {
                                    onJump(section.blockRange.lowerBound)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(section.level == 0 ? "PRE" : "H\(section.level)")
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundStyle(theme.tertiary)
                                                .frame(width: 28, alignment: .leading)
                                            Text(section.headingTitle)
                                                .font(.system(size: 14, weight: section.level <= 2 ? .semibold : .regular))
                                                .foregroundStyle(included ? theme.ink : theme.tertiary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            Spacer(minLength: 4)
                                            Text(MDTokenFormat.compact(section.estimatedTokens))
                                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                                .foregroundStyle(theme.secondary)
                                        }
                                        GeometryReader { geo in
                                            let ratio = CGFloat(section.estimatedTokens) / CGFloat(maxSectionTokens)
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(theme.sunken)
                                                Capsule()
                                                    .fill(included ? theme.accent.opacity(0.65) : theme.tertiary.opacity(0.25))
                                                    .frame(width: max(4, geo.size.width * ratio))
                                            }
                                        }
                                        .frame(height: 4)
                                        .padding(.leading, 34)
                                    }
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                            }
                            .padding(.leading, CGFloat(max(0, section.level - 1)) * 10)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .applyTheme(theme)
    }

    private func distillPill(title: String, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                if !model.store.isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                }
            }
            .foregroundStyle(isOn ? theme.accentText : theme.secondary)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Capsule(style: .continuous).fill(isOn ? theme.accent : theme.sunken))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(id)
    }
}
