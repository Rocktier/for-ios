import Foundation
import CoreGraphics
import Observation
import SwiftUI
import WidgetKit
#if canImport(UserNotifications) && os(iOS)
import UserNotifications
#endif
import LongownCore
import LongownData
import LongownUI

struct ShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

/// Preview state for a blocked fourth-item save: shows the entered item's name
/// plus a blurred Cost/day estimate above the paywall. Never persisted.
struct LimitPreview: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let estimatedDailyCost: Double
    let currencyCode: String
}

@MainActor
@Observable
final class AppModel {
    /// 「Longown Pro」元商品的固定身份：免费额度靠它把这条演示记录排除在外，
    /// 用户手动删掉也就删掉了，不需要额外字段进库。
    static let proItemID = SampleCatalog.proItemID

    private let repository: SwiftDataItemRepository

    var store: StoreManager?
    var items: [OwnedItem] = []
    var photos: [UUID: Data] = [:]
    var receiptPhotos: [UUID: Data] = [:]
    var filter: ItemsView.Filter = .active
    var selectedTab: Int = 0
    var currencyCode: String {
        didSet {
            UserDefaults.standard.set(currencyCode, forKey: "longown.currency")
            writeSnapshot()
        }
    }
    var notificationsEnabled: Bool

    var showingAdd = false
    var showingCalibrator = false
    var showingPaywall = false
    var showingImportBackup = false
    var pendingImportItems: [OwnedItem]?
    var editingItem: OwnedItem?
    var selectedItem: OwnedItem?
    var highlightedMilestoneBadge: String?
    var shareTemplate: ShareTemplate?
    var rootShareTemplate: ShareTemplate?
    var shareItemId: UUID?
    var shareResaleEstimate: Double?
    var shareThesisName: String?
    var shareThesisCurrencyCode: String?
    var shareThesisProjection: AcquisitionProjection?
    var limitPreview: LimitPreview?
    var exportFile: ShareFile?
    var shareFile: ShareFile?
    var limitMessage: String?
    var soldPriceInput = ""
    /// Draft staged while the paywall is up (e.g. 4th-free-item limit); saved
    /// automatically once the purchase unlocks Pro, discarded on cancel.
    var pendingDraft: OwnedItemDraft?

    init(repository: SwiftDataItemRepository) {
        self.repository = repository
        self.currencyCode = UserDefaults.standard.string(forKey: "longown.currency") ?? "USD"
        self.notificationsEnabled = UserDefaults.standard.bool(forKey: MilestoneNotificationScheduler.enabledDefaultsKey)
    }

    /// Money totals stay inside the display currency; counts still cover every item.
    var summary: OwnershipSummary {
        let all = OwnershipEngine.summary(of: items)
        let money = OwnershipEngine.summary(of: items.filter { $0.currencyCode == currencyCode })
        return OwnershipSummary(
            activeCount: all.activeCount,
            totalHeld: money.totalHeld,
            dailyBurn: money.dailyBurn,
            avgDaysHeld: all.avgDaysHeld,
            perUseCount: all.perUseCount
        )
    }
    var activeCount: Int {
        items.filter { $0.status == .active && $0.id != Self.proItemID }.count
    }
    var otherCurrencyActiveCount: Int {
        items.filter { $0.status == .active && $0.id != Self.proItemID && $0.currencyCode != currencyCode }.count
    }

    /// 额度判定专用：`Longown Pro` 是示例里的元商品，不该吃掉用户自己的 3 件名额。
    /// 可见计数仍走 `activeCount`，否则列表数量和卡片会对不上。
    var quotaCount: Int { items.filter { $0.status == .active && $0.id != Self.proItemID }.count }

    var canAdd: Bool {
        (store?.isUnlocked ?? false) || PlanLimits.free.canAddItem(activeCount: quotaCount)
    }

    func load() async {
        do {
            items = try await repository.allItems()
            var loaded: [UUID: Data] = [:]
            var loadedReceipts: [UUID: Data] = [:]
            for item in items {
                if let data = try await repository.photoData(for: item.id) {
                    loaded[item.id] = data
                }
                if let receipt = try await repository.receiptPhotoData(for: item.id) {
                    loadedReceipts[item.id] = receipt
                }
            }
            photos = loaded
            receiptPhotos = loadedReceipts
            await cleanupProSampleIfNeeded()
            writeSnapshot()
            await syncRemindersIfNeeded()
        } catch {
            items = []
        }
    }

