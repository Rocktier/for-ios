import SwiftUI
import All2MDCore
import All2MDData

/// 完整历史记录页（支持搜索与单条删除，解决 iPhone 首页 prefix(5) 之后条目失踪问题）
struct HistoryListScreen: View {
    @Bindable var model: MDAppModel
    @Environment(\.mdTheme) private var theme
    @State private var searchText = ""

    private var filtered: [ConversionHistoryEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return model.history }
        return model.history.filter {
            $0.sourceName.localizedCaseInsensitiveContains(query) ||
                $0.sourceFormat.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                searchBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                if filtered.isEmpty {
                    MDEmptyState(
                        systemImage: "doc.text.magnifyingglass",
                        title: model.history.isEmpty ? L10n.t("No conversions yet") : L10n.t("No matching files"),
                        message: model.history.isEmpty
                            ? L10n.t("Convert a file or scan paper to start.")
                            : L10n.t("Try another search.")
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, entry in
                                HStack(spacing: 8) {
                                    Button {
                                        model.openHistoryEntry(entry)
                                    } label: {
                                        RecentRow(entry: entry)
                                    }
                                    .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                                    .accessibilityIdentifier("history.item.\(index)")

                                    Button {
                                        model.removeHistoryEntry(entry.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(theme.tertiary)
                                            .frame(width: 44, height: 44)
                                    }
                                    .buttonStyle(PressScaleButtonStyle())
                                    .accessibilityLabel(L10n.t("Delete %@ from history", entry.sourceName))
                                    .accessibilityIdentifier("history.delete.\(index)")
                                }
                                .padding(.horizontal, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(theme.elevated)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(theme.hairline, lineWidth: 1)
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 32)
                    }
                }
            }
        }
        .mdInlineTitle(L10n.t("History"))
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.tertiary)
            TextField(L10n.t("Search files"), text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(theme.ink)
                .accessibilityIdentifier("history.search")
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.tertiary)
                        .frame(width: 32, height: 44)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(L10n.t("Clear search"))
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevated))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(theme.hairline, lineWidth: 1))
    }
}

/// 离线隐私脱敏校对面板（单条放行、添加自定义脱敏词、金额开关、进入双向还原、销毁本机映射）
struct RedactionInspectorSheet: View {
    @Bindable var model: MDAppModel
    let onClose: () -> Void
    @Environment(\.mdTheme) private var theme
    @State private var customTerm = ""

    private var matches: [RedactionMatch] {
        model.redactionSession?.matches ?? model.redactionMatches
    }

