import SwiftUI
import LongownCore

public struct SettingsView: View {
    @Environment(\.theme) private var theme

    private let themeID: String
    private let currencyCode: String
    private let isPro: Bool
    private let notificationsEnabled: Bool
    private let onTheme: (String) -> Void
    private let onCurrency: (String) -> Void
    private let onToggleNotifications: ((Bool) -> Void)?
    private let onExportCSV: () -> Void
    private let onExportJSON: () -> Void
    private let onImportJSON: (() -> Void)?
    private let onExportPDF: () -> Void
    private let onPro: () -> Void
    private let onReplayOnboarding: (() -> Void)?
    @State private var showingThemePicker = false
    @State private var pendingProPaywall = false

    public init(
        themeID: String,
        currencyCode: String,
        isPro: Bool,
        notificationsEnabled: Bool = false,
        onTheme: @escaping (String) -> Void,
        onCurrency: @escaping (String) -> Void,
        onToggleNotifications: ((Bool) -> Void)? = nil,
        onExportCSV: @escaping () -> Void,
        onExportJSON: @escaping () -> Void,
        onImportJSON: (() -> Void)? = nil,
        onExportPDF: @escaping () -> Void,
        onPro: @escaping () -> Void,
        onReplayOnboarding: (() -> Void)? = nil
    ) {
        self.themeID = themeID
        self.currencyCode = currencyCode
        self.isPro = isPro
        self.notificationsEnabled = notificationsEnabled
        self.onTheme = onTheme
        self.onCurrency = onCurrency
        self.onToggleNotifications = onToggleNotifications
        self.onExportCSV = onExportCSV
        self.onExportJSON = onExportJSON
        self.onImportJSON = onImportJSON
        self.onExportPDF = onExportPDF
        self.onPro = onPro
        self.onReplayOnboarding = onReplayOnboarding
    }

