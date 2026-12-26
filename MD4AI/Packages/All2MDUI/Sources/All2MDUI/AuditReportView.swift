import SwiftUI
import All2MDCore

enum MDAuditCopy {
    static let autoFixableRuleIDs: Set<String> = ["A2", "A5", "A6", "A7"]

    static func title(for ruleID: String) -> String {
        switch ruleID {
        case "A1": return L10n.t("Heading levels don’t skip")
        case "A2": return L10n.t("Tables keep a full grid")
        case "A3": return L10n.t("Code blocks name a language")
        case "A4": return L10n.t("Images carry alt text")
        case "A5": return L10n.t("No page header/footer noise")
        case "A6": return L10n.t("No broken or invisible characters")
        case "A7": return L10n.t("No empty blocks or repeated blank lines")
        default: return ruleID
        }
    }

    static func why(for ruleID: String) -> String {
        switch ruleID {
        case "A1": return L10n.t("Skipped levels confuse outline and summary hierarchy.")
        case "A2": return L10n.t("Rows and columns must line up so models read cells, not loose words.")
        case "A3": return L10n.t("A language tag tells the model this is code and how to read it.")
        case "A4": return L10n.t("Text models can’t see images; alt text is the only way in.")
        case "A5": return L10n.t("Repeated page numbers and running titles become noise in long documents.")
        case "A6": return L10n.t("Zero-width and replacement characters are corrupted text.")
        case "A7": return L10n.t("Empty headings and stacked blank lines break section continuity.")
        default: return ""
        }
    }

    static func summary(for result: AuditRuleResult) -> String {
        switch result.meta.id {
        case "A1": return L10n.t("A heading starts below h1 or jumps more than one level.")
        case "A2": return L10n.t("A table row has a different number of cells than the rest of the grid.")
        case "A3": return L10n.t("A fenced code block has no language name.")
        case "A4": return L10n.t("An image reference has empty alt text.")
        case "A5": return L10n.t("A page header or footer line repeats inside the body.")
        case "A6": return L10n.t("Invisible or control characters were found in text.")
        case "A7": return L10n.t("An empty heading, empty paragraph, or repeated blank lines were found.")
        default: return result.meta.problem
        }
    }

    static func safeFixCount(in report: AuditReport) -> Int {
        report.results
            .filter { autoFixableRuleIDs.contains($0.meta.id) && $0.severity != .pass }
            .reduce(0) { $0 + max(1, $1.count) }
    }

    static func manualIssueCount(in report: AuditReport) -> Int {
        report.results
            .filter { !autoFixableRuleIDs.contains($0.meta.id) && $0.severity != .pass }
            .reduce(0) { $0 + max(1, $1.count) }
    }
}

struct MDAuditDiff: Equatable {
    let before: String
    let after: String
    var beforeNote: String? = nil
    var afterNote: String? = nil
}

enum MDAuditDiffBuilder {
    static func diff(for result: AuditRuleResult, record: ReaderRecord) -> MDAuditDiff? {
        let idx = result.findings.first(where: { $0.blockIndex >= 0 })?.blockIndex ?? result.firstBlockIndex
        switch result.meta.id {
        case "A2":
            guard idx >= 0, idx < record.blocks.count else { return nil }
            return tableDiff(block: record.blocks[idx])
        case "A5", "A6", "A7":
            return lineDiff(record: record)
        default:
            return nil
        }
    }

    private static func tableDiff(block: DocBlock) -> MDAuditDiff? {
        guard block.kind == .table else { return nil }
        let header = block.header ?? []
        let rows = block.rows ?? []
        let expected = max(header.count, rows.map(\.count).max() ?? 0)
        guard expected > 0, let badIndex = rows.firstIndex(where: { $0.count != expected }) else { return nil }
        let row = rows[badIndex]
        let before = "| " + row.joined(separator: " | ") + " |"
        var fixedRow = Array(row.prefix(expected))
        if fixedRow.count < expected {
            fixedRow += Array(repeating: "", count: expected - fixedRow.count)
        }
        let after = "| " + fixedRow.joined(separator: " | ") + " |"
        return MDAuditDiff(
            before: before,
            after: after,
            beforeNote: L10n.t("%lld cells / %lld columns", row.count, expected),
            afterNote: L10n.t("%lld cells / %lld columns", expected, expected)
        )
    }

