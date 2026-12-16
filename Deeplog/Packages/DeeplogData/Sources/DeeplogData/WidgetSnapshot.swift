import Foundation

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
