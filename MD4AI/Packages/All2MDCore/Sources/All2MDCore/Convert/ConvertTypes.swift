import Foundation

public enum SourceFormat: String, Codable, Sendable {
    case txt = "txt"
    case markdown = "md"
    case csv = "csv"
    case docx = "docx"
    case xlsx = "xlsx"
    case pptx = "pptx"
    case pdf = "pdf"
    case unknown = "unknown"
}

public enum ConvertFailure: String, Codable, Sendable {
    case none = "none"
    case unsupportedFormat = "unsupported_format"
    case emptyFile = "empty_file"
    case brokenPackage = "broken_package"
    case missingDocument = "missing_document"
    case readError = "read_error"
    case emptyDocument = "empty_document"
}

public struct ConvertStats: Codable, Equatable, Sendable {
    public var bytes: Int
    public var blocks: Int
    public var headings: Int
    public var tables: Int
    public var images: Int
    public var lists: Int
    public var chars: Int
    public var lines: Int

    public init(bytes: Int = 0, blocks: Int = 0, headings: Int = 0, tables: Int = 0, images: Int = 0, lists: Int = 0, chars: Int = 0, lines: Int = 0) {
        self.bytes = bytes
        self.blocks = blocks
        self.headings = headings
        self.tables = tables
        self.images = images
        self.lists = lists
        self.chars = chars
        self.lines = lines
    }
}

public struct ConvertOutcome: Equatable, Sendable {
    public var ok: Bool
    public var failure: ConvertFailure
    public var message: String
    public var detail: String
    public var format: SourceFormat
    public var sourceName: String
    public var markdown: String
    public var report: AuditReport?
    public var blocks: [DocBlock]
    public var structureInferred: Bool
    public var stats: ConvertStats

    public init(
        ok: Bool, failure: ConvertFailure, message: String, detail: String, format: SourceFormat,
        sourceName: String, markdown: String, report: AuditReport?, blocks: [DocBlock],
        structureInferred: Bool, stats: ConvertStats
    ) {
        self.ok = ok
        self.failure = failure
        self.message = message
        self.detail = detail
        self.format = format
        self.sourceName = sourceName
        self.markdown = markdown
        self.report = report
        self.blocks = blocks
        self.structureInferred = structureInferred
        self.stats = stats
    }
}

public func emptyStats() -> ConvertStats {
    ConvertStats()
}

public func countLines(_ text: String) -> Int {
    if text.isEmpty { return 0 }
    var lines = 1
    for ch in text where ch == "\n" { lines += 1 }
    return lines
}

public func failureOutcome(
    _ failure: ConvertFailure,
    _ message: String,
    _ format: SourceFormat,
    _ sourceName: String,
    detail: String = ""
) -> ConvertOutcome {
    ConvertOutcome(
        ok: false, failure: failure, message: message, detail: detail, format: format,
        sourceName: sourceName, markdown: "", report: nil, blocks: [],
        structureInferred: false, stats: emptyStats()
    )
}

public func isRetryable(_ failure: ConvertFailure) -> Bool {
    failure == .readError
}
