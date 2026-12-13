import Foundation

public struct MilestoneProgress: Sendable, Equatable {
    public var currentRate: Double
    public var reachedThresholds: [Double]
    public var nextThreshold: Double?
    /// Days from `now` until the next threshold. Nil for per-use mode or zero net cost.
    public var daysToNext: Int?

    public init(
        currentRate: Double,
        reachedThresholds: [Double],
        nextThreshold: Double?,
        daysToNext: Int?
    ) {
        self.currentRate = currentRate
        self.reachedThresholds = reachedThresholds
        self.nextThreshold = nextThreshold
        self.daysToNext = daysToNext
    }
}

public enum MilestoneEngine {
    /// Positive reinforcement ladder in the active currency unit.
    public static let thresholds: [Double] = [100, 50, 20, 10, 5, 2, 1, 0.5, 0.25, 0.1]

    public static func progress(
        for item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> MilestoneProgress {
        let rate = OwnershipEngine.effectiveCost(of: item, at: now, calendar: calendar)
        let reached = thresholds.filter { rate <= $0 }
        // Thresholds descend: first element below current rate is the next goal.
        let next = thresholds.first { $0 < rate }

        var days: Int?
        if item.trackingMode == .perDay, let next, next > 0 {
            let targetDays = ceil(OwnershipEngine.netCost(of: item) / next)
            let currentDays = Double(OwnershipEngine.daysHeld(of: item, at: now, calendar: calendar))
            days = max(0, Int(targetDays - currentDays))
        }

        return MilestoneProgress(
            currentRate: rate,
            reachedThresholds: reached,
            nextThreshold: next,
            daysToNext: days
        )
    }
}
