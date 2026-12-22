import SwiftUI
import WidgetKit
import AppIntents
import LongownCore
import LongownData
import LongownUI

/// Medium widget with a `+1` quick-use button per item. Kept in the widget
/// target so the AppIntent stays in the extension process.
struct MediumUseWidgetView: View {
    let snapshot: WidgetSnapshot

    private var theme: Theme { WidgetThemeStore.current() }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(String(localized: "Daily Burn"))
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(theme.foreground.opacity(0.5))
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
                        .foregroundStyle(theme.accentText)
                    Button(intent: IncrementItemUseIntent(itemID: item.id)) {
                        Image(systemName: "plus.circle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.accentText)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .font(.caption)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(theme.background)
        .foregroundStyle(theme.foreground)
    }
}
