import Foundation

/// 1.7 纯逻辑：练习档案本、专注年轮、时段深度。
/// 全部只读会话，不新增存储；口径与其它聚合一致（时长用 TimerEngine.totalSeconds，
/// 窗口按 endedAt 落窗，正在跑的会话不计入历史窗口）。

// MARK: - 练习档案本（Focus Series）

/// 同一练习焦点（曲目 / 技能点）的纵向复盘。
public struct FocusSeriesPoint: Sendable, Equatable {
    public let focus: String
    public let sessionCount: Int
    public let totalHours: Double
    public let lastPracticedAt: Date
    public let latestNote: String?

    public init(focus: String, sessionCount: Int, totalHours: Double,
                lastPracticedAt: Date, latestNote: String?) {
        self.focus = focus
        self.sessionCount = sessionCount
        self.totalHours = totalHours
        self.lastPracticedAt = lastPracticedAt
        self.latestNote = latestNote
    }
}

extension Aggregation {
    /// 把某项目下非空的 `focus` 按「去空白 + 忽略大小写」聚类。
    /// 展示名取最近一次会话的写法；排序按最近练习时间倒序，并列按名称，
    /// 保证同一份数据永远给同一顺序。
    public static func focusSeries(
        for projectId: UUID,
        in sessions: [PracticeSession],
        at now: Date
    ) -> [FocusSeriesPoint] {
        struct Bucket {
            var display: String
            var latest: Date
            var count: Int
            var seconds: TimeInterval
            var latestNote: String?
            var noteAt: Date
        }

        var buckets: [String: Bucket] = [:]
        for session in sessions where session.projectId == projectId {
            guard let raw = session.focus else { continue }
            let display = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !display.isEmpty else { continue }

            let key = display
                .lowercased()
                .split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
            let activity = session.endedAt ?? session.startedAt
            let seconds = TimerEngine.totalSeconds(of: session, at: now)

            var bucket = buckets[key] ?? Bucket(
                display: display, latest: activity, count: 0,
                seconds: 0, latestNote: nil, noteAt: .distantPast
            )
            bucket.count += 1
            bucket.seconds += seconds
            if activity >= bucket.latest {
                bucket.latest = activity
                bucket.display = display
            }
            if let note = session.note?.trimmingCharacters(in: .whitespacesAndNewlines),
               !note.isEmpty, activity >= bucket.noteAt {
                bucket.latestNote = note
                bucket.noteAt = activity
            }
            buckets[key] = bucket
        }

        return buckets.values
            .sorted { lhs, rhs in
                lhs.latest == rhs.latest
                    ? lhs.display.localizedCaseInsensitiveCompare(rhs.display) == .orderedAscending
                    : lhs.latest > rhs.latest
            }
            .map { bucket in
                FocusSeriesPoint(
                    focus: bucket.display,
                    sessionCount: bucket.count,
                    totalHours: bucket.seconds / 3600,
                    lastPracticedAt: bucket.latest,
                    latestNote: bucket.latestNote
                )
            }
    }
}

// MARK: - 专注年轮（Annual Rings）

/// 年轮上的一天。全年每一天都有条目，没练就是 0，绘图不用补空洞。
public struct AnnualRingDay: Sendable, Equatable {
    public let date: Date
    public let dayOfYear: Int
    public let hours: Double

    public init(date: Date, dayOfYear: Int, hours: Double) {
        self.date = date
        self.dayOfYear = dayOfYear
        self.hours = hours
    }
}

extension Aggregation {
    /// 指定年份的逐日小时数（含闰年 366 天）。
    /// 只统计已结束会话，按 `endedAt` 落入当天；与热力图同一口径。
    public static func annualRings(
        year: Int,
        sessions: [PracticeSession],
        calendar: Calendar,
        now: Date
    ) -> [AnnualRingDay] {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let interval = calendar.dateInterval(of: .year, for: start)
        else { return [] }

        let dayCount = calendar.range(of: .day, in: .year, for: start)?.count ?? 365
        var hoursByDay: [Date: TimeInterval] = [:]
        for session in sessions {
            guard let ended = session.endedAt,
                  ended >= interval.start, ended < interval.end
            else { continue }
            let day = calendar.startOfDay(for: ended)
            hoursByDay[day, default: 0] += TimerEngine.totalSeconds(of: session, at: now)
        }

        return (0..<dayCount).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: interval.start) else {
                return nil
            }
            return AnnualRingDay(
                date: day,
                dayOfYear: offset + 1,
                hours: (hoursByDay[day] ?? 0) / 3600
            )
        }
    }
}

// MARK: - 时段深度（Depth by Time of Day）

/// 一个时段的实证画像：平均单次时长 + Deep Mode 兑现。
public struct TimeOfDayDepth: Sendable, Equatable {
    public let sessionCount: Int
    public let averageMinutes: Double
    public let deepModeCommitment: DeepModeCommitment

    public init(sessionCount: Int, averageMinutes: Double,
                deepModeCommitment: DeepModeCommitment) {
        self.sessionCount = sessionCount
        self.averageMinutes = averageMinutes
        self.deepModeCommitment = deepModeCommitment
    }
}