    func add(draft: OwnedItemDraft) async {
        let item = OwnedItem(
            name: draft.name,
            category: draft.category,
            price: draft.price,
            currencyCode: draft.currencyCode,
            purchasedAt: draft.purchasedAt,
            status: draft.status,
            warrantyExpiresAt: draft.warrantyExpiresAt,
            photoFilename: draft.photoData == nil ? nil : "photo.jpg",
            note: draft.note,
            trackingMode: draft.trackingMode,
            usageCount: draft.usageCount,
            receiptPhotoFilename: draft.receiptPhotoData == nil ? nil : "receipt.jpg",
            serialNumber: draft.serialNumber,
            coolingOffUntil: draft.coolingOffUntil,
            maintenanceIntervalDays: draft.maintenanceIntervalDays
        )
        do {
            try await repository.add(item)
            if let data = draft.photoData {
                try await repository.setPhotoData(data, for: item.id)
                photos[item.id] = data
            }
            if let receipt = draft.receiptPhotoData {
                try await repository.setReceiptPhotoData(receipt, for: item.id)
                receiptPhotos[item.id] = receipt
            }
            items.insert(item, at: 0)
            writeSnapshot()
            await syncRemindersIfNeeded()
        } catch {
            limitMessage = String(localized: "Could not save the item. Please try again.")
        }
    }

    func setPhoto(_ data: Data, for id: UUID) async throws {
        try await repository.setPhotoData(data, for: id)
        photos[id] = data
    }

    func setReceiptPhoto(_ data: Data, for id: UUID) async throws {
        try await repository.setReceiptPhotoData(data, for: id)
        receiptPhotos[id] = data
    }

