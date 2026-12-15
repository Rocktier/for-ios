import WidgetKit
import SwiftUI

private struct GlyphInfo: Identifiable {
    let id: String
    let hanzi: String
    let pinyin: String
    let meaning: String
}

/// 与 app 的 `GlyphAggregation.dailyGlyph` 保持一致：按 id 排序后按 UTC 日序取模。
private let freeGlyphs: [GlyphInfo] = [
    .init(id: "chuan", hanzi: "川", pinyin: "chuān", meaning: "River · Stream"),
    .init(id: "feng", hanzi: "风", pinyin: "fēng", meaning: "Wind"),
    .init(id: "huo", hanzi: "火", pinyin: "huǒ", meaning: "Fire"),
    .init(id: "lin", hanzi: "林", pinyin: "lín", meaning: "Forest · Grove"),
    .init(id: "mu", hanzi: "木", pinyin: "mù", meaning: "Tree · Wood"),
    .init(id: "ri", hanzi: "日", pinyin: "rì", meaning: "Sun · Day"),
    .init(id: "sen", hanzi: "森", pinyin: "sēn", meaning: "Deep Forest"),
    .init(id: "shan", hanzi: "山", pinyin: "shān", meaning: "Mountain"),
    .init(id: "shi", hanzi: "石", pinyin: "shí", meaning: "Stone · Rock"),
    .init(id: "shui", hanzi: "水", pinyin: "shuǐ", meaning: "Water"),
    .init(id: "tu", hanzi: "土", pinyin: "tǔ", meaning: "Earth · Soil"),
    .init(id: "xing", hanzi: "星", pinyin: "xīng", meaning: "Star"),
    .init(id: "yu", hanzi: "雨", pinyin: "yǔ", meaning: "Rain"),
    .init(id: "yue", hanzi: "月", pinyin: "yuè", meaning: "Moon · Month"),
    .init(id: "yun", hanzi: "云", pinyin: "yún", meaning: "Cloud")
]

private func dailyGlyph(on date: Date) -> GlyphInfo {
    let day = Int(Calendar.current.startOfDay(for: date).timeIntervalSince1970 / 86_400)
    return freeGlyphs[abs(day) % freeGlyphs.count]
}

private struct DailyEntry: TimelineEntry {
    let date: Date
    let glyph: GlyphInfo
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DailyEntry {
        DailyEntry(date: Date(), glyph: freeGlyphs[5])
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        completion(DailyEntry(date: Date(), glyph: dailyGlyph(on: Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        let entry = DailyEntry(date: now, glyph: dailyGlyph(on: now))
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

private struct DailyGlyphWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyEntry

    private let paper = Color(red: 0.969, green: 0.953, blue: 0.918)
    private let ink = Color(red: 0.110, green: 0.106, blue: 0.094)
    private let secondary = Color(red: 0.357, green: 0.341, blue: 0.310)
    private let cinnabar = Color(red: 0.698, green: 0.227, blue: 0.165)

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack(spacing: 16) {
                    Text(entry.glyph.hanzi)
                        .font(.system(size: 64, weight: .light, design: .serif))
                        .foregroundStyle(ink)
                    VStack(alignment: .leading, spacing: 4) {
                        header
                        Text(entry.glyph.pinyin)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(cinnabar)
                        Text(entry.glyph.meaning)
                            .font(.caption)
                            .foregroundStyle(secondary)
                        Spacer(minLength: 0)
                        Text("Tap to open")
                            .font(.caption2)
                            .foregroundStyle(secondary.opacity(0.8))
                    }
                    Spacer(minLength: 0)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    header
                    Spacer(minLength: 2)
                    Text(entry.glyph.hanzi)
                        .font(.system(size: 52, weight: .light, design: .serif))
                        .foregroundStyle(ink)
                    Text(entry.glyph.pinyin)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(cinnabar)
                    Text(entry.glyph.meaning)
                        .font(.caption2)
                        .foregroundStyle(secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) { paper }
        .widgetURL(URL(string: "boneandink://glyph/\(entry.glyph.id)"))
    }

    private var header: some View {
        HStack(spacing: 5) {
            Text("骨")
                .font(.system(size: 10, weight: .semibold, design: .serif))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(cinnabar, in: RoundedRectangle(cornerRadius: 4))
            Text("BONE & INK")
                .font(.system(size: 9, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(ink)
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
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