    private var allowlist: Set<String> {
        model.redactionSession?.allowlistedIds ?? []
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    MDCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle(isOn: Binding(
                                get: { model.isRedactionEnabled },
                                set: { _ in model.toggleRedaction() }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.t("Redact for AI"))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(theme.ink)
                                    Text(L10n.t("Replace detected items with local placeholders before copying."))
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.secondary)
                                }
                            }
                            .tint(theme.accent)
                            .accessibilityIdentifier("redact.toggle")

                            Rectangle().fill(theme.hairline).frame(height: 1)

                            Toggle(isOn: Binding(
                                get: { model.redactionIncludeMoney },
                                set: { model.setRedactionIncludeMoney($0) }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L10n.t("Include currency amounts"))
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(theme.ink)
                                    Text(L10n.t("Mask dollar, euro, pound, and yen figures."))
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.tertiary)
                                }
                            }
                            .tint(theme.accent)
                        }
                    }

                    // 添加自定义敏感词（如内部项目代号）
                    MDCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            MDKicker(text: L10n.t("CUSTOM TERM"))
                            HStack(spacing: 8) {
                                TextField(L10n.t("Project codename or client…"), text: $customTerm)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 14))
                                    .foregroundStyle(theme.ink)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.sunken))
                                    .accessibilityIdentifier("redact.customInput")

                                Button {
                                    model.addCustomRedactionTerm(customTerm)
                                    customTerm = ""
                                } label: {
                                    Text(L10n.t("Add"))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(theme.accentText)
                                        .padding(.horizontal, 14)
                                        .frame(minHeight: 44)
                                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.accent))
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .disabled(customTerm.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                                .accessibilityIdentifier("redact.customAdd")
                            }
                        }
                    }

                    // 检出清单与单条放行
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            MDKicker(text: L10n.t("DETECTED ON DEVICE"))
                            Spacer()
                            Text(L10n.t("%lld active", model.activeRedactionCount))
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(theme.accent)
                        }
                        if matches.isEmpty {
                            MDCard(padding: 14) {
                                Text(L10n.t("No emails, phone numbers, keys, or names detected. Add custom terms above if needed."))
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.secondary)
                            }
                        } else {
                            MDCard(padding: 12) {
                                VStack(spacing: 0) {
                                    ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
                                        let allowed = allowlist.contains(match.id)
                                        HStack(spacing: 10) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(match.placeholder)
                                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                                    .foregroundStyle(allowed ? theme.tertiary : theme.elevated)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                            .fill(allowed ? theme.sunken : theme.ink)
                                                    )
                                                Text(match.original)
                                                    .font(.system(size: 13, weight: .medium))
                                                    .foregroundStyle(allowed ? theme.tertiary : theme.ink)
                                                    .strikethrough(allowed)
                                                    .lineLimit(1)
                                            }
                                            Spacer(minLength: 8)
                                            Button {
                                                model.toggleRedactionAllowlist(match.id)
                                            } label: {
                                                Text(allowed ? L10n.t("Mask") : L10n.t("Allow"))
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(allowed ? theme.accent : theme.secondary)
                                                    .padding(.horizontal, 10)
                                                    .frame(minHeight: 36)
                                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.sunken))
                                            }
                                            .buttonStyle(PressScaleButtonStyle())
                                        }
                                        .padding(.vertical, 8)
                                        if index < matches.count - 1 {
                                            Rectangle().fill(theme.hairline).frame(height: 1)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 双向还原与销毁本地映射
                    VStack(spacing: 10) {
                        MDPrimaryButton(
                            title: L10n.t("Unmask AI Reply"),
                            systemImage: "arrow.uturn.backward.circle",
                            identifier: "redact.openUnmask"
                        ) {
                            model.openUnmaskSheet()
                        }
                        if model.redactionSession != nil {
                            MDSecondaryButton(
                                title: L10n.t("Clear Local Map"),
                                systemImage: "trash",
                                identifier: "redact.clearMap"
                            ) {
                                model.destroyRedactionSession()
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(theme.background.ignoresSafeArea())
            .mdInlineTitle(L10n.t("Privacy Shield"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Done"), action: onClose)
                        .accessibilityIdentifier("redact.close")
                }
            }
        }
        .applyTheme(theme)
    }
}

/// AI 脱敏回复双向无损还原面板（粘贴 Claude/ChatGPT 回复 → 本地毫秒还原真名并复制）
struct UnmaskReplySheet: View {
    @Bindable var model: MDAppModel
    let onClose: () -> Void
    @Environment(\.mdTheme) private var theme
    @State private var inputText = ""

    private var outcome: (restored: String, replacedCount: Int) {
        model.unmaskAIReply(inputText)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L10n.t("Paste an AI reply containing placeholders like [COMPANY_1] or [PERSON_1]. Restoration runs 100% on this device."))
                        .font(.system(size: 13))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !model.sampleAIReply().isEmpty {
                        Button {
                            inputText = model.sampleAIReply()
                            MDHaptics.selection()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(L10n.t("Try a sample reply"))
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(Capsule(style: .continuous).fill(theme.accent.opacity(0.12)))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("unmask.sample")
                    }

                    HStack {
                        MDKicker(text: L10n.t("AI REPLY"))
                        Spacer()
                        Button {
                            pasteFromClipboard()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(L10n.t("Paste"))
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundStyle(theme.accent)
                            .frame(minHeight: 36)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("unmask.paste")
                    }

                    TextEditor(text: $inputText)
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(theme.ink)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 140)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevated))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(theme.hairline, lineWidth: 1))
                        .accessibilityIdentifier("unmask.input")

                    if !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        MDCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    MDKicker(text: L10n.t("RESTORED LOCALLY"))
                                    Spacer()
                                    Text(L10n.t("%lld restored", outcome.replacedCount))
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundStyle(outcome.replacedCount > 0 ? theme.success : theme.tertiary)
                                        .accessibilityIdentifier("unmask.count")
                                }
                                Text(outcome.restored)
                                    .font(.system(size: 14))
                                    .foregroundStyle(theme.ink)
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("unmask.preview")
                            }
                        }

                        MDPrimaryButton(
                            title: L10n.t("Copy Restored Reply"),
                            systemImage: "doc.on.doc",
                            identifier: "unmask.copy"
                        ) {
                            model.copyToClipboard(outcome.restored)
                            MDHaptics.success()
                            model.showToast(L10n.t("Copied restored reply (%lld placeholders)", outcome.replacedCount))
                            onClose()
                        }
                    }
                }
                .padding(20)
            }
            .background(theme.background.ignoresSafeArea())
            .mdInlineTitle(L10n.t("Unmask AI Reply"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Close"), action: onClose)
                        .accessibilityIdentifier("unmask.close")
                }
            }
        }
        .applyTheme(theme)
    }

    private func pasteFromClipboard() {
        #if canImport(UIKit)
        if let string = UIPasteboard.general.string {
            inputText = string
            MDHaptics.selection()
        }
        #elseif canImport(AppKit)
        if let string = NSPasteboard.general.string(forType: .string) {
            inputText = string
        }
        #endif
    }
}
