import Foundation
import Observation
import SwiftUI
import WidgetKit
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
    private let repository: SwiftDataItemRepository

    var store: StoreManager?
    var items: [OwnedItem] = []
    var photos: [UUID: Data] = [:]
    var filter: ItemsView.Filter = .active
    var currencyCode: String {
        didSet { UserDefaults.standard.set(currencyCode, forKey: "longown.currency") }
    }

    var showingAdd = false
    var showingPaywall = false
    var editingItem: OwnedItem?
    var selectedItem: OwnedItem?
    var shareTemplate: ShareTemplate?
    var shareItemId: UUID?
    var shareResaleEstimate: Double?
    var limitPreview: LimitPreview?
    var exportFile: ShareFile?
    var shareFile: ShareFile?
    var limitMessage: String?
    var soldPriceInput = ""

    init(repository: SwiftDataItemRepository) {
        self.repository = repository
        self.currencyCode = UserDefaults.standard.string(forKey: "longown.currency") ?? "USD"
    }

    var summary: OwnershipSummary { OwnershipEngine.summary(of: items) }
    var activeCount: Int { items.filter { $0.status == .active }.count }

    var canAdd: Bool {
        (store?.isUnlocked ?? false) || PlanLimits.free.canAddItem(activeCount: activeCount)
    }

    func load() async {
        do {
            items = try await repository.allItems()
            var loaded: [UUID: Data] = [:]
            for item in items {
                if let data = try await repository.photoData(for: item.id) {
                    loaded[item.id] = data
                }
            }
            photos = loaded
            writeSnapshot()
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
            warrantyExpiresAt: draft.warrantyExpiresAt,
            photoFilename: draft.photoData == nil ? nil : "photo.jpg",
            note: draft.note
        )
        do {
            try await repository.add(item)
            if let data = draft.photoData {
                try await repository.setPhotoData(data, for: item.id)
                photos[item.id] = data
            }
            items.insert(item, at: 0)
            writeSnapshot()
        } catch {
            limitMessage = String(localized: "Could not save the item. Please try again.")
        }
    }

    func setPhoto(_ data: Data, for id: UUID) async throws {
        try await repository.setPhotoData(data, for: id)
        photos[id] = data
    }

    func update(_ item: OwnedItem) async {
        do {
            try await repository.update(item)
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index] = item
            }
            if selectedItem?.id == item.id { selectedItem = item }
            writeSnapshot()
        } catch {
            limitMessage = String(localized: "Could not update the item. Please try again.")
        }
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
            selectedItem = nil
            writeSnapshot()
        } catch {
            limitMessage = String(localized: "Could not delete the item. Please try again.")
        }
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
        let samples = [
            OwnedItem(name: "MacBook Pro", category: .tech, price: 1999,
                      purchasedAt: now.addingTimeInterval(-420 * day)),
            OwnedItem(name: "Noise-Cancelling Headphones", category: .tech, price: 349,
                      purchasedAt: now.addingTimeInterval(-260 * day)),
        ]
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

    func exportPDF() {
        let document = AssetInventoryDocument(items: items, photos: photos, currencyCode: currencyCode)
        let renderer = ImageRenderer(content: document.frame(width: 595, height: 842))
        guard let image = renderer.cgImage,
              let pdf = PDFAssetExporter.export(pages: [image]) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-assets.pdf")
        try? pdf.write(to: url)
        exportFile = ShareFile(url: url)
    }

    func saveShareImage(_ data: Data) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("longown-share.jpg")
        try? data.write(to: url)
        shareFile = ShareFile(url: url)
    }

    private func writeSnapshot() {
        let active = items.filter { $0.status == .active }
        let top = active.prefix(3).map {
            WidgetItemSnapshot(
                id: $0.id,
                name: $0.name,
                dailyCost: OwnershipEngine.effectiveCost(of: $0),
                daysHeld: OwnershipEngine.daysHeld(of: $0)
            )
        }
        let snapshot = WidgetSnapshot(
            activeCount: active.count,
            dailyBurn: summary.dailyBurn,
            totalHeld: summary.totalHeld,
            currencyCode: currencyCode,
            topItems: Array(top)
        )
        WidgetSnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
