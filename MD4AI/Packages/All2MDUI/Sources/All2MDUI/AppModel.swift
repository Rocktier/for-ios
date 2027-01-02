import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import All2MDCore
import All2MDData

public struct ReaderRecord: Identifiable, Equatable, Sendable {
    public var id: String
    public var sourceName: String
    public var formatTag: String
    public var markdown: String
    public var blocks: [DocBlock]
    public var report: AuditReport
    public var approxTokens: Int
    public var createdAt: Date
    public var isSample: Bool
    public var ocrPagesProcessed: Int
    public var ocrPagesTotal: Int
    public var truncatedForFreeTier: Bool

    public init(
        id: String,
        sourceName: String,
        formatTag: String,
        markdown: String,
        blocks: [DocBlock],
        report: AuditReport,
        approxTokens: Int,
        createdAt: Date,
        isSample: Bool = false,
        ocrPagesProcessed: Int = 0,
        ocrPagesTotal: Int = 0,
        truncatedForFreeTier: Bool = false
    ) {
        self.id = id
        self.sourceName = sourceName
        self.formatTag = formatTag
        self.markdown = markdown
        self.blocks = blocks
        self.report = report
        self.approxTokens = approxTokens
        self.createdAt = createdAt
        self.isSample = isSample
        self.ocrPagesProcessed = ocrPagesProcessed
        self.ocrPagesTotal = ocrPagesTotal
        self.truncatedForFreeTier = truncatedForFreeTier
    }

    public var issueCount: Int {
        report.results.reduce(0) { partial, result in
            partial + (result.severity == .pass ? 0 : max(1, result.count))
        }
    }

    public var hasIssues: Bool { report.overall != .pass }

    public var tableCount: Int { blocks.filter { $0.kind == .table }.count }
    public var headingCount: Int { blocks.filter { $0.kind == .heading }.count }

    public var statsLine: String {
        var parts: [String] = []
        if ocrPagesTotal > 0 {
            parts.append(L10n.t("%lld pages", ocrPagesTotal))
        }
        if tableCount > 0 {
            parts.append(L10n.t("%lld tables", tableCount))
        }
        if headingCount > 0 {
            parts.append(L10n.t("%lld headings", headingCount))
        }
        return parts.isEmpty ? MDTokenFormat.compact(approxTokens) : parts.joined(separator: " / ")
    }
}

public struct MDPackWindow: Identifiable, Hashable, Sendable {
    public let value: Int
    public let label: String
    public var id: Int { value }
}

/// 3 页免费 OCR 截断后暂存原始输入源（PDF 书签或 Caches 临时 JPEG 文件路径），买断 Pro 后自动重跑全页
public enum PendingOCRSource: Equatable, Sendable {
    case pdfBookmark(recordId: String, fileName: String, url: URL, bookmarkData: Data?)
    case scannedFiles(recordId: String, fileName: String, directory: URL, imageURLs: [URL])

    public var recordId: String {
        switch self {
        case .pdfBookmark(let id, _, _, _): return id
        case .scannedFiles(let id, _, _, _): return id
        }
    }
}

@MainActor
@Observable
public final class MDAppModel {
    public enum AppearancePreference: String, CaseIterable, Identifiable, Sendable {
        case system
        case light
        case dark

        public var id: String { rawValue }

        public var label: String {
            switch self {
            case .system: return L10n.t("System")
            case .light: return L10n.t("Light")
            case .dark: return L10n.t("Dark")
            }
        }
    }

    public enum Route: Hashable, Sendable {
        case reader
        case audit
        case pack
        case history
        case settings
    }

    public enum PaywallReason: Identifiable, Equatable, Sendable {
        case ocrPageLimit(processed: Int, total: Int, fileName: String?)
        case batchPack
        case fullAudit
        case oneClickFix
        case redaction(count: Int)
        case slicer
        case general

        public var id: String {
            switch self {
            case .ocrPageLimit(let processed, let total, let fileName):
                return "ocr-\(processed)-\(total)-\(fileName ?? "")"
            case .batchPack:
                return "batchPack"
            case .fullAudit:
                return "fullAudit"
            case .oneClickFix:
                return "oneClickFix"
            case .redaction(let count):
                return "redaction-\(count)"
            case .slicer:
                return "slicer"
            case .general:
                return "general"
            }
        }
    }

    public enum ActiveSheet: Identifiable, Equatable, Sendable {
        case settings
        case paywall(PaywallReason)
        case unmaskReply
        case redactionInspector

        public var id: String {
            switch self {
            case .settings: return "settings"
            case .paywall(let reason): return "paywall-\(reason.id)"
            case .unmaskReply: return "unmaskReply"
            case .redactionInspector: return "redactionInspector"
            }
        }
    }

    public static let packWindows: [MDPackWindow] = [
        MDPackWindow(value: 32_000, label: "32k"),
        MDPackWindow(value: 128_000, label: "128k"),
        MDPackWindow(value: 200_000, label: "200k"),
        MDPackWindow(value: 1_000_000, label: "1M"),
    ]

    private static let appearanceKey = "md4ai.appearance"

