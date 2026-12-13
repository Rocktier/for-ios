import Foundation

/// 成本衰减曲线的采样（1.1 UI 预研，暂未接入视图）。
///
/// 为什么需要它：`CostDecayChart` 现在按天数线性采样。对 400+ 天的物品，
/// Day 1 → Day 30 的剧烈下跌被压进横轴最左侧 5%，画面像一根 L 形折线；
/// 平方根时间轴把早期天数拉开，曲线才呈现应有的衰减弧线。
public enum CostDecayScale: String, Sendable, Equatable {
    case linear
    case squareRoot
}

public struct CostDecayPoint: Sendable, Equatable {
    public let day: Double
    public let rate: Double

    public init(day: Double, rate: Double) {
        self.day = day
        self.rate = rate
    }
}

public enum CostDecaySeries {
    /// 采样 `samples` 个点（至少 2 个），首点 Day 1、末点今天。
    /// `daysHeld` 小于 1 时按 1 处理，与 `OwnershipEngine` 的除零保护一致。
    public static func points(
        netCost: Double,
        daysHeld: Int,
        samples: Int,
        scale: CostDecayScale
    ) -> [CostDecayPoint] {
        let count = max(2, samples)
        let lastDay = Double(max(1, daysHeld))
        return (0..<count).map { index in
            let t = Double(index) / Double(count - 1)
            let shaped = scale == .squareRoot ? t * t : t
            let day = 1 + (lastDay - 1) * shaped
            return CostDecayPoint(day: day, rate: netCost / max(1, day))
        }
    }
}