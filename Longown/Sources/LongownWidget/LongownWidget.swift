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
            let entry = Entry(date: Date(), snapshot: WidgetSnapshotStore.read() ?? empty)
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(300))))
        }
    }
}

struct WidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: WidgetSnapshot

    var body: some View {
        switch family {
        case .systemMedium: MediumUseWidgetView(snapshot: snapshot)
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
