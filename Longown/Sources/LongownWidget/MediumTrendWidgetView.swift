import SwiftUI
import WidgetKit
import AppIntents
import LongownCore
import LongownData
import LongownUI

/// Medium widget wrapper: injects the widget-target AppIntent button only for
/// per-use rows. Per-day rows never show a `+1` that cannot change their rate.
struct WidgetMediumView: View {
    let snapshot: WidgetSnapshot

    private var theme: Theme { WidgetThemeStore.current() }

    var body: some View {
        MediumUseWidgetView(snapshot: snapshot) { item in
            Button(intent: IncrementItemUseIntent(itemID: item.id)) {
                Image(systemName: "plus.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
