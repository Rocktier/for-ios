import Foundation
import CoreGraphics
import CoreText
import ImageIO
import LongownCore

/// 矢量级 PDF 导出引擎（纯 CoreGraphics + CoreText，无 UIKit/AppKit 依赖，macOS/iOS 通用）。
/// 文字 100% 锐利可搜索可复制序列号，按实测段落高度动态换页，长备注绝不截断。
public enum PDFAssetExporter {
    public static let pageWidth: CGFloat = 595
    public static let pageHeight: CGFloat = 842
    private static let marginX: CGFloat = 44
    private static let marginTop: CGFloat = 48
    private static let marginBottom: CGFloat = 48

    /// 兼容旧接口：将预渲染的 CGImage 拼成 PDF
    public static func export(pages: [CGImage]) -> Data? {
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else {
            return nil
        }
        var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }
        for image in pages {
            let pageBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
            context.beginPDFPage(nil)
            context.draw(image, in: pageBox)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    // MARK: - 真·矢量高清 PDF：家庭财产保险总清单（动态分页，支持 300 字长备注）

    public static func exportVectorInventory(
        items: [OwnedItem],
        currencyCode: String,
        generatedAt: Date = Date()
    ) -> Data? {
        let realItems = items.filter { $0.id != SampleCatalog.proItemID && $0.status != .considering }
        let summary = OwnershipEngine.summary(of: realItems.filter { $0.currencyCode == currencyCode }, at: generatedAt)
        let totalMaintenance = realItems
            .filter { $0.currencyCode == currencyCode }
            .reduce(0.0) { $0 + OwnershipEngine.maintenanceCost(of: $1) }

        let dateFmt = DateFormatter()
        dateFmt.dateStyle = .medium
        dateFmt.timeStyle = .none

        // 先分页排版，算出精确总页数后再写出 `Page X / Y`
        let blocks = buildInventoryBlocks(
            items: realItems,
            summary: summary,
            totalMaintenance: totalMaintenance,
            currencyCode: currencyCode,
            dateFmt: dateFmt,
            generatedAt: generatedAt
        )
        return renderVectorPages(
            title: "LONGOWN · ASSET INVENTORY",
            subtitle: "Generated \(dateFmt.string(from: generatedAt)) · \(realItems.count) items · Private offline ledger",
            blocks: blocks
        )
    }

    // MARK: - 真·矢量高清 PDF：单品二手转卖溯源履历书（Provenance Dossier）

    public static func exportProvenanceDossier(
        item: OwnedItem,
        hidePurchasePrice: Bool = true,
        maskSerialNumber: Bool = false,
        receiptImageData: Data? = nil,
        generatedAt: Date = Date()
    ) -> Data? {
        let dateFmt = DateFormatter()
        dateFmt.dateStyle = .medium
        dateFmt.timeStyle = .none

        let days = OwnershipEngine.daysHeld(of: item, at: generatedAt)
        let maint = OwnershipEngine.maintenanceCost(of: item)
        var blocks: [PDFBlock] = []

        var metaLines: [String] = [
            "Category: \(item.category.rawValue.capitalized)",
            "Purchased: \(dateFmt.string(from: item.purchasedAt)) (\(days) days held)",
            "Status: \(item.status.rawValue.capitalized)",
        ]
        if !hidePurchasePrice {
            metaLines.append("Original Price: \(CurrencyFormat.string(item.price, code: item.currencyCode))")
        }
        if maint > 0 {
            metaLines.append("Recorded Care / Upgrades: \(CurrencyFormat.string(maint, code: item.currencyCode))")
        }
        if let serial = item.serialNumber?.trimmingCharacters(in: .whitespacesAndNewlines), !serial.isEmpty {
            let shown = maskSerialNumber ? maskSerial(serial) : serial
            metaLines.append("Serial Number: \(shown)")
        }
        if let warranty = item.warrantyExpiresAt {
            metaLines.append("Warranty Until: \(dateFmt.string(from: warranty))")
        }
        if let interval = item.maintenanceIntervalDays, interval > 0 {
            metaLines.append("Maintenance Cycle: every \(interval) days")
        }
        blocks.append(PDFBlock(heading: item.name, body: metaLines.joined(separator: "\n"), divider: true))

        if let note = item.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            blocks.append(PDFBlock(heading: "OWNER NOTES", body: note, divider: true))
        }

        if item.events.isEmpty {
            blocks.append(PDFBlock(
                heading: "SERVICE & CARE LOG",
                body: "No maintenance or repair events recorded.",
                divider: false
            ))
        } else {
            let sorted = item.events.sorted { $0.date > $1.date }
            blocks.append(PDFBlock(heading: "SERVICE & CARE LOG (\(sorted.count))", body: "", divider: false))
            for event in sorted {
                let costPart = event.cost > 0 ? " · \(CurrencyFormat.string(event.cost, code: item.currencyCode))" : ""
                let title = "\(dateFmt.string(from: event.date)) · \(event.kind.rawValue.capitalized) — \(event.title)\(costPart)"
                blocks.append(PDFBlock(heading: title, body: event.note, divider: true))
            }
        }

        let receiptImage = receiptImageData.flatMap(decodeImage)
        if receiptImage != nil {
            blocks.append(PDFBlock(
                heading: "RECEIPT ATTACHMENT",
                body: "Compressed offline receipt copy attached on the next page.",
                divider: false
            ))
        }

        return renderVectorPages(
            title: "LONGOWN · PROVENANCE DOSSIER",
            subtitle: "Verified offline ownership record · \(dateFmt.string(from: generatedAt))",
            blocks: blocks,
            trailingImage: receiptImage
        )
    }

