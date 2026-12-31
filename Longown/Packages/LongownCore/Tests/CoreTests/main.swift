import Foundation
import LongownCore

print("Running LongownCore tests...")

func utc(_ text: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withFullDate]
    return formatter.date(from: text)!
}

func daysLater(_ base: Date, _ count: Int) -> Date {
    base.addingTimeInterval(Double(count) * 86_400)
}

var utcCalendar = Calendar(identifier: .gregorian)
utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!

var shanghaiCalendar = Calendar(identifier: .gregorian)
shanghaiCalendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

let jan1 = utc("2024-01-01")

// MARK: - Models

do {
    print("[Models]")
    let item = OwnedItem(name: "Laptop", price: 1200, purchasedAt: jan1)
    TestRunner.check(item.status == .active, "default status active")
    TestRunner.check(item.category == .other, "default category other")
    TestRunner.check(item.trackingMode == .perDay, "default tracking mode perDay")
    TestRunner.check(item.usageCount == 0, "default usageCount 0")

    let full = OwnedItem(
        name: "Coat", category: .clothing, price: 300, currencyCode: "EUR",
        purchasedAt: jan1, status: .sold, endedAt: daysLater(jan1, 90),
        soldPrice: 120, warrantyExpiresAt: daysLater(jan1, 365),
        photoFilename: "coat.jpg", note: "winter", trackingMode: .perUse,
        usageCount: 40, receiptPhotoFilename: "receipt.jpg", serialNumber: "SN-1"
    )
    do {
        let decoded = try JSONDecoder().decode(OwnedItem.self, from: JSONEncoder().encode(full))
        TestRunner.check(decoded == full, "OwnedItem Codable round-trip")
        TestRunner.check(decoded.category == .clothing, "category resolved from raw")
        TestRunner.check(decoded.status == .sold, "status resolved from raw")
        TestRunner.check(decoded.trackingMode == .perUse, "trackingMode resolved from raw")
    } catch {
        TestRunner.check(false, "OwnedItem Codable threw: \(error)")
    }

    var unknown = item
    unknown.categoryRaw = "futureCategory"
    unknown.statusRaw = "futureStatus"
    unknown.trackingModeRaw = "futureMode"
    TestRunner.check(unknown.category == .other, "unknown category falls back to other")
    TestRunner.check(unknown.status == .active, "unknown status falls back to active")
    TestRunner.check(unknown.trackingMode == .perDay, "unknown mode falls back to perDay")
}

// MARK: - OwnershipEngine.daysHeld

do {
    print("[daysHeld]")
    func item(_ status: ItemStatus = .active, purchased: Date = jan1, ended: Date? = nil) -> OwnedItem {
        OwnedItem(name: "X", price: 100, purchasedAt: purchased, status: status, endedAt: ended)
    }

    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(), at: jan1, calendar: utcCalendar) == 1,
        "purchase day counts as 1"
    )
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(), at: daysLater(jan1, 1), calendar: utcCalendar) == 2,
        "next day counts as 2"
    )
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(purchased: daysLater(jan1, 2)), at: jan1, calendar: utcCalendar) == 1,
        "future purchase clamped to 1"
    )
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(.retired, ended: daysLater(jan1, 4)), at: daysLater(jan1, 30), calendar: utcCalendar) == 5,
        "retired locks days at endedAt"
    )
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(.sold, ended: daysLater(jan1, 9)), at: daysLater(jan1, 40), calendar: utcCalendar) == 10,
        "sold locks days at endedAt"
    )

    let boundaryPurchase = utcCalendar.date(from: DateComponents(year: 2024, month: 1, day: 1, hour: 23, minute: 30))!
    let boundaryNow = utcCalendar.date(from: DateComponents(year: 2024, month: 1, day: 2, hour: 0, minute: 30))!
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(purchased: boundaryPurchase), at: boundaryNow, calendar: utcCalendar) == 2,
        "UTC calendar crosses midnight -> 2 days"
    )
    TestRunner.check(
        OwnershipEngine.daysHeld(of: item(purchased: boundaryPurchase), at: boundaryNow, calendar: shanghaiCalendar) == 1,
        "UTC+8 calendar stays same local day -> 1 day"
    )
}

