import XCTest
import Foundation
import All2MDCore
import All2MDData
import All2MDUI
@testable import All2MDApp

private struct FakeEntitlementSource: MDEntitlementSource {
    let records: [MDEntitlementRecord]
    func currentEntitlements() async -> [MDEntitlementRecord] { records }
}

private struct StubEngine: DocumentConversionEngine {
    let execution: ConversionExecution
    func convert(_ input: DocumentConversionInput, isPro: Bool) async -> ConversionExecution {
        execution
    }
}

@MainActor
final class All2MDTests: XCTestCase {
    private func makeModel(
        engine: any DocumentConversionEngine = PlatformConversionEngine(),
        records: [MDEntitlementRecord] = []
    ) async -> (MDAppModel, MDStoreManager, URL) {
        let store = MDStoreManager(entitlements: FakeEntitlementSource(records: records))
        await store.refreshEntitlement()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("md4ai-tests-\(UUID().uuidString)", isDirectory: true)
        let history = ConversionHistoryStore(fileURL: dir.appendingPathComponent("history.json"))
        let suite = "md4ai.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let model = MDAppModel(engine: engine, store: store, historyStore: history, defaults: defaults)
        return (model, store, dir)
    }

    func testPlanLimitsFreeAndPro() {
        XCTAssertEqual(PlanLimits.free.ocrMaxPagesPerFile, 5)
        XCTAssertNil(PlanLimits.pro.ocrMaxPagesPerFile)
        XCTAssertEqual(PlanLimits.free.pagesAllowedForOCR(totalPages: 8, isPro: false), 5)
        XCTAssertEqual(PlanLimits.pro.pagesAllowedForOCR(totalPages: 8, isPro: true), 8)
        XCTAssertFalse(PlanLimits.free.allowsBatchPack)
        XCTAssertTrue(PlanLimits.pro.allowsBatchPack)
    }

