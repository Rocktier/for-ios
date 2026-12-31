import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import LongownCore
import LongownData

print("Running LongownData tests...")

func utc(_ text: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withFullDate]
    return formatter.date(from: text)!
}

var utcCalendar = Calendar(identifier: .gregorian)
utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!

let jan1 = utc("2024-01-01")

// MARK: - PlanLimits

do {
    print("[PlanLimits]")
    TestRunner.check(PlanLimits.free.maxActiveItems == 3, "free allows 3 active items")
    TestRunner.check(PlanLimits.paid.maxActiveItems == nil, "paid is unlimited")
    TestRunner.check(PlanLimits.free.canAddItem(activeCount: 2), "2 active -> can add")
    TestRunner.check(!PlanLimits.free.canAddItem(activeCount: 3), "3 active -> blocked")
    TestRunner.check(PlanLimits.paid.canAddItem(activeCount: 10_000), "paid never blocks")
}

// MARK: - ItemRepository

let repo = InMemoryItemRepository()
let first = OwnedItem(
    id: UUID(), name: "Laptop", category: .tech, price: 1200,
    purchasedAt: jan1, createdAt: jan1
)
let second = OwnedItem(
    id: UUID(), name: "Old coat", category: .clothing, price: 200,
    purchasedAt: jan1.addingTimeInterval(-86_400), status: .retired,
    endedAt: jan1, createdAt: jan1
)

try! await repo.add(first)
try! await repo.add(second)

do {
    print("[ItemRepository]")
    let all = try! await repo.allItems()
    TestRunner.check(all.count == 2, "allItems count")
    TestRunner.check(all.first?.name == "Laptop", "allItems sorted by purchase date")
    let fetched = try! await repo.item(id: first.id)
    TestRunner.check(fetched == first, "item(id:) returns exact value")
    let active = try! await repo.activeCount()
    TestRunner.check(active == 1, "retired item excluded from active count")

    var updated = first
    updated.statusRaw = ItemStatus.sold.rawValue
    updated.soldPrice = 900
    try! await repo.update(updated)
    let afterUpdate = try! await repo.item(id: first.id)
    TestRunner.check(afterUpdate?.status == .sold, "update persists status")
    let activeAfter = try! await repo.activeCount()
    TestRunner.check(activeAfter == 0, "sold item excluded from active count")

    try! await repo.remove(id: first.id)
    let removed = try! await repo.item(id: first.id)
    TestRunner.check(removed == nil, "remove deletes item")
}

// MARK: - WidgetSnapshot

do {
    print("[WidgetSnapshot]")
    let snapshot = WidgetSnapshot(
        generatedAt: jan1,
        activeCount: 2,
        dailyBurn: 3.25,
        totalHeld: 1500,
        currencyCode: "USD",
        topItems: [
            WidgetItemSnapshot(id: first.id, name: "Laptop", dailyCost: 3, daysHeld: 400, currencyCode: "USD"),
            WidgetItemSnapshot(id: second.id, name: "旧相机", dailyCost: 150, daysHeld: 200, currencyCode: "JPY"),
        ]
    )
    do {
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        TestRunner.check(decoded == snapshot, "WidgetSnapshot Codable round-trip")
        TestRunner.check(decoded.topItems.first?.name == "Laptop", "nested widget item preserved")
        TestRunner.check(decoded.topItems.last?.currencyCode == "JPY", "nested widget item currency preserved")
    } catch {
        TestRunner.check(false, "WidgetSnapshot threw: \(error)")
    }
    let legacyJSON = """
    {"schemaVersion": 1, "generatedAt": 0, "activeCount": 1, "dailyBurn": 2, "totalHeld": 100, "currencyCode": "EUR",
     "topItems": [{"id": "\(first.id.uuidString)", "name": "Legacy", "dailyCost": 2, "daysHeld": 10}]}
    """
    do {
        let legacy = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(legacyJSON.utf8))
        TestRunner.check(legacy.topItems.first?.currencyCode == nil, "legacy widget item without currency decodes")
        TestRunner.check(legacy.topItems.first?.supportsUseIncrement == false, "legacy widget item hides +1")
    } catch {
        TestRunner.check(false, "legacy WidgetSnapshot threw: \(error)")
    }
    let perUse = WidgetItemSnapshot(
        id: first.id, name: "Camera", dailyCost: 2, daysHeld: 10,
        trackingMode: TrackingMode.perUse.rawValue
    )
    TestRunner.check(perUse.supportsUseIncrement, "per-use widget item supports +1")
    let perDay = WidgetItemSnapshot(
        id: first.id, name: "Laptop", dailyCost: 2, daysHeld: 10,
        trackingMode: TrackingMode.perDay.rawValue
    )
    TestRunner.check(!perDay.supportsUseIncrement, "per-day widget item hides +1")
}

