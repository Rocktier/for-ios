import Foundation
import DeeplogCore

print("Running DeeplogCore tests...")

// MARK: - Models

do {
    print("[Models]")
    let p = Project(
        id: UUID(), title: "写作", targetHours: nil,
        accentKey: "sage", sortOrder: 0, isArchived: false, createdAt: Date()
    )
    TestRunner.check(p.targetHours == nil, "纯累计模式 targetHours 为 nil")
    TestRunner.check(p.goal == nil, "未设置 goal 时为 nil（Home 隐藏副标题）")

    // goal 往返：用户自定义目标随项目编码解码
    let withGoal = Project(
        id: UUID(), title: "钢琴", goal: "Play Chopin's Nocturnes",
        targetHours: 100, accentKey: "sage", sortOrder: 0,
        isArchived: false, createdAt: Date()
    )
    do {
        let data = try JSONEncoder().encode(withGoal)
        let decoded = try JSONDecoder().decode(Project.self, from: data)
        TestRunner.check(decoded.goal == "Play Chopin's Nocturnes", "Project goal Codable 往返")
    } catch {
        TestRunner.check(false, "Project goal 编解码抛错: \(error)")
    }

    // 会话焦点 + Deep Mode 字段：Codable 往返与默认值
    TestRunner.check(
        PracticeSession(projectId: UUID()).deepMode == false,
        "普通会话 deepMode 默认 false"
    )
    let withFocus = PracticeSession(
        id: UUID(), projectId: UUID(), startedAt: Date(), endedAt: nil,
        accumulatedSeconds: 0, lastResumedAt: nil,
        note: nil, focus: "Nocturne bars 1–24",
        deepMode: true, plannedMinutes: 45, createdAt: Date()
    )
    do {
        let data = try JSONEncoder().encode(withFocus)
        let decoded = try JSONDecoder().decode(PracticeSession.self, from: data)
        TestRunner.check(decoded.focus == "Nocturne bars 1–24", "Session focus Codable 往返")
        TestRunner.check(decoded.deepMode == true, "Session deepMode Codable 往返")
        TestRunner.check(decoded.plannedMinutes == 45, "Session plannedMinutes Codable 往返")
    } catch {
        TestRunner.check(false, "Session focus/deepMode 编解码抛错: \(error)")
    }

    let s = PracticeSession(
        id: UUID(), projectId: UUID(), startedAt: Date(), endedAt: nil,
        accumulatedSeconds: 3600, lastResumedAt: Date(), note: "测试", createdAt: Date()
    )
    do {
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(PracticeSession.self, from: data)
        TestRunner.check(decoded.id == s.id, "Session Codable id 往返")
        TestRunner.check(decoded.accumulatedSeconds == 3600, "Session Codable 累计秒数往返")
        TestRunner.check(decoded.note == "测试", "Session Codable 备注往返")
    } catch {
        TestRunner.check(false, "Session Codable 往返抛错: \(error)")
    }
}

// MARK: - TimerEngine

do {
    print("[TimerEngine]")
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    // 运行中总秒数 = 已完成累计 + (now - lastResumedAt)
    let running = PracticeSession(
        projectId: UUID(), startedAt: t0,
        accumulatedSeconds: 600, lastResumedAt: t0
    )
    TestRunner.check(
        TestRunner.almostEqual(TimerEngine.totalSeconds(of: running, at: t0.addingTimeInterval(90)), 690),
        "运行中总秒数 = 累计600 + 运行90 = 690"
    )

    // 暂停把运行段并入累计并清除标记
    var paused = running
    TimerEngine.pause(&paused, at: t0.addingTimeInterval(30))
    TestRunner.check(TestRunner.almostEqual(paused.accumulatedSeconds, 630), "暂停后累计 = 630")
    TestRunner.check(paused.lastResumedAt == nil, "暂停后 lastResumedAt 为 nil")

    // 系统时间被改回过去：运行段钳制为 0，总时长不低于已完成累计
    TestRunner.check(
        TestRunner.almostEqual(TimerEngine.totalSeconds(of: running, at: t0.addingTimeInterval(-100)), 600),
        "时钟回拨时总秒数钳制为已完成累计 600"
    )

    // 开始 → 结束完整周期
    var cycle = PracticeSession(projectId: UUID(), startedAt: t0)
    TimerEngine.start(&cycle, at: t0)
    TimerEngine.end(&cycle, at: t0.addingTimeInterval(120))
    TestRunner.check(
        TestRunner.almostEqual(TimerEngine.totalSeconds(of: cycle, at: t0.addingTimeInterval(120)), 120),
        "开始到结束 120 秒总时长正确"
    )
    TestRunner.check(cycle.endedAt != nil, "结束后 endedAt 非空")
    TestRunner.check(cycle.lastResumedAt == nil, "结束后 lastResumedAt 为 nil")

    // 模拟杀进程后重开：原会话仍在运行，按 now 还原
    let restored = TimerEngine.restoreTotals(of: [running], at: t0.addingTimeInterval(3600))
    TestRunner.check(
        TestRunner.almostEqual(restored[running.id] ?? -1, 4200),
        "杀进程重开后按绝对时间还原 = 600 + 3600"
    )
}

// MARK: - Aggregation

do {
    print("[Aggregation]")
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    // totalHours：只汇总指定项目的会话
    let pid = UUID()
    let other = UUID()
    let sessions = [
        PracticeSession(projectId: pid, startedAt: t0, endedAt: t0, accumulatedSeconds: 3600),
        PracticeSession(projectId: pid, startedAt: t0, endedAt: t0, accumulatedSeconds: 1800),
        PracticeSession(projectId: other, startedAt: t0, endedAt: t0, accumulatedSeconds: 9999),
    ]
    TestRunner.check(
        TestRunner.almostEqual(Aggregation.totalHours(of: pid, in: sessions, at: t0), 1.5),
        "totalHours 只汇总该项目会话 = 1.5 小时"
    )

    // hours(from:to:)：按会话结束时刻落入区间判定
    let dayStart = cal.startOfDay(for: t0)
    TestRunner.check(
        TestRunner.almostEqual(
            Aggregation.hours(from: dayStart, to: dayStart.addingTimeInterval(86400), in: sessions, at: t0),
            1.5 + 9999 / 3600
        ),
        "区间小时数包含当天结束的全部会话"
    )

    // 同一区间必须能收到项目级：项目详情页此前拿全局合计当「本月」，
    // 于是出现「本月 20h > 累计 19h」这种不可能的数。
    TestRunner.check(
        TestRunner.almostEqual(
            Aggregation.hours(from: dayStart, to: dayStart.addingTimeInterval(86400), of: pid, in: sessions, at: t0),
            1.5
        ),
        "区间小时数按项目过滤 = 1.5 小时"
    )

    // heatmap：按天分组，天数窗口固定
    let d1 = cal.date(byAdding: .day, value: -1, to: t0)!
    let heatSessions = [
        PracticeSession(projectId: UUID(), startedAt: t0, endedAt: t0, accumulatedSeconds: 3600),
        PracticeSession(projectId: UUID(), startedAt: d1, endedAt: d1, accumulatedSeconds: 7200),
    ]
    let heat = Aggregation.heatmap(sessions: heatSessions, days: 7, calendar: cal, now: t0)
    TestRunner.check(heat.count == 7, "热力图窗口固定 7 天")
    TestRunner.check(
        TestRunner.almostEqual(heat.values.reduce(0, +), 10800),
        "热力图总秒数 = 3600 + 7200 = 10800"
    )
    let todayKey = cal.startOfDay(for: t0)
    TestRunner.check(
        TestRunner.almostEqual(heat[todayKey] ?? -1, 3600),
        "热力图当天格 = 3600 秒"
    )

    // distribution：各项目时间占比归一化
    let a = UUID(), b = UUID()
    let distSessions = [
        PracticeSession(projectId: a, startedAt: t0, endedAt: t0, accumulatedSeconds: 3600),
        PracticeSession(projectId: b, startedAt: t0, endedAt: t0, accumulatedSeconds: 3600),
    ]
    let dist = Aggregation.distribution(sessions: distSessions, at: t0)
    TestRunner.check(
        TestRunner.almostEqual(dist[a] ?? -1, 0.5) && TestRunner.almostEqual(dist[b] ?? -1, 0.5),
        "分布各占 0.5"
    )
    TestRunner.check(
        Aggregation.distribution(sessions: [], at: t0).isEmpty,
        "空会话分布为空字典"
    )
}