    public let engine: any DocumentConversionEngine
    public let store: MDStoreManager
    public let historyStore: ConversionHistoryStore
    public let redactionStore: RedactionSessionStore
    public let nerExtractor: PrivacyRedactor.NERExtractor?

    public private(set) var history: [ConversionHistoryEntry]
    public var activeRecord: ReaderRecord?
    public var activeSheet: ActiveSheet?
    public var path: [Route] = []
    public var jumpTarget: MDJumpTarget?
    public var highlightedBlock: Int? {
        get { jumpTarget?.blockIndex }
        set { jumpTarget = newValue.map { MDJumpTarget(blockIndex: $0) } }
    }
    public var isConverting = false
    public var conversionProgress: (current: Int, total: Int)?
    public var errorMessage: String?
    public var toast: String?
    public private(set) var appearance: AppearancePreference
    public private(set) var pendingTruncatedSource: PendingOCRSource?

    // MARK: - 隐私脱敏（A8）状态
    public var isRedactionEnabled = false
    public var redactionIncludeMoney = false
    public private(set) var redactionMatches: [RedactionMatch] = []
    public private(set) var redactionSession: RedactionSession?

    // MARK: - 大纲切片与 Token 瘦身状态
    public var includedSectionIds: Set<String>? = nil
    public var distillation = DistillationOptions()

    // MARK: - Pack for AI 状态
    public var packFormat: PackWrapperFormat = .xmlDocument
    public var packWindow: Int = 32_000
    public var packSelectedIDs: Set<String> = []
    public var packOrder: [String] = []
    public var packRedactEnabled = false
    public var packDistillation = DistillationOptions()

    private var recordCache: [String: ReaderRecord] = [:]
    private var didBootstrap = false
    private var packInitialized = false
    private var toastTask: Task<Void, Never>?
    private var conversionTask: Task<Void, Never>?

    public init(
        engine: any DocumentConversionEngine,
        store: MDStoreManager = MDStoreManager(),
        historyStore: ConversionHistoryStore? = nil,
        redactionStore: RedactionSessionStore? = nil,
        nerExtractor: PrivacyRedactor.NERExtractor? = nil,
        defaults: UserDefaults = .standard
    ) {
        let resolvedHistoryStore = historyStore ?? ConversionHistoryStore(fileURL: Self.defaultHistoryURL())
        let resolvedRedactionStore = redactionStore ?? RedactionSessionStore(directoryURL: Self.defaultRedactionDirectoryURL())
        let initialHistory = resolvedHistoryStore.load()
        self.engine = engine
        self.store = store
        self.historyStore = resolvedHistoryStore
        self.redactionStore = resolvedRedactionStore
        self.nerExtractor = nerExtractor
        self.history = initialHistory
        self.packOrder = initialHistory.map(\.id)
        self.appearance = AppearancePreference(rawValue: defaults.string(forKey: Self.appearanceKey) ?? "") ?? .system
    }

    public static func defaultHistoryURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("md4ai", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    public static func defaultRedactionDirectoryURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("md4ai", isDirectory: true)
            .appendingPathComponent("redaction-sessions", isDirectory: true)
    }

    public var overrideColorScheme: ColorScheme? {
        switch appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    public func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        history = historyStore.load()
        if ProcessInfo.processInfo.arguments.contains("-uiTestSeed") {
            seedScreenshotDemoIfNeeded()
        }
        syncPackOrder()
        await store.configure()
    }

    private func seedScreenshotDemoIfNeeded() {
        let seedID = "screenshot-demo-q3-review"
        guard !history.contains(where: { $0.id == seedID }) else { return }
        let execution = SampleReport.execution(sourceName: "Q3 Review.md")
        let report = execution.report ?? auditDocument(execution.blocks, markdown: execution.markdown)
        let entry = ConversionHistoryEntry(
            id: seedID,
            sourceName: execution.sourceName,
            sourceFormat: execution.formatTag,
            markdown: execution.markdown,
            createdAt: Date(),
            approxTokens: execution.approxTokens,
            passedChecks: report.passedCount,
            totalChecks: report.totalCount,
            issueCount: report.results.reduce(0) { partial, result in
                partial + (result.severity == .pass ? 0 : max(1, result.count))
            }
        )
        try? historyStore.add(entry)
        history = historyStore.load()
    }

    public func setAppearance(_ preference: AppearancePreference) {
        appearance = preference
        UserDefaults.standard.set(preference.rawValue, forKey: Self.appearanceKey)
    }

    // MARK: - Conversion

    public func convertFile(at url: URL) {
        conversionTask?.cancel()
        conversionTask = Task {
            await performConversion(.file(url), replaceRecordId: nil, openPackAfter: false)
        }
    }

