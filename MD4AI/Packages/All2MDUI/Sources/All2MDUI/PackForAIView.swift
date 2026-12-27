import SwiftUI
import All2MDCore
import All2MDData

struct PackForAIView: View {
    @Bindable var model: MDAppModel
    @Environment(\.mdTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var showExporter = false

    private var windowLabel: String {
        MDAppModel.packWindows.first(where: { $0.value == model.packWindow })?.label ?? "\(model.packWindow)"
    }

    private var allSelected: Bool {
        !model.history.isEmpty && model.history.allSatisfy { model.packSelectedIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if model.store.isUnlocked {
                unlockedContent
            } else {
                lockedContent
            }
        }
        .mdInlineTitle(L10n.t("Pack for AI"))
        .fileExporter(
            isPresented: $showExporter,
            document: MarkdownFileDocument(text: model.packResult.markdown),
            contentType: MarkdownFileDocument.readableContentTypes.first ?? .plainText,
            defaultFilename: "context.md"
        ) { result in
            switch result {
            case .success:
                MDHaptics.success()
                model.showToast(L10n.t("Exported context.md"))
            case .failure(let error):
                if (error as NSError).code == NSUserCancelledError { return }
                model.showToast(L10n.t("Couldn’t export context.md."))
            }
        }
    }

    private var lockedContent: some View {
        VStack(spacing: 16) {
            MDEmptyState(
                systemImage: "lock.fill",
                title: L10n.t("Pack for AI is a Pro feature"),
                message: L10n.t("Merge selected documents into one context.md with a token budget.")
            )
            MDPrimaryButton(
                title: L10n.t("Unlock Pro — %@", model.store.displayPrice),
                showsProBadge: true,
                identifier: "pack.unlock"
            ) {
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 380_000_000)
                    model.showPaywall(.batchPack)
                }
            }
            .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var unlockedContent: some View {
        let result = model.packResult
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                budgetCard(result: result)
                prepControlsCard
                filesSection
                wrapperSection(result: result)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 120)
        }
        .safeAreaInset(edge: .bottom) {
            bottomActions(result: result)
        }
    }

    /// 跨文档统一脱敏与 Token 瘦身开关
    private var prepControlsCard: some View {
        MDCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $model.packRedactEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("Redact across all files"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Text(L10n.t("Shared placeholders keep companies & names consistent across docs."))
                            .font(.system(size: 12))
                            .foregroundStyle(theme.secondary)
                    }
                }
                .tint(theme.accent)
                .accessibilityIdentifier("pack.redact")

                Rectangle().fill(theme.hairline).frame(height: 1)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        packDistillChip(title: L10n.t("Tables Only"), isOn: $model.packDistillation.tablesOnly)
                        packDistillChip(title: L10n.t("Strip Links"), isOn: $model.packDistillation.stripLinksAndFootnotes)
                        packDistillChip(title: L10n.t("Compact"), isOn: $model.packDistillation.compactWhitespace)
                    }
                }
            }
        }
    }

    private func packDistillChip(title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
            MDHaptics.selection()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isOn.wrappedValue ? theme.accentText : theme.secondary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(Capsule(style: .continuous).fill(isOn.wrappedValue ? theme.accent : theme.sunken))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func budgetCard(result: PackResult) -> some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    MDKicker(text: L10n.t("CONTEXT BUDGET"))
                    Spacer()
                    Text(L10n.t("%lld files", model.selectedPackCount))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule(style: .continuous).fill(theme.sunken))
                }

                Text(MDTokenFormat.compact(result.totalTokens.tokens))
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("pack.totalTokens")

                budgetBar(result: result)

                let percent = Int((Double(result.totalTokens.tokens) / Double(max(model.packWindow, 1)) * 100).rounded())
                Text(L10n.t("Approx. estimate. %lld%% of a %@ reference window.", percent, windowLabel))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pack.budgetCaption")

                if result.overBudget {
                    Text(L10n.t("Over budget. Trim a file or raise the reference window."))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.amber)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("Reference window"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.secondary)
                    MDSegmentedControl(
                        selection: Binding(
                            get: { model.packWindow },
                            set: { model.packWindow = $0 }
                        ),
                        options: MDAppModel.packWindows.map { MDSegmentedOption(value: $0.value, title: $0.label) },
                        identifier: "pack.window"
                    )
                }
            }
        }
    }

    private func budgetBar(result: PackResult) -> some View {
        let window = max(model.packWindow, 1)
        let total = max(result.totalTokens.tokens, 1)
        let count = result.items.count
        let spacing: CGFloat = 2
        return GeometryReader { geo in
            let fillFraction = min(1.0, Double(result.totalTokens.tokens) / Double(window))
            let available = max(0, geo.size.width * CGFloat(fillFraction))
            let usable = max(0, available - spacing * CGFloat(max(0, count - 1)))
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(theme.sunken)
                    .frame(height: 10)
                if result.totalTokens.tokens > 0 && count > 0 {
                    HStack(spacing: spacing) {
                        ForEach(Array(result.items.enumerated()), id: \.offset) { index, item in
                            Capsule(style: .continuous)
                                .fill(theme.accent.opacity(Self.segmentOpacity(index)))
                                .frame(width: max(3, usable * CGFloat(item.tokens.tokens) / CGFloat(total)))
                        }
                    }
                    .frame(width: available, alignment: .leading)
                }
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private static func segmentOpacity(_ index: Int) -> Double {
        let opacities: [Double] = [1.0, 0.78, 0.62, 0.48, 0.38]
        return opacities[index % opacities.count]
    }

    private var filesSection: some View {
        let ordered = model.orderedHistory
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                MDKicker(text: L10n.t("FILES IN PACK"))
                Spacer()
                if !ordered.isEmpty {
                    Button {
                        toggleAll()
                    } label: {
                        Text(allSelected ? L10n.t("Clear all") : L10n.t("Select all"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 4)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("pack.toggleAll")
                }
            }

            if ordered.isEmpty {
                MDCard(padding: 16) {
                    MDEmptyState(
                        systemImage: "tray",
                        title: L10n.t("No files yet"),
                        message: L10n.t("Convert a document first, then return to pack it.")
                    )
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { index, entry in
                        PackFileRow(
                            entry: entry,
                            isSelected: model.packSelectedIDs.contains(entry.id),
                            canMoveUp: index > 0,
                            canMoveDown: index < ordered.count - 1,
                            onToggle: { model.togglePackSelection(entry.id) },
                            onMoveUp: { model.movePackItemBy(entry.id, offset: -1) },
                            onMoveDown: { model.movePackItemBy(entry.id, offset: 1) }
                        )
                        .draggable(entry.id)
                        .dropDestination(for: String.self) { items, _ in
                            guard let source = items.first else { return false }
                            model.movePackItem(source, before: entry.id)
                            return true
                        }
                        .accessibilityIdentifier("pack.file.\(index)")
                    }
                    endDropZone
                }
            }
        }
    }

    private var endDropZone: some View {
        Color.clear
            .frame(height: 18)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { items, _ in
                guard let source = items.first else { return false }
                model.movePackItemToEnd(source)
                return true
            }
            .accessibilityHidden(true)
    }

    private func toggleAll() {
        let ids = model.history.map(\.id)
        if allSelected {
            for id in ids { model.setPackSelected(id, isOn: false) }
        } else {
            for id in ids { model.setPackSelected(id, isOn: true) }
        }
    }

    private func wrapperSection(result: PackResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            MDKicker(text: L10n.t("WRAPPER FORMAT"))
            MDSegmentedControl(
                selection: $model.packFormat,
                options: [
                    MDSegmentedOption(value: PackWrapperFormat.xmlDocument, title: L10n.t("XML <doc>")),
                    MDSegmentedOption(value: PackWrapperFormat.markdownHeadings, title: L10n.t("MD Headings")),
                    MDSegmentedOption(value: PackWrapperFormat.plainDivider, title: L10n.t("Plain Divider")),
                ],
                identifier: "pack.wrapper"
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    MDKicker(text: L10n.t("PREVIEW"))
                    Spacer()
                    if !result.markdown.isEmpty {
                        Text("context.md")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.accent)
                    }
                }
                if result.markdown.isEmpty {
                    Text(L10n.t("Select files to build a context pack."))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(theme.secondary)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.sunken)
                        )
                } else {
                    Text(Self.previewSnippet(result.markdown))
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(theme.sourceText)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(theme.sunken)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.hairline, lineWidth: 1)
                        )
                        .accessibilityIdentifier("pack.preview")
                }
            }
        }
    }

    private static func previewSnippet(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        let head = lines.prefix(12).joined(separator: "\n")
        return lines.count > 12 ? head + "\n\u{2026}" : head
    }

    private func bottomActions(result: PackResult) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)
            VStack(spacing: 8) {
                Text(L10n.t("Copy or export. Nothing leaves this device."))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    MDSecondaryButton(
                        title: L10n.t("Export"),
                        systemImage: "square.and.arrow.up",
                        isEnabled: !result.markdown.isEmpty,
                        identifier: "pack.export"
                    ) {
                        showExporter = true
                    }
                    .frame(width: 124)
                    MDPrimaryButton(
                        title: L10n.t("Copy context.md"),
                        systemImage: "doc.on.doc",
                        isEnabled: !result.markdown.isEmpty,
                        identifier: "pack.copy"
                    ) {
                        model.copyPack()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 10)
            .background(theme.elevated)
        }
    }
}