// MARK: - Deep Mode 承诺：到点收尾与中断判定
//
// 这两条是 1.2 的地基：记录必须等于事实。
// 到点不收尾 → 用户练 45 分钟放下手机，记录变成几小时；
// 中断靠「练没练满」推断 → 与界面文案「离开 App 即中断」对不上。

do {
    print("[DeepMode]")

    let start = Date(timeIntervalSince1970: 1_700_000_000)
    let deep = PracticeSession(
        projectId: UUID(),
        startedAt: start,
        accumulatedSeconds: 0,
        lastResumedAt: start,
        deepMode: true,
        plannedMinutes: 45
    )

    let deadline = TimerEngine.deepModeDeadline(of: deep)
    TestRunner.check(
        deadline == start.addingTimeInterval(45 * 60),
        "承诺结束时刻 = startedAt + plannedMinutes"
    )

    TestRunner.check(
        TimerEngine.deepModeDeadline(
            of: PracticeSession(projectId: UUID(), startedAt: start, deepMode: false)
        ) == nil,
        "普通会话没有承诺时刻"
    )

    // 未到点：不收尾
    TestRunner.check(
        TimerEngine.autoFinishDate(of: deep, at: start.addingTimeInterval(44 * 60)) == nil,
        "承诺时刻之前不自动收尾"
    )
    // 刚过点：裁到承诺时刻，而不是「此刻」
    TestRunner.check(
        TimerEngine.autoFinishDate(of: deep, at: start.addingTimeInterval(46 * 60))
            == start.addingTimeInterval(45 * 60),
        "越过承诺时刻后按承诺时刻收尾（不记超时部分）"
    )
    // 隔天回来看：仍然只记 45 分钟
    TestRunner.check(
        TimerEngine.autoFinishDate(of: deep, at: start.addingTimeInterval(20 * 3600))
            == start.addingTimeInterval(45 * 60),
        "隔很久再回前台，收尾时刻仍是承诺时刻"
    )
    // 暂停后很晚才恢复：结束时刻不得早于运行段起点
    var lateResume = deep
    lateResume.lastResumedAt = start.addingTimeInterval(50 * 60)
    TestRunner.check(
        TimerEngine.autoFinishDate(of: lateResume, at: start.addingTimeInterval(55 * 60))
            == start.addingTimeInterval(50 * 60),
        "结束时刻不早于当前运行段起点（避免负时长）"
    )

    // 中断判定：事实字段优先
    var leftApp = deep
    leftApp.leftAppAt = start.addingTimeInterval(5 * 60)
    leftApp.accumulatedSeconds = 45 * 60
    TestRunner.check(
        TimerEngine.isInterrupted(leftApp),
        "练满承诺时长但中途离开过 App → 仍标记中断（与文案一致）"
    )

    var stayed = deep
    stayed.accumulatedSeconds = 45 * 60
    TestRunner.check(
        !TimerEngine.isInterrupted(stayed),
        "全程没离开且练满 → 不标记中断"
    )

    var endedEarly = deep
    endedEarly.accumulatedSeconds = 10 * 60
    TestRunner.check(
        TimerEngine.isInterrupted(endedEarly),
        "老数据无 leftAppAt 时退化为「没练满」推断"
    )

    TestRunner.check(
        !TimerEngine.isInterrupted(
            PracticeSession(projectId: UUID(), accumulatedSeconds: 60, deepMode: false)
        ),
        "普通会话永不标记中断"
    )

    // leftAppAt 的 Codable 往返（CloudKit 同步与跨进程传递都靠它）
    do {
        let data = try JSONEncoder().encode(leftApp)
        let decoded = try JSONDecoder().decode(PracticeSession.self, from: data)
        TestRunner.check(decoded.leftAppAt != nil, "leftAppAt Codable 往返")
    } catch {
        TestRunner.check(false, "leftAppAt 编解码抛错: \(error)")
    }
}

// MARK: - Milestone

do {
    print("[Milestone]")

    TestRunner.check(
        Milestone.crossed(previousHours: 9.5, currentHours: 10.2) == 10,
        "跨过 10 小时阈值报一次"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 10.1, currentHours: 10.5) == nil,
        "已过阈值不再重复报"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 9, currentHours: 55) == 50,
        "一次跨两档取较高那档（只弹一条）"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 99, currentHours: 100) == 100,
        "恰好停在阈值上也算跨过"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 100, currentHours: 100) == nil,
        "时长没变不报（区间为空）"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 50, currentHours: 20) == nil,
        "编辑会话把累计改小不算达成"
    )
    TestRunner.check(
        Milestone.crossed(previousHours: 0, currentHours: 0) == nil,
        "零时长不报"
    )
    TestRunner.check(
        Milestone.thresholds == Milestone.thresholds.sorted(),
        "阈值表有序（二分/取最高都依赖它）"
    )

    let hundred = Milestone.line(for: 100)
    TestRunner.check(
        hundred.contains("body of work") && hundred.contains("streak"),
        "100 小时文案点出「不是连续天数，是作品」"
    )
    let thousand = Milestone.line(for: 1000)
    TestRunner.check(
        thousand.hasPrefix(Int(1000).formatted()),
        "1000 小时按当前 locale 分组（1,000 而不是 1000）"
    )
    TestRunner.check(
        !Milestone.line(for: 10).isEmpty,
        "10 小时也有文案"
    )
    TestRunner.check(
        !Milestone.line(for: 999).isEmpty,
        "全区间都有文案（不落空字符串）"
    )
}

// MARK: - Aggregation（长期视角）

