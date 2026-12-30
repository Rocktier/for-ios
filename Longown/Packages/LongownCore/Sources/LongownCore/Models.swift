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
    /// 7-day cooling-off watchlist; excluded from free quota & money totals.
    case considering

    public var id: String { rawValue }
}

/// Cost basis: per-day amortization vs per-use / per-wear tracking.
public enum TrackingMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case perDay
    case perUse

    public var id: String { rawValue }
}

/// BIFL 全生命周期维护/升级/保养/保修事件
public enum LedgerEventKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case maintenance
    case upgrade
    case care
    case warranty

    public var id: String { rawValue }
}

public struct ItemLedgerEvent: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: UUID
    public var date: Date
    public var kind: LedgerEventKind
    public var title: String
    public var cost: Double
    public var note: String

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        kind: LedgerEventKind = .maintenance,
        title: String = "",
        cost: Double = 0,
        note: String = ""
    ) {
        self.id = id
        self.date = date
        self.kind = kind
        self.title = title
        self.cost = cost
        self.note = note
    }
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

    public var trackingModeRaw: String
    public var usageCount: Int
    public var receiptPhotoFilename: String?
    public var serialNumber: String?

    /// 冷静期观察单截止日期（仅 `.considering` 使用）
    public var coolingOffUntil: Date?
    /// 周期保养间隔（天）；配合最近一次保养事件或购买日计算下次保养到期。
    public var maintenanceIntervalDays: Int?
    /// 维修、升级、保养履历事件（编码进 CloudKit 单字段 `eventsJSON` 兼容迁移）
    public var events: [ItemLedgerEvent]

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
        serialNumber: String? = nil,
        coolingOffUntil: Date? = nil,
        maintenanceIntervalDays: Int? = nil,
        events: [ItemLedgerEvent] = []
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
        self.coolingOffUntil = coolingOffUntil
        self.maintenanceIntervalDays = maintenanceIntervalDays
        self.events = events
    }

    enum CodingKeys: String, CodingKey {
        case id, name, categoryRaw, price, currencyCode, purchasedAt, statusRaw
        case endedAt, soldPrice, warrantyExpiresAt, photoFilename, note, createdAt
        case trackingModeRaw, usageCount, receiptPhotoFilename, serialNumber
        case coolingOffUntil, maintenanceIntervalDays, events
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        categoryRaw = try c.decode(String.self, forKey: .categoryRaw)
        price = try c.decode(Double.self, forKey: .price)
        currencyCode = try c.decode(String.self, forKey: .currencyCode)
        purchasedAt = try c.decode(Date.self, forKey: .purchasedAt)
        statusRaw = try c.decode(String.self, forKey: .statusRaw)
        endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt)
        soldPrice = try c.decodeIfPresent(Double.self, forKey: .soldPrice)
        warrantyExpiresAt = try c.decodeIfPresent(Date.self, forKey: .warrantyExpiresAt)
        photoFilename = try c.decodeIfPresent(String.self, forKey: .photoFilename)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        trackingModeRaw = try c.decodeIfPresent(String.self, forKey: .trackingModeRaw) ?? TrackingMode.perDay.rawValue
        usageCount = try c.decodeIfPresent(Int.self, forKey: .usageCount) ?? 0
        receiptPhotoFilename = try c.decodeIfPresent(String.self, forKey: .receiptPhotoFilename)
        serialNumber = try c.decodeIfPresent(String.self, forKey: .serialNumber)
        coolingOffUntil = try c.decodeIfPresent(Date.self, forKey: .coolingOffUntil)
        maintenanceIntervalDays = try c.decodeIfPresent(Int.self, forKey: .maintenanceIntervalDays)
        events = try c.decodeIfPresent([ItemLedgerEvent].self, forKey: .events) ?? []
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
