import Foundation
import SwiftData
import LongownCore
import LongownData

/// SwiftData entity ↔ `OwnedItem` bridge.
/// CloudKit rules: every stored property has a default or is optional; no `@Attribute(.unique)`.
@Model
final class OwnedItemEntity {
    var id: UUID = UUID()
    var name: String = ""
    var categoryRaw: String = "other"
    var price: Double = 0
    var currencyCode: String = "USD"
    var purchasedAt: Date = Date()
    var statusRaw: String = "active"
    var endedAt: Date?
    var soldPrice: Double?
    var warrantyExpiresAt: Date?
    var photoFilename: String?
    /// Compressed JPEG only. External storage keeps the CloudKit record small.
    @Attribute(.externalStorage) var photoData: Data?
    var note: String?
    var createdAt: Date = Date()
    var trackingModeRaw: String = "perDay"
    var usageCount: Int = 0
    var receiptPhotoFilename: String?
    var serialNumber: String?
    var coolingOffUntil: Date?
    var maintenanceIntervalDays: Int?
    /// 全生命周期维修/保养事件列表（单字段 JSON 编码，100% 兼容 CloudKit 轻量迁移）。
    var eventsJSON: Data = Data()
    /// 压缩后的发票/保修凭证照片，外部存储避免撑大 CloudKit 记录。
    @Attribute(.externalStorage) var receiptPhotoData: Data?

    init(
        id: UUID = UUID(),
        name: String = "",
        categoryRaw: String = "other",
        price: Double = 0,
        currencyCode: String = "USD",
        purchasedAt: Date = Date(),
        statusRaw: String = "active",
        endedAt: Date? = nil,
        soldPrice: Double? = nil,
        warrantyExpiresAt: Date? = nil,
        photoFilename: String? = nil,
        photoData: Data? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        trackingModeRaw: String = "perDay",
        usageCount: Int = 0,
        receiptPhotoFilename: String? = nil,
        serialNumber: String? = nil,
        coolingOffUntil: Date? = nil,
        maintenanceIntervalDays: Int? = nil,
        eventsJSON: Data = Data(),
        receiptPhotoData: Data? = nil
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = categoryRaw
        self.price = price
        self.currencyCode = currencyCode
        self.purchasedAt = purchasedAt
        self.statusRaw = statusRaw
        self.endedAt = endedAt
        self.soldPrice = soldPrice
        self.warrantyExpiresAt = warrantyExpiresAt
        self.photoFilename = photoFilename
        self.photoData = photoData
        self.note = note
        self.createdAt = createdAt
        self.trackingModeRaw = trackingModeRaw
        self.usageCount = usageCount
        self.receiptPhotoFilename = receiptPhotoFilename
        self.serialNumber = serialNumber
        self.coolingOffUntil = coolingOffUntil
        self.maintenanceIntervalDays = maintenanceIntervalDays
        self.eventsJSON = eventsJSON
        self.receiptPhotoData = receiptPhotoData
    }

    convenience init(_ model: OwnedItem) {
        self.init(
            id: model.id,
            name: model.name,
            categoryRaw: model.categoryRaw,
            price: model.price,
            currencyCode: model.currencyCode,
            purchasedAt: model.purchasedAt,
            statusRaw: model.statusRaw,
            endedAt: model.endedAt,
            soldPrice: model.soldPrice,
            warrantyExpiresAt: model.warrantyExpiresAt,
            photoFilename: model.photoFilename,
            note: model.note,
            createdAt: model.createdAt,
            trackingModeRaw: model.trackingModeRaw,
            usageCount: model.usageCount,
            receiptPhotoFilename: model.receiptPhotoFilename,
            serialNumber: model.serialNumber,
            coolingOffUntil: model.coolingOffUntil,
            maintenanceIntervalDays: model.maintenanceIntervalDays,
            eventsJSON: Self.encodeEvents(model.events)
        )
    }

