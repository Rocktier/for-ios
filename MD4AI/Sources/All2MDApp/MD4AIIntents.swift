import Foundation
import AppIntents
import All2MDCore
import All2MDData

/// 系统快捷指令（Shortcuts）离线流水线：全部严格校验 StoreKit 2 真实权益，绝不绕过付费门控
enum MDIntentError: Swift.Error, CustomLocalizedStringResourceConvertible {
    case proRequired
    case conversionFailed(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .proRequired:
            return "This action requires md4ai Pro. Open md4ai to unlock once."
        case .conversionFailed(let message):
            return "\(message)"
        }
    }
}

struct ConvertFileToMarkdownIntent: AppIntent {
    static let title: LocalizedStringResource = "Convert File to AI Markdown"
    static let description = IntentDescription("Converts a PDF, Office file, CSV, text file, or image into clean Markdown 100% offline.")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "File")
    var file: IntentFile

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let isPro = await MainActor.run { () async -> Bool in
            let store = MDStoreManager()
            await store.configure(loadProduct: false)
            return store.isUnlocked
        }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("md4ai-intent-\(UUID().uuidString)-\(file.filename)")
        try file.data.write(to: tempURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let engine = PlatformConversionEngine()
        let execution = await engine.convert(.file(tempURL), isPro: isPro)
        guard execution.ok || !execution.markdown.isEmpty else {
            throw MDIntentError.conversionFailed(execution.message)
        }
        return .result(value: execution.markdown)
    }
}

struct AuditAndFixMarkdownIntent: AppIntent {
    static let title: LocalizedStringResource = "Audit & Fix Markdown for AI"
    static let description = IntentDescription("Applies safe A1–A7 structural fixes locally (Pro).")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Markdown")
    var markdown: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let isPro = await MainActor.run { () async -> Bool in
            let store = MDStoreManager()
            await store.configure(loadProduct: false)
            return store.isUnlocked
        }
        guard isPro else { throw MDIntentError.proRequired }
        let parsed = parseMarkdown(markdown, sourceName: "shortcut.md")
        let fixed = autoFixDocumentExtended(parsed.blocks, markdown: markdown)
        return .result(value: fixed.markdown)
    }
}

struct RedactMarkdownForAIIntent: AppIntent {
    static let title: LocalizedStringResource = "Redact Markdown for AI"
    static let description = IntentDescription("Masks names, companies, emails, phones, and API keys offline and stores the local unmask map (Pro).")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Markdown")
    var markdown: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let isPro = await MainActor.run { () async -> Bool in
            let store = MDStoreManager()
            await store.configure(loadProduct: false)
            return store.isUnlocked
        }
        guard isPro else { throw MDIntentError.proRequired }
        let parsed = parseMarkdown(markdown, sourceName: "shortcut.md")
        let matches = PrivacyRedactor.scan(blocks: parsed.blocks, ner: PlatformNER.extract)
        let session = RedactionSession(documentId: "shortcut-latest", matches: matches)
        let storeDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("md4ai", isDirectory: true)
            .appendingPathComponent("redaction-sessions", isDirectory: true)
            ?? FileManager.default.temporaryDirectory
        try? RedactionSessionStore(directoryURL: storeDir).save(session)
        let redacted = PrivacyRedactor.apply(to: parsed.blocks, session: session)
        return .result(value: writeMarkdown(redacted))
    }
}

struct MD4AIShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ConvertFileToMarkdownIntent(),
            phrases: [
                "Convert file to Markdown with \(.applicationName)",
                "Prepare file for AI in \(.applicationName)",
            ],
            shortTitle: "Convert to Markdown",
            systemImageName: "doc.text"
        )
        AppShortcut(
            intent: RedactMarkdownForAIIntent(),
            phrases: [
                "Redact text for AI with \(.applicationName)",
            ],
            shortTitle: "Redact for AI",
            systemImageName: "eye.slash"
        )
    }
}
