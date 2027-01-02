import SwiftUI
import All2MDData

struct SettingsView: View {
    @Bindable var model: MDAppModel
    @Environment(\.mdTheme) private var theme
    @State private var showClearConfirm = false
    @State private var isRestoring = false
    @State private var restoreMessage: String?

    private var versionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    planCard
                    appearanceCard
                    privacyCard
                    aboutCard
                    familyCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
        }
        .mdInlineTitle(L10n.t("Settings"))
        .confirmationDialog(
            L10n.t("Clear history?"),
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.t("Clear History"), role: .destructive) {
                model.clearHistory()
            }
            Button(L10n.t("Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.t("This removes converted documents stored on this device. Original files are not touched."))
        }
    }

    private var planCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: model.store.isUnlocked ? "checkmark.seal.fill" : "lock.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(model.store.isUnlocked ? theme.success : theme.accent)
                        .frame(width: 40, height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(model.store.isUnlocked ? theme.successSoft : theme.sunken)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.store.isUnlocked ? L10n.t("md4ai Pro") : L10n.t("Free plan"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.ink)
                        Text(model.store.isUnlocked
                            ? L10n.t("Unlocked. Thank you for buying once.")
                            : L10n.t("Single-file conversion · OCR up to 3 pages per file"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    if model.store.isUnlocked {
                        MDProBadge()
                    }
                }

                if !model.store.isUnlocked {
                    MDPrimaryButton(
                        title: L10n.t("Unlock Pro — %@", model.store.displayPrice),
                        showsProBadge: true,
                        identifier: "settings.unlock"
                    ) {
                        model.switchSettingsToPaywall(.general)
                    }
                    Text(L10n.t("One-time purchase. No subscription."))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(theme.tertiary)
                }

                Button {
                    Task { await restore() }
                } label: {
                    HStack(spacing: 8) {
                        if isRestoring {
                            ProgressView().controlSize(.small)
                        }
                        Text(L10n.t("Restore Purchases"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(isRestoring)
                .accessibilityIdentifier("settings.restore")

                if let restoreMessage {
                    Text(restoreMessage)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let error = model.store.lastError {
                    Text(error)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var appearanceCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                MDKicker(text: L10n.t("APPEARANCE"))
                MDSegmentedControl(
                    selection: Binding(
                        get: { model.appearance },
                        set: { model.setAppearance($0) }
                    ),
                    options: MDAppModel.AppearancePreference.allCases.map {
                        MDSegmentedOption(value: $0, title: $0.label)
                    },
                    identifier: "settings.appearance"
                )
            }
        }
    }

    private var privacyCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                MDKicker(text: L10n.t("PRIVACY & DATA"))
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.top, 2)
                    Text(L10n.t("Files are converted on this device. No account, no upload, no tracking."))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)

                Button {
                    showClearConfirm = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Text(L10n.t("Clear History"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Spacer(minLength: 8)
                        Text("\(model.history.count)")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.secondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                .disabled(model.history.isEmpty)
                .opacity(model.history.isEmpty ? 0.5 : 1)
                .accessibilityIdentifier("settings.clearHistory")
            }
        }
    }

    private var aboutCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                MDKicker(text: L10n.t("ABOUT"))
                Button {
                    NotificationCenter.default.post(name: .mdShowOnboarding, object: nil)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Text(L10n.t("How to use"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.tertiary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                .accessibilityIdentifier("settings.howToUse")
                Rectangle().fill(theme.hairline).frame(height: 1)
                aboutRow(label: L10n.t("Version"), value: versionText)
                Rectangle().fill(theme.hairline).frame(height: 1)
                warningNone
                Text(L10n.t("No third-party libraries. Core conversion runs in pure Swift."))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var familyCard: some View {
        MDCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                MDKicker(text: L10n.t("MORE FROM ROCKTIER"))
                familyRow(
                    appID: "6840284722",
                    name: "Deeplog",
                    subtitle: L10n.t("Offline deep-focus timer with real-time soundscapes"),
                    identifier: "settings.family.deeplog"
                )
                Rectangle().fill(theme.hairline).frame(height: 1)
                familyRow(
                    appID: "6844368558",
                    name: "Longown",
                    subtitle: L10n.t("Track what you own and what it's worth"),
                    identifier: "settings.family.longown"
                )
                Rectangle().fill(theme.hairline).frame(height: 1)
                familyRow(
                    appID: "6847166748",
                    name: "Bone & Ink",
                    subtitle: L10n.t("Chinese etymology and calligraphy studio"),
                    identifier: "settings.family.boneandink"
                )
                Text(L10n.t("Indie apps, no accounts, no subscriptions, no tracking."))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func familyRow(appID: String, name: String, subtitle: String, identifier: String) -> some View {
        Link(destination: URL(string: "https://apps.apple.com/app/id\(appID)")!) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.accent)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(identifier)
    }

    private var warningNone: some View {
        Text(L10n.t("Works offline. No network permission is used."))
            .font(.system(size: 13, weight: .regular))
            .foregroundStyle(theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func aboutRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(theme.ink)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.secondary)
        }
        .frame(minHeight: 32)
    }

    private func restore() async {
        isRestoring = true
        restoreMessage = nil
        do {
            try await model.store.restore()
            if model.store.isUnlocked {
                restoreMessage = L10n.t("Pro restored on this Apple ID.")
            } else {
                restoreMessage = L10n.t("No previous purchase found for this Apple ID.")
            }
        } catch {
            restoreMessage = mdPurchaseErrorMessage(error)
        }
        isRestoring = false
    }
}