do {
    print("[Aggregation·长期视角]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    func date(_ iso: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.date(from: iso)!
    }

    let now = date("2026-12-15T12:00:00Z")
    let projectA = UUID()
    let projectB = UUID()

    // 各项目小时数：占比之外还要拿绝对数
    let perProject = [
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-10T08:00:00Z"),
            endedAt: date("2026-12-10T10:00:00Z"), accumulatedSeconds: 7200
        ),
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-11T08:00:00Z"),
            endedAt: date("2026-12-11T09:00:00Z"), accumulatedSeconds: 3600
        ),
        PracticeSession(
            projectId: projectB, startedAt: date("2026-12-12T08:00:00Z"),
            endedAt: date("2026-12-12T08:30:00Z"), accumulatedSeconds: 1800
        )
    ]
    let hoursByProject = Aggregation.hoursByProject(sessions: perProject, at: now)
    TestRunner.check(
        TestRunner.almostEqual(hoursByProject[projectA] ?? 0, 3.0),
        "项目 A 累计 3 小时（多会话累加）"
    )
    TestRunner.check(
        TestRunner.almostEqual(hoursByProject[projectB] ?? 0, 0.5),
        "项目 B 累计 0.5 小时"
    )
    TestRunner.check(
        TestRunner.almostEqual(hoursByProject.values.reduce(0, +), 3.5),
        "小时数合计 3.5（3 + 0.5），没有把时长重复算进别的项目"
    )

    // 近一年有多少天在练：只数天数，不要求连续
    let daySessions = [
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-01T08:00:00Z"),
            endedAt: date("2026-12-01T09:00:00Z"), accumulatedSeconds: 3600
        ),
        // 同一天两次，只算一天
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-01T18:00:00Z"),
            endedAt: date("2026-12-01T19:00:00Z"), accumulatedSeconds: 3600
        ),
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-05T08:00:00Z"),
            endedAt: date("2026-12-05T09:00:00Z"), accumulatedSeconds: 3600
        ),
        // 不足 1 分钟不计
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-06T08:00:00Z"),
            endedAt: date("2026-12-06T08:00:40Z"), accumulatedSeconds: 40
        ),
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-14T08:00:00Z"),
            endedAt: date("2026-12-14T09:00:00Z"), accumulatedSeconds: 3600
        ),
        // 窗口外（超过一年）
        PracticeSession(
            projectId: projectA, startedAt: date("2025-11-01T08:00:00Z"),
            endedAt: date("2025-11-01T09:00:00Z"), accumulatedSeconds: 3600
        )
    ]
    TestRunner.check(
        Aggregation.practicedDays(
            sessions: daySessions, days: 365, calendar: utc, now: now
        ) == 3,
        "近一年练习天数：同一天去重、40 秒不计、窗外不计 → 3 天"
    )
    TestRunner.check(
        Aggregation.practicedDays(
            sessions: daySessions, days: 7, calendar: utc, now: now
        ) == 1,
        "7 天窗口（12-09 起）只剩 12-14 那天"
    )
    TestRunner.check(
        Aggregation.practicedDays(
            sessions: [], days: 365, calendar: utc, now: now
        ) == 0,
        "没有会话时返回 0，不是 1"
    )
    TestRunner.check(
        Aggregation.practicedDays(
            sessions: daySessions, days: 0, calendar: utc, now: now
        ) == 0,
        "窗口为 0 时返回 0（不上溢）"
    )

    // 本月至今 vs 上月同期
    let monthSessions = [
        PracticeSession(
            projectId: projectA, startedAt: date("2026-12-10T08:00:00Z"),
            endedAt: date("2026-12-10T09:00:00Z"), accumulatedSeconds: 3600
        ),
        PracticeSession(
            projectId: projectA, startedAt: date("2026-11-10T08:00:00Z"),
            endedAt: date("2026-11-10T10:00:00Z"), accumulatedSeconds: 7200
        ),
        // 上月同期之后（11-20），不该出现在同期对比里
        PracticeSession(
            projectId: projectA, startedAt: date("2026-11-20T08:00:00Z"),
            endedAt: date("2026-11-20T09:00:00Z"), accumulatedSeconds: 3600
        )
    ]
    let comparison = Aggregation.monthToDate(sessions: monthSessions, calendar: utc, now: now)
    TestRunner.check(
        TestRunner.almostEqual(comparison.thisMonth, 1.0),
        "本月至今 1 小时"
    )
    TestRunner.check(
        TestRunner.almostEqual(comparison.lastMonth, 2.0),
        "上月同期 2 小时（11-20 那次不算）"
    )
    TestRunner.check(
        TestRunner.almostEqual(comparison.delta, -1.0),
        "差值带符号：比上月同期少 1 小时"
    )
    TestRunner.check(
        Aggregation.monthToDate(sessions: [], calendar: utc, now: now).delta == 0,
        "没有数据时差值为 0（不显示假增长）"
    )
}

// MARK: - 节律画像（时段分桶）

