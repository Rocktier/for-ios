import Foundation
import CoreGraphics

/// v1.1 home-inventory export. Pages are pre-rendered by the UI layer;
/// this type only assembles them into a valid PDF (no UIKit/AppKit dependency).
public enum PDFAssetExporter {
    public static let pageWidth: CGFloat = 595
    public static let pageHeight: CGFloat = 842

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
}
