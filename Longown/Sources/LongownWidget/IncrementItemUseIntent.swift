import Foundation
import AppIntents
import SwiftData
import WidgetKit
import LongownCore
import LongownData

/// Widget quick action: add one use to an item in the App Group store,
/// then refresh the snapshot so the daily/per-use rate updates immediately.
struct IncrementItemUseIntent: AppIntent {
    static var title: LocalizedStringResource { "Add one use" }
    static var description: IntentDescription { IntentDescription("Increase this item's use count by one.") }

    @Parameter(title: "Item")
    var itemID: String

    init() {}

    init(itemID: UUID) {
        self.itemID = itemID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: itemID) else { return .result() }

        let container = Persistence.makeContainer()
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<OwnedItemEntity>(
            predicate: #Predicate { $0.id == id }
        )
        guard let entity = try context.fetch(descriptor).first else { return .result() }
        // Per-day rates ignore usageCount; only mutate per-use items.
        guard entity.trackingModeRaw == TrackingMode.perUse.rawValue else { return .result() }

        entity.usageCount += 1
        try context.save()

        let all = try context.fetch(FetchDescriptor<OwnedItemEntity>()).map { $0.toModel() }
        let active = all.filter { $0.status == .active && $0.id != SampleCatalog.proItemID }
        let currency = WidgetSnapshotStore.read()?.currencyCode ?? "USD"
        let currencyItems = active.filter { $0.currencyCode == currency }
        let summary = OwnershipEngine.summary(of: currencyItems)
        let drop = OwnershipEngine.dailyCostDrop(of: currencyItems)

        let snapshot = WidgetSnapshot(
            activeCount: active.count,
            dailyBurn: summary.dailyBurn,
            totalHeld: summary.totalHeld,
            currencyCode: currency,
            topItems: active.prefix(3).map {
                WidgetItemSnapshot(
                    id: $0.id,
                    name: $0.name,
                    dailyCost: OwnershipEngine.effectiveCost(of: $0),
                    daysHeld: OwnershipEngine.daysHeld(of: $0),
                    currencyCode: $0.currencyCode,
                    trackingMode: $0.trackingModeRaw,
                    purchasedAt: $0.purchasedAt,
                    netCost: OwnershipEngine.netCost(of: $0),
                    usageCount: $0.usageCount
                )
            },
            todayDrop: drop
        )
        WidgetSnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