do {
    print("[Cadence·TimeOfDay]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    // 桶边界：05/12/17/22 四个换档点，两侧都要对
    let boundaries: [(Int, TimeOfDay)] = [
        (0, .lateNight), (4, .lateNight), (5, .morning), (11, .morning),
        (12, .afternoon), (16, .afternoon), (17, .evening), (21, .evening),
        (22, .lateNight), (23, .lateNight),
    ]
    for (hour, expected) in boundaries {
        TestRunner.check(TimeOfDay(hour: hour) == expected, "\(hour) 点落在 \(expected.rawValue)")
    }

    // 固定「现在」= 2026-12-03 20:00 UTC
    var comps = DateComponents()
    comps.year = 2026; comps.month = 12; comps.day = 3; comps.hour = 20
    let now = utc.date(from: comps)!

    func at(hour: Int, daysAgo: Int = 0, minutes: Int = 60, deep: Bool = false) -> PracticeSession {
        let day = utc.date(byAdding: .day, value: -daysAgo, to: utc.startOfDay(for: now))!
        let start = utc.date(byAdding: .hour, value: hour, to: day)!
        return PracticeSession(
            projectId: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(TimeInterval(minutes * 60)),
            accumulatedSeconds: TimeInterval(minutes * 60),
            deepMode: deep,
            plannedMinutes: deep ? minutes : nil
        )
    }

    let cadence = [
        at(hour: 8),                 // morning 1h
        at(hour: 9, minutes: 30),    // morning +0.5h
        at(hour: 19, minutes: 120),  // evening 2h
        at(hour: 23, minutes: 10),   // lateNight 1/6h
    ]
    let hours = Aggregation.hoursByTimeOfDay(sessions: cadence, days: 7, calendar: utc, now: now)
    TestRunner.check(hours[.morning] != nil && TestRunner.almostEqual(hours[.morning]!, 1.5), "早间 1.5h（按会话时长求和）")
    TestRunner.check(hours[.evening] != nil && TestRunner.almostEqual(hours[.evening]!, 2.0), "晚间 2h")
    TestRunner.check(hours[.afternoon] == nil, "没有下午会话时不给空桶，避免 0h 行")
    TestRunner.check(
        Aggregation.dominantTimeOfDay(sessions: cadence, days: 7, calendar: utc, now: now) == .evening,
        "最稳时段 = 晚间（按小时数，不按次数）"
    )

    // 窗口：8 天前的会话不进 7 天画像；未结束的会话也不进（没有终点）
    var running = at(hour: 8, minutes: 45)
    running.endedAt = nil
    running.lastResumedAt = now
    let windowed = [at(hour: 8, daysAgo: 8), running, at(hour: 8, daysAgo: 6)]
    let windowHours = Aggregation.hoursByTimeOfDay(sessions: windowed, days: 7, calendar: utc, now: now)
    TestRunner.check(TestRunner.almostEqual(windowHours[.morning] ?? 0, 1.0), "只算窗口内且已结束的会话")

    // 并列：固定顺序取最早时段，保证文案不抖
    let tie = [at(hour: 7), at(hour: 18)]
    TestRunner.check(
        Aggregation.dominantTimeOfDay(sessions: tie, days: 7, calendar: utc, now: now) == .morning,
        "并列时按 Morning→Late night 顺序取，结果稳定"
    )
    TestRunner.check(
        Aggregation.dominantTimeOfDay(sessions: [], days: 7, calendar: utc, now: now) == nil,
        "没有数据时不编造时段"
    )
}

// MARK: - Deep Mode 承诺质量

do {
    print("[Cadence·Commitment]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    var comps = DateComponents()
    comps.year = 2026; comps.month = 12; comps.day = 3; comps.hour = 20
    let now = utc.date(from: comps)!

    func deep(minutes: Int, actual: Int, leftApp: Bool, daysAgo: Int = 1) -> PracticeSession {
        let day = utc.date(byAdding: .day, value: -daysAgo, to: utc.startOfDay(for: now))!
        let start = utc.date(byAdding: .hour, value: 9, to: day)!
        return PracticeSession(
            projectId: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(TimeInterval(actual * 60)),
            accumulatedSeconds: TimeInterval(actual * 60),
            deepMode: true,
            plannedMinutes: minutes,
            leftAppAt: leftApp ? start.addingTimeInterval(600) : nil
        )
    }

    let log = [
        deep(minutes: 45, actual: 45, leftApp: false),   // 兑现
        deep(minutes: 25, actual: 25, leftApp: false),   // 兑现
        deep(minutes: 60, actual: 60, leftApp: true),    // 时长够但离开过 → 中断
        deep(minutes: 45, actual: 12, leftApp: false),   // 提前结束 → 中断
        deep(minutes: 45, actual: 45, leftApp: false, daysAgo: 40), // 窗口外，不计
        PracticeSession(projectId: UUID(), startedAt: now, endedAt: now, accumulatedSeconds: 600), // 非 Deep Mode
    ]
    let commitment = Aggregation.deepModeCommitment(sessions: log, days: 30, calendar: utc, now: now)
    TestRunner.check(commitment.completed == 2, "30 天内兑现 2 次")
    TestRunner.check(commitment.interrupted == 2, "离开过 / 提前结束各算一次中断")
    TestRunner.check(commitment.total == 4, "非 Deep Mode 与窗口外会话都不计")
    TestRunner.check(
        commitment.ratio != nil && TestRunner.almostEqual(commitment.ratio!, 0.5),
        "兑现比 2/4 = 0.5"
    )

    let empty = Aggregation.deepModeCommitment(sessions: [], days: 30, calendar: utc, now: now)
    TestRunner.check(empty.ratio == nil, "没有 Deep Mode 时比值为 nil，不显示 0%")
    TestRunner.check(empty.total == 0, "空账本 total = 0")
}

// MARK: - 月度回顾

do {
    print("[MonthlyReview]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    var comps = DateComponents()
    comps.year = 2026; comps.month = 12; comps.day = 3; comps.hour = 20
    let now = utc.date(from: comps)!

    let piano = UUID()
    let writing = UUID()

    func session(
        _ projectId: UUID,
        day: Int,
        month: Int = 12,
        minutes: Int,
        focus: String? = nil
    ) -> PracticeSession {
        var c = DateComponents()
        c.year = 2026; c.month = month; c.day = day; c.hour = 9
        let start = utc.date(from: c)!
        return PracticeSession(
            projectId: projectId,
            startedAt: start,
            endedAt: start.addingTimeInterval(TimeInterval(minutes * 60)),
            accumulatedSeconds: TimeInterval(minutes * 60),
            focus: focus
        )
    }

    let log = [
        session(piano, day: 1, minutes: 60, focus: "Scales"),      // 当日 1h
        session(piano, day: 2, minutes: 90, focus: "Nocturnes"),   // 当日 1.5h，最长
        session(writing, day: 2, minutes: 30, focus: "Outline"),   // 同日 0.5h
        session(writing, day: 3, minutes: 15, focus: ""),          // 当日 0.25h，focus 空
        session(piano, day: 28, month: 11, minutes: 120, focus: "Old"), // 上月，不进
    ]

    let review = Aggregation.monthlyReview(sessions: log, calendar: utc, now: now)
    TestRunner.check(TestRunner.almostEqual(review.totalHours, 3.25), "当月总时长 1+1.5+0.5+0.25 = 3.25h")
    TestRunner.check(review.activeDays == 3, "活跃天数按自然日去重：1/2/3 三天")
    TestRunner.check(review.topProjectId == piano, "投入最多的是钢琴 2.5h")
    TestRunner.check(TestRunner.almostEqual(review.topProjectHours, 2.5), "最多项目的时长 2.5h")
    TestRunner.check(review.highlightFocus == "Nocturnes", "高光取最长那次会话的焦点")
    TestRunner.check(!review.isEmpty, "有数据时 isEmpty = false")

    // 最长那次没有焦点：回落到最近一次有焦点的会话
    let noLongestFocus = [
        session(piano, day: 1, minutes: 20, focus: "Older focus"),
        session(piano, day: 2, minutes: 120, focus: nil),
    ]
    let fallback = Aggregation.monthlyReview(sessions: noLongestFocus, calendar: utc, now: now)
    TestRunner.check(fallback.highlightFocus == "Older focus", "最长无焦点时回落到最近有焦点的会话")

    // 空月份：不编数字
    let empty = Aggregation.monthlyReview(sessions: [], calendar: utc, now: now)
    TestRunner.check(empty.isEmpty, "空月份 isEmpty = true")
    TestRunner.check(empty.topProjectId == nil, "空月份没有最多项目")
    TestRunner.check(empty.activeDays == 0, "空月份活跃天数 0")
    TestRunner.check(empty.highlightFocus == nil, "空月份没有高光")

    // 不满 1 分钟的会话不算活跃日
    let tiny = Aggregation.monthlyReview(
        sessions: [session(piano, day: 5, minutes: 0)],
        calendar: utc,
        now: now
    )
    TestRunner.check(tiny.activeDays == 0, "不足 1 分钟不计入活跃日")
}

// MARK: - 性能基线（一年数据 + 大量会话）

do {
    print("[Performance·一年数据]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    let now = Date()
    let projectA = UUID()
    let projectB = UUID()

    // 一年 × 每天 8 条 = 2920 条，模拟重度用户（每段 45 分钟）
    var many: [PracticeSession] = []
    many.reserveCapacity(2920)
    for day in 0..<365 {
        for slot in 0..<8 {
            let start = now.addingTimeInterval(-Double(day) * 86_400 - Double(slot) * 1_800)
            many.append(
                PracticeSession(
                    projectId: slot.isMultiple(of: 2) ? projectA : projectB,
                    startedAt: start,
                    endedAt: start.addingTimeInterval(2_700),
                    accumulatedSeconds: 2_700
                )
            )
        }
    }

    let started = Date()
    // Insights 一屏要用到的聚合，一次跑齐
    _ = Aggregation.heatmap(sessions: many, days: 365, calendar: utc, now: now)
    _ = Aggregation.hoursByProject(sessions: many, at: now)
    _ = Aggregation.distribution(sessions: many, at: now)
    _ = Aggregation.practicedDays(sessions: many, days: 365, calendar: utc, now: now)
    _ = Aggregation.monthToDate(sessions: many, calendar: utc, now: now)
    _ = Aggregation.hoursByTimeOfDay(sessions: many, days: 90, calendar: utc, now: now)
    _ = Aggregation.deepModeCommitment(sessions: many, days: 90, calendar: utc, now: now)
    // 12 个月柱 + 7 天柱
    for offset in 0..<12 {
        let end = utc.date(byAdding: .month, value: -offset, to: now)!
        let start = utc.date(byAdding: .month, value: -1, to: end)!
        _ = Aggregation.hours(from: start, to: end, in: many, at: now)
    }
    let elapsed = Date().timeIntervalSince(started)

    print(String(format: "  2920 条会话 · Insights 全屏聚合耗时 %.0f ms", elapsed * 1000))
    // 阈值给得很宽（真机 A 系列芯片只会更快）：这条不是测极限，是防有人写出 O(n²)。
    TestRunner.check(elapsed < 1.0, "一年数据下 Insights 聚合 < 1s（防 O(n²) 回退）")

    TestRunner.check(
        TestRunner.almostEqual(
            Aggregation.hoursByProject(sessions: many, at: now).values.reduce(0, +),
            2190.0,
            accuracy: 1.0
        ),
        "365 天 × 8 段 × 45 分钟 = 2190 小时（聚合没漏没重）"
    )
}

// MARK: - SessionEditing（补录 / 微调的时间校验）

do {
    print("[SessionEditing]")
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    // 正常一条：一小时前开始，刚刚结束
    let start = now.addingTimeInterval(-3600)
    TestRunner.check(
        SessionEditing.validate(start: start, end: now, now: now) == nil,
        "刚结束的一小时补录通过"
    )

    // 零长度 / 倒挂
    TestRunner.check(
        SessionEditing.validate(start: now, end: now, now: now) == .endNotAfterStart,
        "零长度被拒"
    )
    TestRunner.check(
        SessionEditing.validate(start: now, end: now.addingTimeInterval(-60), now: now) == .endNotAfterStart,
        "结束早于开始被拒"
    )

    // 未来：超出容差要拒，落在容差内要放（设备时钟略快是常态）
    TestRunner.check(
        SessionEditing.validate(
            start: now.addingTimeInterval(-3600),
            end: now.addingTimeInterval(5 * 60),
            now: now
        ) == .endInFuture,
        "结束时间在未来 5 分钟被拒"
    )
    TestRunner.check(
        SessionEditing.validate(
            start: now.addingTimeInterval(-3600),
            end: now.addingTimeInterval(30),
            now: now
        ) == nil,
        "结束时间超出 30 秒（容差内）放行"
    )

    // 时长上限：24 小时整放行，多一分钟拒绝
    TestRunner.check(
        SessionEditing.validate(
            start: now.addingTimeInterval(-24 * 3600),
            end: now,
            now: now
        ) == nil,
        "正好 24 小时放行"
    )
    TestRunner.check(
        SessionEditing.validate(
            start: now.addingTimeInterval(-25 * 3600),
            end: now,
            now: now
        ) == .durationTooLong(maxHours: 24),
        "25 小时被拒（误输入防护）"
    )

    // 只改时长这条路径：按分钟推 end
    let base = Date(timeIntervalSince1970: 1_700_000_000)
    TestRunner.check(
        SessionEditing.end(start: base, minutes: 90) == base.addingTimeInterval(5400),
        "90 分钟推出正确 end"
    )
    TestRunner.check(
        SessionEditing.end(start: base, minutes: 0) == base.addingTimeInterval(60),
        "0 分钟被夹到 1 分钟（不出零长度会话）"
    )

    // 每个 issue 都要有对应词条 key，避免 UI 拿到空气
    TestRunner.check(
        SessionEditIssue.endInFuture.messageKey == "End can't be in the future",
        "未来时间有对应本地化 key"
    )
    TestRunner.check(
        SessionEditIssue.durationTooLong(maxHours: 24).messageKey.contains("%lld"),
        "超时长提示带占位符（小时数是变量）"
    )
}

// MARK: - FocusInsights（1.7 纯逻辑）

do {
    print("[FocusInsights]")
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    let pid = UUID()
    let base = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 9))!

    let focusSessions = [
        PracticeSession(
            projectId: pid, startedAt: base, endedAt: base.addingTimeInterval(1800),
            accumulatedSeconds: 1800, note: "bars 1–8", focus: "  Chopin Nocturnes "
        ),
        PracticeSession(
            projectId: pid, startedAt: base.addingTimeInterval(3600),
            endedAt: base.addingTimeInterval(7200), accumulatedSeconds: 3600,
            note: "bars 9–16", focus: "chopin   nocturnes"
        ),
        PracticeSession(projectId: pid, startedAt: base, endedAt: base.addingTimeInterval(60), focus: "   "),
        PracticeSession(projectId: UUID(), startedAt: base, endedAt: base.addingTimeInterval(60), focus: "Other"),
    ]
    let series = Aggregation.focusSeries(for: pid, in: focusSessions, at: base.addingTimeInterval(7200))
    TestRunner.check(series.count == 1, "focus 大小写/空白差异聚成一组")
    TestRunner.check(series.first?.sessionCount == 2, "focus 组内会话数")
    TestRunner.check(TestRunner.almostEqual(series.first?.totalHours ?? 0, 1.5), "focus 组内累计小时")
    TestRunner.check(series.first?.latestNote == "bars 9–16", "取最近一次非空反思")
    TestRunner.check(
        Aggregation.focusSeries(for: UUID(), in: focusSessions, at: base).isEmpty,
        "其它项目不被混入"
    )

    let jan5 = cal.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 10))!
    let ringSessions = [
        PracticeSession(projectId: pid, startedAt: jan5, endedAt: jan5.addingTimeInterval(1800),
                        accumulatedSeconds: 1800),
    ]
    let rings = Aggregation.annualRings(year: 2026, sessions: ringSessions, calendar: cal, now: jan5)
    TestRunner.check(rings.count == 365, "平年 365 天全量年轮")
    TestRunner.check(rings.first?.dayOfYear == 1 && rings.last?.dayOfYear == 365, "年轮首尾序号")
    TestRunner.check(
        TestRunner.almostEqual(rings[4].hours, 0.5),
        "1 月 5 日 30 分钟落在正确日格"
    )
    TestRunner.check(
        TestRunner.almostEqual(rings[0].hours, 0),
        "没练的日期是 0 而不是缺格"
    )

    let morning = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 9))!
    let evening = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 20))!
    let depthSessions = [
        PracticeSession(projectId: pid, startedAt: morning,
                        endedAt: morning.addingTimeInterval(1800), accumulatedSeconds: 1800),
        PracticeSession(projectId: pid, startedAt: morning.addingTimeInterval(3600),
                        endedAt: morning.addingTimeInterval(6300), accumulatedSeconds: 2700,
                        deepMode: true, plannedMinutes: 45),
        PracticeSession(projectId: pid, startedAt: evening,
                        endedAt: evening.addingTimeInterval(2700), accumulatedSeconds: 2700,
                        deepMode: true, plannedMinutes: 45, leftAppAt: evening.addingTimeInterval(600)),
    ]
    let depth = Aggregation.timeOfDayDepth(
        sessions: depthSessions, days: 7, calendar: cal, now: morning.addingTimeInterval(86400)
    )
    TestRunner.check(depth.count == 4, "四个时段全部返回")
    TestRunner.check(depth[.morning]?.sessionCount == 2, "morning 会话数")
    TestRunner.check(
        TestRunner.almostEqual(depth[.morning]?.averageMinutes ?? 0, 37.5),
        "morning 平均单次 37.5 分钟"
    )
    TestRunner.check(depth[.morning]?.deepModeCommitment.ratio == 1, "morning Deep Mode 全部兑现")
    TestRunner.check(
        depth[.evening]?.deepModeCommitment.ratio == 0,
        "evening 离开 App 记中断"
    )
    TestRunner.check(depth[.afternoon]?.deepModeCommitment.ratio == nil, "无数据时段 ratio 为 nil")
}

