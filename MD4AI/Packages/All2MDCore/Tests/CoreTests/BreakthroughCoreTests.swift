import Foundation
import All2MDCore

@MainActor
func runBreakthroughCoreTests() {
    print("[PrivacyRedactor]")
    do {
        let blocks: [DocBlock] = [
            makeHeading(level: 1, inlines: plainToInlines("Contract with Acme Corp")),
            makeParagraph(inlines: plainToInlines("Contact alice@acme.com or +1-415-555-0199. Key sk-testSecretKey1234567890.")),
            makeTable(
                header: ["Owner", "Email", "Amount"],
                rows: [
                    ["Alice Chen", "alice@acme.com", "$12,500"],
                    ["Bob Wu", "bob@acme.com", "$8,000"],
                ]
            ),
            makeCode(lang: "bash", code: "export TOKEN=sk-testSecretKey1234567890"),
        ]
        let ner: PrivacyRedactor.NERExtractor = { text in
            var out: [(String, RedactionCategory)] = []
            if text.contains("Acme Corp") { out.append(("Acme Corp", .organization)) }
            if text.contains("Alice Chen") { out.append(("Alice Chen", .person)) }
            return out
        }
        let matches = PrivacyRedactor.scan(
            blocks: blocks,
            ner: ner,
            options: RedactionScanOptions(includeMoney: true, customTerms: ["Project Apollo"])
        )
        TestRunner.check(matches.contains { $0.category == .organization && $0.original == "Acme Corp" }, "detects org via NER")
        TestRunner.check(matches.contains { $0.category == .email && $0.original == "alice@acme.com" }, "detects email")
        TestRunner.check(matches.contains { $0.category == .secretKey && $0.original == "sk-testSecretKey1234567890" }, "detects secret key")
        TestRunner.check(matches.contains { $0.category == .money && $0.original == "$12,500" }, "detects money when opted in")

        let session = RedactionSession(documentId: "doc-1", matches: matches)
        let redactedBlocks = PrivacyRedactor.apply(to: blocks, session: session)
        let redactedMD = writeMarkdown(redactedBlocks)
        TestRunner.check(!redactedMD.contains("alice@acme.com"), "email redacted in markdown")
        TestRunner.check(!redactedMD.contains("sk-testSecretKey1234567890"), "key redacted in code block")
        TestRunner.check(redactedMD.contains("| [PERSON_1] | [EMAIL_1] | [AMOUNT_1] |"), "table structure preserved after redaction")
        TestRunner.equal(auditDocument(redactedBlocks, markdown: redactedMD).results.first { $0.meta.id == "A2" }?.severity, .pass, "redaction preserves table A2 audit")

        // 防 [PERSON_1] 误切 [PERSON_10]
        var manyMatches: [RedactionMatch] = []
        for idx in 1...10 {
            manyMatches.append(
                RedactionMatch(
                    id: "person:Name\(idx)",
                    category: .person,
                    original: "Name\(idx)",
                    placeholder: "[PERSON_\(idx)]",
                    blockIndex: 0
                )
            )
        }
        let manySession = RedactionSession(documentId: "doc-many", matches: manyMatches)
        let reply = "Summary for [PERSON_10] and [PERSON_1]."
        let restored = PrivacyRedactor.unmask(aiReply: reply, session: manySession)
        TestRunner.equal(restored.restored, "Summary for Name10 and Name1.", "unmask replaces longer placeholders first")
        TestRunner.equal(restored.replacedCount, 2, "unmask counts replacements")
    }

    print("[DocumentSlicer]")
    do {
        let blocks: [DocBlock] = [
            makeHeading(level: 1, inlines: plainToInlines("Overview")),
            makeParagraph(inlines: [
                DocInline(kind: .text, text: "See "),
                DocInline(kind: .link, text: "report", href: "https://example.com/long-url"),
                DocInline(kind: .text, text: " [1]."),
            ]),
            makeParagraph(inlines: plainToInlines("[1]: https://example.com/footnote")),
            makeHeading(level: 2, inlines: plainToInlines("Revenue")),
            makeParagraph(inlines: plainToInlines("Strong   quarter   growth.")),
            makeTable(header: ["Region", "Q3"], rows: [["NA", "14.6M"], ["EU", "9.0M"]]),
            makeHeading(level: 2, inlines: plainToInlines("Disclaimer")),
            makeParagraph(inlines: plainToInlines("Legal boilerplate text.")),
        ]
        let sections = DocumentSlicer.sections(in: blocks)
        TestRunner.equal(sections.count, 3, "splits into 3 heading sections")
        TestRunner.equal(sections[1].headingTitle, "Revenue", "second section is Revenue")
        TestRunner.equal(sections[1].tableCount, 1, "Revenue section counts its table")

        // 只保留 Revenue 并抽表
        let tablesOnly = DocumentSlicer.slice(
            blocks: blocks,
            includedSectionIds: [sections[1].id],
            options: DistillationOptions(tablesOnly: true)
        )
        TestRunner.equal(tablesOnly.count, 2, "tablesOnly keeps parent heading + table")
        TestRunner.equal(tablesOnly[0].kind, .heading, "parent heading preserved")
        TestRunner.equal(tablesOnly[1].kind, .table, "table preserved intact")

        // 剥离链接与脚注 + 压缩空格
        let distilled = DocumentSlicer.slice(
            blocks: blocks,
            includedSectionIds: Set(sections.map(\.id)),
            options: DistillationOptions(stripLinksAndFootnotes: true, compactWhitespace: true)
        )
        let distilledMD = writeMarkdown(distilled)
        TestRunner.check(!distilledMD.contains("https://example.com"), "links and footnote definitions stripped")
        TestRunner.check(distilledMD.contains("Strong quarter growth."), "repeated spaces compacted")
    }

    print("[AuditAutoFix: A1/A3 + per-rule isolation]")
    do {
        let blocks: [DocBlock] = [
            makeHeading(level: 2, inlines: plainToInlines("Intro")),
            makeHeading(level: 5, inlines: plainToInlines("Deep Jump")),
            makeCode(lang: "", code: "{\n  \"region\": \"NA\",\n  \"growth\": 0.18\n}"),
            makeCode(lang: "", code: "SELECT id, name FROM accounts WHERE active = 1;"),
            makeTable(header: ["A", "B", "C"], rows: [["1", "2"]]),
            makeParagraph(inlines: plainToInlines("zero\u{200B}width")),
        ]
        let a1Only = autoFixRule("A1", blocks: blocks)
        TestRunner.equal(a1Only.blocks[0].level, 1, "A1 promotes opening h2 to h1")
        TestRunner.equal(a1Only.blocks[1].level, 2, "A1 normalizes h5 jump to h2")
        TestRunner.equal(a1Only.blocks[4].rows, [["1", "2"]], "A1 isolated fix does not touch A2 table")

        let a3Only = autoFixRule("A3", blocks: blocks)
        TestRunner.equal(a3Only.blocks[2].lang, "json", "A3 infers json")
        TestRunner.equal(a3Only.blocks[3].lang, "sql", "A3 infers sql")

        let a6Only = autoFixRule("A6", blocks: blocks)
        TestRunner.equal(a6Only.blocks[5].inlines?.first?.text, "zerowidth", "A6 strips zero-width")
        TestRunner.equal(a6Only.blocks[4].rows, [["1", "2"]], "A6 isolated fix does not touch A2 table")
    }
}
