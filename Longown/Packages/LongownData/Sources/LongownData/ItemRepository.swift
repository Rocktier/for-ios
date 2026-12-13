import Foundation
import LongownCore

public protocol ItemRepository: Sendable {
    func allItems() async throws -> [OwnedItem]
    func item(id: UUID) async throws -> OwnedItem?
    func add(_ item: OwnedItem) async throws
    func update(_ item: OwnedItem) async throws
    func remove(id: UUID) async throws
    func activeCount() async throws -> Int
}

/// Test/seeding repository. SwiftData replaces it in the shipping app.
public actor InMemoryItemRepository: ItemRepository {
    private var items: [UUID: OwnedItem] = [:]

    public init() {}

    public func allItems() async throws -> [OwnedItem] {
        items.values.sorted { $0.purchasedAt > $1.purchasedAt }
    }

    public func item(id: UUID) async throws -> OwnedItem? {
        items[id]
    }

    public func add(_ item: OwnedItem) async throws {
        items[item.id] = item
    }

    public func update(_ item: OwnedItem) async throws {
        items[item.id] = item
    }

    public func remove(id: UUID) async throws {
        items.removeValue(forKey: id)
    }

    public func activeCount() async throws -> Int {
        items.values.filter { $0.status == .active }.count
    }
}
