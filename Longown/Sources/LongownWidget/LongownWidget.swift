import SwiftUI
import WidgetKit
import LongownData
import LongownUI

struct LongownWidget: Widget {
    let kind = "LongownWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WidgetRoot(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Longown")
        .description("Daily cost at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

extension LongownWidget {
    struct Entry: TimelineEntry {
        let date: Date
        let snapshot: WidgetSnapshot
    }

    struct Provider: TimelineProvider {
        private var empty: WidgetSnapshot {
            WidgetSnapshot(
                activeCount: 0, dailyBurn: 0, totalHeld: 0,
                currencyCode: "USD", topItems: []
            )
        }

        func placeholder(in context: Context) -> Entry {
            Entry(date: Date(), snapshot: empty)
        }

        func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
            completion(Entry(date: Date(), snapshot: WidgetSnapshotStore.read() ?? empty))
        }

        func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
            let now = Date()
            let base = WidgetSnapshotStore.read() ?? empty
            let calendar = Calendar.current
            // 预生成当天及未来 3 天每日 00:01 的时间轴（共 4 条 ≤ 7 预算上限），
            // 用户不打开 App 也能在次日清晨看到桌面日均自动下降。
            var entries: [Entry] = [Entry(date: now, snapshot: base.recalculated(at: now, calendar: calendar))]
            let startOfToday = calendar.startOfDay(for: now)
            for offset in 1...3 {
                if let nextDay = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                   let fireDate = calendar.date(byAdding: .minute, value: 1, to: nextDay) {
                    entries.append(Entry(date: fireDate, snapshot: base.recalculated(at: fireDate, calendar: calendar)))
                }
            }
            completion(Timeline(entries: entries, policy: .atEnd))
        }
    }
}

struct WidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: WidgetSnapshot

    var body: some View {
        switch family {
        case .systemMedium: WidgetMediumView(snapshot: snapshot)
        case .accessoryRectangular: WidgetLockView(snapshot: snapshot)
        default: WidgetSmallView(snapshot: snapshot)
        }
    }
}

@main
struct LongownWidgetBundle: WidgetBundle {
    var body: some Widget {
        LongownWidget()
    }
}
