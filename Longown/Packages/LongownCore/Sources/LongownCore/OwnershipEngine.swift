import Foundation

public struct OwnershipSummary: Sendable, Equatable {
    public var activeCount: Int
    public var totalHeld: Double
    public var dailyBurn: Double
    public var avgDaysHeld: Double

    public init(activeCount: Int, totalHeld: Double, dailyBurn: Double, avgDaysHeld: Double) {
        self.activeCount = activeCount
        self.totalHeld = totalHeld
        self.dailyBurn = dailyBurn
        self.avgDaysHeld = avgDaysHeld
    }
}

/// Single source of truth for Cost ÷ Time. Pure Foundation, no UI dependency.
public enum OwnershipEngine {
    /// Inclusive natural days. Purchased day counts as day 1; a future purchase
    /// date is clamped to 1 so division never hits zero.
    public static func daysHeld(
        of item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let start = calendar.startOfDay(for: item.purchasedAt)
        let endSource = item.status == .active ? now : (item.endedAt ?? now)
        let end = calendar.startOfDay(for: endSource)
        guard end >= start else { return 1 }
        let diff = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        return max(1, diff + 1)
    }

    /// Sold items net out resale value; a sale at or above purchase price is zero.
    public static func netCost(of item: OwnedItem) -> Double {
        guard item.status == .sold else { return max(0, item.price) }
        return max(0, item.price - max(0, item.soldPrice ?? 0))
    }

    public static func dailyCost(
        of item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        netCost(of: item) / Double(daysHeld(of: item, at: now, calendar: calendar))
    }

    /// Cost Per Wear/Use. `usageCount` floors at 1 for the same divide-by-zero guard.
    public static func perUseCost(of item: OwnedItem) -> Double {
        netCost(of: item) / Double(max(1, item.usageCount))
    }

    /// Rate used by both UI and milestone logic.
    public static func effectiveCost(
        of item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        item.trackingMode == .perUse
            ? perUseCost(of: item)
            : dailyCost(of: item, at: now, calendar: calendar)
    }

    public static func summary(
        of items: [OwnedItem],
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> OwnershipSummary {
        let active = items.filter { $0.status == .active }
        guard !active.isEmpty else {
            return OwnershipSummary(activeCount: 0, totalHeld: 0, dailyBurn: 0, avgDaysHeld: 0)
        }
        // 「Longown Pro」示例元商品是产品演示行，不计入资产总额与日均成本。
        let billable = active.filter { $0.id != SampleCatalog.proItemID }
        let totalHeld = billable.reduce(0) { $0 + max(0, $1.price) }
        let dailyBurn = billable.reduce(0) { $0 + effectiveCost(of: $1, at: now, calendar: calendar) }
        let totalDays = active.reduce(0) { $0 + daysHeld(of: $1, at: now, calendar: calendar) }
        return OwnershipSummary(
            activeCount: active.count,
            totalHeld: totalHeld,
            dailyBurn: dailyBurn,
            avgDaysHeld: Double(totalDays) / Double(active.count)
        )
    }

    /// How much the combined daily cost fell versus one day earlier. Never negative:
    /// a newly added item raises today's burn, it does not produce a fake "gain".
    public static func dailyCostDrop(
        of items: [OwnedItem],
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let todayBurn = summary(of: items, at: now, calendar: calendar).dailyBurn
        let yesterdayBurn = summary(of: items, at: yesterday, calendar: calendar).dailyBurn
        return max(0, yesterdayBurn - todayBurn)
    }

    /// 模拟若按 estimatedResale 立即转手后的净日均/单次成本，不修改原物品状态。
    public static func simulatedNetDailyCost(
        of item: OwnedItem,
        estimatedResale: Double,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        let net = max(0, item.price - max(0, estimatedResale))
        let divisor = item.trackingMode == .perUse
            ? Double(max(1, item.usageCount))
            : Double(daysHeld(of: item, at: now, calendar: calendar))
        return net / divisor
    }
}
