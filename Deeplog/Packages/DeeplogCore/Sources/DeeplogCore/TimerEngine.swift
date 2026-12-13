import Foundation

/// 绝对时间戳计时核心。不依赖前台每秒累加，切后台/锁屏/杀进程/跨时区后
/// 重新打开一律按 now 与 lastResumedAt 的差值精确还原真实时长。
public enum TimerEngine {
    /// 会话在给定时刻的总秒数。
    public static func totalSeconds(of session: PracticeSession, at now: Date) -> TimeInterval {
        let running = session.lastResumedAt.map { now.timeIntervalSince($0) } ?? 0
        // 系统时钟被用户回拨时，运行段可能为负，钳制为 0。
        return session.accumulatedSeconds + max(0, running)
    }

    /// 开始（或恢复）计时。
    public static func start(_ session: inout PracticeSession, at now: Date) {
        session.lastResumedAt = now
    }

    /// 暂停：把当前运行段并入累计，清除运行标记。
    public static func pause(_ session: inout PracticeSession, at now: Date) {
        if let resumed = session.lastResumedAt {
            session.accumulatedSeconds += max(0, now.timeIntervalSince(resumed))
            session.lastResumedAt = nil
        }
    }

    /// 结束：同暂停，并标记结束时刻。
    public static func end(_ session: inout PracticeSession, at now: Date) {
        pause(&session, at: now)
        session.endedAt = now
    }

    /// App 回到前台时的恢复扫描：返回所有会话按 now 求值的当前总秒数。
    public static func restoreTotals(
        of sessions: [PracticeSession],
        at now: Date
    ) -> [UUID: TimeInterval] {
        Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, totalSeconds(of: $0, at: now)) })
    }

    // MARK: - Deep Mode 承诺

    /// Deep Mode 的承诺结束时刻（startedAt + plannedMinutes）。
    /// 用墙上时钟而不是累计秒数：承诺是「从几点练到几点」，和暂停无关。
    /// 非 Deep Mode 或时长非法时返回 nil。
    public static func deepModeDeadline(of session: PracticeSession) -> Date? {
        guard session.deepMode, let minutes = session.plannedMinutes, minutes > 0 else { return nil }
        return session.startedAt.addingTimeInterval(TimeInterval(minutes) * 60)
    }

    /// 到点收尾时刻：now 已越过承诺时刻则返回承诺时刻，否则 nil。
    /// 调用方据此以「承诺时刻」结束会话——超时部分不记，避免用户放下手机后数字虚高。
    public static func autoFinishDate(of session: PracticeSession, at now: Date) -> Date? {
        guard let deadline = deepModeDeadline(of: session) else { return nil }
        guard now >= deadline else { return nil }
        // 承诺时刻可能早于当前运行段起点（例如中途暂停后很晚才恢复）：
        // 结束时刻不能早于运行段起点，否则会算出负时长。
        return max(deadline, session.lastResumedAt ?? deadline)
    }

    /// 中断判定：Deep Mode 中曾离开过 App，即视为中断。
    /// 事实字段 leftAppAt 优先；老数据没有该字段时，退化为「没练满承诺时长」的近似推断。
    public static func isInterrupted(_ session: PracticeSession) -> Bool {
        guard session.deepMode else { return false }
        if session.leftAppAt != nil { return true }
        guard let planned = session.plannedMinutes, planned > 0 else { return false }
        return session.accumulatedSeconds < Double(planned) * 60 * 0.98
    }
}
