import Foundation
import AppIntents
import SwiftData
import WidgetKit
import LongownCore
import LongownData

/// 快捷指令 / Action Button / NFC 贴纸零摩擦打卡意图：
/// 按物品名称（留空则取最近一条按次计费活跃物品）自动 +1 次并立即刷新桌面小组件。
struct LogUseInLongownIntent: AppIntent {
    static var title: LocalizedStringResource { "Log Use in Longown" }
    static var description: IntentDescription {
        IntentDescription("Record one use for a per-use item and immediately refresh Longown widgets.")
    }
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "Item Name")
    var itemName: String?

    init() {}

    init(itemName: String?) {
        self.itemName = itemName
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = Persistence.makeContainer()
        let context = ModelContext(container)
        let entities = try context.fetch(FetchDescriptor<OwnedItemEntity>(
            sortBy: [SortDescriptor(\.purchasedAt, order: .reverse)]
        ))
        let perUseActive = entities.filter {
            $0.statusRaw == ItemStatus.active.rawValue
                && $0.trackingModeRaw == TrackingMode.perUse.rawValue
                && $0.id != SampleCatalog.proItemID
        }

        let target: OwnedItemEntity?
        if let query = itemName?.trimmingCharacters(in: .whitespacesAndNewlines), !query.isEmpty {
            target = perUseActive.first { $0.name.localizedCaseInsensitiveContains(query) }
        } else {
            target = perUseActive.first
        }

        guard let entity = target else {
            return .result(dialog: IntentDialog("No matching per-use item found in Longown."))
        }

        entity.usageCount += 1
        try context.save()

        let all = entities.map { $0.toModel() }
        let active = all.filter { $0.status == .active && $0.id != SampleCatalog.proItemID }
        let currency = WidgetSnapshotStore.read()?.currencyCode ?? entity.currencyCode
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

        let updatedRate = OwnershipEngine.perUseCost(of: entity.toModel())
        let rateStr = CurrencyFormat.string(updatedRate, code: entity.currencyCode)
        return .result(dialog: IntentDialog("Logged use #\(entity.usageCount) for \(entity.name) — now \(rateStr)/use."))
    }
}

struct LongownShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogUseInLongownIntent(),
            phrases: [
                "Log use in \(.applicationName)",
                "Record a wear in \(.applicationName)",
            ],
            shortTitle: "Log Use",
            systemImageName: "plus.circle"
        )
    }
}
