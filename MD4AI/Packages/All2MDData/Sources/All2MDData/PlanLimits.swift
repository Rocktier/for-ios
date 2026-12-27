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
    public var ocrPagesProcessed: Int?
    public var ocrPagesTotal: Int?
    public var truncatedForFreeTier: Bool?

    public init(
        id: String,
        sourceName: String,
        sourceFormat: String,
        markdown: String,
        createdAt: Date,
        approxTokens: Int,
        passedChecks: Int? = nil,
        totalChecks: Int? = nil,
        issueCount: Int? = nil,
        ocrPagesProcessed: Int? = nil,
        ocrPagesTotal: Int? = nil,
        truncatedForFreeTier: Bool? = nil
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
        self.ocrPagesProcessed = ocrPagesProcessed
        self.ocrPagesTotal = ocrPagesTotal
        self.truncatedForFreeTier = truncatedForFreeTier
    }
}

/// 索引与正文分离存储：轻量索引落 `history.json`，单篇正文落 `items/<id>.md`，兼容旧版内联 markdown 迁移
public final class ConversionHistoryStore: @unchecked Sendable {
    public let fileURL: URL
    private let maxEntries: Int

    public init(fileURL: URL, maxEntries: Int = 100) {
        self.fileURL = fileURL
        self.maxEntries = maxEntries
    }

    private var itemsDirectoryURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("items", isDirectory: true)
    }

    private func bodyURL(for id: String) -> URL {
        let safe = id.replacingOccurrences(of: "/", with: "_")
        return itemsDirectoryURL.appendingPathComponent("\(safe).md")
    }

    public func load() -> [ConversionHistoryEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let rawEntries = try? decoder.decode([ConversionHistoryEntry].self, from: data) else {
            return []
        }
        return rawEntries.map { entry in
            var resolved = entry
            if resolved.markdown.isEmpty, let fileText = try? String(contentsOf: bodyURL(for: entry.id), encoding: .utf8) {
                resolved.markdown = fileText
            }
            return resolved
        }
    }

    public func add(_ entry: ConversionHistoryEntry) throws {
        var entries = load()
        entries.removeAll { $0.id == entry.id }
        entries.insert(entry, at: 0)
        var evicted: [ConversionHistoryEntry] = []
        if entries.count > maxEntries {
            evicted = Array(entries.dropFirst(maxEntries))
            entries = Array(entries.prefix(maxEntries))
        }
        try FileManager.default.createDirectory(at: itemsDirectoryURL, withIntermediateDirectories: true)
        try Data(entry.markdown.utf8).write(to: bodyURL(for: entry.id), options: .atomic)
        for drop in evicted where drop.id != entry.id {
            try? FileManager.default.removeItem(at: bodyURL(for: drop.id))
        }
        try saveIndex(entries)
    }

    public func remove(id: String) throws {
        var entries = load()
        entries.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: bodyURL(for: id))
        try saveIndex(entries)
    }

    private func saveIndex(_ entries: [ConversionHistoryEntry]) throws {
        let indexEntries = entries.map { entry in
            ConversionHistoryEntry(
                id: entry.id,
                sourceName: entry.sourceName,
                sourceFormat: entry.sourceFormat,
                markdown: "",
                createdAt: entry.createdAt,
                approxTokens: entry.approxTokens,
                passedChecks: entry.passedChecks,
                totalChecks: entry.totalChecks,
                issueCount: entry.issueCount,
                ocrPagesProcessed: entry.ocrPagesProcessed,
                ocrPagesTotal: entry.ocrPagesTotal,
                truncatedForFreeTier: entry.truncatedForFreeTier
            )
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(indexEntries)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}

/// 本机隐私脱敏映射沙盒存储（零云同步、文件级加密保护、支持一键销毁）
public final class RedactionSessionStore: @unchecked Sendable {
    public let directoryURL: URL

    public init(directoryURL: URL) {
        self.directoryURL = directoryURL
    }

    private func url(for documentId: String) -> URL {
        let safe = documentId.replacingOccurrences(of: "/", with: "_")
        return directoryURL.appendingPathComponent("\(safe).json")
    }

    public func load(documentId: String) -> RedactionSession? {
        guard let data = try? Data(contentsOf: url(for: documentId)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(RedactionSession.self, from: data)
    }

    public func save(_ session: RedactionSession) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(session)
        let target = url(for: session.documentId)
        #if os(iOS)
        try data.write(to: target, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: target, options: .atomic)
        #endif
    }

    public func remove(documentId: String) {
        try? FileManager.default.removeItem(at: url(for: documentId))
    }

    public func removeAll() {
        try? FileManager.default.removeItem(at: directoryURL)
    }
}