    public func convertFiles(at urls: [URL]) {
        guard !urls.isEmpty else { return }
        if urls.count == 1, let first = urls.first {
            convertFile(at: first)
            return
        }
        conversionTask?.cancel()
        conversionTask = Task {
            var importedIDs: [String] = []
            for (offset, url) in urls.enumerated() {
                if Task.isCancelled { break }
                conversionProgress = (offset + 1, urls.count)
                if let id = await performConversion(.file(url), replaceRecordId: nil, openPackAfter: true) {
                    importedIDs.append(id)
                }
            }
            conversionProgress = nil
            guard !importedIDs.isEmpty else { return }
            if store.isUnlocked {
                ensurePackInitialized()
                for id in importedIDs { packSelectedIDs.insert(id) }
                if path.last != .pack { path.append(.pack) }
                showToast(L10n.t("Imported %lld files into Pack for AI", importedIDs.count))
            } else {
                pushReaderIfNeeded()
                showToast(L10n.t("Imported %lld files", importedIDs.count))
            }
        }
    }

    public func convertScannedImages(_ images: [Data], name: String) {
        conversionTask?.cancel()
        conversionTask = Task {
            await performConversion(.scannedImages(images, name: name), replaceRecordId: nil, openPackAfter: false)
        }
    }

    public func cancelConversion() {
        conversionTask?.cancel()
        conversionTask = nil
        isConverting = false
        conversionProgress = nil
        showToast(L10n.t("Conversion cancelled"))
    }

    /// 买断 Pro 后自动重跑此前被 3 页截断的原 PDF 或扫描图片
    public func resumePendingOCRAfterUnlock() async {
        guard store.isUnlocked, let pending = pendingTruncatedSource else { return }
        switch pending {
        case .pdfBookmark(let recordId, _, let url, let bookmarkData):
            var resolvedURL = url
            if let bookmarkData {
                var stale = false
                if let restored = try? URL(
                    resolvingBookmarkData: bookmarkData,
                    options: [],
                    relativeTo: nil,
                    bookmarkDataIsStale: &stale
                ) {
                    resolvedURL = restored
                }
            }
            clearPendingOCRSource()
            await performConversion(.file(resolvedURL), replaceRecordId: recordId, openPackAfter: false)
            if errorMessage == nil {
                MDHaptics.success()
                showToast(L10n.t("All pages converted with Pro"))
            }
        case .scannedFiles(let recordId, let fileName, _, let imageURLs):
            let images = imageURLs.compactMap { try? Data(contentsOf: $0) }
            clearPendingOCRSource()
            guard !images.isEmpty else { return }
            await performConversion(.scannedImages(images, name: fileName), replaceRecordId: recordId, openPackAfter: false)
            if errorMessage == nil {
                MDHaptics.success()
                showToast(L10n.t("All pages converted with Pro"))
            }
        }
    }

    @discardableResult
    private func performConversion(
        _ input: DocumentConversionInput,
        replaceRecordId: String?,
        openPackAfter: Bool
    ) async -> String? {
        isConverting = true
        errorMessage = nil
        conversionProgress = nil
        let scopedURL: URL?
        if case .file(let url) = input {
            scopedURL = url
            _ = url.startAccessingSecurityScopedResource()
        } else {
            scopedURL = nil
        }
        let execution = await engine.convert(input, isPro: store.isUnlocked) { [weak self] current, total in
            Task { @MainActor [weak self] in
                self?.conversionProgress = (current, total)
            }
        }
        if let scopedURL {
            scopedURL.stopAccessingSecurityScopedResource()
        }
        isConverting = false
        conversionProgress = nil
        if Task.isCancelled { return nil }
        return handle(execution, input: input, replaceRecordId: replaceRecordId, suppressPush: openPackAfter)
    }

    @discardableResult
    private func handle(
        _ execution: ConversionExecution,
        input: DocumentConversionInput,
        replaceRecordId: String?,
        suppressPush: Bool
    ) -> String? {
        guard execution.ok || !execution.markdown.isEmpty else {
            errorMessage = Self.localizedFailureMessage(for: execution)
            return nil
        }
        let markdown = execution.markdown
        var blocks = execution.blocks
        var report = execution.report
        if blocks.isEmpty && !markdown.isEmpty {
            let parsed = parseMarkdown(markdown, sourceName: execution.sourceName)
            blocks = parsed.blocks
            report = auditDocument(parsed.blocks, markdown: markdown)
        }
        if report == nil {
            report = auditDocument(blocks, markdown: markdown)
        }
        let resolvedReport = report ?? auditDocument(blocks, markdown: markdown)
        let now = Date()
        let id = replaceRecordId ?? UUID().uuidString
        let record = ReaderRecord(
            id: id,
            sourceName: execution.sourceName,
            formatTag: execution.formatTag,
            markdown: markdown,
            blocks: blocks,
            report: resolvedReport,
            approxTokens: estimateTokens(markdown).tokens,
            createdAt: now,
            isSample: false,
            ocrPagesProcessed: execution.ocrPagesProcessed,
            ocrPagesTotal: execution.ocrPagesTotal,
            truncatedForFreeTier: execution.truncatedForFreeTier
        )
        recordCache[id] = record
        activeRecord = record
        resetDocumentTransforms(for: record)

        let entry = ConversionHistoryEntry(
            id: id,
            sourceName: record.sourceName,
            sourceFormat: record.formatTag,
            markdown: record.markdown,
            createdAt: now,
            approxTokens: record.approxTokens,
            passedChecks: record.report.passedCount,
            totalChecks: record.report.totalCount,
            issueCount: record.issueCount,
            ocrPagesProcessed: record.ocrPagesProcessed,
            ocrPagesTotal: record.ocrPagesTotal,
            truncatedForFreeTier: record.truncatedForFreeTier
        )
        try? historyStore.add(entry)
        history = historyStore.load()
        if !packOrder.contains(id) {
            packOrder.insert(id, at: 0)
        }
        packSelectedIDs.insert(id)
        if !suppressPush {
            pushReaderIfNeeded()
        }

        if execution.truncatedForFreeTier {
            cachePendingOCRSource(recordId: id, fileName: execution.sourceName, input: input)
            activeSheet = .paywall(.ocrPageLimit(
                processed: execution.ocrPagesProcessed,
                total: execution.ocrPagesTotal,
                fileName: execution.sourceName
            ))
        } else if pendingTruncatedSource?.recordId == id || replaceRecordId == nil {
            clearPendingOCRSource()
        }
        return id
    }

