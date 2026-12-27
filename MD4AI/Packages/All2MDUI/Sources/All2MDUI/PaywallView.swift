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

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    contextHeroCard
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

    /// 根据真实触发入口渲染对应卡片，绝不伪造固定 "42-page Q3-fiscal-report.pdf"
    @ViewBuilder
    private var contextHeroCard: some View {
        switch reason {
        case .ocrPageLimit(let processed, let total, let fileName):
            ocrHeroCard(
                freePages: max(1, min(processed, 5)),
                totalPages: max(total, processed + 1),
                fileName: fileName
            )
        case .redaction(let count):
            contextualHeroCard(
                kicker: L10n.t("PRIVACY SHIELD"),
                title: L10n.t("Redact %lld sensitive items offline", max(count, 1)),
                detail: L10n.t("Replace names, emails, companies, and keys with local placeholders — then restore AI replies in one tap."),
                systemImage: "eye.slash.fill"
            )
        case .slicer:
            contextualHeroCard(
                kicker: L10n.t("OUTLINE SLICER"),
                title: L10n.t("Send only the sections AI needs"),
                detail: L10n.t("Trim appendices, extract tables only, and cut wasted tokens before pasting."),
                systemImage: "scissors"
            )
        case .batchPack:
            contextualHeroCard(
                kicker: L10n.t("PACK FOR AI"),
                title: L10n.t("Merge files into one context.md"),
                detail: L10n.t("Combine PDFs, Office docs, and notes with a shared token budget and optional redaction."),
                systemImage: "square.stack.3d.up.fill"
            )
        case .fullAudit, .oneClickFix:
            contextualHeroCard(
                kicker: L10n.t("AI-READINESS AUDIT"),
                title: L10n.t("Fix broken structure in one tap"),
                detail: L10n.t("Repair tables, heading jumps, code tags, page noise, and invisible characters locally."),
                systemImage: "wand.and.stars"
            )
        case .general:
            contextualHeroCard(
                kicker: L10n.t("MD4AI PRO"),
                title: L10n.t("Complete offline AI prep workbench"),
                detail: L10n.t("Unlimited OCR, batch context packing, privacy redaction, section slicing, and one-tap fixes."),
                systemImage: "sparkles"
            )
        }
    }

    private func contextualHeroCard(kicker: String, title: String, detail: String, systemImage: String) -> some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    MDKicker(text: kicker)
                }
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func ocrHeroCard(freePages: Int, totalPages: Int, fileName: String?) -> some View {
        let remainingPages = max(totalPages - freePages, 1)
        return MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("One %lld-page scan", totalPages))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.ink)
                    if let fileName, !fileName.isEmpty {
                        Text(fileName)
                            .font(.system(size: 13, weight: .regular, design: .monospaced))
                            .foregroundStyle(theme.tertiary)
                            .lineLimit(1)
                    }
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
                title: L10n.t("Offline Privacy Redactor & Restore"),
                detail: L10n.t("Mask names, emails, companies & keys locally, then unmask AI replies in one tap.")
            )
            benefitRow(
                title: L10n.t("Unlimited OCR & Outline Slicer"),
                detail: L10n.t("OCR every page, slice by heading, and extract tables only to save tokens.")
            )
            benefitRow(
                title: L10n.t("Batch Pack & One-Click Audit Fix"),
                detail: L10n.t("Merge files into one context.md and fix A1–A7 structure issues locally.")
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
