import Foundation

/// 从 PracticeSession 实时聚合出的统计视图。
/// 不冗余存储：进度环 / 热力图 / 趋势 / 分布一律由会话按需计算。
public enum Aggregation {
    /// 某项目累计小时数（所有会话，含正在运行）。
    public static func totalHours(
        of projectId: UUID,
        in sessions: [PracticeSession],
        at now: Date
    ) -> Double {
        sessions.filter { $0.projectId == projectId }
            .reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) } / 3600
    }

    /// 区间小时数（按会话结束时刻落入 [start, end) 判定）。
    /// `projectId` 为 nil 时统计全部项目；项目页必须传，否则「本月」会大于「累计」。
    public static func hours(
        from start: Date,
        to end: Date,
        of projectId: UUID? = nil,
        in sessions: [PracticeSession],
        at now: Date
    ) -> Double {
        sessions.filter { s in
            guard let e = s.endedAt else { return false }
            if let projectId, s.projectId != projectId { return false }
            return e >= start && e < end
        }
        .reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) } / 3600
    }

    /// 最近 days 天的每日秒数热力图，key 为当天零点（由传入 calendar 决定时区）。
    public static func heatmap(
        sessions: [PracticeSession],
        days: Int,
        calendar: Calendar,
        now: Date
    ) -> [Date: TimeInterval] {
        let today = calendar.startOfDay(for: now)
        var result: [Date: TimeInterval] = [:]
        for d in 0..<days {
            let day = calendar.date(byAdding: .day, value: -d, to: today)!
            result[day] = 0
        }
        for s in sessions {
            guard let e = s.endedAt else { continue }
            let day = calendar.startOfDay(for: e)
            if result[day] != nil {
                result[day, default: 0] += TimerEngine.totalSeconds(of: s, at: now)
            }
        }
        return result
    }

    /// 各项目时间占比（0...1），按总时长归一化。
    public static func distribution(
        sessions: [PracticeSession],
        at now: Date
    ) -> [UUID: Double] {
        let totals = sessions.reduce(into: [UUID: TimeInterval]()) { acc, s in
            acc[s.projectId, default: 0] += TimerEngine.totalSeconds(of: s, at: now)
        }
        let sum = totals.values.reduce(0, +)
        guard sum > 0 else { return [:] }
        return totals.mapValues { $0 / sum }
    }

    /// 各项目累计小时数（不是占比）。
    /// 分布图上的百分比是「相对」，用户真正想比的是「我在这件事上花了多少时间」，
    /// 所以分布行同时要拿到绝对小时数。
    public static func hoursByProject(
        sessions: [PracticeSession],
        at now: Date
    ) -> [UUID: Double] {
        sessions.reduce(into: [UUID: Double]()) { acc, s in
            acc[s.projectId, default: 0] += TimerEngine.totalSeconds(of: s, at: now) / 3600
        }
    }

    /// 最近 `days` 天窗口内的会话（含今天；`days == nil` 返回全量）。
    /// 免费版 Insights 的总览 / 趋势 / 分布共用这个窗口，口径与热力图一致。
    public static func windowedSessions(
        forLast days: Int?,
        from sessions: [PracticeSession],
        calendar: Calendar,
        now: Date
    ) -> [PracticeSession] {
        guard let days, days > 0 else { return sessions }
        let today = calendar.startOfDay(for: now)
        guard let cutoff = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return sessions }
        return sessions.filter { session in
            let day = calendar.startOfDay(for: session.endedAt ?? session.startedAt)
            return day >= cutoff && day <= today
        }
    }

    /// 活跃天数：全部会话覆盖的自然日数（≥ `minSeconds`）。
    public static func activeDays(
        sessions: [PracticeSession],
        minSeconds: TimeInterval = 60,
        calendar: Calendar,
        now: Date
    ) -> Int {
        let counted = sessions.filter { TimerEngine.totalSeconds(of: $0, at: now) >= minSeconds }
        return Set(counted.map { calendar.startOfDay(for: $0.endedAt ?? $0.startedAt) }).count
    }

    /// 最近 `days` 天里有投入的自然日数（账本口径：只数天数，不要求连续，不显示断签）。
    ///
    /// 这是「账本」口径，不是 streak：只数天数，不要求连续，也不显示断签。
    /// 窗口外与今天之后（时区/补录造成的未来日期）都不计入。
    public static func practicedDays(
        sessions: [PracticeSession],
        days: Int,
        minSeconds: TimeInterval = 60,
        calendar: Calendar,
        now: Date
    ) -> Int {
        guard days > 0 else { return 0 }
        let today = calendar.startOfDay(for: now)
        guard let cutoff = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return 0 }

        let counted = sessions.filter { session in
            TimerEngine.totalSeconds(of: session, at: now) >= minSeconds
        }
        let daySet = Set(counted.map { calendar.startOfDay(for: $0.endedAt ?? $0.startedAt) })
        return daySet.filter { $0 >= cutoff && $0 <= today }.count
    }
}

