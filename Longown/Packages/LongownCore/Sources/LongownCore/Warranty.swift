import Foundation

public enum WarrantyStatus: String, Sendable, Equatable {
    case none
    case active
    case expiringSoon
    case expired
}

public struct WarrantyInfo: Sendable, Equatable {
    public var status: WarrantyStatus
    public var remainingDays: Int?

    public init(status: WarrantyStatus, remainingDays: Int?) {
        self.status = status
        self.remainingDays = remainingDays
    }
}

public enum WarrantyEngine {
    /// Remaining natural days. 30 days or fewer triggers `expiringSoon`.
    public static func info(
        for item: OwnedItem,
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> WarrantyInfo {
        guard let expiry = item.warrantyExpiresAt else {
            return WarrantyInfo(status: .none, remainingDays: nil)
        }
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: expiry)
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        if days < 0 { return WarrantyInfo(status: .expired, remainingDays: days) }
        if days <= 30 { return WarrantyInfo(status: .expiringSoon, remainingDays: days) }
        return WarrantyInfo(status: .active, remainingDays: days)
    }
}