    func update(_ item: OwnedItem) async {
        do {
            try await repository.update(item)
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index] = item
            }
            if selectedItem?.id == item.id { selectedItem = item }
            writeSnapshot()
            await syncRemindersIfNeeded()
        } catch {
            limitMessage = String(localized: "Could not update the item. Please try again.")
        }
    }

    func addLedgerEvent(_ event: ItemLedgerEvent, to item: OwnedItem) async {
        var updated = item
        updated.events.append(event)
        updated.events.sort { $0.date > $1.date }
        await update(updated)
    }

    func removeLedgerEvent(_ eventID: UUID, from item: OwnedItem) async {
        var updated = item
        updated.events.removeAll { $0.id == eventID }
        await update(updated)
    }

    func markRetired(_ item: OwnedItem) async {
        var updated = item
        updated.statusRaw = ItemStatus.retired.rawValue
        updated.endedAt = Date()
        await update(updated)
        ReviewGate.recordFirstRetire()
    }

    func markSold(_ item: OwnedItem) async {
        let entered = Double(soldPriceInput.replacingOccurrences(of: ",", with: ".")) ?? 0
        var updated = item
        updated.statusRaw = ItemStatus.sold.rawValue
        updated.endedAt = Date()
        updated.soldPrice = entered
        soldPriceInput = ""
        await update(updated)
    }

    func addUse(_ item: OwnedItem) async {
        var updated = item
        updated.usageCount += 1
        await update(updated)
    }

    func delete(_ item: OwnedItem) async {
        do {
            try await repository.remove(id: item.id)
            items.removeAll { $0.id == item.id }
            photos.removeValue(forKey: item.id)
            receiptPhotos.removeValue(forKey: item.id)
            // 只在删的是当前详情物时清 selectedItem，防止自动清理 Pro 示例行误踢用户。
            if selectedItem?.id == item.id {
                selectedItem = nil
                highlightedMilestoneBadge = nil
            }
            writeSnapshot()
            await syncRemindersIfNeeded()
        } catch {
            limitMessage = String(localized: "Could not delete the item. Please try again.")
        }
    }

    /// 归档恢复同样受免费 3 件真实活跃上限门控，杜绝「归档→新增→恢复」绕过付费墙。
    func restoreToActive(_ item: OwnedItem) async {
        guard canAdd else {
            limitMessage = String(localized: "Free plan holds 3 active items. Archive one or unlock Pro.")
            showingPaywall = true
            return
        }
        var updated = item
        updated.statusRaw = ItemStatus.active.rawValue
        updated.endedAt = nil
        updated.soldPrice = nil
        updated.coolingOffUntil = nil
        await update(updated)
    }

    /// 7 天观察单转正为真实持有物（同样受免费 3 件门控）。
    func convertConsideringToActive(_ item: OwnedItem) async {
        guard canAdd else {
            limitMessage = String(localized: "Free plan holds 3 active items. Archive one or unlock Pro.")
            showingPaywall = true
            return
        }
        var updated = item
        updated.statusRaw = ItemStatus.active.rawValue
        updated.purchasedAt = Date()
        updated.coolingOffUntil = nil
        filter = .active
        await update(updated)
    }

    func setNotificationsEnabled(_ enabled: Bool) async {
        #if canImport(UserNotifications) && os(iOS)
        if enabled {
            do {
                let granted = try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound])
                notificationsEnabled = granted
                UserDefaults.standard.set(granted, forKey: MilestoneNotificationScheduler.enabledDefaultsKey)
                if !granted {
                    limitMessage = String(localized: "Enable Notifications in iOS Settings to receive milestone reminders.")
                }
            } catch {
                notificationsEnabled = false
                UserDefaults.standard.set(false, forKey: MilestoneNotificationScheduler.enabledDefaultsKey)
            }
        } else {
            notificationsEnabled = false
            UserDefaults.standard.set(false, forKey: MilestoneNotificationScheduler.enabledDefaultsKey)
        }
        await syncRemindersIfNeeded()
        #else
        notificationsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: MilestoneNotificationScheduler.enabledDefaultsKey)
        #endif
    }

    func syncRemindersIfNeeded() async {
        #if canImport(UserNotifications) && os(iOS)
        await MilestoneNotificationScheduler.sync(items: items, enabled: notificationsEnabled)
        #endif
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "longown" else { return }
        switch url.host {
        case "add":
            showingAdd = true
        case "calibrate":
            showingCalibrator = true
        case "milestone":
            let parts = url.pathComponents.filter { $0 != "/" }
            if let rawID = parts.first, let id = UUID(uuidString: rawID),
               let match = items.first(where: { $0.id == id }) {
                selectedTab = 0
                filter = match.status == .active ? .active : .archived
                highlightedMilestoneBadge = parts.dropFirst().first?.removingPercentEncoding
                selectedItem = match
            }
        case "watchlist":
            let parts = url.pathComponents.filter { $0 != "/" }
            selectedTab = 0
            filter = .watchlist
            if let rawID = parts.first, let id = UUID(uuidString: rawID),
               let match = items.first(where: { $0.id == id }) {
                highlightedMilestoneBadge = nil
                selectedItem = match
            }
        case "item":
            let parts = url.pathComponents.filter { $0 != "/" }
            if let rawID = parts.first, let id = UUID(uuidString: rawID),
               let match = items.first(where: { $0.id == id }) {
                selectedTab = 0
                highlightedMilestoneBadge = nil
                selectedItem = match
            }
        default:
            break
        }
    }

    /// Once Pro is bought the `Longown Pro` sample row is just a redundant demo,
    /// so remove it from the ledger automatically.
    func cleanupProSampleIfNeeded() async {
        guard store?.isUnlocked == true,
              let sample = items.first(where: { $0.id == Self.proItemID }) else { return }
        await delete(sample)
    }

    /// Deterministic demo data for CI screenshot walkthroughs.
    func seedDemoIfNeeded() async {
        guard items.isEmpty else { return }
        let now = Date()
        let day: TimeInterval = 86_400
        let demos = [
            OwnedItem(name: "Laptop", category: .tech, price: 1299,
                      purchasedAt: now.addingTimeInterval(-400 * day),
                      note: "Daily workhorse"),
            OwnedItem(name: "Wool Coat", category: .clothing, price: 280,
                      purchasedAt: now.addingTimeInterval(-800 * day)),
            OwnedItem(name: "Old Camera", category: .tech, price: 450,
                      purchasedAt: now.addingTimeInterval(-1200 * day),
                      status: .retired, endedAt: now.addingTimeInterval(-100 * day)),
        ]
        for item in demos { try? await repository.add(item) }
        await load()
    }

    /// First-run icebreaker: two classics that make the decay curve obvious.
    func loadSampleItems() async {
        guard items.filter({ $0.status == .active }).isEmpty else { return }
        guard canAdd else { return }
        let now = Date()
        let day: TimeInterval = 86_400
        // 元商品放第一条：一件用满一年的软件摊到每天是这台设备上最便宜的持有物，
        // 比下面任何一块硬件都便宜——这一屏的说服力就来自这个排序。
        // 价与币种一律取 StoreKit 真值；拿不到商品就不塞，绝不写死一个数冒充。
        var samples: [OwnedItem] = []
        if let amount = store?.productAmount, amount > 0 {
            samples.append(
                OwnedItem(id: Self.proItemID,
                          name: String(localized: "Longown Pro"),
                          category: .other,
                          price: amount,
                          currencyCode: store?.productCurrencyCode ?? "USD",
                          purchasedAt: now.addingTimeInterval(-365 * day),
                          note: String(localized: "One-time purchase, no subscription"))
            )
        }
        // 示例跟随当前展示币种与量级，避免非 USD 用户的示例被总额过滤后归零。
        let scale = CurrencyFormat.milestoneScale(currencyCode)
        let displayCurrency = currencyCode
        samples.append(contentsOf: [
            OwnedItem(name: "MacBook Pro", category: .tech, price: 1999 * scale,
                      currencyCode: displayCurrency,
                      purchasedAt: now.addingTimeInterval(-420 * day)),
            OwnedItem(name: "Noise-Cancelling Headphones", category: .tech, price: 349 * scale,
                      currencyCode: displayCurrency,
                      purchasedAt: now.addingTimeInterval(-260 * day)),
        ])
        for item in samples { try? await repository.add(item) }
        await load()
    }

    func exportCSV() {
        let csv = CSVExporter.export(items)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-items.csv")
        try? csv.write(to: url, atomically: true, encoding: .utf8)
        exportFile = ShareFile(url: url)
    }

    func exportJSON() {
        guard let data = try? BackupCodec.encode(items) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-backup.json")
        try? data.write(to: url)
        exportFile = ShareFile(url: url)
    }

    func prepareImportBackup(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try BackupCodec.decode(data)
            if decoded.isEmpty {
                limitMessage = String(localized: "This backup file contains no items.")
                return
            }
            pendingImportItems = decoded
        } catch {
            limitMessage = String(localized: "Could not read backup file. Make sure it is a valid Longown JSON backup.")
        }
    }

    func confirmImportBackup() async {
        guard let incoming = pendingImportItems else { return }
        pendingImportItems = nil
        let merged = BackupCodec.merge(local: items, incoming: incoming)
        do {
            for item in merged {
                try await repository.update(item)
            }
            await load()
            limitMessage = String(
                format: NSLocalizedString("Imported %lld items from backup.", comment: ""),
                incoming.count
            )
        } catch {
            limitMessage = String(localized: "Could not import the backup. Please try again.")
        }
    }

    /// 真·矢量高清 PDF（CoreGraphics + CoreText 原生绘制，文字可选中搜索序列号，长备注自动分页）。
    func exportPDF(theme: Theme) {
        _ = theme
        guard let pdf = PDFAssetExporter.exportVectorInventory(
            items: items,
            currencyCode: currencyCode
        ) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-assets.pdf")
        try? pdf.write(to: url)
        exportFile = ShareFile(url: url)
    }

    func exportProvenancePDF(for item: OwnedItem, hidePurchasePrice: Bool, maskSerialNumber: Bool) {
        guard let pdf = PDFAssetExporter.exportProvenanceDossier(
            item: item,
            hidePurchasePrice: hidePurchasePrice,
            maskSerialNumber: maskSerialNumber,
            receiptImageData: receiptPhotos[item.id]
        ) else { return }
        let safeName = item.name
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
            .lowercased()
        let filename = safeName.isEmpty ? "longown-provenance.pdf" : "longown-\(safeName)-provenance.pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? pdf.write(to: url)
        exportFile = ShareFile(url: url)
    }

    func saveShareImage(_ data: Data) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-share.jpg")
        try? data.write(to: url)
        shareFile = ShareFile(url: url)
    }

    private func writeSnapshot() {
        let active = items.filter { $0.status == .active && $0.id != Self.proItemID }
        let currencyActive = active.filter { $0.currencyCode == currencyCode }
        let drop = OwnershipEngine.dailyCostDrop(of: currencyActive)
        let top = active.prefix(3).map {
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
        }
        let snapshot = WidgetSnapshot(
            activeCount: active.count,
            dailyBurn: summary.dailyBurn,
            totalHeld: summary.totalHeld,
            currencyCode: currencyCode,
            topItems: Array(top),
            todayDrop: drop
        )
        WidgetSnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