// MARK: - Cost engines

do {
    print("[Cost]")
    func item(_ price: Double, status: ItemStatus = .active, sold: Double? = nil, uses: Int = 0, mode: TrackingMode = .perDay) -> OwnedItem {
        OwnedItem(name: "X", price: price, purchasedAt: jan1, status: status, soldPrice: sold, trackingMode: mode, usageCount: uses)
    }

    let now10 = daysLater(jan1, 9)
    TestRunner.check(OwnershipEngine.netCost(of: item(100)) == 100, "active net cost = price")
    TestRunner.check(OwnershipEngine.netCost(of: item(0)) == 0, "zero-price item")
    TestRunner.check(OwnershipEngine.netCost(of: item(100, status: .sold, sold: 60)) == 40, "sold nets resale")
    TestRunner.check(OwnershipEngine.netCost(of: item(100, status: .sold, sold: 120)) == 0, "sold at gain -> zero")
    TestRunner.check(OwnershipEngine.netCost(of: item(100, status: .sold)) == 100, "sold without price -> full cost")
    TestRunner.check(
        TestRunner.almostEqual(OwnershipEngine.dailyCost(of: item(100), at: now10, calendar: utcCalendar), 10),
        "daily cost = 100 / 10 days"
    )
    TestRunner.check(
        TestRunner.almostEqual(OwnershipEngine.perUseCost(of: item(100, uses: 4)), 25),
        "per-use cost = 100 / 4"
    )
    TestRunner.check(
        TestRunner.almostEqual(OwnershipEngine.perUseCost(of: item(100, uses: 0)), 100),
        "per-use floors at 1 use"
    )
    TestRunner.check(
        TestRunner.almostEqual(
            OwnershipEngine.effectiveCost(of: item(100, uses: 4, mode: .perUse), at: now10, calendar: utcCalendar),
            25
        ),
        "effective cost honours tracking mode"
    )

    let items = [
        item(100),
        item(200),
        OwnedItem(name: "sold", price: 500, purchasedAt: jan1, status: .sold, soldPrice: 500),
    ]
    let summary = OwnershipEngine.summary(of: items, at: now10, calendar: utcCalendar)
    TestRunner.check(summary.activeCount == 2, "summary ignores non-active items")
    TestRunner.check(summary.totalHeld == 300, "summary totalHeld")
    TestRunner.check(TestRunner.almostEqual(summary.dailyBurn, 30), "summary dailyBurn")
    TestRunner.check(summary.avgDaysHeld == 10, "summary avgDaysHeld")
    let empty = OwnershipEngine.summary(of: [], calendar: utcCalendar)
    TestRunner.check(empty.activeCount == 0 && empty.dailyBurn == 0, "empty summary is zeroed")

    let proSample = OwnedItem(
        id: SampleCatalog.proItemID, name: "Longown Pro", price: 49.99,
        purchasedAt: jan1
    )
    let withPro = OwnershipEngine.summary(
        of: [proSample, OwnedItem(name: "Laptop", price: 1000, purchasedAt: jan1)],
        at: now10,
        calendar: utcCalendar
    )
    TestRunner.check(withPro.activeCount == 1, "summary excludes Pro sample from activeCount")
    TestRunner.check(TestRunner.almostEqual(withPro.totalHeld, 1000), "summary excludes Pro sample from totalHeld")
    TestRunner.check(TestRunner.almostEqual(withPro.dailyBurn, 100), "summary excludes Pro sample from dailyBurn")

    let perUseItem = OwnedItem(
        name: "Running Shoes", price: 180, purchasedAt: jan1,
        trackingMode: .perUse, usageCount: 6
    )
    let consideringItem = OwnedItem(
        name: "Watchlist Lens", price: 900, purchasedAt: jan1,
        status: .considering, coolingOffUntil: daysLater(jan1, 7)
    )
    let mixed = OwnershipEngine.summary(
        of: [OwnedItem(name: "Laptop", price: 1000, purchasedAt: jan1), perUseItem, consideringItem],
        at: now10,
        calendar: utcCalendar
    )
    TestRunner.check(mixed.activeCount == 2, "summary excludes .considering from activeCount")
    TestRunner.check(mixed.perUseCount == 1, "summary counts perUse active items separately")
    TestRunner.check(TestRunner.almostEqual(mixed.dailyBurn, 100), "dailyBurn never mixes per-use $/use into $/day")
    TestRunner.check(TestRunner.almostEqual(mixed.totalHeld, 1180), "totalHeld includes active perUse, excludes considering")
}

