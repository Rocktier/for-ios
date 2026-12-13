import Foundation

/// 商业化免费/付费两档的功能裁剪。nil 表示无限制（完整功能）。
public struct PlanLimits: Sendable {
    /// 活跃项目数量上限；nil = 无限。
    public let maxActiveProjects: Int?
    /// 热力图可见天数；nil = 完整。
    public let heatmapDays: Int?
    /// 历史记录可见天数；nil = 完整。
    public let historyDays: Int?

    public init(
        maxActiveProjects: Int?,
        heatmapDays: Int?,
        historyDays: Int?
    ) {
        self.maxActiveProjects = maxActiveProjects
        self.heatmapDays = heatmapDays
        self.historyDays = historyDays
    }

    /// 当前档位能否再建一个活跃项目（核心转化卡点）。
    public func canCreateProject(existingActive: Int) -> Bool {
        guard let max = maxActiveProjects else { return true }
        return existingActive < max
    }

    public static let free = PlanLimits(maxActiveProjects: 1, heatmapDays: 30, historyDays: 14)
    public static let paid = PlanLimits(maxActiveProjects: nil, heatmapDays: nil, historyDays: nil)
}