extension Aggregation {
    /// 近 `days` 天按开始时段统计平均单次时长与 Deep Mode 兑现率。
    /// 四个时段总是全部返回（没数据的时段 sessionCount = 0、ratio = nil），
    /// 避免 UI 因缺 key 出现跳动。
    public static func timeOfDayDepth(
        sessions: [PracticeSession],
        days: Int,
        calendar: Calendar,
        now: Date
    ) -> [TimeOfDay: TimeOfDayDepth] {
        var totals: [TimeOfDay: (seconds: TimeInterval, count: Int)] = [:]
        var completed: [TimeOfDay: Int] = [:]
        var interrupted: [TimeOfDay: Int] = [:]

        let today = calendar.startOfDay(for: now)
        let cutoff = days > 0
            ? calendar.date(byAdding: .day, value: -(days - 1), to: today)
            : nil
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)

        if let cutoff, let tomorrow {
            for session in sessions {
                guard let ended = session.endedAt, ended >= cutoff, ended < tomorrow else { continue }
                let bucket = TimeOfDay(hour: calendar.component(.hour, from: session.startedAt))
                let seconds = TimerEngine.totalSeconds(of: session, at: now)
                let acc = totals[bucket] ?? (0, 0)
                totals[bucket] = (acc.seconds + seconds, acc.count + 1)
                guard session.deepMode else { continue }
                if TimerEngine.isInterrupted(session) {
                    interrupted[bucket, default: 0] += 1
                } else {
                    completed[bucket, default: 0] += 1
                }
            }
        }

        var result: [TimeOfDay: TimeOfDayDepth] = [:]
        for slot in TimeOfDay.allCases {
            let acc = totals[slot] ?? (0, 0)
            let average = acc.count > 0 ? (acc.seconds / 60) / Double(acc.count) : 0
            result[slot] = TimeOfDayDepth(
                sessionCount: acc.count,
                averageMinutes: average,
                deepModeCommitment: DeepModeCommitment(
                    completed: completed[slot] ?? 0,
                    interrupted: interrupted[slot] ?? 0
                )
            )
        }
        return result
    }
}

// MARK: - 诚实证据卡（Master Receipt / Evidence Card）

/// 分享用「总账」：所有数字都从会话实时聚合，不估算、不取整、不美化。
/// - totalHours：全部会话累计小时（含正在运行的那一段，与 App 其它总时长同口径）。
/// - deepModeSessions：已结束的 Deep Mode 会话数；正在跑的那次承诺还没有结果，不计入。
/// - unbrokenDeepSessions：其中未中断（`TimerEngine.isInterrupted == false`）的次数。
/// - longestSessionSeconds：最长单次会话（含运行中的当前段）。
public struct EvidenceCard: Sendable, Equatable {
    public let totalHours: Double
    public let sessionCount: Int
    public let deepModeSessions: Int
    public let unbrokenDeepSessions: Int
    public let longestSessionSeconds: TimeInterval
    public let hoursTo100: Double
    public let hoursTo1000: Double

    public init(
        totalHours: Double,
        sessionCount: Int,
        deepModeSessions: Int,
        unbrokenDeepSessions: Int,
        longestSessionSeconds: TimeInterval,
        hoursTo100: Double,
        hoursTo1000: Double
    ) {
        self.totalHours = totalHours
        self.sessionCount = sessionCount
        self.deepModeSessions = deepModeSessions
        self.unbrokenDeepSessions = unbrokenDeepSessions
        self.longestSessionSeconds = longestSessionSeconds
        self.hoursTo100 = hoursTo100
        self.hoursTo1000 = hoursTo1000
    }

    /// 未中断的 Deep Mode 占比；没有 Deep Mode 会话时为 nil（不写 0%，避免假指控）。
    public var unbrokenFocusRatio: Double? {
        deepModeSessions > 0 ? Double(unbrokenDeepSessions) / Double(deepModeSessions) : nil
    }

    public var reached100: Bool { totalHours >= 100 }
    public var reached1000: Bool { totalHours >= 1000 }
}

extension Aggregation {
    public static func evidenceCard(
        sessions: [PracticeSession],
        at now: Date
    ) -> EvidenceCard {
        var totalSeconds: TimeInterval = 0
        var longest: TimeInterval = 0
        var deepCount = 0
        var unbroken = 0

        for session in sessions {
            let seconds = max(0, TimerEngine.totalSeconds(of: session, at: now))
            totalSeconds += seconds
            if seconds > longest { longest = seconds }
            guard session.deepMode, session.endedAt != nil else { continue }
            deepCount += 1
            if !TimerEngine.isInterrupted(session) { unbroken += 1 }
        }

        let hours = totalSeconds / 3600
        return EvidenceCard(
            totalHours: hours,
            sessionCount: sessions.count,
            deepModeSessions: deepCount,
            unbrokenDeepSessions: unbroken,
            longestSessionSeconds: longest,
            hoursTo100: max(0, 100 - hours),
            hoursTo1000: max(0, 1000 - hours)
        )
    }
}
