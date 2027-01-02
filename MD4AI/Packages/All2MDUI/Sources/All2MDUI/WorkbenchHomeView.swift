import SwiftUI
import All2MDData

struct MDKicker: View {
    let text: String
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .tracking(1.3)
            .foregroundStyle(theme.tertiary)
    }
}

struct WorkbenchHomeView: View {
    @Bindable var model: MDAppModel
    var onScanPaper: (() -> Void)?
    @Environment(\.mdTheme) private var theme
    @State private var showImporter = false

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    paperDropCard
                    privacyLine
                    if model.store.isUnlocked && model.redactionSession != nil {
                        unmaskShortcutCard
                    }
                    if !model.history.isEmpty {
                        recentCard
                    }
                    sampleCard
                    demoContractCard
                    packCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 36)
            }
        }
        .mdHideNavigationBar()
        .mdFileImporter(
            isPresented: $showImporter,
            onPickedMultiple: { model.convertFiles(at: $0) },
            onFailed: { model.pickerFailed($0) }
        )
        .alert(
            L10n.t("Couldn’t finish"),
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button(L10n.t("OK"), role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("md4ai")
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.ink)
                    .accessibilityIdentifier("home.brand")
                Text(L10n.t("Offline prep for AI"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.secondary)
            }
            Spacer(minLength: 8)
            MDIconButton(
                systemImage: "gearshape",
                label: L10n.t("Settings"),
                identifier: "home.settings"
            ) {
                model.openSettings()
            }
        }
        .padding(.top, 4)
    }

    private var paperDropCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        MDKicker(text: L10n.t("PAPER DROP"))
                        Text(L10n.t("Turn documents into clean Markdown for AI."))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    MDOfflineBadge()
                }

                VStack(spacing: 10) {
                    MDPrimaryButton(
                        title: L10n.t("Convert File"),
                        systemImage: "arrow.up.doc",
                        isEnabled: !model.isConverting,
                        identifier: "home.convertFile"
                    ) {
                        showImporter = true
                    }
                    MDSecondaryButton(
                        title: L10n.t("Scan Paper (OCR)"),
                        systemImage: "camera.viewfinder",
                        subtitle: L10n.t("3 pages free per file"),
                        isEnabled: !model.isConverting,
                        identifier: "home.scanPaper"
                    ) {
                        onScanPaper?()
                    }
                }

                if model.isConverting {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        if let progress = model.conversionProgress, progress.total > 0 {
                            Text(L10n.t("Converting page %lld of %lld…", progress.current, progress.total))
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(theme.secondary)
                        } else {
                            Text(L10n.t("Converting on device…"))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.secondary)
                        }
                        Spacer()
                        Button {
                            model.cancelConversion()
                        } label: {
                            Text(L10n.t("Cancel"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                .frame(minHeight: 36)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("home.cancelConvert")
                    }
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 50), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(MDFormat.badgeOrder, id: \.self) { tag in
                        FormatChip(text: tag)
                    }
                }
            }
        }
    }

    private var privacyLine: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.tertiary)
                .padding(.top, 1)
            Text(L10n.t("Files never leave this device. No account, no upload, no tracking."))
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    private var unmaskShortcutCard: some View {
        Button {
            model.openUnmaskSheet()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.uturn.backward.circle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    MDKicker(text: L10n.t("PRIVACY SHIELD"))
                    Text(L10n.t("Unmask an AI reply locally"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.elevated))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(theme.hairline, lineWidth: 1))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.99))
        .accessibilityIdentifier("home.unmask")
    }

    private var recentCard: some View {
        let entries = Array(model.history.prefix(5))
        return MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    MDKicker(text: L10n.t("RECENT"))
                    Spacer()
                    Button {
                        model.openHistory()
                    } label: {
                        HStack(spacing: 4) {
                            Text(L10n.t("See all"))
                                .font(.system(size: 13, weight: .semibold))
                            if model.history.count > entries.count {
                                Text("(\(model.history.count))")
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                            }
                        }
                        .foregroundStyle(theme.accent)
                        .frame(minHeight: 36)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("home.seeAll")
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    Button {
                        model.openHistoryEntry(entry)
                    } label: {
                        RecentRow(entry: entry)
                    }
                    .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                    .contextMenu {
                        Button(role: .destructive) {
                            model.removeHistoryEntry(entry.id)
                        } label: {
                            Label(L10n.t("Delete"), systemImage: "trash")
                        }
                    }
                    .accessibilityIdentifier("home.recent.\(index)")
                    if index < entries.count - 1 {
                        Rectangle()
                            .fill(theme.hairline)
                            .frame(height: 1)
                    }
                }
            }
        }
    }

    private var sampleCard: some View {
        Button {
            model.openSample()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.sunken)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    MDKicker(text: L10n.t("TRY THE SAMPLE REPORT"))
                    Text(L10n.t("See the 6/7 audit and one-click fix"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.elevated)
                    .shadow(color: theme.shadow, radius: 8, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.99))
        .accessibilityIdentifier("home.sample")
    }

    private var demoContractCard: some View {
        Button {
            model.openDemoContract()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "eye.slash")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.sunken)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        MDKicker(text: L10n.t("PRIVACY SHIELD · DEMO"))
                        if !model.store.isUnlocked {
                            MDProBadge()
                        }
                    }
                    Text(L10n.t("Scrub names & amounts in a demo contract"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.elevated)
                    .shadow(color: theme.shadow, radius: 8, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(theme.accent.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.99))
        .accessibilityIdentifier("home.demoContract")
    }

    private var packCard: some View {
        Button {
            model.openPack()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        MDKicker(text: L10n.t("PACK FOR AI"))
                        if !model.store.isUnlocked {
                            MDProBadge()
                        }
                    }
                    Text(L10n.t("Merge documents into one token budget."))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.elevated.opacity(theme.isDark ? 1 : 0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(theme.accent.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.99))
        .accessibilityIdentifier("home.pack")
    }
}

struct RecentRow: View {
    let entry: ConversionHistoryEntry
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            FormatBadge(formatTag: entry.sourceFormat, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.sourceName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text("\(MDFormat.label(for: entry.sourceFormat)) · \(MDTokenFormat.compact(entry.approxTokens))")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            AuditStatusBadge(
                passedChecks: entry.passedChecks,
                totalChecks: entry.totalChecks,
                issueCount: entry.issueCount
            )
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
