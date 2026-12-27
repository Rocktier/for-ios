import XCTest
import SwiftUI
import PDFKit
import LongownCore
import LongownData
import LongownUI
@testable import LongownApp

@MainActor
final class AppSmokeTests: XCTestCase {
    func testSmoke() {
        XCTAssertEqual(1 + 1, 2)
    }

    /// P0-1 回归：分享海报逻辑 360pt × 3x scale，必须导出真 1080×1920 与 1080×1440 非空像素。
    func testSharePosterExportsTrueRetinaDimensions() {
        let sample = VStack { Text("Longown").font(.title) }.background(Color.black)
        let tall = ShareStudioView.renderPosterCGImage(sample, tall: true, theme: Theme.midnight)
        XCTAssertEqual(tall?.width, 1080)
        XCTAssertEqual(tall?.height, 1920)

        let card = ShareStudioView.renderPosterCGImage(sample, tall: false, theme: Theme.midnight)
        XCTAssertEqual(card?.width, 1080)
        XCTAssertEqual(card?.height, 1440)
    }

    /// 亮点 3 回归：真·矢量 PDF 在 25 件含 300 字长备注下自动多页且 PDFDocument.string 可搜到序列号。
    func testVectorPDFMultiPageAndSearchableSerial() {
        let longNote = String(repeating: "Detailed service provenance record for insurance audit. ", count: 6)
        let items: [OwnedItem] = (1...25).map { i in
            OwnedItem(
                name: "Gear \(i)",
                category: .tech,
                price: Double(200 * i),
                purchasedAt: Date().addingTimeInterval(-Double(i) * 86_400),
                note: longNote,
                serialNumber: "SN-VERIFY-\(i)"
            )
        }
        guard let data = PDFAssetExporter.exportVectorInventory(items: items, currencyCode: "USD"),
              let doc = PDFDocument(data: data) else {
            XCTFail("Failed to build searchable PDFDocument")
            return
        }
        XCTAssertGreaterThan(doc.pageCount, 1, "25 items with long notes must paginate across multiple pages")
        let extracted = doc.string ?? ""
        XCTAssertTrue(extracted.contains("SN-VERIFY-1"), "First serial must be searchable in vector PDF")
        XCTAssertTrue(extracted.contains("SN-VERIFY-25"), "Last serial must be searchable in vector PDF")
    }

    /// P0-4 回归：免费用户归档恢复不得绕过 3 件活跃真实物品上限。
    func testRestoreToActiveEnforcesFreeQuota() async {
        let container = Persistence.makeContainer(inMemory: true)
        let repo = SwiftDataItemRepository(modelContainer: container)
        let model = AppModel(repository: repo)
        for i in 1...3 {
            await model.add(draft: OwnedItemDraft(
                name: "Active \(i)", price: 100, currencyCode: "USD",
                purchasedAt: Date(), category: .tech
            ))
        }
        let archived = OwnedItem(name: "Retired Gear", price: 300, purchasedAt: Date(), status: .retired, endedAt: Date())
        try? await repo.add(archived)
        await model.load()

        await model.restoreToActive(archived)
        XCTAssertTrue(model.showingPaywall, "Restoring a 4th item on free tier must trigger paywall")
        XCTAssertEqual(model.items.first(where: { $0.id == archived.id })?.status, .retired)
    }
}
