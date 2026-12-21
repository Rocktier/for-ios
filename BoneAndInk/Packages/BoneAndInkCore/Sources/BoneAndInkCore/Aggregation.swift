import Foundation

/// 目录级纯逻辑：今日一字、类目计数、解锁进度。
/// 无状态、无 IO——数据从 BoneAndInkData 注入。
public enum GlyphAggregation {

    /// 今日一字：对给定候选集做按天确定性轮转（同一自然日必得同一字；
    /// Widget 与 App 在同一台设备上共用 `Calendar.current`，同日同字）。
    /// 日序按本地历法的自然日差计算，不用 `timeIntervalSince1970 / 86_400`——
    /// 夏令时 23/25 小时日会让整除结果重复或跳号。
    public static func dailyGlyph(in glyphs: [Glyph], on date: Date, calendar: Calendar = .current) -> Glyph? {
        guard !glyphs.isEmpty else { return nil }
        let day = calendarDayIndex(for: date, calendar: calendar)
        let sorted = glyphs.sorted { $0.id < $1.id }   // 与输入顺序无关
        return sorted[abs(day) % sorted.count]
    }

    /// 本地历法自然日序号：以本地时区的 1970-01-01 为零点按公历日差计数。
    public static func calendarDayIndex(for date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let epoch = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        return calendar.dateComponents([.day], from: epoch, to: start).day ?? 0
    }

    /// 某主题的字数（Bento 卡右上角计数）。
    public static func count(in glyphs: [Glyph], category: GlyphCategory) -> Int {
        glyphs.lazy.filter { $0.category == category }.count
    }

    /// 全主题计数（保持 Bento 展示顺序）。
    public static func countsByCategory(in glyphs: [Glyph]) -> [GlyphCategory: Int] {
        var result: [GlyphCategory: Int] = [:]
        for c in GlyphCategory.allCases { result[c] = count(in: glyphs, category: c) }
        return result
    }

    /// 免费可见字数 / 总字数（`15 of 80 characters free` 状态行）。
    public static func freeCount(in glyphs: [Glyph]) -> Int {
        glyphs.lazy.filter(\.free).count
    }

    /// 解锁进度比例（0...1，Pro 已解锁时为 1）。
    public static func progress(unlockedCount: Int, in glyphs: [Glyph]) -> Double {
        guard !glyphs.isEmpty else { return 0 }
        return min(1, Double(unlockedCount) / Double(glyphs.count))
    }
}
