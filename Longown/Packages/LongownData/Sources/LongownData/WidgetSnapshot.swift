import Foundation
import LongownCore

/// Compact values the app writes to App Group UserDefaults. The Widget never
/// builds a CloudKit container; it only decodes this snapshot and recalculates
/// midnight drops locally from `purchasedAt` + `netCost`.
public struct WidgetItemSnapshot: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var dailyCost: Double
    public var daysHeld: Int
    public var currencyCode: String?
    public var trackingMode: String?
    /// 供 Widget 跨午夜自动重算降价，无需打开 App
    public var purchasedAt: Date?
    public var netCost: Double?
    public var usageCount: Int?

    public init(
        id: UUID,
        name: String,
        dailyCost: Double,
        daysHeld: Int,
        currencyCode: String? = nil,
        trackingMode: String? = nil,
        purchasedAt: Date? = nil,
        netCost: Double? = nil,
        usageCount: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.dailyCost = dailyCost
        self.daysHeld = daysHeld
        self.currencyCode = currencyCode
        self.trackingMode = trackingMode
        self.purchasedAt = purchasedAt
        self.netCost = netCost
        self.usageCount = usageCount
    }

    public var supportsUseIncrement: Bool {
        trackingMode == TrackingMode.perUse.rawValue
    }

    public func recalculated(at date: Date, calendar: Calendar = .current) -> WidgetItemSnapshot {
        guard !supportsUseIncrement, let purchasedAt, let netCost else { return self }
        let start = calendar.startOfDay(for: purchasedAt)
        let end = calendar.startOfDay(for: date)
        let diff = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        let days = max(1, diff + 1)
        var copy = self
        copy.daysHeld = days
        copy.dailyCost = max(0, netCost) / Double(days)
        return copy
    }

    /// 距下一里程碑的剩余天数（供锁屏小组件显示，如 `Sony A7IV · 6d to $2/day`）
    public func nextMilestoneSummary(at date: Date = Date(), fallbackCurrency: String = "USD") -> (threshold: Double, daysRemaining: Int)? {
        guard !supportsUseIncrement, let netCost, netCost > 0 else { return nil }
        let code = currencyCode ?? fallbackCurrency
        let current = recalculated(at: date)
        let thresholds = MilestoneEngine.thresholds(for: code)
        guard let next = thresholds.first(where: { $0 < current.dailyCost }), next > 0 else { return nil }
        let targetDays = Int(ceil(netCost / next))
        return (next, max(0, targetDays - current.daysHeld))
    }
}

public struct WidgetSnapshot: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var generatedAt: Date
    public var activeCount: Int
    public var dailyBurn: Double
    public var totalHeld: Double
    public var currencyCode: String
    public var topItems: [WidgetItemSnapshot]
    /// 当天相较昨日的自动日均降幅（跨午夜重算时同步更新）
    public var todayDrop: Double?

    public init(
        schemaVersion: Int = 2,
        generatedAt: Date = Date(),
        activeCount: Int,
        dailyBurn: Double,
        totalHeld: Double,
        currencyCode: String = "USD",
        topItems: [WidgetItemSnapshot],
        todayDrop: Double? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.activeCount = activeCount
        self.dailyBurn = dailyBurn
        self.totalHeld = totalHeld
        self.currencyCode = currencyCode
        self.topItems = topItems
        self.todayDrop = todayDrop
    }

    /// 跨午夜自动降价重算：不打开 App，桌面数字次日 00:01 自动跳低
    public func recalculated(at date: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        let updatedItems = topItems.map { $0.recalculated(at: date, calendar: calendar) }
        let matchingPerDay = updatedItems.filter { !$0.supportsUseIncrement && ($0.currencyCode ?? currencyCode) == currencyCode && $0.purchasedAt != nil && $0.netCost != nil }
        guard !matchingPerDay.isEmpty else {
            var copy = self
            copy.generatedAt = date
            copy.topItems = updatedItems
            return copy
        }
        // 用原快照基准时间与目标日差额做增量调整，兼容活跃物品 > 3 件的总 dailyBurn
        let baselineItems = topItems.map { $0.recalculated(at: generatedAt, calendar: calendar) }
        let baseSum = baselineItems
            .filter { !$0.supportsUseIncrement && ($0.currencyCode ?? currencyCode) == currencyCode }
            .reduce(0) { $0 + $1.dailyCost }
        let nextSum = matchingPerDay.reduce(0) { $0 + $1.dailyCost }
        let delta = max(0, baseSum - nextSum)

        let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        let yestSum = topItems
            .filter { !$0.supportsUseIncrement && ($0.currencyCode ?? currencyCode) == currencyCode && $0.purchasedAt != nil && $0.netCost != nil }
            .map { $0.recalculated(at: yesterday, calendar: calendar) }
            .reduce(0) { $0 + $1.dailyCost }

        var copy = self
        copy.generatedAt = date
        copy.topItems = updatedItems
        copy.dailyBurn = max(0, dailyBurn - delta)
        copy.todayDrop = max(0, yestSum - nextSum)
        return copy
    }
}
