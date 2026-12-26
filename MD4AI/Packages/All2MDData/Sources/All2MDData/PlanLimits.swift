import Foundation
import All2MDCore

public enum PlanTier: String, Codable, Sendable {
    case free
    case pro
}

public struct PlanLimits: Codable, Equatable, Sendable {
    public var tier: PlanTier
    public var ocrMaxPagesPerFile: Int?
    public var allowsBatchPack: Bool
    public var allowsFullAudit: Bool
    public var allowsOneClickFix: Bool

    public init(tier: PlanTier, ocrMaxPagesPerFile: Int?, allowsBatchPack: Bool, allowsFullAudit: Bool, allowsOneClickFix: Bool) {
        self.tier = tier
        self.ocrMaxPagesPerFile = ocrMaxPagesPerFile
        self.allowsBatchPack = allowsBatchPack
        self.allowsFullAudit = allowsFullAudit
        self.allowsOneClickFix = allowsOneClickFix
    }

    public static let free = PlanLimits(
        tier: .free, ocrMaxPagesPerFile: 5,
        allowsBatchPack: false, allowsFullAudit: false, allowsOneClickFix: false
    )

    public static let pro = PlanLimits(
        tier: .pro, ocrMaxPagesPerFile: nil,
        allowsBatchPack: true, allowsFullAudit: true, allowsOneClickFix: true
    )

    public static func forTier(_ tier: PlanTier) -> PlanLimits {
        tier == .pro ? .pro : .free
    }

    public func canProcessOCR(pageCount: Int, isPro: Bool) -> Bool {
        if isPro { return true }
        guard let max = ocrMaxPagesPerFile else { return true }
        return pageCount <= max
    }

    public func pagesAllowedForOCR(totalPages: Int, isPro: Bool) -> Int {
        if isPro { return totalPages }
        guard let max = ocrMaxPagesPerFile else { return totalPages }
        return min(totalPages, max)
    }
}

public struct ConversionHistoryEntry: Codable, Equatable, Sendable {
    public var id: String
    public var sourceName: String
    public var sourceFormat: String
    public var markdown: String
    public var createdAt: Date
    public var approxTokens: Int
    public var passedChecks: Int?
    public var totalChecks: Int?
    public var issueCount: Int?

    public init(
        id: String,
        sourceName: String,
        sourceFormat: String,
        markdown: String,
        createdAt: Date,
        approxTokens: Int,
        passedChecks: Int? = nil,
        totalChecks: Int? = nil,
        issueCount: Int? = nil
    ) {
        self.id = id
        self.sourceName = sourceName
        self.sourceFormat = sourceFormat
        self.markdown = markdown
        self.createdAt = createdAt
        self.approxTokens = approxTokens
        self.passedChecks = passedChecks
        self.totalChecks = totalChecks
        self.issueCount = issueCount
    }
}

public final class ConversionHistoryStore: @unchecked Sendable {
    public let fileURL: URL
    private let maxEntries: Int

    public init(fileURL: URL, maxEntries: Int = 100) {
        self.fileURL = fileURL
        self.maxEntries = maxEntries
    }

    public func load() -> [ConversionHistoryEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ConversionHistoryEntry].self, from: data)) ?? []
    }

    public func add(_ entry: ConversionHistoryEntry) throws {
        var entries = load()
        entries.removeAll { $0.id == entry.id }
        entries.insert(entry, at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
        try save(entries)
    }

    public func remove(id: String) throws {
        var entries = load()
        entries.removeAll { $0.id == id }
        try save(entries)
    }

    private func save(_ entries: [ConversionHistoryEntry]) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(entries)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