// MARK: - Insights 权益窗口（1.8）

do {
    let cal = Calendar(identifier: .gregorian)
    var utc = cal
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    let iso = ISO8601DateFormatter()
    func parse(_ s: String) -> Date { iso.date(from: s)! }
    let now = parse("2026-12-20T12:00:00Z")
    let pid = UUID()
    let mixed = [
        PracticeSession(projectId: pid, startedAt: parse("2026-12-20T08:00:00Z"),
                        endedAt: parse("2026-12-20T09:00:00Z"), accumulatedSeconds: 3600),
        PracticeSession(projectId: pid, startedAt: parse("2026-11-25T08:00:00Z"),
                        endedAt: parse("2026-11-25T09:00:00Z"), accumulatedSeconds: 3600),
        PracticeSession(projectId: pid, startedAt: parse("2026-10-01T08:00:00Z"),
                        endedAt: parse("2026-10-01T09:00:00Z"), accumulatedSeconds: 3600),
    ]
    let windowed = Aggregation.windowedSessions(forLast: 30, from: mixed, calendar: utc, now: now)
    TestRunner.check(windowed.count == 2, "免费 30 天窗口只留 11-25 与 12-20 两段")
    TestRunner.check(
        Aggregation.windowedSessions(forLast: nil, from: mixed, calendar: utc, now: now).count == 3,
        "付费 nil 窗口返回全量"
    )
    TestRunner.check(
        Aggregation.windowedSessions(forLast: 30, from: mixed, calendar: utc, now: now)
            .contains { $0.startedAt == parse("2026-10-01T08:00:00Z") } == false,
        "窗外 10-01 被截掉"
    )
    TestRunner.check(
        Aggregation.activeDays(sessions: mixed, calendar: utc, now: now) == 3,
        "全量活跃天数 = 3"
    )
    TestRunner.check(
        Aggregation.activeDays(sessions: windowed, calendar: utc, now: now) == 2,
        "窗口内活跃天数 = 2"
    )
    TestRunner.check(
        Aggregation.activeDays(sessions: [], calendar: utc, now: now) == 0,
        "空会话活跃天数 = 0"
    )
}

