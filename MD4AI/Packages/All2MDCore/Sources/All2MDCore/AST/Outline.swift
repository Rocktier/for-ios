import Foundation

public struct OutlineEntry: Codable, Equatable, Sendable {
    public var index: Int
    public var level: Int
    public var text: String

    public init(index: Int, level: Int, text: String) {
        self.index = index
        self.level = level
        self.text = text
    }
}

public let OUTLINE_MAX_LEVEL = 3

public func buildOutline(_ blocks: [DocBlock], maxLevel: Int = OUTLINE_MAX_LEVEL) -> [OutlineEntry] {
    var out: [OutlineEntry] = []
    for (i, b) in blocks.enumerated() {
        guard b.kind == .heading else { continue }
        var level = b.level ?? 1
        if level < 1 { level = 1 }
        if level > maxLevel { continue }
        let text = inlineToText(b.inlines ?? []).trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { continue }
        out.append(OutlineEntry(index: i, level: level, text: text))
    }
    return out
}