    private func cachePendingOCRSource(recordId: String, fileName: String, input: DocumentConversionInput) {
        clearPendingOCRSource()
        switch input {
        case .file(let url):
            let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            pendingTruncatedSource = .pdfBookmark(recordId: recordId, fileName: fileName, url: url, bookmarkData: bookmark)
        case .scannedImages(let images, let name):
            let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let dir = base.appendingPathComponent("pending-ocr", isDirectory: true)
                .appendingPathComponent(recordId, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                var urls: [URL] = []
                for (index, data) in images.enumerated() {
                    let target = dir.appendingPathComponent("page-\(index).jpg")
                    try data.write(to: target, options: .atomic)
                    urls.append(target)
                }
                pendingTruncatedSource = .scannedFiles(recordId: recordId, fileName: name, directory: dir, imageURLs: urls)
            } catch {
                pendingTruncatedSource = nil
            }
        }
    }

    public func clearPendingOCRSource() {
        if case .scannedFiles(_, _, let dir, _) = pendingTruncatedSource {
            try? FileManager.default.removeItem(at: dir)
        }
        pendingTruncatedSource = nil
    }

    private static func localizedFailureMessage(for execution: ConversionExecution) -> String {
        switch execution.outcome.failure {
        case .unsupportedFormat:
            return L10n.t("This file type isn’t supported in md4ai 1.0.")
        case .emptyFile:
            return L10n.t("This file is empty.")
        case .brokenPackage:
            return L10n.t("This Office file can’t be opened. It may be damaged or password-protected.")
        case .missingDocument:
            return L10n.t("The document content is missing.")
        case .readError:
            return L10n.t("Couldn’t read this file. Try saving it again as UTF-8.")
        case .emptyDocument:
            return L10n.t("No text was found in this file.")
        case .none:
            return execution.message.isEmpty ? L10n.t("Conversion failed. Try another file.") : execution.message
        }
    }

    public func pickerFailed(_ error: Error) {
        errorMessage = L10n.t("Could not open that file.")
    }

    // MARK: - Records

    public func selectHistoryEntry(_ entry: ConversionHistoryEntry) {
        let rec = record(for: entry)
        activeRecord = rec
        resetDocumentTransforms(for: rec)
    }

    public func openHistoryEntry(_ entry: ConversionHistoryEntry) {
        selectHistoryEntry(entry)
        pushReaderIfNeeded()
    }

    public func removeHistoryEntry(_ id: String) {
        try? historyStore.remove(id: id)
        redactionStore.remove(documentId: id)
        history = historyStore.load()
        packOrder.removeAll { $0 == id }
        packSelectedIDs.remove(id)
        recordCache.removeValue(forKey: id)
        if activeRecord?.id == id {
            activeRecord = nil
            redactionSession = nil
            redactionMatches = []
        }
        MDHaptics.light()
        showToast(L10n.t("Removed from history"))
    }

    private func record(for entry: ConversionHistoryEntry) -> ReaderRecord {
        if let cached = recordCache[entry.id] {
            return cached
        }
        let doc = parseMarkdown(entry.markdown, sourceName: entry.sourceName)
        let report = auditDocument(doc.blocks, markdown: entry.markdown)
        let record = ReaderRecord(
            id: entry.id,
            sourceName: entry.sourceName,
            formatTag: entry.sourceFormat,
            markdown: entry.markdown,
            blocks: doc.blocks,
            report: report,
            approxTokens: entry.approxTokens,
            createdAt: entry.createdAt,
            isSample: false,
            ocrPagesProcessed: entry.ocrPagesProcessed ?? 0,
            ocrPagesTotal: entry.ocrPagesTotal ?? 0,
            truncatedForFreeTier: entry.truncatedForFreeTier ?? false
        )
        recordCache[entry.id] = record
        return record
    }

    public func openSample(push: Bool = true) {
        let execution = SampleReport.execution()
        let report = execution.report ?? auditDocument(execution.blocks, markdown: execution.markdown)
        let record = ReaderRecord(
            id: "sample",
            sourceName: execution.sourceName,
            formatTag: execution.formatTag,
            markdown: execution.markdown,
            blocks: execution.blocks,
            report: report,
            approxTokens: execution.approxTokens,
            createdAt: Date(),
            isSample: true
        )
        recordCache["sample"] = record
        activeRecord = record
        resetDocumentTransforms(for: record)
        if push {
            pushReaderIfNeeded()
        }
    }