// MARK: - CSVExporter

do {
    print("[CSVExporter]")
    let item = OwnedItem(
        id: UUID(), name: "Winter, coat", price: 300, currencyCode: "EUR",
        purchasedAt: jan1, status: .sold, endedAt: jan1.addingTimeInterval(90 * 86_400),
        soldPrice: 120, note: "gift \"from\" mom"
    )
    let csv = CSVExporter.export([item], at: jan1, calendar: utcCalendar)
    let lines = csv.split(separator: "\n").map(String.init)
    TestRunner.check(lines.count == 2, "header + one row")
    TestRunner.check(lines[0] == CSVExporter.header.joined(separator: ","), "English header exact")
    TestRunner.check(csv.contains("2024-01-01"), "ISO 8601 date in CSV")
    TestRunner.check(csv.contains("\"Winter, coat\""), "comma escaped with quotes")
    TestRunner.check(csv.contains("\"gift \"\"from\"\" mom\""), "embedded quotes doubled")
    TestRunner.check(csv.contains(",300.0,EUR,"), "price column present")
}

// MARK: - BackupCodec

do {
    print("[BackupCodec]")
    let older = OwnedItem(id: first.id, name: "Old", price: 100, purchasedAt: jan1, createdAt: jan1)
    let newer = OwnedItem(
        id: first.id, name: "New", price: 200, purchasedAt: jan1,
        createdAt: jan1.addingTimeInterval(86_400)
    )
    let other = OwnedItem(id: UUID(), name: "Other", price: 50, purchasedAt: jan1, createdAt: jan1)

    do {
        let encoded = try BackupCodec.encode([older, other])
        let decoded = try BackupCodec.decode(encoded)
        TestRunner.check(decoded.count == 2, "backup round-trip count")
        TestRunner.check(decoded.contains(other), "backup preserves item value")
    } catch {
        TestRunner.check(false, "backup round-trip threw: \(error)")
    }

    let merged = BackupCodec.merge(local: [older, other], incoming: [newer])
    TestRunner.check(merged.count == 2, "merge deduplicates by id")
    TestRunner.check(merged.first { $0.id == first.id }?.name == "New", "merge keeps newer createdAt")

    let future = BackupEnvelope(schemaVersion: 99, exportedAt: jan1, items: [])
    do {
        let data = try JSONEncoder().encode(future)
        _ = try BackupCodec.decode(data)
        TestRunner.check(false, "future schema must throw")
    } catch BackupError.incompatibleSchema(let version) {
        TestRunner.check(version == 99, "incompatible schema carries version")
    } catch {
        TestRunner.check(false, "unexpected backup error: \(error)")
    }
}

// MARK: - PDFAssetExporter

do {
    print("[PDF]")
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil, width: 120, height: 160, bitsPerComponent: 8,
        bytesPerRow: 0, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ), let image = context.makeImage() else {
        TestRunner.check(false, "test page CGImage creation")
        TestRunner.finish()
    }
    if let pdf = PDFAssetExporter.export(pages: [image]) {
        let header = String(bytes: pdf.prefix(5), encoding: .ascii) ?? ""
        TestRunner.check(header == "%PDF-", "PDF export writes a valid header: \(header)")
    } else {
        TestRunner.check(false, "PDF export returned nil")
    }

    // 真·矢量多页 PDF：25 件含 300 字备注与序列号
    let longNote = String(repeating: "Longown BIFL provenance test note for dynamic line wrapping. ", count: 6)
    let twentyFive: [OwnedItem] = (1...25).map { idx in
        OwnedItem(
            name: "Precision Item \(idx)",
            category: .tech,
            price: Double(100 * idx),
            purchasedAt: jan1,
            note: longNote,
            serialNumber: "SN-LONGOWN-\(idx)"
        )
    }
    if let vectorPDF = PDFAssetExporter.exportVectorInventory(items: twentyFive, currencyCode: "USD", generatedAt: jan1) {
        let header = String(bytes: vectorPDF.prefix(5), encoding: .ascii) ?? ""
        TestRunner.check(header == "%PDF-", "vector inventory PDF has valid header")
        TestRunner.check(vectorPDF.count > 4000, "vector inventory PDF has multi-page content (\(vectorPDF.count) bytes)")
    } else {
        TestRunner.check(false, "vector inventory PDF returned nil")
    }

    if let dossier = PDFAssetExporter.exportProvenanceDossier(
        item: twentyFive[0],
        hidePurchasePrice: true,
        maskSerialNumber: false,
        generatedAt: jan1
    ) {
        let header = String(bytes: dossier.prefix(5), encoding: .ascii) ?? ""
        TestRunner.check(header == "%PDF-", "provenance dossier PDF has valid header")
    } else {
        TestRunner.check(false, "provenance dossier PDF returned nil")
    }
}

