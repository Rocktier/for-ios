import Foundation

/// 分类装备合集的日均与总额（EDC / Desk / Wardrobe 等由类别直接聚合）。
public struct CategoryBundle: Sendable, Equatable, Identifiable {
    public let category: ItemCategory
    public let itemCount: Int
    public let totalSpend: Double
    public let dailyBurn: Double

    public var id: String { category.rawValue }

    public init(category: ItemCategory, itemCount: Int, totalSpend: Double, dailyBurn: Double) {
        self.category = category
        self.itemCount = itemCount
        self.totalSpend = totalSpend
        self.dailyBurn = dailyBurn
    }
}

public enum CategoryBundleEngine {
    /// 只统计真实活跃且与展示币种一致的物品；`.considering` 与示例行永不污染。
    public static func bundles(
        of items: [OwnedItem],
        currencyCode: String,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> [CategoryBundle] {
        let eligible = items.filter {
            $0.status == .active &&
                $0.id != SampleCatalog.proItemID &&
                $0.currencyCode == currencyCode
        }
        let grouped = Dictionary(grouping: eligible) { $0.category }
        return grouped.map { category, list in
            let spend = list.reduce(0.0) { $0 + OwnershipEngine.netCost(of: $1) }
            let daily = list
                .filter { $0.trackingMode == .perDay }
                .reduce(0.0) { $0 + OwnershipEngine.dailyCost(of: $1, at: now, calendar: calendar) }
            return CategoryBundle(
                category: category,
                itemCount: list.count,
                totalSpend: spend,
                dailyBurn: daily
            )
        }
        .sorted {
            if abs($0.dailyBurn - $1.dailyBurn) > 1e-9 { return $0.dailyBurn > $1.dailyBurn }
            if abs($0.totalSpend - $1.totalSpend) > 1e-9 { return $0.totalSpend > $1.totalSpend }
            return $0.category.rawValue < $1.category.rawValue
        }
    }
}
