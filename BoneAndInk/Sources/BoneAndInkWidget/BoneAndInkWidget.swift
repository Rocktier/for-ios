import WidgetKit
import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

private struct DailyEntry: TimelineEntry {
    let date: Date
    let glyph: Glyph?
}

/// 与 App 共用 `GlyphCatalog` 数据包与 `GlyphAggregation.dailyGlyph`，不再内嵌 15 字副本；
/// 日期口径是本地历法自然日序（`Calendar.current`），两边同日同字。
private struct Provider: TimelineProvider {
    private static let catalog: [Glyph] = {
        let loaded = (try? GlyphCatalog.load()) ?? []
        return loaded.filter(\.free)
    }()

    func placeholder(in context: Context) -> DailyEntry {
        DailyEntry(date: Date(), glyph: Self.catalog.first)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        let now = Date()
        completion(DailyEntry(date: now, glyph: GlyphAggregation.dailyGlyph(in: Self.catalog, on: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        let entry = DailyEntry(date: now, glyph: GlyphAggregation.dailyGlyph(in: Self.catalog, on: now))
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

private struct DailyGlyphWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: DailyEntry

    /// 随系统深浅模式在宣纸昼/松烟夜之间切换，与 App 的同一套主题色值对齐。
    /// 用户在 App 内手动指定的主题（与系统相反时）需要 App Group 共享，留待能力开通后接入。
    private var theme: BnInkTheme {
        colorScheme == .dark ? .midnightInk : .xuanPaper
    }

    var body: some View {
        Group {
            if let glyph = entry.glyph {
                if family == .accessoryCircular {
                    ZStack {
                        AccessoryWidgetBackground()
                        Text(glyph.fontText(for: .oracle))
                            .font(.custom("Oracular", size: 30))
                            .minimumScaleFactor(0.6)
                    }
                } else if family == .accessoryRectangular {
                    HStack(spacing: 8) {
                        Text(glyph.fontText(for: .oracle))
                            .font(.custom("Oracular", size: 32))
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(glyph.hanzi) · \(glyph.pinyin)")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Text(glyph.meaning)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                } else if family == .systemMedium {
                    HStack(spacing: 16) {
                        Text(glyph.hanzi)
                            .font(.custom("BnInkKai", size: 64))
                            .foregroundStyle(theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        VStack(alignment: .leading, spacing: 4) {
                            header
                            Text(glyph.pinyin)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(theme.cinnabar)
                            Text(glyph.meaning)
                                .font(.caption)
                                .foregroundStyle(theme.inkSecondary)
                            Spacer(minLength: 0)
                            Text("Tap to open")
                                .font(.caption2)
                                .foregroundStyle(theme.inkSecondary.opacity(0.8))
                        }
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        header
                        Spacer(minLength: 2)
                        Text(glyph.hanzi)
                            .font(.custom("BnInkKai", size: 52))
                            .foregroundStyle(theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(glyph.pinyin)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.cinnabar)
                        Text(glyph.meaning)
                            .font(.caption2)
                            .foregroundStyle(theme.inkSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    header
                    Spacer(minLength: 2)
                    Text("Bone & Ink")
                        .font(.headline)
                        .foregroundStyle(theme.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) { theme.background }
        .widgetURL(entry.glyph.flatMap { URL(string: "boneandink://glyph/\($0.id)") })
    }

    private var header: some View {
        HStack(spacing: 5) {
            Text("骨")
                .font(.custom("BnInkKai", size: 12))
                .foregroundStyle(theme.cinnabarButtonForeground)
                .frame(width: 18, height: 18)
                .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
            Text("BONE & INK")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(theme.ink)
        }
    }
}

@main
struct BoneAndInkWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BoneAndInkDailyGlyph", provider: Provider()) { entry in
            DailyGlyphWidgetView(entry: entry)
        }
        .configurationDisplayName("Glyph of the Day")
        .description("One Chinese character a day, from oracle bone to modern.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
