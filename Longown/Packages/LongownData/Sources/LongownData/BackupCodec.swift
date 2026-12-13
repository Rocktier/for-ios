import Foundation
import LongownCore

public struct BackupEnvelope: Codable, Sendable {
    public var schemaVersion: Int
    public var exportedAt: Date
    public var items: [OwnedItem]

    public init(schemaVersion: Int, exportedAt: Date, items: [OwnedItem]) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.items = items
    }
}

public enum BackupError: Error, Equatable {
    case incompatibleSchema(Int)
    case malformed
}

public enum BackupCodec {
    public static let currentSchema = 1

    public static func encode(_ items: [OwnedItem]) throws -> Data {
        let envelope = BackupEnvelope(
            schemaVersion: currentSchema,
            exportedAt: Date(),
            items: items
        )
        return try JSONEncoder().encode(envelope)
    }

    public static func decode(_ data: Data) throws -> [OwnedItem] {
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)
        guard envelope.schemaVersion <= currentSchema else {
            throw BackupError.incompatibleSchema(envelope.schemaVersion)
        }
        return envelope.items
    }

    /// Union by id. On conflict the newer `createdAt` wins; unknown ids append.
    public static func merge(local: [OwnedItem], incoming: [OwnedItem]) -> [OwnedItem] {
        var byID: [UUID: OwnedItem] = [:]
        for item in local + incoming {
            if let existing = byID[item.id] {
                if item.createdAt > existing.createdAt { byID[item.id] = item }
            } else {
                byID[item.id] = item
            }
        }
        return byID.values.sorted { $0.purchasedAt > $1.purchasedAt }
    }
}
