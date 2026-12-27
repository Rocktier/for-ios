import Foundation
import ImageIO
import PDFKit
import Vision
import UIKit
import UniformTypeIdentifiers
import All2MDCore
import All2MDData

/// iOS platform bridge: PDFKit text boxes + offline Vision OCR + the shared data pipeline.
/// Free tier caps OCR at 5 pages per file; Pro has no cap. All work stays on-device.
struct PlatformConversionEngine: DocumentConversionEngine {
    /// 最长边上限：足够 Vision `.accurate` 精准识别，同时把 48MP 照片单帧内存从 ~190MB 压至 ~12MB（防 Share Extension 120MB OOM）
    static let maxOCRPixelSize = 2048

    init() {}

    func convert(_ input: DocumentConversionInput, isPro: Bool) async -> ConversionExecution {
        await convert(input, isPro: isPro, onProgress: nil)
    }

    func convert(
        _ input: DocumentConversionInput,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution {
        switch input {
        case .file(let url):
            return await convertFile(at: url, isPro: isPro, onProgress: onProgress)
        case .scannedImages(let images, let name):
            return await convertScannedImages(images, name: name, isPro: isPro, onProgress: onProgress)
        }
    }

    // MARK: - Files

    private func convertFile(
        at url: URL,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution {
        let fileName = url.lastPathComponent
        let format = detectFormat(fileName)
        if format == .pdf {
            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch {
                return .failure(.readError, "Couldn’t read this PDF.", format: .pdf, name: fileName)
            }
            return await convertPDFData(data, fileName: fileName, isPro: isPro, onProgress: onProgress)
        }
        if format == .unknown, let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) {
            let images: [Data]
            do {
                images = [try Data(contentsOf: url)]
            } catch {
                return .failure(.readError, "Couldn’t read this image.", format: .unknown, name: fileName)
            }
            return await convertScannedImages(images, name: fileName, isPro: isPro, onProgress: onProgress)
        }
        do {
            let data = try Data(contentsOf: url)
            return LocalDocumentConverter.convertData(data, fileName: fileName)
        } catch {
            return .failure(.readError, "Couldn’t read this file.", format: format, name: fileName)
        }
    }

    // MARK: - PDFs

    private func convertPDFData(
        _ data: Data,
        fileName: String,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution {
        guard !data.isEmpty else {
            return .failure(.emptyFile, "This PDF is empty.", format: .pdf, name: fileName)
        }
        guard let document = PDFDocument(data: data) else {
            return .failure(.readError, "This PDF can’t be opened. It may be damaged.", format: .pdf, name: fileName)
        }
        if document.isLocked {
            return .failure(.readError, "This PDF is password-protected.", format: .pdf, name: fileName)
        }
        let pageCount = document.pageCount
        guard pageCount > 0 else {
            return .failure(.emptyDocument, "No pages were found in this PDF.", format: .pdf, name: fileName)
        }

        let limits = PlanLimits.forTier(isPro ? .pro : .free)
        let maxOCR = limits.ocrMaxPagesPerFile ?? Int.max
        var ocrTotalInDoc = 0
        var ocrConverted = 0
        var skippedOCR = 0
        var pages: [PdfPageText] = []

        for index in 0..<pageCount {
            if Task.isCancelled {
                return .failure(.readError, "Conversion cancelled.", format: .pdf, name: fileName)
            }
            onProgress?(index + 1, pageCount)
            guard let page = document.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let extracted = extractTextItems(from: page, bounds: bounds)
            if !extracted.isEmpty {
                pages.append(
                    PdfPageText(
                        page: index + 1,
                        width: Double(max(bounds.width, 1)),
                        height: Double(max(bounds.height, 1)),
                        items: extracted
                    )
                )
                continue
            }
            ocrTotalInDoc += 1
            if ocrTotalInDoc > maxOCR {
                skippedOCR += 1
                continue
            }
            let pageText: PdfPageText = autoreleasepool {
                if let image = renderPageImage(page, bounds: bounds) {
                    let items = recognizeTextItems(cgImage: image)
                    return PdfPageText(
                        page: index + 1,
                        width: Double(image.width),
                        height: Double(image.height),
                        items: items
                    )
                }
                return PdfPageText(
                    page: index + 1,
                    width: Double(max(bounds.width, 1)),
                    height: Double(max(bounds.height, 1)),
                    items: []
                )
            }
            ocrConverted += 1
            pages.append(pageText)
        }

        let truncated = skippedOCR > 0
        // 统一口径：纯文本 PDF 记录总页数，发生 OCR 截断时精准报告已转换 OCR 页 vs 总扫描页
        let reportedProcessed = truncated ? ocrConverted : pages.count
        let reportedTotal = truncated ? ocrTotalInDoc : pageCount
        return LocalDocumentConverter.convertPDFPages(
            pages,
            fileName: fileName,
            byteCount: data.count,
            ocrPagesProcessed: reportedProcessed,
            ocrPagesTotal: reportedTotal,
            truncatedForFreeTier: truncated,
            formatTag: "pdf"
        )
    }

    private func extractTextItems(from page: PDFPage, bounds: CGRect) -> [PdfTextItem] {
        guard let selection = page.selection(for: bounds) else { return [] }
        let lines = selection.selectionsByLine()
        var items: [PdfTextItem] = []
        for line in lines {
            let text = (line.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            let box = line.bounds(for: page)
            guard box.width > 0 || box.height > 0 else { continue }
            let size = max(1, min(96, Double(box.height) * 0.78))
            items.append(
                PdfTextItem(
                    text: text,
                    x: Double(box.minX),
                    y: Double(box.midY),
                    size: size
                )
            )
        }
        items.sort { lhs, rhs in
            if abs(lhs.y - rhs.y) > 1.0 { return lhs.y > rhs.y }
            return lhs.x < rhs.x
        }
        return items
    }

    private func renderPageImage(_ page: PDFPage, bounds: CGRect) -> CGImage? {
        let width = max(bounds.width, 1)
        let height = max(bounds.height, 1)
        let size = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = true
        let longest = max(width, height)
        let targetMax = CGFloat(Self.maxOCRPixelSize)
        format.scale = longest > targetMax / 2 ? max(1, targetMax / longest) : 2
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let cg = context.cgContext
            cg.translateBy(x: 0, y: height)
            cg.scaleBy(x: 1, y: -1)
            cg.translateBy(x: -bounds.minX, y: -bounds.minY)
            page.draw(with: .mediaBox, to: cg)
        }
        return image.cgImage
    }

    // MARK: - Scanned images（ImageIO 下采样防 OOM）

    private func convertScannedImages(
        _ images: [Data],
        name: String,
        isPro: Bool,
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async -> ConversionExecution {
        let total = images.count
        guard total > 0 else {
            return .failure(.emptyFile, "No pages to scan.", format: .pdf, name: name)
        }
        let limits = PlanLimits.forTier(isPro ? .pro : .free)
        let allowed = limits.pagesAllowedForOCR(totalPages: total, isPro: isPro)
        var pages: [PdfPageText] = []
        var totalBytes = 0

        for index in 0..<allowed {
            if Task.isCancelled {
                return .failure(.readError, "Conversion cancelled.", format: .pdf, name: name)
            }
            onProgress?(index + 1, allowed)
            let data = images[index]
            totalBytes += data.count
            let pageText: PdfPageText? = autoreleasepool {
                guard let cgImage = Self.downsampledCGImage(from: data, maxPixelSize: Self.maxOCRPixelSize) else {
                    return nil
                }
                let items = recognizeTextItems(cgImage: cgImage)
                return PdfPageText(
                    page: index + 1,
                    width: Double(cgImage.width),
                    height: Double(cgImage.height),
                    items: items
                )
            }
            if let pageText {
                pages.append(pageText)
            }
        }

        return LocalDocumentConverter.convertPDFPages(
            pages,
            fileName: name,
            byteCount: totalBytes,
            ocrPagesProcessed: pages.count,
            ocrPagesTotal: total,
            truncatedForFreeTier: allowed < total,
            formatTag: "ocr"
        )
    }

    /// 使用 CGImageSourceCreateThumbnailAtIndex 直接在解码期下采样并应用 EXIF 方向，杜绝 48MP 原图撑爆内存
    static func downsampledCGImage(from data: Data, maxPixelSize: Int = maxOCRPixelSize) -> CGImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary)
    }

    // MARK: - Vision OCR

    private func recognizeTextItems(cgImage: CGImage) -> [PdfTextItem] {
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)
        guard width > 0, height > 0 else { return [] }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        guard let observations = request.results else { return [] }

        var items: [PdfTextItem] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            let box = observation.boundingBox
            let x = Double(box.minX) * width
            let y = Double(box.midY) * height
            let size = max(6, Double(box.height) * height * 0.78)
            items.append(PdfTextItem(text: text, x: x, y: y, size: size))
        }
        items.sort { lhs, rhs in
            if abs(lhs.y - rhs.y) > 1.0 { return lhs.y > rhs.y }
            return lhs.x < rhs.x
        }
        return items
    }
}
