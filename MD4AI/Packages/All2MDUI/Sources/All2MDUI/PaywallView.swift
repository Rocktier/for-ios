import SwiftUI
import All2MDData

struct PaywallView: View {
    @Bindable var store: MDStoreManager
    let reason: MDAppModel.PaywallReason
    let onClose: () -> Void
    let onUnlocked: () -> Void
    @Environment(\.mdTheme) private var theme
    @State private var isWorking = false
    @State private var localError: String?

    private var totalPages: Int {
        if case .ocrPageLimit(_, let total, _) = reason {
            return max(total, 6)
        }
        return 42
    }

    private var freePages: Int {
        if case .ocrPageLimit(let processed, _, _) = reason {
            return max(1, min(processed, 5))
        }
        return 5
    }

    private var remainingPages: Int {
        max(totalPages - freePages, 1)
    }

    private var fileName: String {
        if case .ocrPageLimit(_, _, let name) = reason, let name, !name.isEmpty {
            return name
        }
        return "Q3-fiscal-report.pdf"
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    comparisonCard
                    formatStrip
                    benefits
                    priceBlock
                    ctaBlock
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .applyTheme(theme)
    }

    private var topBar: some View {
        HStack {
            MDIconButton(
                systemImage: "xmark",
                label: L10n.t("Close"),
                identifier: "paywall.close",
                action: onClose
            )
            Spacer()
            Button {
                Task { await restore() }
            } label: {
                Text(L10n.t("Restore"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.secondary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(isWorking)
            .accessibilityIdentifier("paywall.restore")
        }
    }

    private var comparisonCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("One %lld-page scan", totalPages))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.ink)
                    Text(fileName)
                        .font(.system(size: 13, weight: .regular, design: .monospaced))
                        .foregroundStyle(theme.tertiary)
                        .lineLimit(1)
                }
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.t("FREE · FIRST %lld PAGES", freePages))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.secondary)
                        HStack(spacing: 4) {
                            ForEach(0..<freePages, id: \.self) { _ in
                                PageThumb(locked: false)
                            }
                        }
                        Text(L10n.t("OCR & Markdown included"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(theme.secondary)
                    }
                    Rectangle()
                        .fill(theme.hairline)
                        .frame(width: 1, height: 92)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.t("PRO · REMAINING %lld", remainingPages))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.accent)
                        ZStack {
                            HStack(spacing: 4) {
                                ForEach(0..<3, id: \.self) { _ in
                                    PageThumb(locked: true)
                                }
                            }
                            .blur(radius: 1.1)
                            Image(systemName: "lock.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(theme.accentText)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(theme.accent))
                        }
                        Text(L10n.t("Unlimited pages"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                }
            }
        }
    }

    private var formatStrip: some View {
        HStack(spacing: 8) {
            FormatChip(text: "PDF")
            FormatChip(text: "DOCX")
            FormatChip(text: "PPTX")
            Image(systemName: "arrow.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.tertiary)
            Text("context.md")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.accent)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.sunken)
        )
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 14) {
            benefitRow(
                title: L10n.t("Unlimited OCR"),
                detail: L10n.t("Convert every page of long scans and PDFs.")
            )
            benefitRow(
                title: L10n.t("Batch Pack & Token Budget"),
                detail: L10n.t("Merge files into one context.md with a budget window.")
            )
            benefitRow(
                title: L10n.t("Full Audit & One-Click Fix"),
                detail: L10n.t("See A1–A7 findings and apply safe fixes in one tap.")
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
    }

    private func benefitRow(title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.ink)
                Text(detail)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var priceBlock: some View {
        VStack(spacing: 6) {
            Text(L10n.t("%@ one-time purchase", store.displayPrice))
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(theme.ink)
            Text(L10n.t("Free stays free: single-file conversion and 5-page OCR."))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var ctaBlock: some View {
        VStack(spacing: 10) {
            if let message = localError ?? store.lastError {
                Text(message)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Task { await buy() }
            } label: {
                HStack(spacing: 8) {
                    if isWorking {
                        ProgressView()
                            .controlSize(.small)
                            .tint(theme.accentText)
                    }
                    Text(L10n.t("%@ — Buy Once", store.displayPrice))
                        .font(.system(size: 16, weight: .semibold))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 16)
                .foregroundStyle(theme.accentText)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isWorking ? theme.accent.opacity(0.65) : theme.accent)
                )
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(isWorking)
            .accessibilityIdentifier("paywall.buy")
            Text(L10n.t("No subscription · 100% offline · Family Sharing included"))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(theme.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func buy() async {
        isWorking = true
        localError = nil
        do {
            try await store.purchase()
            if store.isUnlocked {
                onUnlocked()
            }
        } catch {
            localError = mdPurchaseErrorMessage(error)
        }
        isWorking = false
    }

    private func restore() async {
        isWorking = true
        localError = nil
        do {
            try await store.restore()
            if store.isUnlocked {
                onUnlocked()
            } else {
                localError = L10n.t("No previous purchase found for this Apple ID.")
            }
        } catch {
            localError = mdPurchaseErrorMessage(error)
        }
        isWorking = false
    }
}

private struct PageThumb: View {
    let locked: Bool
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(spacing: 3) {
            ForEach(0..<4, id: \.self) { line in
                RoundedRectangle(cornerRadius: 1)
                    .fill(locked ? theme.sunken : theme.ink.opacity(0.20))
                    .frame(width: line == 3 ? 8 : 14, height: 2)
            }
        }
        .frame(width: 24, height: 34)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(theme.sunken.opacity(theme.isDark ? 0.9 : 0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
    }
}
