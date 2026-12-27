import Foundation
import All2MDCore
import All2MDData

private func fixtureURL(_ name: String) -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("All2MDCore")
        .appendingPathComponent("Tests")
        .appendingPathComponent("CoreTests")
        .appendingPathComponent("Fixtures")
        .appendingPathComponent(name)
}

private struct FakeEntitlementSource: MDEntitlementSource {
    let records: [MDEntitlementRecord]
    func currentEntitlements() async -> [MDEntitlementRecord] { records }
}

@MainActor
func runPipelineTests() async {
    print("[ZipArchive + OfficePackageReader]")
    do {
        let docxData = try Data(contentsOf: fixtureURL("供应商接入须知.docx"))
        let docx = LocalDocumentConverter.convertData(docxData, fileName: "供应商接入须知.docx")
        TestRunner.check(docx.ok, "docx fixture converts through ZipArchive")
        TestRunner.check(docx.markdown.contains("# 供应商接入须知"), "docx fixture markdown has title")
        TestRunner.check(docx.report?.results.contains { $0.meta.id == "A4" && $0.severity != .pass } == true, "docx fixture audit flags A4")

        let xlsxData = try Data(contentsOf: fixtureURL("sales-sample.xlsx"))
        let xlsx = LocalDocumentConverter.convertData(xlsxData, fileName: "sales-sample.xlsx")
        TestRunner.check(xlsx.ok, "xlsx fixture converts through ZipArchive")
        TestRunner.check(xlsx.markdown.contains("| 2026-07-01 | 甲公司 | 12800 | 含税 |"), "xlsx fixture keeps table row")
        TestRunner.equal(xlsx.outcome.stats.tables, 2, "xlsx fixture has two tables")

        let pptxData = try Data(contentsOf: fixtureURL("quarterly-review.pptx"))
        let pptx = LocalDocumentConverter.convertData(pptxData, fileName: "quarterly-review.pptx")
        TestRunner.check(pptx.ok, "pptx fixture converts through ZipArchive")
        TestRunner.check(pptx.markdown.contains("# 第三季度复盘"), "pptx fixture keeps first slide title")
        TestRunner.check(pptx.markdown.contains("> **备注**"), "pptx fixture keeps slide notes")

        let zip = try ZipArchive(data: xlsxData)
        TestRunner.check(zip.contains("xl/workbook.xml"), "ZipArchive contains workbook entry")
        TestRunner.check(!zip.contains("xl/missing.xml"), "ZipArchive reports missing entry")
    } catch {
        TestRunner.check(false, "office fixture threw: \(error)")
    }

    do {
        print("[LocalDocumentConverter failures + text]")
        let txt = LocalDocumentConverter.convertData(Data("Hello md4ai\n".utf8), fileName: "note.txt")
        TestRunner.check(txt.ok && txt.markdown.contains("Hello md4ai"), "plain text converts")
        let md = LocalDocumentConverter.convertData(Data("# Already MD\n".utf8), fileName: "note.md")
        TestRunner.check(md.ok && md.markdown == "# Already MD\n", "markdown passes through unchanged")
        let csv = LocalDocumentConverter.convertData(Data("name,qty\nA,1\n".utf8), fileName: "stock.csv")
        TestRunner.check(csv.ok && csv.markdown.contains("| name | qty |"), "csv converts to table")
        let bad = LocalDocumentConverter.convertData(Data([0x50, 0x4B, 0x03, 0x04, 0x00]), fileName: "broken.docx")
        TestRunner.equal(bad.outcome.failure, .brokenPackage, "broken zip reports brokenPackage")
        let legacy = LocalDocumentConverter.convertData(Data([0xD0, 0xCF]), fileName: "old.xls")
        TestRunner.equal(legacy.outcome.failure, .unsupportedFormat, "legacy xls reports unsupportedFormat")
        let bom = Data([0xEF, 0xBB, 0xBF]) + Data("hello\n".utf8)
        TestRunner.equal(LocalDocumentConverter.decodeText(bom), "hello\n", "UTF-8 BOM stripped")
        // 偶数长度 GB18030 中文（无 BOM）不得被 UTF-16 截胡成乱码
        let gbBytes = Data([0xD6, 0xD0, 0xCE, 0xC4]) // "中文" in GB18030 (4 bytes, even)
        #if canImport(CoreFoundation)
        TestRunner.equal(LocalDocumentConverter.decodeText(gbBytes), "中文", "even-length GB18030 decoded cleanly")
        #endif
    }

    do {
        print("[PackBuilder]")
        let items = [
            PackItem(name: "alpha.pdf", markdown: "# Alpha\n\n> Quote & code: `a < b && c > d`.", sourceKind: "pdf"),
            PackItem(name: "beta.docx", markdown: "# Beta\n\nBody two.", sourceKind: "docx"),
        ]
        let md = buildContextPack(items: items, title: "Research", format: .markdownHeadings, tokenBudget: 10_000)
        TestRunner.check(md.markdown.contains("## Contents"), "MD pack has contents")
        TestRunner.check(md.markdown.contains("<!-- md4ai:begin 1 -->"), "MD pack has document markers")
        TestRunner.equal(md.items.map(\.name), ["alpha.pdf", "beta.docx"], "MD pack lists items")
        TestRunner.check(!md.overBudget, "MD pack fits generous budget")

        let xml = buildContextPack(items: items, title: "Research", format: .xmlDocument, tokenBudget: 1)
        TestRunner.check(xml.markdown.contains("<md4ai_context"), "XML pack has root element")
        TestRunner.check(xml.markdown.contains("<document index=\"2\" source=\"beta.docx\""), "XML pack has document attributes")
        TestRunner.check(xml.markdown.contains("> Quote & code: `a < b && c > d`."), "XML pack preserves raw Markdown body")
        TestRunner.check(!xml.markdown.contains("&gt; Quote"), "XML pack does not corrupt Markdown blockquotes")
        TestRunner.check(xml.overBudget, "XML pack detects over budget")

        let emptyXml = buildContextPack(items: [], title: "Research", format: .xmlDocument, tokenBudget: 1000)
        TestRunner.equal(emptyXml.markdown, "", "empty XML pack returns empty markdown")
        TestRunner.equal(emptyXml.totalTokens.tokens, 0, "empty XML pack has 0 tokens")

        let plain = buildContextPack(items: items, title: "Research", format: .plainDivider, tokenBudget: nil)
        TestRunner.check(plain.markdown.contains("<<< DOCUMENT 2 / 2: beta.docx"), "plain pack has divider")
        TestRunner.check(!plain.overBudget, "plain pack without budget never over budget")
    }

    do {
        print("[RedactionSessionStore]")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("md4ai-redact-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = RedactionSessionStore(directoryURL: dir)
        let session = RedactionSession(
            documentId: "doc-1",
            matches: [RedactionMatch(id: "email:a@b.com", category: .email, original: "a@b.com", placeholder: "[EMAIL_1]", blockIndex: 0)]
        )
        do {
            try store.save(session)
            let loaded = store.load(documentId: "doc-1")
            TestRunner.equal(loaded?.matches.count, 1, "redaction session persists locally")
            store.remove(documentId: "doc-1")
            TestRunner.check(store.load(documentId: "doc-1") == nil, "redaction session removed cleanly")
        } catch {
            TestRunner.check(false, "redaction store threw: \(error)")
        }
    }

    do {
        print("[SampleReport]")
        let sample = SampleReport.execution()
        TestRunner.check(sample.ok, "sample report converts")
        TestRunner.equal(sample.report?.totalCount, 7, "sample audits all seven rules")
        TestRunner.equal(sample.report?.passedCount, 6, "sample passes six of seven rules")
        TestRunner.equal(sample.issueCount, 1, "sample has one safe fix ready")
        let failing = sample.report?.results.filter { $0.severity != .pass }.map(\.meta.id)
        TestRunner.equal(failing ?? [], ["A2"], "sample fails only A2")
        let fixed = autoFixDocument(sample.blocks, markdown: sample.markdown)
        TestRunner.equal(fixed.report.passedCount, 7, "auto fix clears sample A2")
    }

    do {
        print("[MDStoreManager]")
        let freeStore = MDStoreManager(entitlements: FakeEntitlementSource(records: []))
        await freeStore.refreshEntitlement()
        TestRunner.equal(freeStore.state, .free, "no entitlement is free")
        TestRunner.check(!freeStore.isUnlocked, "free store is locked")

        let ownedStore = MDStoreManager(entitlements: FakeEntitlementSource(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID)
        ]))
        await ownedStore.refreshEntitlement()
        TestRunner.equal(ownedStore.state, .purchased, "matching entitlement unlocks")
        TestRunner.check(ownedStore.isUnlocked, "owned store is unlocked")

        let revokedStore = MDStoreManager(entitlements: FakeEntitlementSource(records: [
            MDEntitlementRecord(productID: MDStoreManager.productID, isRevoked: true)
        ]))
        await revokedStore.refreshEntitlement()
        TestRunner.equal(revokedStore.state, .free, "revoked entitlement is free")

        let otherStore = MDStoreManager(entitlements: FakeEntitlementSource(records: [
            MDEntitlementRecord(productID: "com.rocktier.longown.pro")
        ]))
        await otherStore.refreshEntitlement()
        TestRunner.equal(otherStore.state, .free, "other product id does not unlock")
        TestRunner.equal(MDStoreManager.productID, "com.rocktier.md4ai.pro", "product id matches ASC plan")
    }
}