// MARK: - Midnight Widget Recalculation & Notifications (1.3)

do {
    print("[WidgetMidnight & Notifications]")
    let day10 = jan1.addingTimeInterval(9 * 86_400)
    let day11 = jan1.addingTimeInterval(10 * 86_400)
    let snap = WidgetSnapshot(
        generatedAt: day10,
        activeCount: 1,
        dailyBurn: 100,
        totalHeld: 1000,
        currencyCode: "USD",
        topItems: [
            WidgetItemSnapshot(
                id: first.id,
                name: "Camera",
                dailyCost: 100,
                daysHeld: 10,
                currencyCode: "USD",
                trackingMode: TrackingMode.perDay.rawValue,
                purchasedAt: jan1,
                netCost: 1000
            )
        ]
    )
    let nextDay = snap.recalculated(at: day11, calendar: utcCalendar)
    TestRunner.check(nextDay.topItems[0].daysHeld == 11, "midnight recalculation increments daysHeld")
    TestRunner.check(nextDay.dailyBurn < snap.dailyBurn, "midnight recalculation lowers dailyBurn")
    TestRunner.check((nextDay.todayDrop ?? 0) > 0, "midnight recalculation computes positive todayDrop")

    let upcomingItem = OwnedItem(
        name: "Camera",
        price: 100,
        purchasedAt: jan1,
        warrantyExpiresAt: jan1.addingTimeInterval(50 * 86_400)
    )
    let watchlistItem = OwnedItem(
        name: "Desk",
        price: 800,
        purchasedAt: jan1,
        status: .considering,
        coolingOffUntil: jan1.addingTimeInterval(7 * 86_400)
    )
    let plans = MilestoneNotificationScheduler.plan(
        for: [upcomingItem, watchlistItem],
        now: jan1,
        calendar: utcCalendar
    )
    TestRunner.check(!plans.isEmpty, "scheduler generates local reminder plans")
    TestRunner.check(plans.count <= MilestoneNotificationScheduler.maxScheduledCount, "scheduler caps at 16 reminders")
    TestRunner.check(plans.contains { $0.deepLink.hasPrefix("longown://watchlist/") }, "scheduler includes 7-day cooling-off link")
}

// MARK: - Warranty / Maintenance Reminders & Receipt PDF (1.4)

