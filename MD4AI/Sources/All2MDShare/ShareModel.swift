import Foundation
import Observation
import UIKit
import UniformTypeIdentifiers
import All2MDCore
import All2MDData
import All2MDUI

@MainActor
@Observable
final class ShareModel {
    struct Result {
        let sourceName: String
        let formatTag: String
        let markdown: String
        let blocks: [DocBlock]
        let approxTokens: Int
        let passedChecks: Int
        let totalChecks: Int
        let issueCount: Int
        let ocrPagesProcessed: Int
        let ocrPagesTotal: Int
        let truncatedForFreeTier: Bool
    }

    enum Phase {
        case loading
        case ready(Result)
        case failed(String)
    }

    private let engine = PlatformConversionEngine()
    private let store = MDStoreManager()

    var phase: Phase = .loading
    var copied = false

    func load(providers: [NSItemProvider]) {
        phase = .loading
        copied = false
        Task { @MainActor in
            await store.configure(loadProduct: false)
            let isPro = store.isUnlocked

            let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
            if !fileProviders.isEmpty {
                var executions: [ConversionExecution] = []
                for provider in fileProviders.prefix(10) {
                    guard let url = await Self.loadURL(from: provider) else { continue }
                    let scoped = url.startAccessingSecurityScopedResource()
                    let execution = await engine.convert(.file(url), isPro: isPro)
                    if scoped {
                        url.stopAccessingSecurityScopedResource()
                    }
                    if execution.ok || !execution.markdown.isEmpty {
                        executions.append(execution)
                    } else if fileProviders.count == 1 {
                        finish(execution)
                        return
                    }
                }
                guard let first = executions.first else {
                    phase = .failed(L10n.t("Couldn’t read this file. Try sharing it again."))
                    return
                }
                if executions.count == 1 {
                    finish(first)
                } else {
                    let packItems = executions.map {
                        PackItem(name: $0.sourceName, markdown: $0.markdown, sourceKind: $0.formatTag)
                    }
                    let packed = buildContextPack(items: packItems, title: "md4ai Context Pack", format: .xmlDocument)
                    let parsed = parseMarkdown(packed.markdown, sourceName: "context.md")
                    let report = auditDocument(parsed.blocks, markdown: packed.markdown)
                    let combined = ConversionExecution(
                        outcome: first.outcome,
                        markdown: packed.markdown,
                        blocks: parsed.blocks,
                        report: report,
                        sourceName: L10n.t("%lld files · context.md", executions.count),
                        formatTag: "md"
                    )
                    finish(combined)
                }
                return
            }

            let imageProviders = providers.filter { provider in
                provider.registeredTypeIdentifiers.contains { id in
                    UTType(id)?.conforms(to: .image) == true
                }
            }
            guard !imageProviders.isEmpty else {
                phase = .failed(L10n.t("Share a PDF, Office file, CSV, text file, or photos."))
                return
            }

            var images: [Data] = []
            for provider in imageProviders.prefix(20) {
                if let data = await Self.loadImageData(from: provider) {
                    images.append(data)
                }
            }
            guard !images.isEmpty else {
                phase = .failed(L10n.t("Couldn’t load those photos."))
                return
            }
            let execution = await engine.convert(.scannedImages(images, name: L10n.t("Scanned Pages")), isPro: isPro)
            finish(execution)
        }
    }

    private func finish(_ execution: ConversionExecution) {
        guard execution.ok || !execution.markdown.isEmpty else {
            phase = .failed(Self.failureMessage(for: execution))
            return
        }
        var blocks = execution.blocks
        var passedChecks = execution.passedChecks
        var totalChecks = execution.totalChecks
        var issueCount = execution.issueCount
        if blocks.isEmpty && !execution.markdown.isEmpty {
            let parsed = parseMarkdown(execution.markdown, sourceName: execution.sourceName)
            blocks = parsed.blocks
            let report = auditDocument(blocks, markdown: execution.markdown)
            passedChecks = report.passedCount
            totalChecks = report.totalCount
            issueCount = report.results.reduce(0) { partial, result in
                partial + (result.severity == .pass ? 0 : max(1, result.count))
            }
        }
        phase = .ready(
            Result(
                sourceName: execution.sourceName,
                formatTag: execution.formatTag,
                markdown: execution.markdown,
                blocks: blocks,
                approxTokens: execution.approxTokens,
                passedChecks: passedChecks,
                totalChecks: totalChecks,
                issueCount: issueCount,
                ocrPagesProcessed: execution.ocrPagesProcessed,
                ocrPagesTotal: execution.ocrPagesTotal,
                truncatedForFreeTier: execution.truncatedForFreeTier
            )
        )
    }

    func copyMarkdown() {
        guard case .ready(let result) = phase, !result.markdown.isEmpty else { return }
        UIPasteboard.general.string = result.markdown
        copied = true
    }

    private static func loadURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var resolved: URL?
                if let url = item as? URL {
                    resolved = url
                } else if let url = item as? NSURL {
                    resolved = url as URL
                } else if let data = item as? Data, let text = String(data: data, encoding: .utf8) {
                    resolved = URL(string: text)
                }
                continuation.resume(returning: resolved)
            }
        }
    }

    private static func loadImageData(from provider: NSItemProvider) async -> Data? {
        let typeID = provider.registeredTypeIdentifiers.first { id in
            UTType(id)?.conforms(to: .image) == true
        } ?? UTType.image.identifier
        return await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: typeID) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    private static func failureMessage(for execution: ConversionExecution) -> String {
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
}