    private static func lineDiff(record: ReaderRecord) -> MDAuditDiff? {
        let fixed = autoFixDocument(record.blocks, markdown: record.markdown)
        let beforeLines = record.markdown.components(separatedBy: "\n")
        let afterLines = fixed.markdown.components(separatedBy: "\n")
        let count = max(beforeLines.count, afterLines.count)
        for index in 0..<count {
            let before = index < beforeLines.count ? beforeLines[index] : nil
            let after = index < afterLines.count ? afterLines[index] : nil
            if before == after { continue }
            switch (before, after) {
            case (let b?, let a?):
                return MDAuditDiff(before: visible(b), after: visible(a))
            case (let b?, nil):
                return MDAuditDiff(before: visible(b), after: L10n.t("(removed)"))
            case (nil, let a?):
                return MDAuditDiff(before: L10n.t("(missing)"), after: visible(a))
            case (nil, nil):
                continue
            }
        }
        return nil
    }

    private static func visible(_ line: String) -> String {
        var out = ""
        for scalar in line.unicodeScalars {
            if isInvisibleOrControl(scalar) {
                out.unicodeScalars.append("\u{00B7}")
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        let trimmed = out.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return L10n.t("(blank line)") }
        if trimmed.count > 110 {
            return String(trimmed.prefix(110)) + "\u{2026}"
        }
        return trimmed
    }
}

struct AuditReportContent: View {
    let record: ReaderRecord
    let isPro: Bool
    let onApplyFix: () -> Void
    let onRequestPaywall: (MDAppModel.PaywallReason) -> Void
    var onJump: ((Int) -> Void)?
    @Environment(\.mdTheme) private var theme

    private var failingResults: [AuditRuleResult] {
        record.report.results.filter { $0.severity != .pass }
    }

    private var passedResults: [AuditRuleResult] {
        record.report.results.filter { $0.severity == .pass }
    }

    private var safeFixCount: Int {
        MDAuditCopy.safeFixCount(in: record.report)
    }