/// 本月至今 vs 上月同期。
///
/// 「同期」的定义是**同样的已过去时长**，不是同一天号。因为月长不等，
/// 拿 12 月 3 日的数据去比 11 月全月，会得出「这个月在退步」的假结论——
/// 而这款产品的前提就是记录不说谎。
public struct MonthComparison: Sendable, Equatable {
    public let thisMonth: Double
    public let lastMonth: Double

    public init(thisMonth: Double, lastMonth: Double) {
        self.thisMonth = thisMonth
        self.lastMonth = lastMonth
    }

    public var delta: Double { thisMonth - lastMonth }
}

extension Aggregation {
    /// 本月至今，与上月走过同样时长的区间对比。
    /// 只看已结束的会话（`endedAt` 落在区间内），正在跑的那段不计入——它还没有终点。
    public static func monthToDate(
        sessions: [PracticeSession],
        calendar: Calendar,
        now: Date
    ) -> MonthComparison {
        guard let thisStart = calendar.dateInterval(of: .month, for: now)?.start,
              let lastStart = calendar.date(byAdding: .month, value: -1, to: thisStart)
        else {
            return MonthComparison(thisMonth: 0, lastMonth: 0)
        }

        let elapsed = now.timeIntervalSince(thisStart)
        let lastEnd = lastStart.addingTimeInterval(max(0, elapsed))

        return MonthComparison(
            thisMonth: hours(from: thisStart, to: now, in: sessions, at: now),
            lastMonth: hours(from: lastStart, to: lastEnd, in: sessions, at: now)
        )
    }
}

// MARK: - 节律画像（1.4）

/// 一天里的四个时段。分桶按会话的 `startedAt`：用户关心的是「我几点坐下来」，
/// 而不是某段练习在第几小时结束。
public enum TimeOfDay: String, CaseIterable, Sendable, Equatable {
    case morning        // 05:00–11:59
    case afternoon      // 12:00–16:59
    case evening        // 17:00–21:59
    case lateNight      // 22:00–04:59

    public init(hour: Int) {
        switch hour {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<22: self = .evening
        default: self = .lateNight
        }
    }

    /// 界面文案（Insights 的节律句要用它），按 App 的本地化目录取值。
    public var label: String {
        switch self {
        case .morning: return String(localized: "Morning")
        case .afternoon: return String(localized: "Afternoon")
        case .evening: return String(localized: "Evening")
        case .lateNight: return String(localized: "Late night")
        }
    }
}

extension Aggregation {
    /// 最近 `days` 天按开始时刻分桶的小时数。
    ///
    /// 窗口与 `practicedDays` 同一口径（`endedAt` 落窗），只用已结束会话：
    /// 正在跑的那段还没有终点，放进来会让画像每秒微跳。
    /// 跨时段的会话整体记在开始时段——账本口径是「一次练习」，不切分钟。
    public static func hoursByTimeOfDay(
        sessions: [PracticeSession],
        days: Int,
        calendar: Calendar,
        now: Date
    ) -> [TimeOfDay: Double] {
        guard days > 0 else { return [:] }
        let today = calendar.startOfDay(for: now)
        guard let cutoff = calendar.date(byAdding: .day, value: -(days - 1), to: today),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)
        else { return [:] }

        var result: [TimeOfDay: Double] = [:]
        for session in sessions {
            guard let ended = session.endedAt, ended >= cutoff, ended < tomorrow else { continue }
            let bucket = TimeOfDay(hour: calendar.component(.hour, from: session.startedAt))
            result[bucket, default: 0] += TimerEngine.totalSeconds(of: session, at: now) / 3600
        }
        return result
    }

    /// 投入最稳定的时段。没有数据返回 nil；并列时按 Morning→Late night 的固定顺序取第一个，
    /// 保证同样的数据永远给同一句文案（否则每次刷新画像都在变，用户不会信）。
    public static func dominantTimeOfDay(
        sessions: [PracticeSession],
        days: Int,
        calendar: Calendar,
        now: Date
    ) -> TimeOfDay? {
        let hours = hoursByTimeOfDay(sessions: sessions, days: days, calendar: calendar, now: now)
        var best: (TimeOfDay, Double)?
        for slot in TimeOfDay.allCases {
            guard let value = hours[slot], value > 0 else { continue }
            if best == nil || value > best!.1 {
                best = (slot, value)
            }
        }
        return best?.0
    }
}

// MARK: - Deep Mode 承诺质量（1.4）

/// 近 N 天 Deep Mode 的兑现情况。只数账，不打分、不评判。
public struct DeepModeCommitment: Sendable, Equatable {
    public let completed: Int
    public let interrupted: Int