// MARK: - Deeplog 2.0：六轨实时流式立体声 DSP + 问表提示音 + 档案本与跨年年轮

do {
    print("[Deeplog 2.0 DSP & FocusInsights]")

    // 1. 全部 6 轨（含 Escapement）10 秒离线渲染：无 NaN/Inf、无削波（<=1.0）、非静音、真立体声（|corr| < 0.95）
    for kind in SoundTrackKind.allCases {
        let rendered = SoundscapeDSP.renderTrack(kind, seconds: 10.0, sampleRate: 44_100, binaural: false)
        var allFinite = true
        var peakL: Float = 0
        var peakR: Float = 0
        for i in 0..<rendered.left.count {
            let l = rendered.left[i]
            let r = rendered.right[i]
            if !l.isFinite || !r.isFinite {
                allFinite = false
                break
            }
            peakL = max(peakL, abs(l))
            peakR = max(peakR, abs(r))
        }
        TestRunner.check(allFinite, "DSP \(kind.rawValue) 10s 无 NaN/Inf")
        TestRunner.check(peakL > 0.03 && peakR > 0.03, "DSP \(kind.rawValue) 双声道非静音")
        TestRunner.check(peakL <= 1.0 && peakR <= 1.0, "DSP \(kind.rawValue) 双声道无削波")
        let corr = abs(SoundscapeDSP.pearsonCorrelation(left: rendered.left, right: rendered.right))
        TestRunner.check(corr < 0.95, "DSP \(kind.rawValue) 真立体声相关度 < 0.95（实测 \(String(format: "%.3f", corr))）")
    }

    // 2. 连续 20 秒非周期重复验证（前 10s 与后 10s 不可硬循环一致）
    for kind in SoundTrackKind.allCases {
        let rendered = SoundscapeDSP.renderTrack(kind, seconds: 20.0, sampleRate: 16_000, binaural: false)
        let half = rendered.left.count / 2
        var maxDiff: Float = 0
        for i in 0..<half {
            maxDiff = max(maxDiff, abs(rendered.left[i] - rendered.left[i + half]))
        }
        TestRunner.check(maxDiff > 0.005, "DSP \(kind.rawValue) 连续 20s 无周期重复断层")
    }

    // 3. 问表三谐波提示音（Minute Repeater）
    let chime = SoundscapeDSP.renderMinuteRepeater(sampleRate: 44_100)
    var chimeFinite = true
    var chimePeak: Float = 0
    for i in 0..<chime.left.count {
        let l = chime.left[i]
        let r = chime.right[i]
        if !l.isFinite || !r.isFinite { chimeFinite = false; break }
        chimePeak = max(chimePeak, max(abs(l), abs(r)))
    }
    let chimeCorr = abs(SoundscapeDSP.pearsonCorrelation(left: chime.left, right: chime.right))
    TestRunner.check(chimeFinite && chimePeak > 0.08 && chimePeak <= 1.0, "问表 Minute Repeater 无 NaN、非静音、无削波")
    TestRunner.check(chimeCorr < 0.95, "问表 Minute Repeater 具立体声空间感")

    // 4. 跨年年份列表 + 年轮当日主 Focus + 档案本反思轴与未中断率
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    let pid = UUID()
    let d2025 = utc.date(from: DateComponents(year: 2025, month: 6, day: 15, hour: 10))!
    let d2026a = utc.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 9))!
    let d2026b = utc.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 14))!
    let sessions = [
        PracticeSession(
            projectId: pid, startedAt: d2025, endedAt: d2025.addingTimeInterval(3600),
            accumulatedSeconds: 3600, note: "2025 baseline", focus: "Etude Op.10",
            deepMode: true, plannedMinutes: 60
        ),
        PracticeSession(
            projectId: pid, startedAt: d2026a, endedAt: d2026a.addingTimeInterval(1800),
            accumulatedSeconds: 1800, note: "slow hands", focus: "Scales"
        ),
        PracticeSession(
            projectId: pid, startedAt: d2026b, endedAt: d2026b.addingTimeInterval(3600),
            accumulatedSeconds: 3600, note: "clean phrasing", focus: "Etude Op.10",
            deepMode: true, plannedMinutes: 60, leftAppAt: d2026b.addingTimeInterval(600)
        ),
    ]

    let years = Aggregation.availableYears(in: sessions, calendar: utc, fallbackYear: 2026)
    TestRunner.check(years == [2026, 2025], "跨年 availableYears 返回倒序 [2026, 2025]")

    let ring2026 = Aggregation.annualRings(year: 2026, sessions: sessions, calendar: utc, now: d2026b.addingTimeInterval(3600))
    let mar8 = ring2026.first { utc.component(.month, from: $0.date) == 3 && utc.component(.day, from: $0.date) == 8 }
    TestRunner.check(mar8?.primaryFocus == "Etude Op.10", "年轮同日多 Focus 取投入最长者作为当日主 Focus")

    let dossier = Aggregation.focusSeries(for: pid, in: sessions, at: d2026b.addingTimeInterval(3600))
    let etude = dossier.first { $0.focus == "Etude Op.10" }
    TestRunner.check(etude?.deepModeSessions == 2, "档案本统计 Deep Mode 次数")
    TestRunner.check(etude?.unbrokenDeepSessions == 1, "档案本统计未中断次数")
    TestRunner.check(TestRunner.almostEqual(etude?.unbrokenRatio ?? 0, 0.5), "档案本未中断率 50%")
    TestRunner.check(etude?.reflections.count == 2, "档案本保留完整反思时间轴")
    TestRunner.check(etude?.reflections.first?.note == "clean phrasing", "档案本反思按最新倒序")
}