    private var manualCount: Int {
        MDAuditCopy.manualIssueCount(in: record.report)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            summaryHeader

            if failingResults.isEmpty {
                MDCard(padding: 14) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(theme.success)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.t("AI-ready"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(theme.ink)
                            Text(L10n.t("All checks passed. This document is ready for AI."))
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                MDKicker(text: L10n.t("NEEDS A FIX"))
                ForEach(failingResults, id: \.meta.id) { result in
                    failingRuleCard(result)
                }
                if safeFixCount > 0 {
                    applyFixSection
                } else {
                    Text(L10n.t("These findings need a manual edit. Open the block and adjust it."))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !passedResults.isEmpty {
                MDKicker(text: L10n.t("PASSED"))
                passedCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("audit.report")
    }

    private var summaryHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            MDKicker(text: L10n.t("AI-READINESS AUDIT"))
            Text(L10n.t("%lld of %lld checks passed", record.report.passedCount, record.report.totalCount))
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(theme.ink)
                .accessibilityIdentifier("audit.headline")

            HStack(spacing: 8) {
                if record.hasIssues {
                    if safeFixCount > 0 {
                        statusPill(text: L10n.t("%lld safe fix ready", safeFixCount), color: theme.amber, background: theme.amberSoft)
                    }
                    if manualCount > 0 {
                        statusPill(text: L10n.t("%lld to review", manualCount), color: theme.amber, background: theme.amberSoft)
                    }
                } else {
                    statusPill(text: L10n.t("AI-ready"), color: theme.success, background: theme.successSoft)
                }
            }

            HStack(alignment: .top, spacing: 6) {
                ForEach(record.report.results, id: \.meta.id) { result in
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(result.severity == .pass ? theme.success : theme.amber)
                            .frame(height: 5)
                        Text(result.meta.id)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(result.severity == .pass ? theme.tertiary : theme.amber)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.t("A1 to A7 rule status"))

            HStack(spacing: 10) {
                FormatBadge(formatTag: record.formatTag, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.sourceName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                        .lineLimit(1)
                    Text("\(MDFormat.label(for: record.formatTag)) · \(record.statsLine)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(theme.tertiary)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.elevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
        }
    }

    private func statusPill(text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule(style: .continuous).fill(background))
    }

    private func failingRuleCard(_ result: AuditRuleResult) -> some View {
        let ruleID = result.meta.id
        let dismissibleBlock = result.findings.first(where: { $0.blockIndex >= 0 })?.blockIndex ?? result.firstBlockIndex
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(ruleID)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule(style: .continuous).fill(theme.amberSoft))
                Text(MDAuditCopy.title(for: ruleID))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.ink)
                Spacer(minLength: 6)
                Text(result.severity == .fail ? L10n.t("Fail") : L10n.t("Warn"))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.amber)
            }

            Text(MDAuditCopy.summary(for: result))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text(MDAuditCopy.why(for: ruleID))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(theme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if isPro {
                if let diff = MDAuditDiffBuilder.diff(for: result, record: record) {
                    MDAuditDiffView(diff: diff)
                }
                if let onJump, dismissibleBlock >= 0 {
                    Button {
                        onJump(dismissibleBlock)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.doc")
                                .font(.system(size: 12, weight: .semibold))
                            Text(L10n.t("Jump to block"))
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(theme.sunken)
                        )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("audit.jump.\(ruleID)")
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("Full findings and Before/After diff are part of Pro."))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            onRequestPaywall(.fullAudit)
                        } label: {
                            Text(L10n.t("Unlock full audit"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .frame(minHeight: 44, alignment: .leading)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("audit.unlock")
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.sunken)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.amber.opacity(0.35), lineWidth: 1)
        )
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(theme.amber)
                .frame(width: 3)
                .padding(.vertical, 14)
        }
        .accessibilityIdentifier("audit.rule.\(ruleID)")
    }

    private var applyFixSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isPro {
                MDPrimaryButton(
                    title: L10n.t("Apply Safe Fixes"),
                    systemImage: "wand.and.stars",
                    identifier: "audit.applyFix",
                    action: onApplyFix
                )
            } else {
                MDPrimaryButton(
                    title: L10n.t("Apply Safe Fixes"),
                    systemImage: "wand.and.stars",
                    showsProBadge: true,
                    identifier: "audit.applyFix"
                ) {
                    onRequestPaywall(.oneClickFix)
                }
            }
            Text(L10n.t("Safe fixes adjust structure only. Your wording is kept."))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(theme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var passedCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(passedResults.enumerated()), id: \.element.meta.id) { index, result in
                HStack(spacing: 10) {
                    Text(result.meta.id)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.success)
                        .frame(width: 28, alignment: .leading)
                    Text(MDAuditCopy.title(for: result.meta.id))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.ink)
                    Spacer(minLength: 8)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.success)
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("audit.passed.\(result.meta.id)")
                if index < passedResults.count - 1 {
                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
    }
}

struct MDAuditDiffView: View {
    let diff: MDAuditDiff
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                MDKicker(text: L10n.t("BEFORE"))
                Spacer()
                if let note = diff.beforeNote {
                    Text(note)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.tertiary)
                }
            }
            Text(diff.before)
                .font(.system(size: 12, weight: .regular, design: .monospaced))
                .foregroundStyle(theme.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(theme.sunken)
                )
            HStack {
                MDKicker(text: L10n.t("AFTER"))
                Spacer()
                if let note = diff.afterNote {
                    Text(note)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.amber)
                }
            }
            Text(diff.after)
                .font(.system(size: 12, weight: .regular, design: .monospaced))
                .foregroundStyle(theme.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(theme.amberSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(theme.amber.opacity(0.35), lineWidth: 1)
                )
                .accessibilityIdentifier("audit.diff.after")
        }
    }
}

struct AuditReportScreen: View {
    @Bindable var model: MDAppModel
    @Environment(\.mdTheme) private var theme

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if let record = model.activeRecord {
                ScrollView {
                    AuditReportContent(
                        record: record,
                        isPro: model.store.isUnlocked,
                        onApplyFix: { _ = model.applyAutoFix() },
                        onRequestPaywall: { model.showPaywall($0) },
                        onJump: { model.jumpToBlockFromAudit($0) }
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .mdInlineTitle(L10n.t("Audit Report"))
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        ShareLink(item: record.markdown) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(L10n.t("Share Markdown"))
                        .accessibilityIdentifier("audit.share")
                    }
                }
            } else {
                MDEmptyState(
                    systemImage: "checklist",
                    title: L10n.t("No document selected"),
                    message: L10n.t("Convert a file or open the sample report to see its audit.")
                )
                .mdInlineTitle(L10n.t("Audit Report"))
            }
        }
    }
}