// MARK: - Milestones

do {
    print("[Milestones]")
    let now500 = daysLater(jan1, 499) // day 500 inclusive
    let price350 = OwnedItem(name: "Camera", price: 350, purchasedAt: jan1)
    let progress = MilestoneEngine.progress(for: price350, at: now500, calendar: utcCalendar)
    TestRunner.check(TestRunner.almostEqual(progress.currentRate, 0.7, accuracy: 0.001), "rate = 350 / 500")
    TestRunner.check(progress.nextThreshold == 0.5, "next threshold below 0.7 is 0.5")
    TestRunner.check(progress.daysToNext == 200, "ceil(350/0.5) - 500 = 200 days")
    TestRunner.check(progress.reachedThresholds == [100, 50, 25, 10, 5, 2, 1], "reached ladder at 0.7")
    TestRunner.check(progress.reachedThresholds.last == 1, "lowest reached threshold is .last ($1)")

    let free = OwnedItem(name: "Gift", price: 0, purchasedAt: jan1)
    let freeProgress = MilestoneEngine.progress(for: free, at: now500, calendar: utcCalendar)
    TestRunner.check(freeProgress.reachedThresholds.count == MilestoneEngine.thresholds.count, "zero cost breaks all milestones")
    TestRunner.check(freeProgress.nextThreshold == nil && freeProgress.daysToNext == nil, "zero cost has no next goal")

    let exact = OwnedItem(name: "Exact", price: 100, purchasedAt: jan1)
    let exactProgress = MilestoneEngine.progress(for: exact, at: daysLater(jan1, 99), calendar: utcCalendar)
    TestRunner.check(exactProgress.nextThreshold == 0.5, "exact 1.0/day advances to 0.5")

    let perUse = OwnedItem(name: "Boots", price: 200, purchasedAt: jan1, trackingMode: .perUse, usageCount: 200)
    let useProgress = MilestoneEngine.progress(for: perUse, at: now500, calendar: utcCalendar)
    TestRunner.check(useProgress.currentRate == 1 && useProgress.daysToNext == nil, "per-use has no day countdown")
}

// MARK: - Warranty

do {
    print("[Warranty]")
    func item(_ expiry: Date?) -> OwnedItem {
        OwnedItem(name: "X", price: 10, purchasedAt: jan1, warrantyExpiresAt: expiry)
    }
    let now = jan1
    TestRunner.check(WarrantyEngine.info(for: item(nil), at: now, calendar: utcCalendar).status == .none, "no warranty")
    TestRunner.check(
        WarrantyEngine.info(for: item(daysLater(now, 31)), at: now, calendar: utcCalendar).status == .active,
        "31 days -> active"
    )
    let soon = WarrantyEngine.info(for: item(daysLater(now, 30)), at: now, calendar: utcCalendar)
    TestRunner.check(soon.status == .expiringSoon && soon.remainingDays == 30, "30 days -> expiringSoon")
    let expired = WarrantyEngine.info(for: item(daysLater(now, -1)), at: now, calendar: utcCalendar)
    TestRunner.check(expired.status == .expired && expired.remainingDays == -1, "-1 day -> expired")
}