    public var body: some View {
        Form {
                Section {
                    Button { showingThemePicker = true } label: {
                        HStack(spacing: 10) {
                            Text(String(localized: "Theme"))
                                .foregroundStyle(.primary)
                            Spacer()
                            ThemeSwatches(theme: Theme.resolved(themeID))
                            Text(Theme.resolved(themeID).name)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(rowBackground)
                    .accessibilityIdentifier("settings.theme")
                    Picker(String(localized: "Default Currency"), selection: Binding(
                        get: { currencyCode },
                        set: { onCurrency($0) }
                    )) {
                        ForEach(CurrencyFormat.supportedCodes, id: \.self) { Text($0).tag($0) }
                    }
                    .listRowBackground(rowBackground)
                    #if os(iOS)
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Text(String(localized: "Language"))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(Self.currentLanguageName)
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.up.forward")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .listRowBackground(rowBackground)
                    .accessibilityIdentifier("settings.language")
                    #endif
                } header: {
                    SectionTitle(String(localized: "Appearance"))
                }
                .sheet(isPresented: $showingThemePicker, onDismiss: {
                    if pendingProPaywall {
                        pendingProPaywall = false
                        onPro()
                    }
                }) {
                    ThemePickerSheet(selectedID: themeID, isPro: isPro, onLocked: {
                        pendingProPaywall = true
                    }) { id in
                        onTheme(id)
                    }
                    .applyTheme(theme)
                }

                if let onToggleNotifications {
                    Section {
                        Toggle(
                            String(localized: "Milestone Reminders"),
                            isOn: Binding(
                                get: { notificationsEnabled },
                                set: { onToggleNotifications($0) }
                            )
                        )
                        .listRowBackground(rowBackground)
                        .accessibilityIdentifier("settings.notifications")
                    } header: {
                        SectionTitle(String(localized: "Reminders"))
                    } footer: {
                        Text(String(localized: "On-device reminders when an item crosses a cost milestone, anniversary, or 7-day cooling-off."))
                    }
                }

                Section {
                    Button { onExportCSV() } label: {
                        Label(String(localized: "Export CSV"), systemImage: "square.and.arrow.up")
                    }
                    .listRowBackground(rowBackground)
                    Button { onExportJSON() } label: {
                        Label(String(localized: "Export JSON Backup"), systemImage: "externaldrive")
                    }
                    .listRowBackground(rowBackground)
                    if let onImportJSON {
                        Button { onImportJSON() } label: {
                            Label(String(localized: "Import JSON Backup"), systemImage: "square.and.arrow.down")
                        }
                        .listRowBackground(rowBackground)
                        .accessibilityIdentifier("settings.import.json")
                    }
                    Button { onExportPDF() } label: {
                        HStack {
                            Label(String(localized: "Export PDF Inventory"), systemImage: "doc.text")
                            Spacer()
                            if !isPro {
                                Image(systemName: "lock.fill")
                                    .font(.footnote)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .listRowBackground(rowBackground)
                    .accessibilityIdentifier("settings.export.pdf")
                    if let onReplayOnboarding {
                        Button { onReplayOnboarding() } label: {
                            Label(String(localized: "Replay Onboarding"), systemImage: "arrow.counterclockwise")
                        }
                        .listRowBackground(rowBackground)
                        .accessibilityIdentifier("settings.replayOnboarding")
                    }
                } header: {
                    SectionTitle(String(localized: "Data"))
                } footer: {
                    Text(String(localized: "Private by default: data stays on device and in your private iCloud container."))
                }

                Section {
                    if isPro {
                        Label(String(localized: "Pro unlocked"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(theme.accentText)
                            .listRowBackground(rowBackground)
                    } else {
                        Button { onPro() } label: {
                            Label(String(localized: "Unlock Pro — one-time"), systemImage: "sparkles")
                        }
                        .listRowBackground(rowBackground)
                        .accessibilityIdentifier("settings.pro")
                    }
                } header: {
                    SectionTitle(String(localized: "Longown Pro"))
                }

                RocktierFamilyCard()
            }
            .scrollContentBackground(.hidden)
            .background(theme.background.ignoresSafeArea())
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if theme.appearance == .dark {
            theme.background.overlay(theme.foreground.opacity(0.05))
        } else {
            Color.white.opacity(0.78)
        }
    }

    /// `localizedString(forLanguageCode:)` collapses Simplified and Traditional
    /// Chinese into one label; resolve the script/region explicitly instead.
    private static var currentLanguageName: String {
        let locale = Locale.current
        let code = locale.language.languageCode?.identifier ?? "en"
        if code == "zh" {
            let script = locale.language.script?.identifier
            let region = locale.region?.identifier
            let isTraditional = script == "Hant" || ["TW", "HK", "MO"].contains(region ?? "")
            let identifier = isTraditional ? "zh-Hant" : "zh-Hans"
            return locale.localizedString(forIdentifier: identifier)
                ?? locale.localizedString(forLanguageCode: code)
                ?? "中文"
        }
        return locale.localizedString(forLanguageCode: code) ?? "English"
    }
}

public struct RocktierFamilyCard: View {
    @Environment(\.theme) private var theme

    public init() {}

    public var body: some View {
        Section {
            row(
                title: String(localized: "Deeplog"),
                subtitle: String(localized: "Offline deep-focus timer with real-time soundscapes"),
                id: "6840284722",
                identifier: "settings.family.deeplog"
            )
            row(
                title: String(localized: "md4ai"),
                subtitle: String(localized: "Private on-device redaction before you paste into AI"),
                id: "6852696109",
                identifier: "settings.family.md4ai"
            )
            row(
                title: String(localized: "Bone & Ink"),
                subtitle: String(localized: "Chinese etymology and calligraphy studio"),
                id: "6847166748",
                identifier: "settings.family.boneandink"
            )
        } header: {
            SectionTitle(String(localized: "More from Rocktier"))
        } footer: {
            Text(String(localized: "Indie apps, no accounts, no subscriptions, no tracking."))
        }
    }

    private func row(title: String, subtitle: String, id: String, identifier: String) -> some View {
        Link(destination: URL(string: "https://apps.apple.com/app/id\(id)")!) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.forward.app")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accentText)
            }
            .contentShape(Rectangle())
        }
        .listRowBackground(rowBackground)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if theme.appearance == .dark {
            theme.background.overlay(theme.foreground.opacity(0.05))
        } else {
            Color.white.opacity(0.78)
        }
    }
}

private struct ThemeSwatches: View {
    let theme: Theme

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(theme.background)
                .frame(width: 16, height: 16)
                .overlay(Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
            Circle()
                .fill(theme.accent)
                .frame(width: 16, height: 16)
        }
        .accessibilityHidden(true)
    }
}

private struct ThemePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let selectedID: String
    /// 不给默认值：默认 `true` 正是这个门控能长期假到没人发现的原因——
    /// 调用方漏传就等于全套主题白送。
    let isPro: Bool
    var onLocked: (() -> Void)? = nil
    let onSelect: (String) -> Void

    var body: some View {
        NavigationStack {
            List(Theme.all) { item in
                Button {
                    if item.isPro && !isPro {
                        // 先登记待弹付费墙再收起本页，由宿主的 onDismiss 触发，无硬睡眠竞态。
                        onLocked?()
                        dismiss()
                        return
                    }
                    onSelect(item.id)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        ThemeSwatches(theme: item)
                        Text(item.name)
                            .foregroundStyle(.primary)
                        Spacer()
                        if item.isPro && !isPro {
                            // 不加 accessibilityLabel：`lock.fill` 由系统读成当地语言的
                            // "Locked"，自己写一句就要为 10 个 .lproj 补键。
                            Image(systemName: "lock.fill")
                                .font(.footnote)
                                .foregroundStyle(.tertiary)
                        } else if item.id == selectedID {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(theme.accentText)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(theme.background.overlay(theme.foreground.opacity(0.035)))
                .accessibilityIdentifier("settings.theme.\(item.id)")
            }
            .scrollContentBackground(.hidden)
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(String(localized: "Theme"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Close")) { dismiss() }
                }
            }
        }
    }
}