    private static func decodeImage(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: - CoreText 矢量分页引擎

    private struct PDFBlock {
        let heading: String
        let body: String
        let divider: Bool
    }

    private static func buildInventoryBlocks(
        items: [OwnedItem],
        summary: OwnershipSummary,
        totalMaintenance: Double,
        currencyCode: String,
        dateFmt: DateFormatter,
        generatedAt: Date
    ) -> [PDFBlock] {
        var blocks: [PDFBlock] = []
        let overview = """
        Active items: \(summary.activeCount)   ·   Total net held (\(currencyCode)): \(CurrencyFormat.string(summary.totalHeld, code: currencyCode))
        Daily burn (\(currencyCode)): \(CurrencyFormat.string(summary.dailyBurn, code: currencyCode))/day   ·   Recorded care/upgrades: \(CurrencyFormat.string(totalMaintenance, code: currencyCode))
        """
        blocks.append(PDFBlock(heading: "SUMMARY", body: overview, divider: true))

        if items.isEmpty {
            blocks.append(PDFBlock(heading: "NO ITEMS", body: "No owned items recorded yet.", divider: false))
            return blocks
        }

        for (index, item) in items.enumerated() {
            let days = OwnershipEngine.daysHeld(of: item, at: generatedAt)
            let rate = OwnershipEngine.effectiveCost(of: item, at: generatedAt)
            let unit = item.trackingMode == .perUse ? "use" : "day"
            let heading = "\(index + 1). \(item.name)  —  \(CurrencyFormat.string(rate, code: item.currencyCode))/\(unit)"
            var lines: [String] = [
                "\(item.category.rawValue.capitalized) · \(item.status.rawValue.capitalized) · Purchased \(dateFmt.string(from: item.purchasedAt)) (\(days)d) · Price \(CurrencyFormat.string(item.price, code: item.currencyCode))"
            ]
            if let serial = item.serialNumber?.trimmingCharacters(in: .whitespacesAndNewlines), !serial.isEmpty {
                lines.append("Serial: \(serial)")
            }
            if let warranty = item.warrantyExpiresAt {
                lines.append("Warranty until: \(dateFmt.string(from: warranty))")
            }
            if let interval = item.maintenanceIntervalDays, interval > 0 {
                lines.append("Maintenance cycle: every \(interval) days")
            }
            if !item.events.isEmpty {
                let careTotal = OwnershipEngine.maintenanceCost(of: item)
                lines.append("Service log: \(item.events.count) entries (\(CurrencyFormat.string(careTotal, code: item.currencyCode)))")
            }
            if let note = item.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                lines.append("Note: \(note)")
            }
            blocks.append(PDFBlock(heading: heading, body: lines.joined(separator: "\n"), divider: true))
        }
        return blocks
    }

