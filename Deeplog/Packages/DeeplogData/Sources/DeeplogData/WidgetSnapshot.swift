import Foundation
import DeeplogCore

/// App → Widget 的状态快照（Task 10 / 1.2 三尺寸扩展）。
/// 字段级快照比传整段会话列表更稳：Widget 不重新聚合，渲染只看这几个值；
/// 放在 DeeplogData 以便 App 与 Widget 共享同一份定义。
///
/// 1.2 新增字段全部 optional：老版本写下的快照仍能解码（缺失即 nil），
/// Widget 侧对 nil 降级渲染，不会因为一次结构升级显示成空白。
public struct WidgetSnapshot: Codable, Sendable {
    public var projectTitle: String
    public var projectHours: Double
    public var targetHours: Double?
    public var todayHours: Double
    public var isRunning: Bool
    /// 近 7 天每日小时数，旧 → 新（最后一个 = 今天）。
    public var weekHours: [Double]?
    /// 最近三条已结束记录，新 → 旧。
    public var recent: [WidgetRecentSession]?
    /// 全部项目累计小时（大尺寸页脚用）。
    public var totalHours: Double?
    /// 当年专注年轮（锁屏 accessory 小组件用）。全部 optional：旧快照缺字段时降级渲染。
    public var annualYear: Int?
    public var annualHours: Double?
    public var annualActiveDays: Int?
    /// 当年逐日小时数（1 月 1 日起，长度 = 当年天数），用于画迷你年轮。
    public var annualDayHours: [Double]?

    public init(
        projectTitle: String,
        projectHours: Double,
        targetHours: Double?,
        todayHours: Double,
        isRunning: Bool,
        weekHours: [Double]? = nil,
        recent: [WidgetRecentSession]? = nil,
        totalHours: Double? = nil,
        annualYear: Int? = nil,
        annualHours: Double? = nil,
        annualActiveDays: Int? = nil,
        annualDayHours: [Double]? = nil
    ) {
        self.projectTitle = projectTitle
        self.projectHours = projectHours
        self.targetHours = targetHours
        self.todayHours = todayHours
        self.isRunning = isRunning
        self.weekHours = weekHours
        self.recent = recent
        self.totalHours = totalHours
        self.annualYear = annualYear
        self.annualHours = annualHours
        self.annualActiveDays = annualActiveDays
        self.annualDayHours = annualDayHours
    }
}

/// Widget 里的一条最近记录（只带渲染需要的几个值）。
public struct WidgetRecentSession: Codable, Sendable, Identifiable {
    public var id: UUID
    public var projectTitle: String
    public var seconds: TimeInterval
    public var endedAt: Date

    public init(id: UUID = UUID(), projectTitle: String, seconds: TimeInterval, endedAt: Date) {
        self.id = id
        self.projectTitle = projectTitle
        self.seconds = seconds
        self.endedAt = endedAt
    }
}

// MARK: - 唯一共享快照聚合器（AppModel 与 AppIntents 共用，消除状态断层）

public extension WidgetSnapshot {
    /// 按主 App 与 Widget 统一口径从项目与会话列表实时生成快照。
    /// 优先级：运行中 / 暂停中未结束会话所属项目 > preferredProjectId > 最近已结束会话所属项目 > 首个活跃项目。
    static func build(
        projects: [Project],
        sessions: [PracticeSession],
        preferredProjectId: UUID? = nil,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> WidgetSnapshot? {
        let activeProjects = projects
            .filter { !$0.isArchived }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }

        let running = sessions.first { $0.lastResumedAt != nil }
        let paused = sessions.first { $0.endedAt == nil && $0.lastResumedAt == nil }
        let activeSession = running ?? paused

        let currentProject: Project? = {
            if let active = activeSession,
               let match = projects.first(where: { $0.id == active.projectId }) {
                return match
            }
            if let preferredProjectId,
               let match = activeProjects.first(where: { $0.id == preferredProjectId }) {
                return match
            }
            if let recent = sessions
                .filter({ $0.endedAt != nil })
                .max(by: { ($0.endedAt ?? .distantPast) < ($1.endedAt ?? .distantPast) }),
               let match = projects.first(where: { $0.id == recent.projectId }) {
                return match
            }
            return activeProjects.first
        }()

        guard let project = currentProject else { return nil }

        let startOfToday = calendar.startOfDay(for: now)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        let projectHours = Aggregation.totalHours(of: project.id, in: sessions, at: now)
        let todayEndedHours = Aggregation.hours(
            from: startOfToday,
            to: startOfTomorrow,
            of: project.id,
            in: sessions,
            at: now
        )
        // 若当前有运行/暂停中且属于该项目的会话（今天开始），也计入今日实时显示，避免桌面看到 0.0 h
        let liveTodayExtra: Double
        if let active = activeSession,
           active.projectId == project.id,
           calendar.isDate(active.startedAt, inSameDayAs: now) {
            liveTodayExtra = TimerEngine.totalSeconds(of: active, at: now) / 3600
        } else {
            liveTodayExtra = 0
        }
        let todayHours = todayEndedHours + liveTodayExtra

        let heatmapMap = Aggregation.heatmap(sessions: sessions, days: 7, calendar: calendar, now: now)
        let weekSeries = (0..<7).reversed().map { offset -> Double in
            let day = calendar.date(byAdding: .day, value: -offset, to: startOfToday) ?? startOfToday
            return (heatmapMap[day] ?? 0) / 3600
        }

        let recent: [WidgetRecentSession] = sessions
            .filter { $0.endedAt != nil }
            .sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }
            .prefix(3)
            .map { session in
                WidgetRecentSession(
                    id: session.id,
                    projectTitle: projects.first { $0.id == session.projectId }?.title ?? "",
                    seconds: session.accumulatedSeconds,
                    endedAt: session.endedAt ?? session.startedAt
                )
            }

        let totalAll = projects.reduce(0.0) { $0 + Aggregation.totalHours(of: $1.id, in: sessions, at: now) }
        let year = calendar.component(.year, from: now)
        let ringDays = Aggregation.annualRings(year: year, sessions: sessions, calendar: calendar, now: now)
        let annualHours = ringDays.reduce(0.0) { $0 + $1.hours }
        let annualActiveDays = ringDays.filter { $0.hours > 0 }.count

        return WidgetSnapshot(
            projectTitle: project.title,
            projectHours: projectHours,
            targetHours: project.targetHours,
            todayHours: todayHours,
            isRunning: running != nil,
            weekHours: weekSeries,
            recent: recent,
            totalHours: totalAll,
            annualYear: year,
            annualHours: annualHours,
            annualActiveDays: annualActiveDays,
            annualDayHours: ringDays.map(\.hours)
        )
    }
}