do {
    print("[MaintenanceReminders & ReceiptPDF]")
    let now = jan1
    let maintenanceItem = OwnedItem(
        name: "Espresso Machine",
        price: 1200,
        purchasedAt: jan1,
        maintenanceIntervalDays: 30
    )
    let plans = MilestoneNotificationScheduler.plan(for: [maintenanceItem], now: now, calendar: utcCalendar)
    TestRunner.check(plans.contains { $0.id.hasPrefix("maintenance-") }, "maintenance reminder scheduled when due within horizon")
    let duePlan = plans.first { $0.id.hasPrefix("maintenance-") }
    let expected = utcCalendar.date(byAdding: .day, value: 30, to: jan1)!
    TestRunner.check(duePlan?.fireDate == milMorning(utcCalendar, expected), "maintenance reminder fires 9am on due date")

    let servicedItem = OwnedItem(
        name: "Laptop",
        price: 1500,
        purchasedAt: jan1,
        maintenanceIntervalDays: 30,
        events: [ItemLedgerEvent(date: jan1.addingTimeInterval(20 * 86_400), kind: .maintenance, title: "Dust clean")]
    )
    let servicedPlans = MilestoneNotificationScheduler.plan(for: [servicedItem], now: jan1, calendar: utcCalendar)
    let servicedPlan = servicedPlans.first { $0.id.hasPrefix("maintenance-") }
    let servicedExpected = utcCalendar.date(byAdding: .day, value: 30, to: jan1.addingTimeInterval(20 * 86_400))!
    TestRunner.check(servicedPlan?.fireDate == milMorning(utcCalendar, servicedExpected), "maintenance anchor follows latest maintenance event")

    let noInterval = OwnedItem(name: "Book", price: 20, purchasedAt: jan1)
    let noPlans = MilestoneNotificationScheduler.plan(for: [noInterval], now: jan1, calendar: utcCalendar)
    TestRunner.check(!noPlans.contains { $0.id.hasPrefix("maintenance-") }, "no maintenance plan without interval")

    // A `.care` log must reset the anchor just like `.maintenance`.
    let careItem = OwnedItem(
        name: "Leather Boots",
        price: 320,
        purchasedAt: jan1,
        maintenanceIntervalDays: 30,
        events: [ItemLedgerEvent(date: jan1.addingTimeInterval(20 * 86_400), kind: .care, title: "Conditioning")]
    )
    let carePlans = MilestoneNotificationScheduler.plan(for: [careItem], now: jan1, calendar: utcCalendar)
    let careDue = utcCalendar.date(byAdding: .day, value: 30, to: jan1.addingTimeInterval(20 * 86_400))!
    TestRunner.check(
        carePlans.first { $0.id.hasPrefix("maintenance-") }?.fireDate == milMorning(utcCalendar, careDue),
        "care event acts as maintenance anchor"
    )

    // An overdue cycle rolls forward to the next future occurrence instead of vanishing.
    let overdueItem = OwnedItem(name: "Filter", price: 80, purchasedAt: jan1, maintenanceIntervalDays: 30)
    let overdueNow = utcCalendar.date(byAdding: .day, value: 75, to: jan1)!
    let overduePlans = MilestoneNotificationScheduler.plan(for: [overdueItem], now: overdueNow, calendar: utcCalendar)
    let overdueDue = utcCalendar.date(byAdding: .day, value: 90, to: jan1)!
    TestRunner.check(
        overduePlans.first { $0.id.hasPrefix("maintenance-") }?.fireDate == milMorning(utcCalendar, overdueDue),
        "overdue maintenance rolls forward by interval"
    )

    let farItem = OwnedItem(name: "Safe", price: 900, purchasedAt: jan1, maintenanceIntervalDays: 300)
    let farPlans = MilestoneNotificationScheduler.plan(for: [farItem], now: jan1, calendar: utcCalendar)
    TestRunner.check(!farPlans.contains { $0.id.hasPrefix("maintenance-") }, "maintenance beyond horizon is not scheduled")

    // Build a tiny real JPEG receipt to embed
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmap = CGContext(
        data: nil, width: 120, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    bitmap.setFillColor(CGColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1))
    bitmap.fill(CGRect(x: 0, y: 0, width: 120, height: 160))
    bitmap.setFillColor(CGColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1))
    bitmap.fill(CGRect(x: 12, y: 20, width: 96, height: 8))
    let cgImage = bitmap.makeImage()!
    let jpegData = NSMutableData()
    let dest = CGImageDestinationCreateWithData(jpegData, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, cgImage, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
    TestRunner.check(CGImageDestinationFinalize(dest), "test receipt JPEG encodes")
    let receiptBytes = jpegData as Data

    let receiptItem = OwnedItem(
        name: "Camera",
        price: 900,
        purchasedAt: jan1,
        warrantyExpiresAt: jan1.addingTimeInterval(365 * 86_400),
        maintenanceIntervalDays: 180
    )
    let withReceipt = PDFAssetExporter.exportProvenanceDossier(
        item: receiptItem,
        hidePurchasePrice: false,
        maskSerialNumber: false,
        receiptImageData: receiptBytes,
        generatedAt: jan1
    )
    let withoutReceipt = PDFAssetExporter.exportProvenanceDossier(
        item: receiptItem,
        hidePurchasePrice: false,
        maskSerialNumber: false,
        generatedAt: jan1
    )
    if let withReceipt, let withoutReceipt {
        let header = String(bytes: withReceipt.prefix(5), encoding: .ascii) ?? ""
        TestRunner.check(header == "%PDF-", "dossier with receipt is valid PDF")
        TestRunner.check(withReceipt.count > withoutReceipt.count, "receipt attachment adds a rendered image page")
    } else {
        TestRunner.check(false, "dossier PDF export returned nil")
    }
}

func milMorning(_ calendar: Calendar, _ date: Date) -> Date {
    var comps = calendar.dateComponents([.year, .month, .day], from: date)
    comps.hour = 9
    comps.minute = 0
    return calendar.date(from: comps) ?? date
}

TestRunner.finish()