    private static func renderVectorPages(
        title: String,
        subtitle: String,
        blocks: [PDFBlock],
        trailingImage: CGImage? = nil
    ) -> Data? {
        let contentWidth = pageWidth - marginX * 2
        let headerHeight: CGFloat = 54
        let footerHeight: CGFloat = 24
        let usableHeight = pageHeight - marginTop - marginBottom - headerHeight - footerHeight

        let headingFont = CTFontCreateWithName("Helvetica-Bold" as CFString, 11.5, nil)
        let bodyFont = CTFontCreateWithName("Helvetica" as CFString, 9.5, nil)
        let titleFont = CTFontCreateWithName("Helvetica-Bold" as CFString, 15, nil)
        let subFont = CTFontCreateWithName("Helvetica" as CFString, 9.5, nil)

        // 先按实测高度把 block 精确切分到各页
        var pages: [[(block: PDFBlock, hAttr: NSAttributedString, hH: CGFloat, bAttr: NSAttributedString?, bH: CGFloat)]] = [[]]
        var cursorY: CGFloat = 0

        for block in blocks {
            let hAttr = makeAttributed(block.heading, font: headingFont, color: CGColor(gray: 0.12, alpha: 1))
            let hH = measureHeight(hAttr, width: contentWidth)
            let bAttr: NSAttributedString? = block.body.isEmpty
                ? nil
                : makeAttributed(block.body, font: bodyFont, color: CGColor(gray: 0.28, alpha: 1), lineSpacing: 2.5)
            let bH = bAttr.map { measureHeight($0, width: contentWidth) } ?? 0
            let blockTotal = hH + (bH > 0 ? bH + 3 : 0) + (block.divider ? 14 : 8)

            if cursorY > 0 && cursorY + blockTotal > usableHeight {
                pages.append([])
                cursorY = 0
            }
            pages[pages.count - 1].append((block, hAttr, hH, bAttr, bH))
            cursorY += blockTotal
        }

        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return nil }
        var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }

        let totalPages = max(1, pages.count + (trailingImage == nil ? 0 : 1))
        for (pageIndex, pageItems) in pages.enumerated() {
            ctx.beginPDFPage(nil)
            ctx.setFillColor(CGColor(gray: 1.0, alpha: 1.0))
            ctx.fill(mediaBox)

            // 页眉
            let titleAttr = makeAttributed(title, font: titleFont, color: CGColor(gray: 0.08, alpha: 1))
            let subAttr = makeAttributed(subtitle, font: subFont, color: CGColor(gray: 0.42, alpha: 1))
            drawAttributed(titleAttr, in: CGRect(x: marginX, y: pageHeight - marginTop - 20, width: contentWidth, height: 22), ctx: ctx)
            drawAttributed(subAttr, in: CGRect(x: marginX, y: pageHeight - marginTop - 38, width: contentWidth, height: 16), ctx: ctx)

            ctx.setStrokeColor(CGColor(gray: 0.82, alpha: 1))
            ctx.setLineWidth(0.75)
            let headerRuleY = pageHeight - marginTop - headerHeight + 8
            ctx.move(to: CGPoint(x: marginX, y: headerRuleY))
            ctx.addLine(to: CGPoint(x: pageWidth - marginX, y: headerRuleY))
            ctx.strokePath()

            // 正文（自顶向下排版，转为 PDF 左下角坐标系）
            var yFromTop = marginTop + headerHeight
            for entry in pageItems {
                let hRect = CGRect(x: marginX, y: pageHeight - yFromTop - entry.hH, width: contentWidth, height: entry.hH + 2)
                drawAttributed(entry.hAttr, in: hRect, ctx: ctx)
                yFromTop += entry.hH

                if let bAttr = entry.bAttr, entry.bH > 0 {
                    yFromTop += 3
                    let bRect = CGRect(x: marginX, y: pageHeight - yFromTop - entry.bH, width: contentWidth, height: entry.bH + 2)
                    drawAttributed(bAttr, in: bRect, ctx: ctx)
                    yFromTop += entry.bH
                }

                if entry.block.divider {
                    yFromTop += 6
                    let ruleY = pageHeight - yFromTop
                    ctx.setStrokeColor(CGColor(gray: 0.90, alpha: 1))
                    ctx.setLineWidth(0.5)
                    ctx.move(to: CGPoint(x: marginX, y: ruleY))
                    ctx.addLine(to: CGPoint(x: pageWidth - marginX, y: ruleY))
                    ctx.strokePath()
                    yFromTop += 8
                } else {
                    yFromTop += 8
                }
            }

            // 页脚 `Page X / Y`
            let footerAttr = makeAttributed(
                "Longown · Page \(pageIndex + 1) / \(totalPages)",
                font: subFont,
                color: CGColor(gray: 0.45, alpha: 1)
            )
            drawAttributed(footerAttr, in: CGRect(x: marginX, y: marginBottom - 16, width: contentWidth, height: 16), ctx: ctx)
            ctx.endPDFPage()
        }

        if let image = trailingImage {
            let imagePageIndex = pages.count
            ctx.beginPDFPage(nil)
            ctx.setFillColor(CGColor(gray: 1.0, alpha: 1.0))
            ctx.fill(mediaBox)

            let titleAttr = makeAttributed("\(title) · RECEIPT", font: titleFont, color: CGColor(gray: 0.08, alpha: 1))
            drawAttributed(titleAttr, in: CGRect(x: marginX, y: pageHeight - marginTop - 20, width: contentWidth, height: 22), ctx: ctx)

            let availW = contentWidth
            let availH = pageHeight - marginTop - marginBottom - headerHeight - footerHeight
            let imgW = CGFloat(image.width)
            let imgH = CGFloat(image.height)
            let scale = min(availW / max(imgW, 1), availH / max(imgH, 1))
            let drawW = imgW * scale
            let drawH = imgH * scale
            let drawX = marginX + (availW - drawW) / 2
            let drawY = marginBottom + footerHeight + (availH - drawH) / 2
            ctx.draw(image, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))

            let footerAttr = makeAttributed(
                "Longown · Page \(imagePageIndex + 1) / \(totalPages)",
                font: subFont,
                color: CGColor(gray: 0.45, alpha: 1)
            )
            drawAttributed(footerAttr, in: CGRect(x: marginX, y: marginBottom - 16, width: contentWidth, height: 16), ctx: ctx)
            ctx.endPDFPage()
        }

        ctx.closePDF()
        return data as Data
    }

    private static func makeAttributed(
        _ string: String,
        font: CTFont,
        color: CGColor,
        lineSpacing: CGFloat = 1.5
    ) -> NSAttributedString {
        let spacing = lineSpacing
        let style: CTParagraphStyle = withUnsafeBytes(of: spacing) { buffer in
            var setting = CTParagraphStyleSetting(
                spec: .lineSpacingAdjustment,
                valueSize: MemoryLayout<CGFloat>.size,
                value: buffer.baseAddress!
            )
            return CTParagraphStyleCreate(&setting, 1)
        }
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style,
        ]
        return NSAttributedString(string: string, attributes: attrs)
    }

    private static func measureHeight(_ attr: NSAttributedString, width: CGFloat) -> CGFloat {
        let framesetter = CTFramesetterCreateWithAttributedString(attr)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter,
            CFRange(location: 0, length: attr.length),
            nil,
            CGSize(width: width, height: 10_000),
            nil
        )
        return ceil(size.height)
    }

    private static func drawAttributed(_ attr: NSAttributedString, in rect: CGRect, ctx: CGContext) {
        let framesetter = CTFramesetterCreateWithAttributedString(attr)
        let path = CGPath(rect: rect, transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: attr.length), path, nil)
        CTFrameDraw(frame, ctx)
    }

    private static func maskSerial(_ serial: String) -> String {
        guard serial.count > 4 else { return String(repeating: "•", count: serial.count) }
        return String(repeating: "•", count: serial.count - 4) + serial.suffix(4)
    }
}
