import WidgetKit
import SwiftUI
import DeeplogData
import DeeplogUI

/// 桌面小组件（1.2：小 / 中 / 大 三尺寸）。
/// 只读 App 写入的 WidgetSnapshot 字段级快照（App Group），不在扩展里重新聚合。
///
/// 尺寸分工：
/// - 小：当前项目 + 今日分钟（一眼看到今天有没有动）
/// - 中：今日 + 近 7 天柱 + 「Start」一键开练（四步压成一步，本批单位收益最高）
/// - 大：项目进度环 + 最近三条记录（复利看得见）
struct DeeplogWidget: Widget {
    let kind: String = "DeeplogWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Deeplog")
        .description("Today, this week, and the hours behind what you're becoming.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular,
        ])
    }
}

// SimpleEntry 与三尺寸视图都在 Sources/DeeplogShared/WidgetViews.swift：
// 那个目录同时被 App 和扩展编译，单元测试才能借 App 渲染组件出图。
// 这里只留「注册组件」这件事。

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
        completion(loadEntry() ?? SimpleEntry(date: Date(), snapshot: .preview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        // App 每次会话变化都会 reloadAllTimelines；兜底每 30 分钟刷新一次
        let entry = loadEntry() ?? SimpleEntry(date: Date(), snapshot: nil)
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(1800))))
    }

    private func loadEntry() -> SimpleEntry? {
        guard let defaults = UserDefaults(suiteName: "group.com.rocktier.deeplog"),
              let data = defaults.data(forKey: "widgetSnapshot"),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return SimpleEntry(date: Date(), snapshot: snapshot)
    }
}
