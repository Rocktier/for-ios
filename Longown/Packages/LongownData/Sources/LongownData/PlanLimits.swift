import Foundation

/// Free/paid gating. `nil` means unlimited. Archived items (retired/sold) are
/// never counted by callers, which keeps the free tier a positive nudge.
public struct PlanLimits: Sendable {
    public let maxActiveItems: Int?

    public init(maxActiveItems: Int?) {
        self.maxActiveItems = maxActiveItems
    }

    public func canAddItem(activeCount: Int) -> Bool {
        guard let max = maxActiveItems else { return true }
        return activeCount < max
    }

    public static let free = PlanLimits(maxActiveItems: 10)
    public static let paid = PlanLimits(maxActiveItems: nil)
}