// MARK: - Deeplog 2.1：Flow Drift 心流微演化

do {
    print("[Flow Drift]")

    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: 0) == 0, "Flow Drift 0 分钟深度为 0")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: 1799) == 0, "Flow Drift 29:59 深度仍为 0")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: 1800) == 0, "Flow Drift 30:00 warmup 边界深度为 0")
    TestRunner.check(TestRunner.almostEqual(FlowDriftEnvelope.depth(afterFocusSeconds: 2700), 0.5), "Flow Drift 45:00 过渡中点为 0.5")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: 3600) == 1, "Flow Drift 60:00 达到满深度 1")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: 36_000) == 1, "Flow Drift 超长专注不越界")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: -10) == 0, "Flow Drift 负时长深度为 0")
    TestRunner.check(FlowDriftEnvelope.depth(afterFocusSeconds: .nan) == 0, "Flow Drift NaN 深度为 0")

    // warmup 前开启与关闭逐样本一致
    for kind in SoundTrackKind.allCases {
        let off = SoundscapeDSP.renderTrack(kind, seconds: 4.0, sampleRate: 16_000)
        let warm = SoundscapeDSP.renderTrack(
            kind, seconds: 4.0, sampleRate: 16_000,
            flowDrift: true, focusElapsedSeconds: 1200
        )
        TestRunner.check(
            off.left == warm.left && off.right == warm.right,
            "Flow Drift \(kind.rawValue) warmup 前与关闭逐样本一致"
        )
    }

    // depth = 1 下 20 秒：无 NaN/Inf、无削波、非静音、真立体声、确实改变输出
    for kind in SoundTrackKind.allCases {
        let drifted = SoundscapeDSP.renderTrack(
            kind, seconds: 20.0, sampleRate: 16_000,
            flowDrift: true, focusElapsedSeconds: 4200
        )
        let baseline = SoundscapeDSP.renderTrack(kind, seconds: 20.0, sampleRate: 16_000)
        var finite = true
        var peak: Float = 0
        var sumSquares = 0.0
        var differs = false
        for i in 0..<drifted.left.count {
            let l = drifted.left[i]
            let r = drifted.right[i]
            if !l.isFinite || !r.isFinite { finite = false; break }
            peak = max(peak, max(abs(l), abs(r)))
            sumSquares += Double(l * l + r * r)
            if l != baseline.left[i] || r != baseline.right[i] { differs = true }
        }
        let rms = sqrt(sumSquares / Double(max(1, drifted.left.count * 2)))
        TestRunner.check(finite, "Flow Drift \(kind.rawValue) 20s 无 NaN/Inf")
        TestRunner.check(
            peak > 0.03 && peak <= 1.0,
            "Flow Drift \(kind.rawValue) 20s 非静音且无削波（peak \(String(format: "%.3f", peak))）"
        )
        TestRunner.check(rms > 0.01, "Flow Drift \(kind.rawValue) 20s RMS 非零")
        let corr = abs(SoundscapeDSP.pearsonCorrelation(left: drifted.left, right: drifted.right))
        TestRunner.check(
            corr < 0.95,
            "Flow Drift \(kind.rawValue) 20s 保持真立体声（corr \(String(format: "%.3f", corr))）"
        )
        TestRunner.check(differs, "Flow Drift \(kind.rawValue) depth=1 确实改变波形")
    }
}

// MARK: - Deeplog 2.1：Watch 同步载体与 SessionSyncMerge 纯函数合并