    func toModel() -> OwnedItem {
        OwnedItem(
            id: id,
            name: name,
            category: ItemCategory(rawValue: categoryRaw) ?? .other,
            price: price,
            currencyCode: currencyCode,
            purchasedAt: purchasedAt,
            status: ItemStatus(rawValue: statusRaw) ?? .active,
            endedAt: endedAt,
            soldPrice: soldPrice,
            warrantyExpiresAt: warrantyExpiresAt,
            photoFilename: photoFilename,
            note: note,
            createdAt: createdAt,
            trackingMode: TrackingMode(rawValue: trackingModeRaw) ?? .perDay,
            usageCount: usageCount,
            receiptPhotoFilename: receiptPhotoFilename,
            serialNumber: serialNumber,
            coolingOffUntil: coolingOffUntil,
            maintenanceIntervalDays: maintenanceIntervalDays,
            events: Self.decodeEvents(eventsJSON)
        )
    }

    /// Overwrites mutable fields. `photoData` & `receiptPhotoData` are managed separately.
    func apply(_ item: OwnedItem) {
        name = item.name
        categoryRaw = item.categoryRaw
        price = item.price
        currencyCode = item.currencyCode
        purchasedAt = item.purchasedAt
        statusRaw = item.statusRaw
        endedAt = item.endedAt
        soldPrice = item.soldPrice
        warrantyExpiresAt = item.warrantyExpiresAt
        photoFilename = item.photoFilename
        note = item.note
        trackingModeRaw = item.trackingModeRaw
        usageCount = item.usageCount
        receiptPhotoFilename = item.receiptPhotoFilename
        serialNumber = item.serialNumber
        coolingOffUntil = item.coolingOffUntil
        maintenanceIntervalDays = item.maintenanceIntervalDays
        eventsJSON = Self.encodeEvents(item.events)
    }

    private static func encodeEvents(_ events: [ItemLedgerEvent]) -> Data {
        guard !events.isEmpty else { return Data() }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(events)) ?? Data()
    }

    /// 解码异常时静默回退为空数组，绝不因历史或同步脏数据崩溃。
    private static func decodeEvents(_ data: Data) -> [ItemLedgerEvent] {
        guard !data.isEmpty else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ItemLedgerEvent].self, from: data)) ?? []
    }
}

/// SwiftData implementation of `ItemRepository`. No legacy migration path —
/// new project, so the store opens directly in the App Group with CloudKit
/// and falls back to local when entitlements are unavailable.
@ModelActor
public actor SwiftDataItemRepository: ItemRepository {
    public func allItems() async throws -> [OwnedItem] {
        let descriptor = FetchDescriptor<OwnedItemEntity>(
            sortBy: [SortDescriptor(\.purchasedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map { $0.toModel() }
    }

    public func item(id: UUID) async throws -> OwnedItem? {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first?.toModel()
    }

    public func add(_ item: OwnedItem) async throws {
        modelContext.insert(OwnedItemEntity(item))
        try modelContext.save()
    }

    public func update(_ item: OwnedItem) async throws {
        let id = item.id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            existing.apply(item)
        } else {
            modelContext.insert(OwnedItemEntity(item))
        }
        try modelContext.save()
    }

    public func remove(id: UUID) async throws {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            modelContext.delete(existing)
            try modelContext.save()
        }
    }

    public func activeCount() async throws -> Int {
        let descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.statusRaw == "active" }
        )
        return try modelContext.fetchCount(descriptor)
    }

    public func setPhotoData(_ data: Data?, for id: UUID) async throws {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        try modelContext.fetch(descriptor).first?.photoData = data
        try modelContext.save()
    }

    public func photoData(for id: UUID) async throws -> Data? {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first?.photoData
    }

    public func setReceiptPhotoData(_ data: Data?, for id: UUID) async throws {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        try modelContext.fetch(descriptor).first?.receiptPhotoData = data
        try modelContext.save()
    }

    public func receiptPhotoData(for id: UUID) async throws -> Data? {
        let id = id
        var descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first?.receiptPhotoData
    }
}

public enum Persistence {
    public static let storeFileName = "default.store"

    public static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([OwnedItemEntity.self])
        if inMemory {
            return try! ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
            )
        }
        let shared = ModelConfiguration(
            schema: schema,
            groupContainer: .identifier(LongownAppGroup.id),
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: [shared])
        } catch {
            // No entitlement / signed-out: stay usable locally, never crash on launch.
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            do {
                return try ModelContainer(for: schema, configurations: [local])
            } catch {
                fatalError("Failed to create ModelContainer: \(error)")
            }
        }
    }
}