// MARK: - CurrencyFormat

do {
    print("[CurrencyFormat]")
    let yen = CurrencyFormat.string(50_000, code: "JPY")
    TestRunner.check(!yen.contains("."), "JPY has no decimal fraction: \(yen)")
    TestRunner.check(CurrencyFormat.usesZeroDecimals("KRW"), "KRW flagged zero-decimal")
    TestRunner.check(CurrencyFormat.usesZeroDecimals("IDR"), "IDR flagged zero-decimal")
    let idr = CurrencyFormat.string(50_000, code: "IDR")
    TestRunner.check(!idr.contains("."), "IDR has no decimal fraction: \(idr)")
    let usd = CurrencyFormat.string(1_234.5, code: "USD")
    TestRunner.check(usd.contains("1,234") && usd.contains("50"), "USD grouped with 2 fractions: \(usd)")
    TestRunner.check(Set(CurrencyFormat.supportedCodes).count == CurrencyFormat.supportedCodes.count, "supported currency codes unique")
    TestRunner.check(CurrencyFormat.supportedCodes.count == 26, "26 supported currencies")
    TestRunner.check(CurrencyFormat.supportedCodes.contains("JPY"), "JPY supported")
}

// MARK: - Currency-scaled milestones

do {
    print("[Milestones·Scaled]")
    TestRunner.check(CurrencyFormat.milestoneScale("JPY") == 100, "JPY milestone scale")
    TestRunner.check(CurrencyFormat.milestoneScale("KRW") == 1_000, "KRW milestone scale")
    TestRunner.check(CurrencyFormat.milestoneScale("VND") == 10_000, "VND milestone scale")
    TestRunner.check(CurrencyFormat.milestoneScale("IDR") == 10_000, "IDR milestone scale")
    TestRunner.check(CurrencyFormat.milestoneScale("USD") == 1, "USD milestone scale")
    let jpyThresholds = MilestoneEngine.thresholds(for: "JPY")
    TestRunner.check(jpyThresholds.first == 10_000, "JPY first threshold scaled to 10000")
    TestRunner.check(jpyThresholds.last == 100, "JPY drops USD fractional thresholds")
    TestRunner.check(MilestoneEngine.ladderStages(for: "JPY") == [10_000, 5_000, 2_500, 1_000, 500, 100], "JPY ladder stages")
    TestRunner.check(MilestoneEngine.thresholds(for: "USD").contains(0.1), "USD keeps fractional thresholds")

    let jpy = OwnedItem(name: "Laptop", price: 1_000_000, currencyCode: "JPY", purchasedAt: jan1)
    let progress = MilestoneEngine.progress(for: jpy, at: daysLater(jan1, 99), calendar: utcCalendar)
    TestRunner.check(TestRunner.almostEqual(progress.currentRate, 10_000), "JPY rate = 1,000,000 / 100")
    TestRunner.check(progress.nextThreshold == 5_000, "JPY next threshold is 5000, not 0.5")
    TestRunner.check(progress.daysToNext == 100, "JPY days to next = ceil(1e6/5000) - 100")
}

// MARK: - Daily cost drop

do {
    print("[DailyCostDrop]")
    let laptop = OwnedItem(name: "Laptop", price: 1000, purchasedAt: jan1)
    let now = daysLater(jan1, 99)
    let today = OwnershipEngine.summary(of: [laptop], at: now, calendar: utcCalendar).dailyBurn
    let yesterday = OwnershipEngine.summary(of: [laptop], at: daysLater(now, -1), calendar: utcCalendar).dailyBurn
    let drop = OwnershipEngine.dailyCostDrop(of: [laptop], at: now, calendar: utcCalendar)
    TestRunner.check(abs(drop - (yesterday - today)) < 1e-9, "drop equals yesterday minus today")
    TestRunner.check(drop > 0, "holding one more day lowers daily cost")
    TestRunner.check(OwnershipEngine.dailyCostDrop(of: [], at: now, calendar: utcCalendar) == 0, "empty set no drop")

    let fresh = OwnedItem(name: "Fresh", price: 500, purchasedAt: now)
    TestRunner.check(
        OwnershipEngine.dailyCostDrop(of: [fresh], at: now, calendar: utcCalendar) == 0,
        "day-one item clamps to no negative drop"
    )
}

