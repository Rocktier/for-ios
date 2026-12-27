import Foundation

public struct OwnershipSummary: Sendable, Equatable {
    public var activeCount: Int
    public var totalHeld: Double
    public var dailyBurn: Double
    public var avgDaysHeld: Double
    public var perUseCount: Int

    public init(
        activeCount: Int,
        totalHeld: Double,
        dailyBurn: Double,
        avgDaysHeld: Double,
        perUseCount: Int = 0
    ) {
        self.activeCount = activeCount
        self.totalHeld = totalHeld
        self.dailyBurn = dailyBurn
        self.avgDaysHeld = avgDaysHeld
        self.perUseCount = perUseCount
    }
}

public struct BenchmarkMatch: Sendable, Equatable {
    public let itemName: String
    public let itemDailyCost: Double
    public let deltaRatio: Double   // 负数表示比账本参考物更便宜

    public init(itemName: String, itemDailyCost: Double, deltaRatio: Double) {
        self.itemName = itemName
        self.itemDailyCost = itemDailyCost
        self.deltaRatio = deltaRatio
    }
}

/// Pre-Buy Calibrator 买前精密模拟结果
public struct AcquisitionProjection: Sendable, Equatable {
    public let price: Double
    public let expectedYears: Double
    public let expectedResaleRatio: Double
    public let projectedNetCost: Double
    public let projectedDailyCost: Double
    public let dateReachingOnePerDay: Date?
    public let nearestBenchmarkedItem: BenchmarkMatch?

    public init(
        price: Double,
        expectedYears: Double,
        expectedResaleRatio: Double,
        projectedNetCost: Double,
        projectedDailyCost: Double,
        dateReachingOnePerDay: Date?,
        nearestBenchmarkedItem: BenchmarkMatch?
    ) {
        self.price = price
        self.expectedYears = expectedYears
        self.expectedResaleRatio = expectedResaleRatio
        self.projectedNetCost = projectedNetCost
        self.projectedDailyCost = projectedDailyCost
        self.dateReachingOnePerDay = dateReachingOnePerDay
        self.nearestBenchmarkedItem = nearestBenchmarkedItem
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

    /// 计入维修/升级等事件花费；已售物品再扣除转手回血金额（最低为 0）。
    public static func maintenanceCost(of item: OwnedItem, upTo date: Date? = nil) -> Double {
        item.events.reduce(0) { acc, event in
            if let date, event.date > date { return acc }
            return acc + max(0, event.cost)
        }
    }

    public static func netCost(of item: OwnedItem) -> Double {
        let gross = max(0, item.price) + maintenanceCost(of: item)
        guard item.status == .sold else { return gross }
        return max(0, gross - max(0, item.soldPrice ?? 0))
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
        // 严格剔除 `.considering` 观察单与 `SampleCatalog.proItemID` 演示行，避免污染任何指标
        let realActive = items.filter { $0.status == .active && $0.id != SampleCatalog.proItemID }
        guard !realActive.isEmpty else {
            return OwnershipSummary(activeCount: 0, totalHeld: 0, dailyBurn: 0, avgDaysHeld: 0, perUseCount: 0)
        }
        let totalHeld = realActive.reduce(0) { $0 + netCost(of: $1) }
        // 严格分离量纲：dailyBurn 仅汇总 `.perDay` 物品，不把 $/use 硬加进 $/day
        let perDayItems = realActive.filter { $0.trackingMode == .perDay }
        let perUseItems = realActive.filter { $0.trackingMode == .perUse }
        let dailyBurn = perDayItems.reduce(0) { $0 + dailyCost(of: $1, at: now, calendar: calendar) }
        let totalDays = realActive.reduce(0) { $0 + daysHeld(of: $1, at: now, calendar: calendar) }
        return OwnershipSummary(
            activeCount: realActive.count,
            totalHeld: totalHeld,
            dailyBurn: dailyBurn,
            avgDaysHeld: Double(totalDays) / Double(realActive.count),
            perUseCount: perUseItems.count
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
        let gross = max(0, item.price) + maintenanceCost(of: item)
        let net = max(0, gross - max(0, estimatedResale))
        let divisor = item.trackingMode == .perUse
            ? Double(max(1, item.usageCount))
            : Double(daysHeld(of: item, at: now, calendar: calendar))
        return net / divisor
    }

    /// Pre-Buy Calibrator 纯函数引擎：计算买前目标日均价、破 1 单位/天日期及账本锚点对比
    public static func projectAcquisition(
        price: Double,
        expectedYears: Double,
        expectedResaleRatio: Double,
        currencyCode: String,
        existingItems: [OwnedItem],
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> AcquisitionProjection {
        let clampedPrice = max(0, price)
        let clampedYears = max(0.5, min(10.0, expectedYears))
        let clampedResale = max(0.0, min(0.7, expectedResaleRatio))
        let net = clampedPrice * (1.0 - clampedResale)
        let days = max(1.0, (clampedYears * 365.0).rounded())
        let daily = net / days

        let oneUnit = CurrencyFormat.milestoneScale(currencyCode)
        let oneDate: Date?
        if net > oneUnit, oneUnit > 0 {
            let neededDays = Int(ceil(net / oneUnit))
            oneDate = calendar.date(byAdding: .day, value: neededDays, to: calendar.startOfDay(for: now))
        } else {
            oneDate = nil
        }

        // 在同币种真实活跃按天物品中找日均成本最接近的一件做直觉锚点
        let candidates = existingItems.filter {
            $0.status == .active &&
                $0.id != SampleCatalog.proItemID &&
                $0.trackingMode == .perDay &&
                $0.currencyCode == currencyCode
        }
        let nearest: BenchmarkMatch? = candidates
            .map { item -> (OwnedItem, Double) in
                (item, dailyCost(of: item, at: now, calendar: calendar))
            }
            .min { abs($0.1 - daily) < abs($1.1 - daily) }
            .map { pair in
                let delta = pair.1 > 0 ? (daily - pair.1) / pair.1 : 0
                return BenchmarkMatch(itemName: pair.0.name, itemDailyCost: pair.1, deltaRatio: delta)
            }

        return AcquisitionProjection(
            price: clampedPrice,
            expectedYears: clampedYears,
            expectedResaleRatio: clampedResale,
            projectedNetCost: net,
            projectedDailyCost: daily,
            dateReachingOnePerDay: oneDate,
            nearestBenchmarkedItem: nearest
        )
    }
}
