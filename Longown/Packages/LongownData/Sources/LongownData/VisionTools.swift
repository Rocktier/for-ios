import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#if canImport(Vision)
import Vision
import CoreImage
#endif

/// 100% 离线 Vision 小票文字识别。返回识别到的原始文本行，字段解析交给 Core 的 `ReceiptParser`。
public enum ReceiptTextRecognizer {
    public static func recognizeLines(from imageData: Data) -> [String] {
        #if canImport(Vision)
        guard let cgImage = decodeCGImage(imageData) else { return [] }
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
        let observations = request.results ?? []
        return observations.compactMap { $0.topCandidates(1).first?.string }
        #else
        return []
        #endif
    }
}

/// iOS 17+ 原生 `VNGenerateForegroundInstanceMaskRequest` 一键离线去背，输出带透明通道的 PNG。
/// 任何一步失败都返回 nil，由调用方诚实回退原图。
public enum ForegroundCutout {
    #if canImport(Vision)
    public static func cutoutPNG(from imageData: Data) -> Data? {
        guard let cgImage = decodeCGImage(imageData) else { return nil }
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let request = VNGenerateForegroundInstanceMaskRequest()
        do {
            try handler.perform([request])
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return nil }
            let masked = try observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: masked)
            let context = CIContext()
            guard let cutout = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }
            let scaled = downscale(cutout, maxEdge: 1200)
            return encodePNG(scaled)
        } catch {
            return nil
        }
    }
    #endif
}

private func decodeCGImage(_ data: Data) -> CGImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    // Vision and CoreGraphics see raw pixels: apply the EXIF orientation during
    // decode or portrait receipts/cutouts arrive rotated 90°.
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 4096,
        kCGImageSourceShouldCacheImmediately: true,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        ?? CGImageSourceCreateImageAtIndex(source, 0, nil)
}

private func downscale(_ image: CGImage, maxEdge: Int) -> CGImage {
    let longest = max(image.width, image.height)
    guard longest > maxEdge, maxEdge > 0 else { return image }
    let ratio = CGFloat(maxEdge) / CGFloat(longest)
    let width = max(1, Int((CGFloat(image.width) * ratio).rounded()))
    let height = max(1, Int((CGFloat(image.height) * ratio).rounded()))
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return image }
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage() ?? image
}

private func encodePNG(_ image: CGImage) -> Data? {
    let output = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(
        output, UTType.png.identifier as CFString, 1, nil
    ) else { return nil }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return output as Data
}
