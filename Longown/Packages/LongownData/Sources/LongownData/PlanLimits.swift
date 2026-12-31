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

    public static let free = PlanLimits(maxActiveItems: 3)
    public static let paid = PlanLimits(maxActiveItems: nil)
}

/// Free-tier metering that is not tied to item count. Stored in UserDefaults so
/// the limit survives relaunch without an account or server.
public enum FreeUsage {
    public static let receiptScanLimit = 2
    public static let receiptScansKey = "longown.free.receiptScansUsed"
    public static let preBuyLimit = 1
    public static let preBuyUsedKey = "longown.free.preBuyUsed"

    public static func preBuyUsed(defaults: UserDefaults = .standard) -> Int {
        max(0, defaults.integer(forKey: preBuyUsedKey))
    }

    public static func remainingPreBuys(defaults: UserDefaults = .standard) -> Int {
        max(0, preBuyLimit - preBuyUsed(defaults: defaults))
    }

    public static func recordPreBuyUse(defaults: UserDefaults = .standard) {
        defaults.set(preBuyUsed(defaults: defaults) + 1, forKey: preBuyUsedKey)
    }

    public static func receiptScansUsed(defaults: UserDefaults = .standard) -> Int {
        max(0, defaults.integer(forKey: receiptScansKey))
    }

    public static func remainingReceiptScans(defaults: UserDefaults = .standard) -> Int {
        max(0, receiptScanLimit - receiptScansUsed(defaults: defaults))
    }

    public static func recordReceiptScan(defaults: UserDefaults = .standard) {
        defaults.set(receiptScansUsed(defaults: defaults) + 1, forKey: receiptScansKey)
    }

    public static func resetReceiptScans(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: receiptScansKey)
    }
}