    public static let demoContractID = "demo-contract"

    public func openDemoContract(push: Bool = true) {
        let markdown = DemoContract.markdown
        let doc = parseMarkdown(markdown, sourceName: DemoContract.sourceName)
        let report = auditDocument(doc.blocks, markdown: markdown)
        let record = ReaderRecord(
            id: Self.demoContractID,
            sourceName: DemoContract.sourceName,
            formatTag: "pdf",
            markdown: markdown,
            blocks: doc.blocks,
            report: report,
            approxTokens: estimateTokens(markdown).tokens,
            createdAt: Date(),
            isSample: true
        )
        recordCache[Self.demoContractID] = record
        redactionIncludeMoney = true
        activeRecord = record
        resetDocumentTransforms(for: record)
        if push {
            pushReaderIfNeeded()
        }
    }

    private func resetDocumentTransforms(for record: ReaderRecord) {
        jumpTarget = nil
        includedSectionIds = nil
        distillation = DistillationOptions()
        isRedactionEnabled = false
        scanRedaction(for: record)
    }

    private func pushReaderIfNeeded() {
        if path.last != .reader {
            path.append(.reader)
        }
    }

    public func openAudit() {
        if path.last != .audit {
            path.append(.audit)
        }
    }

    public func openHistory() {
        if path.last != .history {
            path.append(.history)
        }
    }

    public func jump(toBlock index: Int) {
        jumpTarget = MDJumpTarget(blockIndex: index)
        MDHaptics.selection()
    }

    public func openPack() {
        guard store.isUnlocked else {
            activeSheet = .paywall(.batchPack)
            return
        }
        ensurePackInitialized()
        if path.last != .pack {
            path.append(.pack)
        }
    }

    // MARK: - 离线隐私脱敏（A8）与双向还原

    public func scanRedaction(for record: ReaderRecord? = nil) {
        guard let target = record ?? activeRecord else {
            redactionMatches = []
            redactionSession = nil
            return
        }
        let persisted = redactionStore.load(documentId: target.id)
        let customTerms = persisted?.customTerms ?? []
        let matches = PrivacyRedactor.scan(
            blocks: target.blocks,
            ner: nerExtractor,
            options: RedactionScanOptions(includeMoney: redactionIncludeMoney, customTerms: customTerms)
        )
        redactionMatches = matches
        let session = RedactionSession(
            documentId: target.id,
            createdAt: persisted?.createdAt ?? Date(),
            matches: matches,
            allowlistedIds: persisted?.allowlistedIds ?? [],
            customTerms: customTerms
        )
        redactionSession = session
        if !matches.isEmpty || !customTerms.isEmpty {
            try? redactionStore.save(session)
        }
    }

    public var activeRedactionCount: Int {
        redactionSession?.activeMatches.count ?? 0
    }

    public func toggleRedaction() {
        guard store.isUnlocked else {
            activeSheet = .paywall(.redaction(count: max(redactionMatches.count, 1)))
            return
        }
        if redactionSession == nil {
            scanRedaction()
        }
        isRedactionEnabled.toggle()
        MDHaptics.selection()
        if isRedactionEnabled {
            let count = activeRedactionCount
            showToast(count > 0
                ? L10n.t("Redacted %lld sensitive items on device", count)
                : L10n.t("No sensitive items detected — add custom terms anytime"))
        } else {
            showToast(L10n.t("Showing original text"))
        }
    }

    public func toggleRedactionAllowlist(_ matchID: String) {
        guard var session = redactionSession else { return }
        if session.allowlistedIds.contains(matchID) {
            session.allowlistedIds.remove(matchID)
        } else {
            session.allowlistedIds.insert(matchID)
        }
        redactionSession = session
        try? redactionStore.save(session)
        MDHaptics.selection()
    }

