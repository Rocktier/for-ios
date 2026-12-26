import SwiftUI
import All2MDUI

struct ShareEntryView: View {
    @Bindable var model: ShareModel
    let onDone: () -> Void
    let onCancel: () -> Void
    @Environment(\.colorScheme) private var systemScheme

    private var theme: MDTheme {
        MDTheme.resolved(systemScheme)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(theme.hairline)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            footer
        }
        .background(theme.background.ignoresSafeArea())
        .applyTheme(theme)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button(action: onCancel) {
                Text(L10n.t("Cancel"))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.secondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("share.cancel")

            Spacer(minLength: 4)

            Text("md4ai")
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.ink)

            Spacer(minLength: 4)

            Button(action: onDone) {
                Text(L10n.t("Done"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("share.done")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(theme.elevated)
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            VStack(spacing: 12) {
                Spacer(minLength: 60)
                ProgressView()
                Text(L10n.t("Converting on device…"))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.secondary)
                Spacer(minLength: 60)
            }
        case .failed(let message):
            VStack(spacing: 12) {
                Spacer(minLength: 60)
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(theme.amber)
                Text(L10n.t("Couldn’t finish"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.ink)
                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Spacer(minLength: 60)
            }
            .accessibilityIdentifier("share.error")
        case .ready(let result):
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summary(result)
                    if result.truncatedForFreeTier {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .padding(.top, 2)
                            Text(L10n.t("Free plan includes the first 5 scanned pages. Pro unlocks every page."))
                                .font(.system(size: 13))
                                .foregroundStyle(theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(theme.sunken)
                        )
                        .accessibilityIdentifier("share.truncated")
                    }
                    if result.blocks.isEmpty {
                        MarkdownSourceView(markdown: result.markdown)
                    } else {
                        MarkdownBlocksView(blocks: result.blocks)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
                .padding(16)
            }
            .accessibilityIdentifier("share.preview")
        }
    }

    private func summary(_ result: ShareModel.Result) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(result.sourceName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.ink)
                .lineLimit(2)
            HStack(spacing: 8) {
                Text(MDFormat.tag(for: result.formatTag))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(result.formatTag.lowercased() == "ocr" ? theme.accentText : theme.secondary)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(result.formatTag.lowercased() == "ocr" ? theme.accent : theme.sunken)
                    )
                Text(MDTokenFormat.compact(result.approxTokens))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.secondary)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 28)
                    .background(
                        Capsule(style: .continuous)
                            .fill(theme.sunken)
                    )
                if result.issueCount > 0 {
                    Text(L10n.t("%lld to fix", result.issueCount))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.amber)
                        .padding(.horizontal, 9)
                        .frame(minHeight: 28)
                        .background(Capsule(style: .continuous).fill(theme.amberSoft))
                } else {
                    Text("\(result.passedChecks)/\(result.totalChecks)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.success)
                        .padding(.horizontal, 9)
                        .frame(minHeight: 28)
                        .background(Capsule(style: .continuous).fill(theme.successSoft))
                }
            }
        }
        .accessibilityIdentifier("share.summary")
    }

    @ViewBuilder
    private var footer: some View {
        if case .ready(let result) = model.phase, !result.markdown.isEmpty {
            VStack(spacing: 0) {
                Divider().overlay(theme.hairline)
                Button {
                    model.copyMarkdown()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: model.copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 16, weight: .semibold))
                        Text(model.copied ? L10n.t("Copied Markdown") : L10n.t("Copy Markdown"))
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(theme.accentText)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(theme.accent)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("share.copy")
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 12)
                .background(theme.elevated)
            }
        }
    }
}
