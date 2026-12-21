import SwiftUI
import LongownCore
import LongownData

/// Widget reads only the theme id + recent entitlement from App Group — no CloudKit container.
public enum WidgetThemeStore {
    public static func current() -> Theme {
        let defaults = UserDefaults(suiteName: LongownAppGroup.id)
        let key = defaults?.string(forKey: "longown.theme.id") ?? "midnight"
        let isPro = defaults?.bool(forKey: "longown.pro") ?? false
        return Theme.resolved(Theme.clamp(key, pro: isPro))
    }
}

public struct WidgetSmallView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) { self.snapshot = snapshot }

    public var body: some View {
        let theme = WidgetThemeStore.current()
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(String(localized: "Daily Burn"))
            CostRateText(
                rate: snapshot.dailyBurn,
                currencyCode: snapshot.currencyCode,
                style: .title2.weight(.semibold)
            )
            Text("\(snapshot.activeCount) \(String(localized: "active items"))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.background)
        .foregroundStyle(theme.foreground)
        .environment(\.theme, theme)
    }
}

public struct WidgetMediumView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) { self.snapshot = snapshot }

    public var body: some View {
        let theme = WidgetThemeStore.current()
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(String(localized: "Daily Burn"))
                Spacer()
                Text(CurrencyFormat.string(snapshot.dailyBurn, code: snapshot.currencyCode))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }
            ForEach(snapshot.topItems.prefix(3)) { item in
                HStack {
                    Text(item.name).lineLimit(1)
                    Spacer()
                    Text(CurrencyFormat.string(item.dailyCost, code: item.currencyCode ?? snapshot.currencyCode))
                        .monospacedDigit()
                        .foregroundStyle(theme.accent)
                }
                .font(.caption)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.background)
        .foregroundStyle(theme.foreground)
        .environment(\.theme, theme)
    }
}

public struct WidgetLockView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) { self.snapshot = snapshot }

    public var body: some View {
        let theme = WidgetThemeStore.current()
        HStack(spacing: 8) {
            Image(systemName: "hourglass")
                .foregroundStyle(theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.topItems.first?.name ?? "Longown")
                    .font(.caption2)
                Text(CurrencyFormat.string(snapshot.topItems.first?.dailyCost ?? 0, code: snapshot.topItems.first?.currencyCode ?? snapshot.currencyCode))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(theme.background)
        .foregroundStyle(theme.foreground)
        .environment(\.theme, theme)
    }
}