private struct PackFileRow: View {
    let entry: ConversionHistoryEntry
    let isSelected: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onToggle: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onToggle) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isSelected ? theme.accent : theme.tertiary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel(isSelected ? L10n.t("Deselect file") : L10n.t("Select file"))
            .accessibilityValue(isSelected ? L10n.t("selected") : L10n.t("unselected"))
            .accessibilityIdentifier("pack.check.\(entry.id)")
            FormatBadge(formatTag: entry.sourceFormat, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.sourceName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text(MDFormat.label(for: entry.sourceFormat))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(MDTokenFormat.compact(entry.approxTokens))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.secondary)
                .lineLimit(1)
            VStack(spacing: 0) {
                Button(action: onMoveUp) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(canMoveUp ? theme.secondary : theme.tertiary.opacity(0.3))
                        .frame(width: 28, height: 22)
                }
                .disabled(!canMoveUp)
                .accessibilityLabel(L10n.t("Move up"))
                Button(action: onMoveDown) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(canMoveDown ? theme.secondary : theme.tertiary.opacity(0.3))
                        .frame(width: 28, height: 22)
                }
                .disabled(!canMoveDown)
                .accessibilityLabel(L10n.t("Move down"))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isSelected ? theme.elevated : theme.elevated.opacity(theme.isDark ? 0.55 : 0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isSelected ? theme.hairline : theme.hairline.opacity(0.6), lineWidth: 1)
        )
    }
}
