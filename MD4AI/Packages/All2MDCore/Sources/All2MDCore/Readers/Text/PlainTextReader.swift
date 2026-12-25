import Foundation

public struct PlainTextReadOptions: Equatable, Sendable {
    public var inferHeadings: Bool
    public var sourceKind: String

    public init(inferHeadings: Bool = false, sourceKind: String = "txt") {
        self.inferHeadings = inferHeadings
        self.sourceKind = sourceKind
    }
}

public func defaultPlainTextOptions() -> PlainTextReadOptions {
    PlainTextReadOptions(inferHeadings: false, sourceKind: "txt")
}

public func readPlainText(_ content: String, sourceName: String, options: PlainTextReadOptions? = nil) -> DocDocument {
    let opts = options ?? defaultPlainTextOptions()
    let lines = toRawLines(content)
    let reflowed = reflowParagraphs(lines, inferHeadings: opts.inferHeadings)
    let blocks = reflowedToBlocks(reflowed, sourceKind: opts.sourceKind)

    return DocDocument(
        blocks: blocks,
        sourceName: sourceName,
        sourceKind: opts.sourceKind,
        structureInferred: true
    )
}

public func toRawLines(_ content: String) -> [RawLine] {
    splitLines(content).map { RawLine(text: $0, page: 0) }
}
