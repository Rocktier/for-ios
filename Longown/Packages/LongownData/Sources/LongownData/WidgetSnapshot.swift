import Foundation

/// Compact values the app writes to App Group UserDefaults. The Widget never
/// builds a CloudKit container; it only decodes this snapshot.
public struct WidgetItemSnapshot: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var dailyCost: Double
    public var daysHeld: Int
    /// Optional so snapshots written before the per-item currency field still decode.
    public var currencyCode: String?

    public init(id: UUID, name: String, dailyCost: Double, daysHeld: Int, currencyCode: String? = nil) {
        self.id = id
        self.name = name
        self.dailyCost = dailyCost
        self.daysHeld = daysHeld
        self.currencyCode = currencyCode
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

    public init(
        schemaVersion: Int = 1,
        generatedAt: Date = Date(),
        activeCount: Int,
        dailyBurn: Double,
        totalHeld: Double,
        currencyCode: String = "USD",
        topItems: [WidgetItemSnapshot]
    ) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.activeCount = activeCount
        self.dailyBurn = dailyBurn
        self.totalHeld = totalHeld
        self.currencyCode = currencyCode
        self.topItems = topItems
    }
}
