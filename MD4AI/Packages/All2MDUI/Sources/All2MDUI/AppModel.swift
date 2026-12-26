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
        case settings
    }

    public enum PaywallReason: Identifiable, Equatable, Sendable {
        case ocrPageLimit(processed: Int, total: Int, fileName: String?)
        case batchPack
        case fullAudit
        case oneClickFix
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
            case .general:
                return "general"
            }
        }
    }

    public enum ActiveSheet: Identifiable, Equatable, Sendable {
        case settings
        case paywall(PaywallReason)

        public var id: String {
            switch self {
            case .settings: return "settings"
            case .paywall(let reason): return "paywall-\(reason.id)"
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

    public private(set) var history: [ConversionHistoryEntry]
    public var activeRecord: ReaderRecord?
    public var activeSheet: ActiveSheet?
    public var path: [Route] = []
    public var highlightedBlock: Int?
    public var isConverting = false
    public var errorMessage: String?
    public var toast: String?
    public private(set) var appearance: AppearancePreference

    public var packFormat: PackWrapperFormat = .xmlDocument
    public var packWindow: Int = 32_000
    public var packSelectedIDs: Set<String> = []
    public var packOrder: [String] = []

    private var recordCache: [String: ReaderRecord] = [:]
    private var didBootstrap = false
    private var packInitialized = false
    private var toastTask: Task<Void, Never>?

    public init(
        engine: any DocumentConversionEngine,
        store: MDStoreManager = MDStoreManager(),
        historyStore: ConversionHistoryStore? = nil,
        defaults: UserDefaults = .standard
    ) {
        let resolvedHistoryStore = historyStore ?? ConversionHistoryStore(fileURL: Self.defaultHistoryURL())
        self.engine = engine
        self.store = store
        self.historyStore = resolvedHistoryStore
        self.history = resolvedHistoryStore.load()
        self.packOrder = resolvedHistoryStore.load().map(\.id)
        self.appearance = AppearancePreference(rawValue: defaults.string(forKey: Self.appearanceKey) ?? "") ?? .system
    }

    public static func defaultHistoryURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("md4ai", isDirectory: true)
            .appendingPathComponent("history.json")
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
        syncPackOrder()
        await store.configure()
    }

    public func setAppearance(_ preference: AppearancePreference) {
        appearance = preference
        UserDefaults.standard.set(preference.rawValue, forKey: Self.appearanceKey)
    }

    // MARK: - Conversion

    public func convertFile(at url: URL) {
        Task { await performConversion(.file(url)) }
    }

    public func convertScannedImages(_ images: [Data], name: String) {
        Task { await performConversion(.scannedImages(images, name: name)) }
    }

    private func performConversion(_ input: DocumentConversionInput) async {
        isConverting = true
        errorMessage = nil
        let scopedURL: URL?
        if case .file(let url) = input {
            scopedURL = url
            _ = url.startAccessingSecurityScopedResource()
        } else {
            scopedURL = nil
        }
        let execution = await engine.convert(input, isPro: store.isUnlocked)
        if let scopedURL {
            scopedURL.stopAccessingSecurityScopedResource()
        }
        isConverting = false
        handle(execution)
    }

    private func handle(_ execution: ConversionExecution) {
        guard execution.ok || !execution.markdown.isEmpty else {
            errorMessage = Self.localizedFailureMessage(for: execution)
            return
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
        let id = UUID().uuidString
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
        highlightedBlock = nil

        let entry = ConversionHistoryEntry(
            id: id,
            sourceName: record.sourceName,
            sourceFormat: record.formatTag,
            markdown: record.markdown,
            createdAt: now,
            approxTokens: record.approxTokens,
            passedChecks: record.report.passedCount,
            totalChecks: record.report.totalCount,
            issueCount: record.issueCount
        )
        try? historyStore.add(entry)
        history = historyStore.load()
        if !packOrder.contains(id) {
            packOrder.insert(id, at: 0)
        }
        packSelectedIDs.insert(id)
        pushReaderIfNeeded()

        if execution.truncatedForFreeTier {
            activeSheet = .paywall(.ocrPageLimit(
                processed: execution.ocrPagesProcessed,
                total: execution.ocrPagesTotal,
                fileName: execution.sourceName
            ))
        }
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
        activeRecord = record(for: entry)
        highlightedBlock = nil
    }

    public func openHistoryEntry(_ entry: ConversionHistoryEntry) {
        selectHistoryEntry(entry)
        pushReaderIfNeeded()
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
            isSample: false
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
        highlightedBlock = nil
        if push {
            pushReaderIfNeeded()
        }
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

    public func jump(toBlock index: Int) {
        highlightedBlock = index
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

    // MARK: - Audit fixes

    @discardableResult
    public func applyAutoFix(copyAfter: Bool = false) -> Int? {
        guard store.isUnlocked else {
            activeSheet = .paywall(.oneClickFix)
            return nil
        }
        guard var record = activeRecord else { return nil }
        let fixed = autoFixDocument(record.blocks, markdown: record.markdown)
        let actionCount = fixed.actions.count
        record.blocks = fixed.blocks
        record.markdown = fixed.markdown
        record.report = fixed.report
        record.approxTokens = estimateTokens(fixed.markdown).tokens
        recordCache[record.id] = record
        activeRecord = record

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
                issueCount: record.issueCount
            )
            try? historyStore.add(entry)
            history = historyStore.load()
        }

        if copyAfter {
            copyToClipboard(record.markdown)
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

    public func copyMarkdown(for record: ReaderRecord) {
        copyToClipboard(record.markdown)
        showToast(L10n.t("Markdown copied"))
    }

    public func copyFixedOrCurrent() {
        guard let record = activeRecord else { return }
        guard store.isUnlocked else {
            activeSheet = .paywall(.oneClickFix)
            return
        }
        if record.hasIssues {
            _ = applyAutoFix(copyAfter: true)
        } else {
            copyToClipboard(record.markdown)
            showToast(L10n.t("Markdown copied"))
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
    }

    public func movePackItemToEnd(_ sourceID: String) {
        let current = orderedHistory.map(\.id)
        guard current.contains(sourceID) else { return }
        var next = current.filter { $0 != sourceID }
        next.append(sourceID)
        packOrder = next
    }

    public var packItems: [PackItem] {
        orderedHistory
            .filter { packSelectedIDs.contains($0.id) }
            .map { PackItem(name: $0.sourceName, markdown: $0.markdown, sourceKind: $0.sourceFormat) }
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
        packItems.count
    }

    public func copyPack() {
        let markdown = packResult.markdown
        guard !markdown.isEmpty else { return }
        copyToClipboard(markdown)
        showToast(L10n.t("Copied context.md"))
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
        history = historyStore.load()
        packOrder = []
        packSelectedIDs = []
        packInitialized = false
        if let active = activeRecord, !active.isSample {
            activeRecord = nil
        }
        recordCache = recordCache.filter { $0.value.isSample }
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
        var types: [UTType] = [.pdf, .plainText, .commaSeparatedText]
        for ext in ["docx", "xlsx", "pptx", "md", "markdown", "tsv"] {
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
        self.fileImporter(
            isPresented: isPresented,
            allowedContentTypes: MDFileImport.allowedTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    onPicked(url)
                }
            case .failure(let error):
                onFailed(error)
            }
        }
    }
}

public extension MDAppModel {
    func jumpToBlockFromAudit(_ index: Int) {
        highlightedBlock = index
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