do {
    print("[SessionSyncMerge]")
    let t0 = Date(timeIntervalSince1970: 1_760_000_000)
    let pid = UUID()

    func dto(
        id: UUID,
        project: UUID,
        started: Date,
        ended: Date? = nil,
        updated: Date,
        focus: String? = nil,
        deep: Bool = false,
        target: TimeInterval? = nil,
        deleted: Bool = false
    ) -> WatchSyncSessionDTO {
        WatchSyncSessionDTO(
            id: id,
            projectId: project,
            startedAt: started,
            endedAt: ended,
            pausedAt: nil,
            pausedDuration: 0,
            isDeepMode: deep,
            targetDuration: target,
            focusNote: focus,
            updatedAt: updated,
            isDeleted: deleted
        )
    }

    // 1. 同 UUID 幂等性
    let idA = UUID()
    let idB = UUID()
    let endedA = dto(id: idA, project: pid, started: t0, ended: t0 + 1800, updated: t0 + 1900, focus: "Scales")
    let openB = dto(id: idB, project: pid, started: t0 + 3600, updated: t0 + 3700, deep: true, target: 2700)
    let localSet = [endedA, openB]
    let idem = SessionSyncMerge.merge(local: localSet, incoming: localSet)
    TestRunner.check(idem.merged.count == 2, "同 UUID 幂等去重保留 2 条")
    TestRunner.check(idem.autoClosedOlderActiveIds.isEmpty, "幂等合并不触发自动收口")
    TestRunner.check(idem.merged.contains(endedA) && idem.merged.contains(openB), "幂等合并字段原样保留")
    let idemAgain = SessionSyncMerge.merge(local: idem.merged, incoming: idem.merged)
    TestRunner.check(idemAgain == idem, "已合并结果再次合并完全幂等")

    // 2. 交换律 + 冲突裁决
    let idC = UUID()
    let idD = UUID()
    let idE = UUID()
    let idOldActive = UUID()
    let localConflict = [
        // Ended 旧时间戳 vs Open 新时间戳（ended 必须胜出）
        dto(id: idA, project: pid, started: t0, ended: t0 + 1800, updated: t0 + 100),
        // Tombstone 较新（必须保持删除）
        dto(id: idB, project: pid, started: t0, ended: t0 + 600, updated: t0 + 50, deleted: true),
        // 已结束态较新（旧 tombstone 不能覆盖）
        dto(id: idC, project: pid, started: t0, ended: t0 + 900, updated: t0 + 300),
        // 同 updatedAt 同状态：有 focusNote 者胜出
        dto(id: idD, project: pid, started: t0, ended: t0 + 300, updated: t0 + 400, focus: nil),
        // 双端离线并发开表：本地是较早的开放会话
        dto(id: idOldActive, project: pid, started: t0 + 500, updated: t0 + 500),
    ]
    let incomingConflict = [
        dto(id: idA, project: pid, started: t0, updated: t0 + 999), // open 更新但必须输给 ended
        dto(id: idB, project: pid, started: t0, ended: t0 + 600, updated: t0 + 40), // 旧 tombstone
        dto(id: idC, project: pid, started: t0, ended: t0 + 900, updated: t0 + 10, deleted: true), // 旧删除
        dto(id: idD, project: pid, started: t0, ended: t0 + 300, updated: t0 + 400, focus: "bars 1–8"),
        dto(id: idE, project: pid, started: t0 + 800, updated: t0 + 800), // 另一端较新的开放会话
    ]
    let forward = SessionSyncMerge.merge(local: localConflict, incoming: incomingConflict)
    let reverse = SessionSyncMerge.merge(local: incomingConflict, incoming: localConflict)
    TestRunner.check(forward == reverse, "交换律 merge(A, B) == merge(B, A)")
    TestRunner.check(forward.merged.count == 6, "去重合并后共 6 条")

    let resolvedA = forward.merged.first { $0.id == idA }
    TestRunner.check(
        resolvedA?.endedAt == t0 + 1800 && resolvedA?.updatedAt == t0 + 100,
        "已结束覆盖 open（即便 open 的 updatedAt 更新）"
    )
    let resolvedB = forward.merged.first { $0.id == idB }
    TestRunner.check(resolvedB?.isDeleted == true, "较新 tombstone 阻止删除复活")
    let resolvedC = forward.merged.first { $0.id == idC }
    TestRunner.check(
        resolvedC?.isDeleted == false && resolvedC?.endedAt == t0 + 900,
        "较旧 tombstone 不覆盖已结束新记录"
    )
    let resolvedD = forward.merged.first { $0.id == idD }
    TestRunner.check(resolvedD?.focusNote == "bars 1–8", "同时间戳同状态按非空 focusNote 决胜")

    // 3. 双端离线并发开表：保留 startedAt 最新的一条，旧表以最新 startedAt 封口
    let activeAfter = forward.merged.filter { $0.isOpenAndAlive }
    TestRunner.check(activeAfter.count == 1, "并发开表合并后仅剩 1 条 active")
    TestRunner.check(activeAfter.first?.id == idE, "保留 startedAt 最新的 active")
    let autoClosedOld = forward.merged.first { $0.id == idOldActive }
    TestRunner.check(
        autoClosedOld?.endedAt == t0 + 800,
        "旧开放会话以最新 active 的 startedAt 作为 endedAt 封口"
    )
    TestRunner.check(
        forward.autoClosedOlderActiveIds == [idOldActive],
        "自动收口的旧 id 记入 autoClosedOlderActiveIds"
    )
    let afterAutoClose = SessionSyncMerge.merge(local: forward.merged, incoming: forward.merged)
    TestRunner.check(
        afterAutoClose.merged == forward.merged && afterAutoClose.autoClosedOlderActiveIds.isEmpty,
        "自动收口结果再次合并幂等且不再收口"
    )

    // 3b. startedAt 并列时：按 max(older.startedAt, older.updatedAt) 封口且确定性
    let tieOlderID = UUID()
    let tieOlder = dto(id: tieOlderID, project: pid, started: t0 + 300, updated: t0 + 350)
    let tieNewer = dto(id: UUID(), project: pid, started: t0 + 300, updated: t0 + 400)
    let tieResolved = SessionSyncMerge.merge(local: [tieOlder, tieNewer], incoming: [])
    let tieClosed = tieResolved.merged.first { $0.id == tieOlderID }
    TestRunner.check(tieClosed?.endedAt == t0 + 350, "startedAt 并列时按 max(startedAt, updatedAt) 封口")
    TestRunner.check(tieResolved.merged.filter { $0.isOpenAndAlive }.count == 1, "并列 startedAt 仍只留 1 条 active")

    // 3c. 已暂停旧表被自动收口：封口后 pausedAt 清空、暂停后的静止段计入暂停时长
    let pausedOlderID = UUID()
    let pausedOlder = WatchSyncSessionDTO(
        id: pausedOlderID,
        projectId: pid,
        startedAt: t0 + 100,
        endedAt: nil,
        pausedAt: t0 + 1000,
        pausedDuration: 60,
        updatedAt: t0 + 1000
    )
    let newer = dto(id: UUID(), project: pid, started: t0 + 2000, updated: t0 + 2000)
    let pausedResolved = SessionSyncMerge.merge(local: [pausedOlder, newer], incoming: [])
    let pausedClosed = pausedResolved.merged.first { $0.id == pausedOlderID }
    TestRunner.check(pausedClosed?.endedAt == t0 + 2000, "暂停旧表以最新 active 的 startedAt 封口")
    TestRunner.check(pausedClosed?.pausedAt == nil, "自动收口后 pausedAt 必须清空")
    TestRunner.check(
        pausedClosed?.pausedDuration == 1060,
        "暂停点之后的静止段计入 pausedDuration（实测 \(pausedClosed?.pausedDuration ?? -1)）"
    )
    TestRunner.check(
        pausedResolved.merged.filter { $0.isOpenAndAlive }.count == 1,
        "暂停旧表收口后仍只留 1 条 active"
    )

    // 3d. focusNote nil vs "" 必须分出严格先后，保持交换律
    let nilNote = WatchSyncSessionDTO(
        id: UUID(), projectId: pid, startedAt: t0, endedAt: t0 + 300,
        focusNote: nil, updatedAt: t0 + 400
    )
    let emptyNote = WatchSyncSessionDTO(
        id: nilNote.id, projectId: pid, startedAt: t0, endedAt: t0 + 300,
        focusNote: "", updatedAt: t0 + 400
    )
    let noteForward = SessionSyncMerge.merge(local: [nilNote], incoming: [emptyNote])
    let noteReverse = SessionSyncMerge.merge(local: [emptyNote], incoming: [nilNote])
    TestRunner.check(noteForward == noteReverse, "focusNote nil vs 空串合并满足交换律")
    TestRunner.check(noteForward.merged.first?.focusNote == "", "nil 与空串竞争时确定性取非 nil 空串")

    // 4. 60 条会话快照序列化体积 < 40KB（applicationContext 安全余量）
    var recentSessions: [WatchSyncSessionDTO] = []
    for i in 0..<60 {
        let started = t0.addingTimeInterval(Double(i) * 3600)
        recentSessions.append(
            WatchSyncSessionDTO(
                id: UUID(),
                projectId: pid,
                startedAt: started,
                endedAt: started.addingTimeInterval(1500 + Double(i % 5) * 300),
                pausedAt: nil,
                pausedDuration: Double(i % 3) * 30,
                isDeepMode: i % 2 == 0,
                targetDuration: i % 2 == 0 ? 2700 : nil,
                focusNote: "Chopin Nocturne Op.9 bars \(i + 1)",
                updatedAt: started.addingTimeInterval(2400),
                isDeleted: i % 17 == 0
            )
        )
    }
    var projects: [WatchSyncProjectDTO] = []
    for i in 0..<6 {
        let projectId = i == 0 ? pid : UUID()
        let accent = i % 2 == 0 ? "glacier" : "sage"
        projects.append(WatchSyncProjectDTO(
            id: projectId,
            name: "Project \(i + 1)",
            accentId: accent,
            isArchived: false,
            sortOrder: i,
            updatedAt: t0,
            totalSeconds: Double(i) * 3600
        ))
    }
    let dailyMinutes = (0..<365).map { $0 % 90 }
    let snapshot = WatchSyncSnapshot(
        generatedAt: t0,
        selectedProjectId: pid,
        themeId: "midnight",
        isProUnlocked: true,
        projects: projects,
        activeSession: nil,
        recentSessions: recentSessions,
        yearlyActiveDays: 210,
        yearlyTotalSeconds: 7_560_000,
        yearlyDailyMinutes: dailyMinutes
    )
    TestRunner.check(snapshot.schemaVersion == 1, "WatchSyncSnapshot schemaVersion 初始值为 1")
    do {
        let data = try JSONEncoder().encode(snapshot)
        TestRunner.check(
            data.count < 40 * 1024,
            "60 条会话快照 JSON < 40KB（实测 \(data.count) bytes）"
        )
        let decoded = try JSONDecoder().decode(WatchSyncSnapshot.self, from: data)
        TestRunner.check(decoded == snapshot, "WatchSyncSnapshot Codable 往返一致")
        TestRunner.check(decoded.projects.first(where: { $0.id == pid })?.totalSeconds == 0, "项目 totalSeconds 往返保留")
        TestRunner.check(decoded.yearlyDailyMinutes == dailyMinutes, "年度每日分钟数组往返保留")
    } catch {
        TestRunner.check(false, "WatchSyncSnapshot 编解码抛错: \(error)")
    }
}

TestRunner.finish()
