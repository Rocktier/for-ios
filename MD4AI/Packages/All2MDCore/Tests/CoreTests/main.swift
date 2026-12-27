import Foundation
import All2MDCore

print("Running All2MDCore tests...")

do {
    print("[DocumentNode]")
    let h = makeHeading(level: 9, inlines: plainToInlines("Title"))
    TestRunner.check(h.kind == .heading && h.level == 6, "heading level clamps to 6")
    TestRunner.check(plainToInlines("").isEmpty, "empty plain text yields no inlines")
    TestRunner.check(blockText(makeTable(header: ["A", "B"], rows: [])) == "A | B", "table text joins header")
    TestRunner.check(isEmptyTextBlock(makeParagraph(inlines: plainToInlines("  "))), "blank paragraph is empty")
}

do {
    print("[Outline]")
    let blocks: [DocBlock] = [
        makeHeading(level: 1, inlines: plainToInlines("One")),
        makeParagraph(inlines: plainToInlines("body")),
        makeHeading(level: 4, inlines: plainToInlines("Deep")),
        makeHeading(level: 2, inlines: []),
    ]
    let outline = buildOutline(blocks)
    TestRunner.equal(outline, [OutlineEntry(index: 0, level: 1, text: "One")], "outline keeps h1, skips h4 and empty")
}

runWriterTests()
runAuditTests()
runPackTests()
runTextMarkdownTests()
runOfficeXmlTests()
runOfficeSheetsSlidesTests()
runPdfTests()
runDocxSampleTests()
runXlsxSampleTests()
runPptxSampleTests()
runBreakthroughCoreTests()

TestRunner.finish()