    public func addCustomRedactionTerm(_ term: String) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, let record = activeRecord else { return }
        var session = redactionSession ?? RedactionSession(documentId: record.id)
        if !session.customTerms.contains(trimmed) {
            session.customTerms.append(trimmed)
            try? redactionStore.save(session)
        }
        scanRedaction(for: record)
        if store.isUnlocked {
            isRedactionEnabled = true
        }
        MDHaptics.success()
    }

    public func setRedactionIncludeMoney(_ include: Bool) {
        redactionIncludeMoney = include
        scanRedaction()
    }

    public func destroyRedactionSession() {
        if let id = activeRecord?.id {
            redactionStore.remove(documentId: id)
        }
        isRedactionEnabled = false
        redactionSession = nil
        redactionMatches = []
        MDHaptics.light()
        showToast(L10n.t("Local redaction map cleared"))
    }

    public func openUnmaskSheet() {
        guard store.isUnlocked else {
            activeSheet = .paywall(.redaction(count: max(redactionMatches.count, 1)))
            return
        }
        activeSheet = .unmaskReply
    }

    public func openRedactionInspector() {
        guard store.isUnlocked else {
            activeSheet = .paywall(.redaction(count: max(redactionMatches.count, 1)))
            return
        }
        if redactionSession == nil { scanRedaction() }
        activeSheet = .redactionInspector
    }

    public func unmaskAIReply(_ text: String) -> (restored: String, replacedCount: Int) {
        guard let session = redactionSession else { return (text, 0) }
        return PrivacyRedactor.unmask(aiReply: text, session: session)
    }

    /// Deterministic sample AI reply that references every active placeholder once.
    public func sampleAIReply() -> String {
        guard let session = redactionSession else { return "" }
        var seen = Set<String>()
        var placeholders: [String] = []
        for match in session.activeMatches where seen.insert(match.placeholder).inserted {
            placeholders.append(match.placeholder)
        }
        guard !placeholders.isEmpty else { return "" }
        let refs = placeholders.prefix(8).joined(separator: ", ")
        return "Review summary\n\nPlease confirm the parties, contacts and payment terms: \(refs).\n\nEverything else follows the standard template."
    }

    // MARK: - 大纲切片与 Token 瘦身

    public var isSlicerActive: Bool {
        includedSectionIds != nil || distillation.isActive
    }

    public func sections(for record: ReaderRecord) -> [DocumentSectionSlice] {
        DocumentSlicer.sections(in: record.blocks)
    }

    public func isSectionIncluded(_ id: String, in record: ReaderRecord) -> Bool {
        guard let included = includedSectionIds else { return true }
        return included.contains(id)
    }

    public func toggleSection(_ id: String, in record: ReaderRecord) {
        guard store.isUnlocked else {
            activeSheet = .paywall(.slicer)
            return
        }
        let allIDs = Set(sections(for: record).map(\.id))
        var next = includedSectionIds ?? allIDs
        if next.contains(id) {
            next.remove(id)
        } else {
            next.insert(id)
        }
        includedSectionIds = next == allIDs ? nil : next
        MDHaptics.selection()
    }

    public func setDistillation(_ options: DistillationOptions) {
        guard store.isUnlocked else {
            activeSheet = .paywall(.slicer)
            return
        }
        distillation = options
        MDHaptics.selection()
    }

    public func resetSlicer() {
        includedSectionIds = nil
        distillation = DistillationOptions()
        MDHaptics.light()
    }

    /// 经切片、瘦身与脱敏后的当前有效块与 Markdown（驱动 Reader、Copy 与 Export）
    public func effectiveBlocks(for record: ReaderRecord) -> [DocBlock] {
        var blocks = record.blocks
        if store.isUnlocked && isSlicerActive {
            blocks = DocumentSlicer.slice(blocks: blocks, includedSectionIds: includedSectionIds, options: distillation)
        }
        if store.isUnlocked && isRedactionEnabled, let session = redactionSession, !session.activeMatches.isEmpty {
            blocks = PrivacyRedactor.apply(to: blocks, session: session)
        }
        return blocks
    }

    public func effectiveMarkdown(for record: ReaderRecord) -> String {
        if !(store.isUnlocked && (isSlicerActive || isRedactionEnabled)) {
            return record.markdown
        }
        let blocks = effectiveBlocks(for: record)
        return writeMarkdown(blocks)
    }

    public func effectiveTokens(for record: ReaderRecord) -> Int {
        estimateTokens(effectiveMarkdown(for: record)).tokens
    }

    public func sourceStartLine(for blockIndex: Int, in record: ReaderRecord) -> Int? {
        let blocks = effectiveBlocks(for: record)
        guard blockIndex >= 0, blockIndex < blocks.count else { return nil }
        let pieces = blocks.map { writeMarkdown([$0]).trimmingCharacters(in: .newlines) }
        let starts = blockStartLines(blocks, pieces)
        guard blockIndex < starts.count, starts[blockIndex] > 0 else { return nil }
        return starts[blockIndex]
    }

    // MARK: - Audit fixes（全量 + 单规则微修）

    @discardableResult
    public func applyAutoFix(copyAfter: Bool = false) -> Int? {
        guard store.isUnlocked else {
            activeSheet = .paywall(.oneClickFix)
            return nil
        }
        guard var record = activeRecord else { return nil }
        let fixed = autoFixDocumentExtended(record.blocks, markdown: record.markdown)
        let actionCount = fixed.actions.count
        record.blocks = fixed.blocks
        record.markdown = fixed.markdown
        record.report = fixed.report
        record.approxTokens = estimateTokens(fixed.markdown).tokens
        commitUpdatedRecord(record)
        MDHaptics.success()

        if copyAfter {
            copyToClipboard(effectiveMarkdown(for: record))
            showToast(actionCount > 0
                ? L10n.t("Applied %lld safe fixes and copied Markdown", actionCount)
                : L10n.t("Markdown copied"))
        } else {
            showToast(actionCount > 0
                ? L10n.t("Applied %lld safe fixes", actionCount)
                : L10n.t("No safe automatic fixes left"))
        }
        return actionCount
    }

    @discardableResult
    public func applyRuleFix(_ ruleID: String) -> Int? {
        guard store.isUnlocked else {
            activeSheet = .paywall(.oneClickFix)
            return nil
        }
        guard var record = activeRecord else { return nil }
        let fixed = autoFixRule(ruleID, blocks: record.blocks, markdown: record.markdown)
        let count = fixed.actions.count
        guard count > 0 else {
            showToast(L10n.t("No safe automatic fixes left"))
            return 0
        }
        record.blocks = fixed.blocks
        record.markdown = fixed.markdown
        record.report = fixed.report
        record.approxTokens = estimateTokens(fixed.markdown).tokens
        commitUpdatedRecord(record)
        MDHaptics.success()
        showToast(L10n.t("Fixed %@ (%lld updates)", ruleID, count))
        return count
    }

    private func commitUpdatedRecord(_ record: ReaderRecord) {
        recordCache[record.id] = record
        activeRecord = record
        scanRedaction(for: record)

        if !record.isSample {
            let entry = ConversionHistoryEntry(
                id: record.id,
                sourceName: record.sourceName,
                sourceFormat: record.formatTag,
                markdown: record.markdown,
                createdAt: record.createdAt,
                approxTokens: record.approxTokens,
                passedChecks: record.report.passedCount,
                totalChecks: record.report.totalCount,
                issueCount: record.issueCount,
                ocrPagesProcessed: record.ocrPagesProcessed,
                ocrPagesTotal: record.ocrPagesTotal,
                truncatedForFreeTier: record.truncatedForFreeTier
            )
            try? historyStore.add(entry)
            history = historyStore.load()
        }
    }

    public func copyMarkdown(for record: ReaderRecord) {
        copyToClipboard(effectiveMarkdown(for: record))
        MDHaptics.success()
        if store.isUnlocked && isRedactionEnabled {
            showToast(L10n.t("Copied redacted Markdown"))
        } else {
            showToast(L10n.t("Markdown copied"))
        }
    }

    public func copyFixedOrCurrent() {
        guard let record = activeRecord else { return }
        if !store.isUnlocked {
            copyMarkdown(for: record)
            return
        }
        if record.hasIssues {
            _ = applyAutoFix(copyAfter: true)
        } else {
            copyMarkdown(for: record)
        }
    }

    // MARK: - Pack

    public var orderedHistory: [ConversionHistoryEntry] {
        let map = Dictionary(history.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        var out: [ConversionHistoryEntry] = []
        for id in packOrder {
            if let entry = map[id], seen.insert(id).inserted {
                out.append(entry)
            }
        }
        for entry in history where seen.insert(entry.id).inserted {
            out.append(entry)
        }
        return out
    }

    private func syncPackOrder() {
        let ids = history.map(\.id)
        var seen = Set<String>()
        var next = packOrder.filter { ids.contains($0) && seen.insert($0).inserted }
        for id in ids where seen.insert(id).inserted {
            next.append(id)
        }
        packOrder = next
        packSelectedIDs.formIntersection(ids)
    }

    private func ensurePackInitialized() {
        if !packInitialized {
            packSelectedIDs = Set(history.map(\.id))
            packInitialized = true
        }
        syncPackOrder()
    }

    public func togglePackSelection(_ id: String) {
        if packSelectedIDs.contains(id) {
            packSelectedIDs.remove(id)
        } else {
            packSelectedIDs.insert(id)
        }
        MDHaptics.selection()
    }

    public func setPackSelected(_ id: String, isOn: Bool) {
        if isOn {
            packSelectedIDs.insert(id)
        } else {
            packSelectedIDs.remove(id)
        }
    }

    public func movePackItem(_ sourceID: String, before targetID: String) {
        guard sourceID != targetID else { return }
        let current = orderedHistory.map(\.id)
        guard current.contains(sourceID), current.contains(targetID) else { return }
        var next = current.filter { $0 != sourceID }
        guard let targetIndex = next.firstIndex(of: targetID) else { return }
        next.insert(sourceID, at: targetIndex)
        packOrder = next
        MDHaptics.selection()
    }

    public func movePackItemBy(_ id: String, offset: Int) {
        var current = orderedHistory.map(\.id)
        guard let index = current.firstIndex(of: id) else { return }
        let target = max(0, min(current.count - 1, index + offset))
        guard target != index else { return }
        current.remove(at: index)
        current.insert(id, at: target)
        packOrder = current
        MDHaptics.selection()
    }

    public func movePackItemToEnd(_ sourceID: String) {
        let current = orderedHistory.map(\.id)
        guard current.contains(sourceID) else { return }
        var next = current.filter { $0 != sourceID }
        next.append(sourceID)
        packOrder = next
        MDHaptics.selection()
    }

    public var packItems: [PackItem] {
        let selected = orderedHistory.filter { packSelectedIDs.contains($0.id) }
        guard !selected.isEmpty else { return [] }

        var transformedBlocksList: [(entry: ConversionHistoryEntry, blocks: [DocBlock])] = selected.map { entry in
            let parsed = parseMarkdown(entry.markdown, sourceName: entry.sourceName)
            let blocks = packDistillation.isActive
                ? DocumentSlicer.slice(blocks: parsed.blocks, includedSectionIds: nil, options: packDistillation)
                : parsed.blocks
            return (entry, blocks)
        }

        // 批量打包开启脱敏时，跨多文件共享同一占位符编号，确保 AI 理解同一公司/人名
        if packRedactEnabled {
            let combinedBlocks = transformedBlocksList.flatMap(\.blocks)
            let matches = PrivacyRedactor.scan(
                blocks: combinedBlocks,
                ner: nerExtractor,
                options: RedactionScanOptions(includeMoney: redactionIncludeMoney)
            )
            let packSession = RedactionSession(documentId: "pack-latest", matches: matches)
            try? redactionStore.save(packSession)
            transformedBlocksList = transformedBlocksList.map { pair in
                (pair.entry, PrivacyRedactor.apply(to: pair.blocks, session: packSession))
            }
        }

        return transformedBlocksList.map { pair in
            let md = (packDistillation.isActive || packRedactEnabled)
                ? writeMarkdown(pair.blocks)
                : pair.entry.markdown
            return PackItem(name: pair.entry.sourceName, markdown: md, sourceKind: pair.entry.sourceFormat)
        }
    }

    public var packResult: PackResult {
        buildContextPack(
            items: packItems,
            title: "md4ai Context Pack",
            format: packFormat,
            tokenBudget: packWindow
        )
    }

    public var selectedPackCount: Int {
        orderedHistory.filter { packSelectedIDs.contains($0.id) }.count
    }

    public func copyPack() {
        let markdown = packResult.markdown
        guard !markdown.isEmpty else { return }
        copyToClipboard(markdown)
        MDHaptics.success()
        showToast(packRedactEnabled ? L10n.t("Copied redacted context.md") : L10n.t("Copied context.md"))
    }

    // MARK: - Sheets, toasts, history

    public func openSettings() {
        activeSheet = .settings
    }

    public func closeSheet() {
        activeSheet = nil
    }

    public func showPaywall(_ reason: PaywallReason) {
        activeSheet = .paywall(reason)
    }

    public func switchSettingsToPaywall(_ reason: PaywallReason) {
        activeSheet = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 320_000_000)
            guard let self, self.activeSheet == nil else { return }
            self.activeSheet = .paywall(reason)
        }
    }

    public func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    public func clearHistory() {
        for entry in history {
            try? historyStore.remove(id: entry.id)
        }
        redactionStore.removeAll()
        clearPendingOCRSource()
        history = historyStore.load()
        packOrder = []
        packSelectedIDs = []
        packInitialized = false
        if let active = activeRecord, !active.isSample {
            activeRecord = nil
        }
        recordCache = recordCache.filter { $0.value.isSample }
        redactionSession = nil
        redactionMatches = []
        isRedactionEnabled = false
        MDHaptics.light()
        showToast(L10n.t("History cleared"))
    }

    public func copyToClipboard(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

public enum MDFileImport {
    public static var allowedTypes: [UTType] {
        var types: [UTType] = [.pdf, .plainText, .commaSeparatedText, .image]
        for ext in ["docx", "xlsx", "pptx", "md", "markdown", "tsv", "png", "jpg", "jpeg", "heic", "webp"] {
            if let type = UTType(filenameExtension: ext), !types.contains(type) {
                types.append(type)
            }
        }
        return types
    }
}

public struct MarkdownFileDocument: FileDocument {
    public static var readableContentTypes: [UTType] {
        var types: [UTType] = [.plainText]
        if let md = UTType(filenameExtension: "md") {
            types.insert(md, at: 0)
        }
        return types
    }

    public var text: String

    public init(text: String) {
        self.text = text
    }

    public init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents, let string = String(data: data, encoding: .utf8) {
            text = string
        } else {
            text = ""
        }
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

public extension View {
    @ViewBuilder
    func mdHideNavigationBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func mdInlineTitle(_ title: String) -> some View {
        #if os(iOS)
        self.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        #else
        self.navigationTitle(title)
        #endif
    }

    func mdFileImporter(
        isPresented: Binding<Bool>,
        onPicked: @escaping (URL) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> some View {
        mdFileImporter(
            isPresented: isPresented,
            onPickedMultiple: { urls in
                if let first = urls.first { onPicked(first) }
            },
            onFailed: onFailed
        )
    }

    func mdFileImporter(
        isPresented: Binding<Bool>,
        onPickedMultiple: @escaping ([URL]) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> some View {
        self.fileImporter(
            isPresented: isPresented,
            allowedContentTypes: MDFileImport.allowedTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                if !urls.isEmpty {
                    onPickedMultiple(urls)
                }
            case .failure(let error):
                onFailed(error)
            }
        }
    }
}

public extension MDAppModel {
    func jumpToBlockFromAudit(_ index: Int) {
        jumpTarget = MDJumpTarget(blockIndex: index)
        MDHaptics.selection()
        if path.contains(.audit) {
            path = [.reader]
        }
    }
}

public extension MDAppModel {
    func preparePackForPresentation() {
        ensurePackInitialized()
        syncPackOrder()
    }
}