    public init(completed: Int, interrupted: Int) {
        self.completed = completed
        self.interrupted = interrupted
    }

    public var total: Int { completed + interrupted }

    /// 兑现比例；没有 Deep Mode 会话时为 nil（不是 0，避免「0% 兑现」的假指控）。
    public var ratio: Double? {
        total > 0 ? Double(completed) / Double(total) : nil
    }
}

extension Aggregation {
    /// 近 `days` 天已结束的 Deep Mode 会话，按 `TimerEngine.isInterrupted` 分两类。
    /// 判定沿用引擎口径（离开过 App，或实际时长不足承诺 98%），不在统计层另立一套。
    public static func deepModeCommitment(
        sessions: [PracticeSession],
        days: Int,
        calendar: Calendar,
        now: Date
    ) -> DeepModeCommitment {
        guard days > 0 else { return DeepModeCommitment(completed: 0, interrupted: 0) }
        let today = calendar.startOfDay(for: now)
        guard let cutoff = calendar.date(byAdding: .day, value: -(days - 1), to: today),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)
        else { return DeepModeCommitment(completed: 0, interrupted: 0) }

        var completed = 0
        var interrupted = 0
        for session in sessions {
            guard session.deepMode,
                  let ended = session.endedAt, ended >= cutoff, ended < tomorrow
            else { continue }
            if TimerEngine.isInterrupted(session) {
                interrupted += 1
            } else {
                completed += 1
            }
        }
        return DeepModeCommitment(completed: completed, interrupted: interrupted)
    }
}

// MARK: - 月度回顾（1.4）

/// 一个月的账本快照，给「月度回顾」用。
///
/// 口径与其它聚合一致：只看**已结束**的会话，按 `endedAt` 落月——还没结束的那段没有终点，
/// 不能算进任何一个月。
public struct MonthlyReview: Sendable, Equatable {
    public let monthStart: Date
    public let totalHours: Double
    public let activeDays: Int
    /// 当月投入最多的项目；当月没有会话时为 nil。
    public let topProjectId: UUID?
    public let topProjectHours: Double
    /// 高光焦点：当月**最长**那次会话的 focus（没有就回落到最近一次有 focus 的会话）。
    /// 选最长而不是最新：回顾要的是「这个月最投入的一段时间」，不是「最后一次记了什么」。
    public let highlightFocus: String?

    public init(
        monthStart: Date,
        totalHours: Double,
        activeDays: Int,
        topProjectId: UUID?,
        topProjectHours: Double,
        highlightFocus: String?
    ) {
        self.monthStart = monthStart
        self.totalHours = totalHours
        self.activeDays = activeDays
        self.topProjectId = topProjectId
        self.topProjectHours = topProjectHours
        self.highlightFocus = highlightFocus
    }

    public var isEmpty: Bool { totalHours <= 0 }
}

extension Aggregation {
    public static func monthlyReview(
        sessions: [PracticeSession],
        calendar: Calendar,
        now: Date
    ) -> MonthlyReview {
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: now)),
              let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart)
        else {
            return MonthlyReview(
                monthStart: now, totalHours: 0, activeDays: 0,
                topProjectId: nil, topProjectHours: 0, highlightFocus: nil
            )
        }

        let monthly = sessions.filter { session in
            guard let ended = session.endedAt else { return false }
            return ended >= monthStart && ended < monthEnd
        }

        var hoursByProject: [UUID: Double] = [:]
        var daySet: Set<Date> = []
        for session in monthly {
            let seconds = TimerEngine.totalSeconds(of: session, at: now)
            hoursByProject[session.projectId, default: 0] += seconds / 3600
            if seconds >= 60, let ended = session.endedAt {
                daySet.insert(calendar.startOfDay(for: ended))
            }
        }

        // 并列按 projectId 稳定排序，保证同一份数据永远给同一个「投入最多」。
        let top = hoursByProject
            .sorted { lhs, rhs in
                lhs.value == rhs.value ? lhs.key.uuidString < rhs.key.uuidString : lhs.value > rhs.value
            }
            .first

        let longest = monthly.max { lhs, rhs in
            let left = TimerEngine.totalSeconds(of: lhs, at: now)
            let right = TimerEngine.totalSeconds(of: rhs, at: now)
            if left == right { return lhs.startedAt < rhs.startedAt }
            return left < right
        }
        let highlight = longest?.focus?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = monthly
            .sorted { $0.startedAt > $1.startedAt }
            .compactMap { $0.focus?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }

        return MonthlyReview(
            monthStart: monthStart,
            totalHours: hoursByProject.values.reduce(0, +),
            activeDays: daySet.count,
            topProjectId: top?.key,
            topProjectHours: top?.value ?? 0,
            highlightFocus: (highlight?.isEmpty == false ? highlight : fallback)
        )
    }
}
