import Foundation

/// 展示格式化。数字一律 monospacedDigit 防抖动（HIG Motion：跳字不加动画）。
enum Format {
    /// 小时数："72.0" / "1,207"；< 100 保留一位小数。
    static func hours(_ h: Double) -> String {
        if h < 100 {
            return String(format: "%.1f", h)
        }
        return String(format: "%.0f", h)
    }

    /// 自然时长：全站唯一口径，走已译好的 `%lld min` / `%lld h %@ min`。
    /// 曾经这里输出 "2h 15m"、`shortDuration` 输出 "1 h 35 min"，同屏两套语法；
    /// 而短的那套压根没进译文目录。合并到被翻译的那一套，不新增 key。
    static func naturalDuration(hours h: Double) -> String {
        shortDuration(h * 3600)
    }

    /// 计时显示：>= 1h 为 h:mm:ss，否则 mm:ss。
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        }
        return String(format: "%02d:%02d", m, sec)
    }

    /// 倒计时：>= 60 分钟为 h:mm:ss，否则 mm:ss（告别 90:00）。
    static func countdown(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded()))
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        }
        return String(format: "%02d:%02d", m, sec)
    }

    /// 短时长："45 min" / "1 h 05 min"。
    ///
    /// 单位不是「%d + 单词」拼出来的，而是整句交给译文：中文要写成「45 分钟」，
    /// 拼接出来的前缀无法重排。英文输出不变。
    static func shortDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(max(0, seconds) / 60)
        if mins < 60 {
            return String(localized: "\(mins) min")
        }
        return String(localized: "\(mins / 60) h \(String(format: "%02d", mins % 60)) min")
    }

    /// 时间线分组头："Today" / "Yesterday" / "Nov 26"。
    static func dayStamp(_ date: Date, now: Date) -> String {
        let cal = Calendar.current
        // 相对日期是文案（"Today"/"Yesterday"），不是数字格式，需要查表；
        // 具体日期（"Nov 26"）交给 DateFormatter 按 locale 出。
        if cal.isDate(date, inSameDayAs: now) { return String(localized: "Today") }
        if let yesterday = cal.date(byAdding: .day, value: -1, to: now),
           cal.isDate(date, inSameDayAs: yesterday) { return String(localized: "Yesterday") }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }

    /// 分享海报上的日期：**绝对日期，不用 "Today"**。
    ///
    /// 海报是要被分享出去的图片，会脱离拍摄当天独立存在。之前三处调用点都传
    /// `dayStamp(Date(), now: Date())`，对一张刚生成的海报永远返回 "Today"——
    /// 一周后别人看到"TODAY"这张图，无从知道是哪天。时间线需要相对时间，
    /// 沉淀下来的记录需要绝对时间，两者不该共用一个格式器。
    static func posterStamp(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "MMM d, yyyy"
        return df.string(from: date)
    }
}
