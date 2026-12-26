import Foundation
import PDFKit
import Vision
import UIKit
import UniformTypeIdentifiers
import All2MDCore
import All2MDData

/// iOS platform bridge: PDFKit text boxes + offline Vision OCR + the shared data pipeline.
/// Free tier caps OCR at 5 pages per file; Pro has no cap. All work stays on-device.
struct PlatformConversionEngine: DocumentConversionEngine {
    init() {}

    func convert(_ input: DocumentConversionInput, isPro: Bool) async -> ConversionExecution {
        switch input {
        case .file(let url):
            return convertFile(at: url, isPro: isPro)
        case .scannedImages(let images, let name):
            return convertScannedImages(images, name: name, isPro: isPro)
        }
    }

    // MARK: - Files

    private func convertFile(at url: URL, isPro: Bool) -> ConversionExecution {
        let fileName = url.lastPathComponent
        let format = detectFormat(fileName)
        if format == .pdf {
            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch {
                return .failure(.readError, "Couldn’t read this PDF.", format: .pdf, name: fileName)
            }
            return convertPDFData(data, fileName: fileName, isPro: isPro)
        }
        if format == .unknown, let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) {
            let images: [Data]
            do {
                images = [try Data(contentsOf: url)]
            } catch {
                return .failure(.readError, "Couldn’t read this image.", format: .unknown, name: fileName)
            }
            return convertScannedImages(images, name: fileName, isPro: isPro)
        }
        do {
            let data = try Data(contentsOf: url)
            return LocalDocumentConverter.convertData(data, fileName: fileName)
        } catch {
            return .failure(.readError, "Couldn’t read this file.", format: format, name: fileName)
        }
    }

    // MARK: - PDFs

    private func convertPDFData(_ data: Data, fileName: String, isPro: Bool) -> ConversionExecution {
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
        var ocrAttempted = 0
        var skippedOCR = 0
        var pages: [PdfPageText] = []

        for index in 0..<pageCount {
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
            ocrAttempted += 1
            if ocrAttempted > maxOCR {
                skippedOCR += 1
                continue
            }
            if let image = renderPageImage(page, bounds: bounds) {
                let items = recognizeTextItems(cgImage: image)
                pages.append(
                    PdfPageText(
                        page: index + 1,
                        width: Double(image.width),
                        height: Double(image.height),
                        items: items
                    )
                )
            } else {
                pages.append(
                    PdfPageText(
                        page: index + 1,
                        width: Double(max(bounds.width, 1)),
                        height: Double(max(bounds.height, 1)),
                        items: []
                    )
                )
            }
        }

        let processed = pages.count
        let truncated = skippedOCR > 0
        return LocalDocumentConverter.convertPDFPages(
            pages,
            fileName: fileName,
            byteCount: data.count,
            ocrPagesProcessed: processed,
            ocrPagesTotal: pageCount,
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
        format.scale = longest > 1600 ? max(1, 2200 / longest) : 2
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

    // MARK: - Scanned images

    private func convertScannedImages(_ images: [Data], name: String, isPro: Bool) -> ConversionExecution {
        let total = images.count
        guard total > 0 else {
            return .failure(.emptyFile, "No pages to scan.", format: .pdf, name: name)
        }
        let limits = PlanLimits.forTier(isPro ? .pro : .free)
        let allowed = limits.pagesAllowedForOCR(totalPages: total, isPro: isPro)
        var pages: [PdfPageText] = []
        var totalBytes = 0

        for index in 0..<allowed {
            let data = images[index]
            totalBytes += data.count
            guard let image = UIImage(data: data), let cgImage = normalizedCGImage(from: image) else {
                continue
            }
            let items = recognizeTextItems(cgImage: cgImage)
            pages.append(
                PdfPageText(
                    page: index + 1,
                    width: Double(cgImage.width),
                    height: Double(cgImage.height),
                    items: items
                )
            )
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

    private func normalizedCGImage(from image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cgImage = image.cgImage {
            return cgImage
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: max(image.size.width, 1), height: max(image.size.height, 1))
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let normalized = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return normalized.cgImage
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
