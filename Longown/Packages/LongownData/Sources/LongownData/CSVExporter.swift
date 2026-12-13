import Foundation
import LongownCore

/// English headers and ISO 8601 dates. Header keys are export contract, never localized.
public enum CSVExporter {
    public static let header = [
        "id", "name", "category", "price", "currency_code", "purchased_at",
        "status", "ended_at", "sold_price", "warranty_expires_at",
        "days_held", "net_cost", "daily_cost", "note",
    ]

    private static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter.string(from: date)
    }

    public static func export(
        _ items: [OwnedItem],
        at now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        var lines = [header.joined(separator: ",")]
        for item in items {
            let days = OwnershipEngine.daysHeld(of: item, at: now, calendar: calendar)
            let cost = OwnershipEngine.netCost(of: item)
            let daily = OwnershipEngine.dailyCost(of: item, at: now, calendar: calendar)
            let row = [
                item.id.uuidString,
                item.name,
                item.categoryRaw,
                String(item.price),
                item.currencyCode,
                iso(item.purchasedAt),
                item.statusRaw,
                item.endedAt.map { iso($0) } ?? "",
                item.soldPrice.map { String(describing: $0) } ?? "",
                item.warrantyExpiresAt.map { iso($0) } ?? "",
                String(describing: days),
                String(describing: cost),
                String(describing: daily),
                item.note ?? "",
            ]
            lines.append(row.map(escape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else {
            return field
        }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