// MARK: - CostDecaySeries（1.1 预研）

do {
    print("[CostDecaySeries]")
    let net = 1_299.0
    let linear = CostDecaySeries.points(netCost: net, daysHeld: 401, samples: 3, scale: .linear)
    let sqrt = CostDecaySeries.points(netCost: net, daysHeld: 401, samples: 3, scale: .squareRoot)
    TestRunner.check(linear.count == 3, "线性采样点数")
    TestRunner.check(
        TestRunner.almostEqual(linear[0].day, 1) && TestRunner.almostEqual(linear[2].day, 401),
        "线性首尾为 Day 1 / 今天"
    )
    TestRunner.check(
        TestRunner.almostEqual(linear[1].day, 201),
        "线性中点按天数等距"
    )
    TestRunner.check(
        TestRunner.almostEqual(sqrt[1].day, 101),
        "平方根中点把早期天数拉开（1 + 400×0.25）"
    )
    TestRunner.check(
        TestRunner.almostEqual(sqrt[0].rate, net) && TestRunner.almostEqual(sqrt[2].rate, net / 401),
        "首点原价、末点今日日均"
    )
    TestRunner.check(
        CostDecaySeries.points(netCost: net, daysHeld: 0, samples: 1, scale: .linear).count == 2,
        "样本数与天数下限保护"
    )
}

do {
    print("[ResaleSimulator]")
    let cal = utcCalendar
    let start = cal.startOfDay(for: Date())
    let now = cal.date(byAdding: .day, value: 9, to: start)! // 10 days held
    let item = OwnedItem(
        id: UUID(),
        name: "Camera",
        price: 1000,
        currencyCode: "USD",
        purchasedAt: start
    )
    let half = OwnershipEngine.simulatedNetDailyCost(of: item, estimatedResale: 400, at: now, calendar: cal)
    TestRunner.check(abs(half - 60) < 1e-9, "转手抵扣后净日均 = (1000-400)/10")
    let over = OwnershipEngine.simulatedNetDailyCost(of: item, estimatedResale: 1200, at: now, calendar: cal)
    TestRunner.check(abs(over - 0) < 1e-9, "转手价高于原价时钳制为 0")
}

// MARK: - Pre-Buy Calibrator & Ledger Events (1.3)

do {
    print("[PreBuyCalibrator]")
    let bench = OwnedItem(name: "MacBook Pro", price: 1000, purchasedAt: jan1)
    let now500 = daysLater(jan1, 499) // $2.00/day
    let proj = OwnershipEngine.projectAcquisition(
        price: 1000,
        expectedYears: 4.0,
        expectedResaleRatio: 0.25,
        currencyCode: "USD",
        existingItems: [bench],
        at: now500,
        calendar: utcCalendar
    )
    TestRunner.check(TestRunner.almostEqual(proj.projectedNetCost, 750), "projected net cost after 25% resale")
    TestRunner.check(TestRunner.almostEqual(proj.projectedDailyCost, 750.0 / (4.0 * 365.0), accuracy: 0.001), "projected daily cost")
    TestRunner.check(proj.dateReachingOnePerDay != nil, "reaches $1/day date computed")
    TestRunner.check(proj.nearestBenchmarkedItem?.itemName == "MacBook Pro", "nearest benchmark resolved")
    TestRunner.check((proj.nearestBenchmarkedItem?.deltaRatio ?? 0) < 0, "cheaper than benchmark has negative delta")
}

