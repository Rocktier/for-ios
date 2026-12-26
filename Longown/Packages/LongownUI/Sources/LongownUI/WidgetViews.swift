import SwiftUI
import WidgetKit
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
                size: 22
            )
            Text("\(snapshot.activeCount) \(String(localized: "active items"))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .containerBackground(theme.background, for: .widget)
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
                .foregroundStyle(theme.accentText)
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
        .containerBackground(theme.background, for: .widget)
        .foregroundStyle(theme.foreground)
        .environment(\.theme, theme)
    }
}

/// Medium widget: daily burn header + the top two items. Only per-use items get
/// the interactive `+1` control (per-day rates ignore usageCount). The whole
/// layout is compact enough for the 141pt systemMedium height even when two
/// per-use rows each carry a 44pt hit target.
public struct MediumUseWidgetView<IncrementButton: View>: View {
    public static var visibleItemLimit: Int { 2 }

    private let snapshot: WidgetSnapshot
    private let incrementButton: (WidgetItemSnapshot) -> IncrementButton

    public init(
        snapshot: WidgetSnapshot,
        @ViewBuilder incrementButton: @escaping (WidgetItemSnapshot) -> IncrementButton
    ) {
        self.snapshot = snapshot
        self.incrementButton = incrementButton
    }

    public var body: some View {
        let theme = WidgetThemeStore.current()
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "Daily Burn"))
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(theme.foreground.opacity(0.5))
                Spacer(minLength: 4)
                Text(CurrencyFormat.string(snapshot.dailyBurn, code: snapshot.currencyCode))
                    .font(.headline.weight(.semibold))
                    .monospacedDigit()
            }
            ForEach(Array(snapshot.topItems.prefix(Self.visibleItemLimit))) { item in
                HStack(spacing: 4) {
                    Text(item.name)
                        .font(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Text(CurrencyFormat.string(item.dailyCost, code: item.currencyCode ?? snapshot.currencyCode))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(theme.accentText)
                    if item.supportsUseIncrement {
                        incrementButton(item)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .containerBackground(theme.background, for: .widget)
        .foregroundStyle(theme.foreground)
        .environment(\.theme, theme)
    }
}