    func testEntitlementOwnedAndRevoked() async {
        let free = MDStoreManager(entitlements: FakeEntitlementSource(records: []))
        await free.refreshEntitlement()
        XCTAssertFalse(free.isUnlocked)
        XCTAssertEqual(free.state, .free)

        let owned = MDStoreManager(entitlements: FakeEntitlementSource(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID)
        ]))
        await owned.refreshEntitlement()
        XCTAssertTrue(owned.isUnlocked)

        let revoked = MDStoreManager(entitlements: FakeEntitlementSource(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID, isRevoked: true)
        ]))
        await revoked.refreshEntitlement()
        XCTAssertFalse(revoked.isUnlocked)
        XCTAssertEqual(revoked.state, .free)
    }

    func testFreeGatesAndProAutoFix() async {
        let (freeModel, _, _) = await makeModel()
        freeModel.openSample()
        XCTAssertEqual(freeModel.path, [MDAppModel.Route.reader])
        XCTAssertEqual(freeModel.activeRecord?.report.passedCount, 6)
        XCTAssertEqual(freeModel.activeRecord?.issueCount, 1)

        XCTAssertNil(freeModel.applyAutoFix())
        XCTAssertEqual(freeModel.activeSheet, MDAppModel.ActiveSheet.paywall(.oneClickFix))
        freeModel.closeSheet()

        freeModel.openPack()
        XCTAssertEqual(freeModel.activeSheet, MDAppModel.ActiveSheet.paywall(.batchPack))
        XCTAssertFalse(freeModel.path.contains(.pack))

        let (proModel, _, _) = await makeModel(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID)
        ])
        proModel.openSample()
        let actions = proModel.applyAutoFix()
        XCTAssertEqual(actions, 1)
        XCTAssertEqual(proModel.activeRecord?.report.passedCount, 7)
        XCTAssertEqual(proModel.activeRecord?.issueCount, 0)
        proModel.preparePackForPresentation()
        proModel.openPack()
        XCTAssertTrue(proModel.path.contains(.pack))
    }

    func testConversionTruncationOpensPaywall() async throws {
        let pages = (1...5).map { index in
            PdfPageText(
                page: index,
                width: 200,
                height: 200,
                items: [PdfTextItem(text: "Page \(index) sample", x: 10, y: 150, size: 12)]
            )
        }
        let execution = LocalDocumentConverter.convertPDFPages(
            pages,
            fileName: "scan.pdf",
            byteCount: 512,
            ocrPagesProcessed: 5,
            ocrPagesTotal: 8,
            truncatedForFreeTier: true,
            formatTag: "pdf"
        )
        let (model, _, _) = await makeModel(engine: StubEngine(execution: execution))
        model.convertScannedImages([Data([1, 2, 3])], name: "scan")
        for _ in 0..<50 where model.activeRecord == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertNotNil(model.activeRecord)
        XCTAssertTrue(model.activeRecord?.truncatedForFreeTier == true)
        XCTAssertEqual(model.activeRecord?.ocrPagesTotal, 8)
        XCTAssertEqual(
            model.activeSheet,
            MDAppModel.ActiveSheet.paywall(.ocrPageLimit(processed: 5, total: 8, fileName: "scan.pdf"))
        )
    }

    func testPlatformEngineFailures() async {
        let engine = PlatformConversionEngine()
        let missing = URL(fileURLWithPath: "/tmp/md4ai-missing-\(UUID().uuidString).txt")
        let missingResult = await engine.convert(.file(missing), isPro: false)
        XCTAssertFalse(missingResult.ok)
        XCTAssertEqual(missingResult.outcome.failure, .readError)

        let emptyScan = await engine.convert(.scannedImages([], name: "Empty"), isPro: false)
        XCTAssertFalse(emptyScan.ok)
        XCTAssertEqual(emptyScan.outcome.failure, .emptyFile)
    }

    func testPlatformEnginePlainTextFile() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("md4ai-\(UUID().uuidString).txt")
        try Data("Hello md4ai plain text\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let result = await PlatformConversionEngine().convert(.file(url), isPro: false)
        XCTAssertTrue(result.ok)
        XCTAssertTrue(result.markdown.contains("Hello md4ai plain text"))
        XCTAssertEqual(result.formatTag, "txt")
    }

    func testLocalizationResourcesAreBundled() {
        let languages = Set(Bundle.main.localizations)
        for code in ["en", "zh-Hans", "zh-Hant", "ja", "de"] {
            XCTAssertTrue(languages.contains(code), "missing localization \(code)")
            guard let path = Bundle.main.path(forResource: code, ofType: "lproj"),
                  let bundle = Bundle(path: path) else {
                XCTFail("missing lproj for \(code)")
                continue
            }
            let value = bundle.localizedString(forKey: "Settings", value: nil, table: "Localizable")
            XCTAssertFalse(value.isEmpty)
            if code != "en" {
                XCTAssertNotEqual(value, "Settings", "\(code) should translate Settings")
            }
        }
    }

    func testPendingOCRResumesAfterUnlock() async throws {
        final class SwitchingEngine: DocumentConversionEngine, @unchecked Sendable {
            func convert(_ input: DocumentConversionInput, isPro: Bool) async -> ConversionExecution {
                let count = isPro ? 8 : 5
                let pages = (1...count).map { index in
                    PdfPageText(
                        page: index,
                        width: 200,
                        height: 200,
                        items: [PdfTextItem(text: "Page \(index) text", x: 10, y: 150, size: 12)]
                    )
                }
                return LocalDocumentConverter.convertPDFPages(
                    pages,
                    fileName: "scan.pdf",
                    byteCount: 512,
                    ocrPagesProcessed: count,
                    ocrPagesTotal: 8,
                    truncatedForFreeTier: !isPro,
                    formatTag: "ocr"
                )
            }
        }

        final class MutableEntitlement: MDEntitlementSource, @unchecked Sendable {
            var unlocked = false
            func currentEntitlements() async -> [MDEntitlementRecord] {
                unlocked ? [MDEntitlementRecord(productID: MDStoreManager.productID)] : []
            }
        }

        let source = MutableEntitlement()
        let store = MDStoreManager(entitlements: source)
        await store.refreshEntitlement()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("md4ai-resume-\(UUID().uuidString)")
        let model = MDAppModel(
            engine: SwitchingEngine(),
            store: store,
            historyStore: ConversionHistoryStore(fileURL: dir.appendingPathComponent("history.json"))
        )

        model.convertScannedImages(Array(repeating: Data([0xFF, 0xD8, 0xFF]), count: 8), name: "scan")
        for _ in 0..<50 where model.activeRecord == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(model.activeRecord?.truncatedForFreeTier == true)
        XCTAssertNotNil(model.pendingTruncatedSource)

        source.unlocked = true
        await store.refreshEntitlement()
        await model.resumePendingOCRAfterUnlock()
        XCTAssertEqual(model.activeRecord?.ocrPagesProcessed, 8)
        XCTAssertEqual(model.activeRecord?.truncatedForFreeTier, false)
        XCTAssertNil(model.pendingTruncatedSource)
    }

    func testRedactionAndSlicerAndSingleDelete() async {
        let (proModel, _, _) = await makeModel(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID)
        ])
        proModel.openSample()
        proModel.addCustomRedactionTerm("North America")
        XCTAssertTrue(proModel.isRedactionEnabled)
        let redactedMD = proModel.effectiveMarkdown(for: proModel.activeRecord!)
        XCTAssertFalse(redactedMD.contains("North America"))
        XCTAssertTrue(redactedMD.contains("[TERM_1]"))

        let unmasked = proModel.unmaskAIReply("Growth led by [TERM_1].")
        XCTAssertEqual(unmasked.restored, "Growth led by North America.")
        XCTAssertEqual(unmasked.replacedCount, 1)

        var opts = DistillationOptions()
        opts.tablesOnly = true
        proModel.setDistillation(opts)
        let sliced = proModel.effectiveBlocks(for: proModel.activeRecord!)
        XCTAssertTrue(sliced.contains { $0.kind == .table })
        XCTAssertFalse(sliced.contains { $0.kind == .code })
    }
}