do {
    print("[LedgerEvents]")
    let batteryEvent = ItemLedgerEvent(
        date: daysLater(jan1, 50),
        kind: .maintenance,
        title: "Battery replacement",
        cost: 100,
        note: "Official service"
    )
    let phone = OwnedItem(
        name: "Phone",
        price: 1000,
        purchasedAt: jan1,
        events: [batteryEvent]
    )
    let now100 = daysLater(jan1, 99) // 100 days
    TestRunner.check(TestRunner.almostEqual(OwnershipEngine.maintenanceCost(of: phone), 100), "maintenanceCost sums events")
    TestRunner.check(TestRunner.almostEqual(OwnershipEngine.netCost(of: phone), 1100), "netCost includes maintenance events")
    let curve = CostDecaySeries.points(for: phone, at: now100, calendar: utcCalendar, samples: 11, scale: .linear)
    TestRunner.check(curve.count == 11, "stepped decay curve sample count")
    TestRunner.check(TestRunner.almostEqual(curve.last?.rate ?? 0, 11.0, accuracy: 0.01), "end rate includes maintenance event (1100/100)")
    let markers = CostDecaySeries.eventMarkers(for: phone, at: now100, calendar: utcCalendar, scale: .squareRoot)
    TestRunner.check(markers.count == 1 && markers[0].event.title == "Battery replacement", "event marker emitted")
}

// MARK: - Receipt Parser & Category Bundles (1.4)

do {
    print("[ReceiptParser]")
    let now = utc("2026-12-30")
    let result = ReceiptParser.parse(
        lines: ["ACME COFFEE", "2026-11-05 09:12", "Americano 4.50", "Total $12.80", "Card 12.80"],
        now: now
    )
    TestRunner.check(result.merchantOrName == "ACME COFFEE", "receipt parser picks first non-total line as name")
    TestRunner.check(TestRunner.almostEqual(result.total ?? -1, 12.80), "receipt parser picks keyword total line")
    if let date = result.date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        TestRunner.check(comps.year == 2026 && comps.month == 11 && comps.day == 5, "receipt parser extracts ISO date")
    } else {
        TestRunner.check(false, "receipt parser extracts date")
    }

    let eu = ReceiptParser.parse(lines: ["Laden", "03.02.2026", "Shop 1.299,50", "TOTAL EUR 1.349,00"], now: now)
    TestRunner.check(TestRunner.almostEqual(eu.total ?? -1, 1349.00), "receipt parser handles European decimal comma")
    TestRunner.check(eu.merchantOrName == "Laden", "receipt parser picks merchant in EU format")

    let fallback = ReceiptParser.parse(lines: ["No keyword store", "2026-10-01", "9.99", "25.00"], now: now)
    TestRunner.check(TestRunner.almostEqual(fallback.total ?? -1, 25.00), "receipt parser falls back to max amount")

    // DD/MM/YYYY and DD.MM.YYYY must not be read as month/day.
    var gcal = Calendar(identifier: .gregorian)
    gcal.timeZone = TimeZone(secondsFromGMT: 0)!
    let dmySlash = ReceiptParser.parse(lines: ["Bakery", "25/02/2026", "TOTAL 18.40"], now: now)
    if let date = dmySlash.date {
        let comps = gcal.dateComponents([.year, .month, .day], from: date)
        TestRunner.check(comps.year == 2026 && comps.month == 2 && comps.day == 25, "receipt parser reads DD/MM/YYYY when day > 12")
    } else {
        TestRunner.check(false, "receipt parser parses DD/MM/YYYY")
    }
    let dmyDot = ReceiptParser.parse(lines: ["Bäckerei", "03.02.2026", "TOTAL 7,10"], now: now)
    if let date = dmyDot.date {
        let comps = gcal.dateComponents([.year, .month, .day], from: date)
        TestRunner.check(comps.year == 2026 && comps.month == 2 && comps.day == 3, "receipt parser prefers DD.MM.YYYY for dot separator")
    } else {
        TestRunner.check(false, "receipt parser parses DD.MM.YYYY")
    }
    TestRunner.check(TestRunner.almostEqual(dmyDot.total ?? -1, 7.10), "receipt parser reads comma decimal total")

    // Subtotal / item counts must not be mistaken for the amount due.
    let subtotal = ReceiptParser.parse(
        lines: ["Corner Shop", "Subtotal 20.00", "Total items 3", "Total saved 2.50", "TOTAL 17.50"],
        now: now
    )
    TestRunner.check(TestRunner.almostEqual(subtotal.total ?? -1, 17.50), "receipt parser ignores subtotal/total items/total saved lines")
    let onlySubtotal = ReceiptParser.parse(
        lines: ["Corner Shop", "Subtotal 20.00", "SALES TAX 1.20", "22.40"],
        now: now
    )
    TestRunner.check(TestRunner.almostEqual(onlySubtotal.total ?? -1, 22.40), "receipt parser falls back past subtotal exclusion")
}

