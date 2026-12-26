import Foundation
import All2MDData

print("Running All2MDData tests...")

do {
    print("[PlanLimits]")
    let free = PlanLimits.forTier(.free)
    TestRunner.check(free.ocrMaxPagesPerFile == 5, "free OCR page cap is 5")
    TestRunner.check(!free.canProcessOCR(pageCount: 6, isPro: false), "free cannot OCR 6 pages")
    TestRunner.check(free.canProcessOCR(pageCount: 5, isPro: false), "free can OCR 5 pages")
    TestRunner.check(free.pagesAllowedForOCR(totalPages: 9, isPro: false) == 5, "free caps OCR pages")
    TestRunner.check(PlanLimits.pro.canProcessOCR(pageCount: 500, isPro: false), "pro flag overrides cap")
    TestRunner.check(!free.allowsBatchPack && PlanLimits.pro.allowsBatchPack, "batch pack is pro")
    TestRunner.check(!free.allowsFullAudit && PlanLimits.pro.allowsFullAudit, "full audit is pro")
    TestRunner.check(!free.allowsOneClickFix && PlanLimits.pro.allowsOneClickFix, "one-click fix is pro")
}

do {
    print("[ConversionHistoryStore]")
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("md4ai-datatest-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = ConversionHistoryStore(fileURL: dir.appendingPathComponent("history.json"), maxEntries: 2)
    TestRunner.check(store.load().isEmpty, "empty store starts empty")
    let e1 = ConversionHistoryEntry(id: "1", sourceName: "a.pdf", sourceFormat: "pdf", markdown: "# a\n", createdAt: Date(timeIntervalSince1970: 100), approxTokens: 3)
    let e2 = ConversionHistoryEntry(id: "2", sourceName: "b.docx", sourceFormat: "docx", markdown: "# b\n", createdAt: Date(timeIntervalSince1970: 200), approxTokens: 3)
    let e3 = ConversionHistoryEntry(id: "3", sourceName: "c.txt", sourceFormat: "txt", markdown: "# c\n", createdAt: Date(timeIntervalSince1970: 300), approxTokens: 3)
    do {
        try store.add(e1)
        try store.add(e2)
        try store.add(e3)
        let loaded = store.load()
        TestRunner.equal(loaded.map(\.id), ["3", "2"], "newest first and capped at maxEntries")
        try store.remove(id: "3")
        TestRunner.equal(store.load().map(\.id), ["2"], "remove deletes by id")
    } catch {
        TestRunner.check(false, "store threw: \(error)")
    }
}

await runPipelineTests()

TestRunner.finish()
