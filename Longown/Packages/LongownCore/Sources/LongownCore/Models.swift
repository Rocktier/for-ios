import Foundation

/// Fixed identities for first-run sample rows that are product demos rather than
/// user assets. Shared so the App and the Widget strip them from money totals.
public enum SampleCatalog {
    public static let proItemID = UUID(uuidString: "4640EF1D-ED67-4486-9690-B860F319E698")!
}

public enum ItemCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case tech
    case gear
    case home
    case clothing
    case consumable
    case other

    public var id: String { rawValue }
}

public enum ItemStatus: String, Codable, Sendable, CaseIterable, Identifiable {
    case active
    case retired
    case sold

    public var id: String { rawValue }
}

/// Cost basis. `perUse` is reserved for v1.1 Cost Per Wear/Use UI.
public enum TrackingMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case perDay
    case perUse

    public var id: String { rawValue }
}

/// Raw string fields keep Codable decoding tolerant of future enum cases.
public struct OwnedItem: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var categoryRaw: String
    public var price: Double
    public var currencyCode: String
    public var purchasedAt: Date
    public var statusRaw: String
    public var endedAt: Date?
    public var soldPrice: Double?
    public var warrantyExpiresAt: Date?
    public var photoFilename: String?
    public var note: String?
    public var createdAt: Date

    // Future-proof fields: defaults keep MVP schema stable across migration.
    public var trackingModeRaw: String
    public var usageCount: Int
    public var receiptPhotoFilename: String?
    public var serialNumber: String?

    public init(
        id: UUID = UUID(),
        name: String,
        category: ItemCategory = .other,
        price: Double,
        currencyCode: String = "USD",
        purchasedAt: Date = Date(),
        status: ItemStatus = .active,
        endedAt: Date? = nil,
        soldPrice: Double? = nil,
        warrantyExpiresAt: Date? = nil,
        photoFilename: String? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        trackingMode: TrackingMode = .perDay,
        usageCount: Int = 0,
        receiptPhotoFilename: String? = nil,
        serialNumber: String? = nil
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = category.rawValue
        self.price = price
        self.currencyCode = currencyCode
        self.purchasedAt = purchasedAt
        self.statusRaw = status.rawValue
        self.endedAt = endedAt
        self.soldPrice = soldPrice
        self.warrantyExpiresAt = warrantyExpiresAt
        self.photoFilename = photoFilename
        self.note = note
        self.createdAt = createdAt
        self.trackingModeRaw = trackingMode.rawValue
        self.usageCount = usageCount
        self.receiptPhotoFilename = receiptPhotoFilename
        self.serialNumber = serialNumber
    }

    public var category: ItemCategory {
        ItemCategory(rawValue: categoryRaw) ?? .other
    }

    public var status: ItemStatus {
        ItemStatus(rawValue: statusRaw) ?? .active
    }

    public var trackingMode: TrackingMode {
        TrackingMode(rawValue: trackingModeRaw) ?? .perDay
    }
}