do {
    print("[CategoryBundleEngine]")
    let now100 = daysLater(jan1, 99) // 100 days
    let bundleItems = [
        OwnedItem(name: "Laptop", category: .tech, price: 1000, purchasedAt: jan1), // 10/day
        OwnedItem(name: "Phone", category: .tech, price: 500, purchasedAt: jan1), // 5/day
        OwnedItem(name: "Coat", category: .clothing, price: 200, purchasedAt: jan1), // 2/day
        OwnedItem(name: "Watch", category: .gear, price: 300, purchasedAt: jan1, trackingMode: .perUse, usageCount: 3),
        OwnedItem(name: "Watchlist", category: .tech, price: 999, purchasedAt: jan1, status: .considering),
        OwnedItem(name: "Other currency", category: .tech, price: 999, currencyCode: "EUR", purchasedAt: jan1),
    ]
    let bundles = CategoryBundleEngine.bundles(of: bundleItems, currencyCode: "USD", at: now100, calendar: utcCalendar)
    TestRunner.check(bundles.count == 3, "bundles group by category, excluding watchlist and other currencies")
    TestRunner.check(bundles.first?.category == .tech, "highest daily burn category first")
    TestRunner.check(bundles.first?.itemCount == 2, "tech bundle count")
    TestRunner.check(TestRunner.almostEqual(bundles.first?.dailyBurn ?? 0, 15.0, accuracy: 0.001), "tech bundle daily burn sums per-day costs")
    TestRunner.check(TestRunner.almostEqual(bundles.first?.totalSpend ?? 0, 1500.0, accuracy: 0.001), "tech bundle total spend")
    let gear = bundles.first { $0.category == .gear }
    TestRunner.check(gear?.dailyBurn == 0, "per-use items contribute no daily burn")
    TestRunner.check(TestRunner.almostEqual(gear?.totalSpend ?? 0, 300.0), "per-use items still count in total spend")

    let encoded = try! JSONEncoder().encode(OwnedItem(name: "Drill", price: 120, purchasedAt: jan1, maintenanceIntervalDays: 90))
    let decoded = try! JSONDecoder().decode(OwnedItem.self, from: encoded)
    TestRunner.check(decoded.maintenanceIntervalDays == 90, "maintenanceIntervalDays survives Codable round-trip")
    let legacyJSON = #"{"id":"11111111-1111-1111-1111-111111111111","name":"Old","categoryRaw":"other","price":1,"currencyCode":"USD","purchasedAt":0,"statusRaw":"active","createdAt":0}"#
    let legacy = try! JSONDecoder().decode(OwnedItem.self, from: Data(legacyJSON.utf8))
    TestRunner.check(legacy.maintenanceIntervalDays == nil, "legacy payload decodes with nil maintenance interval")
}

TestRunner.finish()
