import Foundation

/// 成本衰减曲线采样：支持平方根时间轴与维修/升级阶跃事件打钉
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

public struct CostDecayEventMarker: Sendable, Equatable, Identifiable {
    public var id: UUID { event.id }
    public let fraction: Double
    public let day: Double
    public let rate: Double
    public let event: ItemLedgerEvent

    public init(fraction: Double, day: Double, rate: Double, event: ItemLedgerEvent) {
        self.fraction = fraction
        self.day = day
        self.rate = rate
        self.event = event
    }
}

public enum CostDecaySeries {
    /// 采样 `samples` 个点（至少 2 个），首点 Day 1、末点今天。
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

    /// 含维修/升级阶跃事件的真实折旧曲线（花钱续命当日微抬，随后再次被时间摊平）
    public static func points(
        for item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current,
        samples: Int = 41,
        scale: CostDecayScale = .squareRoot
    ) -> [CostDecayPoint] {
        let count = max(2, samples)
        let totalDays = max(1, OwnershipEngine.daysHeld(of: item, at: now, calendar: calendar))
        let start = calendar.startOfDay(for: item.purchasedAt)
        let basePrice = max(0, item.price)
        let resaleOffset = item.status == .sold ? max(0, item.soldPrice ?? 0) : 0

        if item.events.isEmpty {
            return points(netCost: OwnershipEngine.netCost(of: item), daysHeld: totalDays, samples: count, scale: scale)
        }

        return (0..<count).map { index in
            let t = Double(index) / Double(count - 1)
            let shaped = scale == .squareRoot ? t * t : t
            let day = 1 + Double(totalDays - 1) * shaped
            let sampleDate = calendar.date(byAdding: .day, value: Int(day.rounded()) - 1, to: start) ?? now
            let eventSum = item.events.reduce(0.0) { acc, ev in
                calendar.startOfDay(for: ev.date) <= sampleDate ? acc + max(0, ev.cost) : acc
            }
            let cumulative = max(0, basePrice + eventSum - (index == count - 1 ? resaleOffset : 0))
            return CostDecayPoint(day: day, rate: cumulative / max(1, day))
        }
    }

    /// 计算各维修/升级事件在平方根横轴上的精确落点，用于在曲线上打精密刻度钉
    public static func eventMarkers(
        for item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current,
        scale: CostDecayScale = .squareRoot
    ) -> [CostDecayEventMarker] {
        let totalDays = max(1, OwnershipEngine.daysHeld(of: item, at: now, calendar: calendar))
        let start = calendar.startOfDay(for: item.purchasedAt)
        let basePrice = max(0, item.price)

        return item.events.compactMap { event in
            let eventDayStart = calendar.startOfDay(for: event.date)
            let diff = calendar.dateComponents([.day], from: start, to: eventDayStart).day ?? 0
            let dayIndex = Double(max(1, min(totalDays, diff + 1)))
            let linear = totalDays > 1 ? (dayIndex - 1) / Double(totalDays - 1) : 1.0
            let fraction = scale == .squareRoot ? sqrt(max(0, min(1, linear))) : max(0, min(1, linear))
            let eventSum = item.events.reduce(0.0) { acc, ev in
                calendar.startOfDay(for: ev.date) <= eventDayStart ? acc + max(0, ev.cost) : acc
            }
            let rate = (basePrice + eventSum) / max(1, dayIndex)
            return CostDecayEventMarker(fraction: fraction, day: dayIndex, rate: rate, event: event)
        }
    }
}
