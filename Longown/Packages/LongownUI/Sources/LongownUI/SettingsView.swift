import SwiftUI

public struct SettingsView: View {
    @Environment(\.theme) private var theme

    private let themeID: String
    private let currencyCode: String
    private let isPro: Bool
    private let onTheme: (String) -> Void
    private let onCurrency: (String) -> Void
    private let onExportCSV: () -> Void
    private let onExportJSON: () -> Void
    private let onExportPDF: () -> Void
    private let onPro: () -> Void
    private let onProThemeLocked: (() -> Void)?
    @State private var showingThemePicker = false

    private static let currencies = [
        "USD", "EUR", "GBP", "JPY", "KRW", "CNY", "HKD", "TWD", "SGD",
        "AUD", "CAD", "VND", "THB", "MYR", "IDR", "BRL", "AED", "SAR", "CHF",
    ]

    public init(
        themeID: String,
        currencyCode: String,
        isPro: Bool,
        onTheme: @escaping (String) -> Void,
        onCurrency: @escaping (String) -> Void,
        onExportCSV: @escaping () -> Void,
        onExportJSON: @escaping () -> Void,
        onExportPDF: @escaping () -> Void,
        onPro: @escaping () -> Void,
        onProThemeLocked: (() -> Void)? = nil
    ) {
        self.themeID = themeID
        self.currencyCode = currencyCode
        self.isPro = isPro
        self.onTheme = onTheme
        self.onCurrency = onCurrency
        self.onExportCSV = onExportCSV
        self.onExportJSON = onExportJSON
        self.onExportPDF = onExportPDF
        self.onPro = onPro
        self.onProThemeLocked = onProThemeLocked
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
                    .accessibilityIdentifier("settings.theme")
                    Picker(String(localized: "Default Currency"), selection: Binding(
                        get: { currencyCode },
                        set: { onCurrency($0) }
                    )) {
                        ForEach(Self.currencies, id: \.self) { Text($0).tag($0) }
                    }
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
                            Text(Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "en") ?? String(localized: "English"))
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.up.forward")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .accessibilityIdentifier("settings.language")
                    #endif
                } header: {
                    SectionTitle(String(localized: "Appearance"))
                }
                .sheet(isPresented: $showingThemePicker) {
                    ThemePickerSheet(selectedID: themeID, isPro: isPro, onLocked: onProThemeLocked) { id in
                        onTheme(id)
                    }
                    .applyTheme(theme)
                }

                Section {
                    Button { onExportCSV() } label: {
                        Label(String(localized: "Export CSV"), systemImage: "square.and.arrow.up")
                    }
                    Button { onExportJSON() } label: {
                        Label(String(localized: "Export JSON Backup"), systemImage: "externaldrive")
                    }
                    Button { onExportPDF() } label: {
                        Label(String(localized: "Export PDF Inventory"), systemImage: "doc.text")
                    }
                    .accessibilityIdentifier("settings.export.pdf")
                } header: {
                    SectionTitle(String(localized: "Data"))
                } footer: {
                    Text(String(localized: "Private by default: data stays on device and in your private iCloud container."))
                }

                Section {
                    if isPro {
                        Label(String(localized: "Pro unlocked"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(theme.accent)
                    } else {
                        Button { onPro() } label: {
                            Label(String(localized: "Unlock Pro — one-time"), systemImage: "sparkles")
                        }
                        .accessibilityIdentifier("settings.pro")
                    }
                } header: {
                    SectionTitle(String(localized: "Longown Pro"))
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background.ignoresSafeArea())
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
                        // 先收掉这层再报付费墙：付费墙挂在上一层 presenter 上，
                        // 主题选择器还盖着的时候它是被静默丢弃的那一个。
                        dismiss()
                        onLocked?()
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
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
