import Foundation
import All2MDCore
#if canImport(CoreFoundation)
import CoreFoundation
#endif

/// Result of one conversion, including whether OCR was truncated by the free cap.
public struct ConversionExecution: Equatable, Sendable {
    public var outcome: ConvertOutcome
    public var markdown: String
    public var blocks: [DocBlock]
    public var report: AuditReport?
    public var ocrPagesProcessed: Int
    public var ocrPagesTotal: Int
    public var truncatedForFreeTier: Bool
    public var sourceName: String
    public var formatTag: String

    public init(
        outcome: ConvertOutcome,
        markdown: String,
        blocks: [DocBlock],
        report: AuditReport?,
        ocrPagesProcessed: Int = 0,
        ocrPagesTotal: Int = 0,
        truncatedForFreeTier: Bool = false,
        sourceName: String,
        formatTag: String? = nil
    ) {
        self.outcome = outcome
        self.markdown = markdown
        self.blocks = blocks
        self.report = report
        self.ocrPagesProcessed = ocrPagesProcessed
        self.ocrPagesTotal = ocrPagesTotal
        self.truncatedForFreeTier = truncatedForFreeTier
        self.sourceName = sourceName
        self.formatTag = formatTag ?? outcome.format.rawValue
    }

    public var ok: Bool { outcome.ok }
    public var message: String { outcome.message }
    public var approxTokens: Int { estimateTokens(markdown).tokens }
    public var passedChecks: Int { report?.passedCount ?? 0 }
    public var totalChecks: Int { report?.totalCount ?? Int(AUDIT_RULES.count) }
    public var issueCount: Int {
        guard let report else { return 0 }
        return report.results.reduce(0) { partial, result in
            partial + (result.severity == .pass ? 0 : max(1, result.count))
        }
    }

    public static func failure(_ failure: ConvertFailure, _ message: String, format: SourceFormat, name: String) -> ConversionExecution {
        let outcome = failureOutcome(failure, message, format, name)
        return ConversionExecution(outcome: outcome, markdown: "", blocks: [], report: nil, sourceName: name)
    }
}

public enum DocumentConversionInput: Sendable {
    case file(URL)
    case scannedImages([Data], name: String)
}

/// Platform bridge for conversions that need PDFKit / Vision. The UI only sees this protocol.
public protocol DocumentConversionEngine: Sendable {
    func convert(_ input: DocumentConversionInput, isPro: Bool) async -> ConversionExecution
    func convert(
        _ input: DocumentConversionInput,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution
}

public extension DocumentConversionEngine {
    func convert(
        _ input: DocumentConversionInput,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution {
        await convert(input, isPro: isPro)
    }
}

/// File-level conversion that works without UIKit/Vision: Office packages, CSV, TXT, MD.
public enum LocalDocumentConverter {
    public static func convertData(_ data: Data, fileName: String) -> ConversionExecution {
        let format = detectFormat(fileName)
        if !isSupported(format) {
            let outcome = unsupportedOutcome(fileName)
            return ConversionExecution(outcome: outcome, markdown: "", blocks: [], report: nil, sourceName: fileName)
        }
        if format == .pdf {
            return .failure(.readError, "PDF text extraction needs the platform converter.", format: .pdf, name: fileName)
        }
        if format == .docx || format == .xlsx || format == .pptx {
            return convertOffice(data, fileName: fileName, format: format)
        }
        guard let text = decodeText(data) else {
            return .failure(.readError, "Unable to decode text encoding. Save as UTF-8 and try again.", format: format, name: fileName)
        }
        let outcome = convertText(text, fileName: fileName, bytes: data.count)
        return execution(from: outcome)
    }

    public static func convertOffice(_ data: Data, fileName: String, format: SourceFormat) -> ConversionExecution {
        do {
            let archive = try ZipArchive(data: data)
            let outcome: ConvertOutcome
            switch format {
            case .docx:
                outcome = convertDocx(parts: try OfficePackageReader.docxParts(archive), fileName: fileName, bytes: data.count)
            case .xlsx:
                outcome = convertXlsx(parts: try OfficePackageReader.xlsxParts(archive), fileName: fileName, bytes: data.count)
            case .pptx:
                outcome = convertPptx(parts: try OfficePackageReader.pptxParts(archive), fileName: fileName, bytes: data.count)
            default:
                outcome = unsupportedOutcome(fileName)
            }
            return execution(from: outcome)
        } catch {
            return .failure(.brokenPackage, "Couldn’t open this Office file. It may be damaged or password-protected.", format: format, name: fileName)
        }
    }

    public static func convertPDFPages(
        _ pages: [PdfPageText],
        fileName: String,
        byteCount: Int,
        ocrPagesProcessed: Int = 0,
        ocrPagesTotal: Int = 0,
        truncatedForFreeTier: Bool = false,
        formatTag: String? = nil
    ) -> ConversionExecution {
        let outcome = convertPdf(pages: pages, fileName: fileName, bytes: byteCount)
        return ConversionExecution(
            outcome: outcome,
            markdown: outcome.markdown,
            blocks: outcome.blocks,
            report: outcome.report,
            ocrPagesProcessed: ocrPagesProcessed,
            ocrPagesTotal: ocrPagesTotal,
            truncatedForFreeTier: truncatedForFreeTier,
            sourceName: fileName,
            formatTag: formatTag
        )
    }

    public static func execution(from outcome: ConvertOutcome) -> ConversionExecution {
        ConversionExecution(
            outcome: outcome,
            markdown: outcome.markdown,
            blocks: outcome.blocks,
            report: outcome.report,
            sourceName: outcome.sourceName
        )
    }

    public static func decodeText(_ data: Data) -> String? {
        if data.isEmpty { return "" }
        // 1. UTF-8 优先
        if let text = String(data: data, encoding: .utf8) {
            return stripLeadingBOM(text)
        }
        // 2. 仅在明确存在 UTF-16 BOM 时才走 UTF-16，防止偶数长度 GB18030 中文文件被误解为乱码
        if data.count >= 2 {
            let bom = [UInt8](data.prefix(2))
            if bom == [0xFF, 0xFE], let text = String(data: data, encoding: .utf16LittleEndian) {
                return stripLeadingBOM(text)
            }
            if bom == [0xFE, 0xFF], let text = String(data: data, encoding: .utf16BigEndian) {
                return stripLeadingBOM(text)
            }
        }
        // 3. GB18030 / Shift-JIS（CJK 常见非 UTF-8 编码）
        #if canImport(CoreFoundation)
        let gbRaw = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        if let text = String(data: data, encoding: String.Encoding(rawValue: gbRaw)) {
            return stripLeadingBOM(text)
        }
        #endif
        if let text = String(data: data, encoding: .shiftJIS) {
            return stripLeadingBOM(text)
        }
        // 4. ISO-8859-1 兜底
        if let text = String(data: data, encoding: .isoLatin1) {
            return stripLeadingBOM(text)
        }
        return nil
    }

    private static func stripLeadingBOM(_ text: String) -> String {
        guard let first = text.unicodeScalars.first, first.value == 0xFEFF else { return text }
        return String(text.unicodeScalars.dropFirst())
    }
}
