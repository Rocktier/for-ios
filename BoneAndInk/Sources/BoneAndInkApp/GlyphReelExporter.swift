import Foundation
import AVFoundation
import CoreGraphics
import CoreText
import UIKit
import SwiftUI
import BoneAndInkCore
import BoneAndInkUI

private enum ReelSpec {
    static let width = 1080
    static let height = 1920
    static let fps: Int32 = 30
    static let totalFrames = 120 // 4.0 seconds
}

/// 4 秒 9:16「3,000 Years」汉字演变竖屏短片离线合成器：
/// 全程在后台线程通过 `AVAssetWriter` + 纯 CoreGraphics / CoreText 渲染 1080×1920 @ 30fps（120 帧），
/// 零主线程卡顿、零内存飙升；若随包 `Resources/Audio/glyph_<id>.m4a` 存在则自动混入人声朗读，缺失静默退化为静音短片。
@MainActor
final class GlyphReelExporter {
    struct Configuration: Sendable {
        let glyph: Glyph
        let isDark: Bool
        let includeAudio: Bool
        /// 免费带克制底部品牌落款，Pro 无水印高清。
        let watermark: Bool
    }

    enum ExportError: LocalizedError {
        case writerSetupFailed
        case frameCreationFailed
        case cancelled
        case muxFailed

        var errorDescription: String? {
            switch self {
            case .writerSetupFailed: return "Could not initialize video encoder."
            case .frameCreationFailed: return "Could not allocate video frame."
            case .cancelled: return "Export cancelled."
            case .muxFailed: return "Could not finalize reel audio."
            }
        }
    }

    func exportMP4(
        config: Configuration,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        // 提前在主线程读取随包插画 CGImage 与音频路径，避免后台触碰 UIKit 资产表。
        let artworkCG: CGImage? = config.glyph.artwork.imageName.flatMap { UIImage(named: $0)?.cgImage }
        let audioURL: URL? = config.includeAudio
            ? (Bundle.main.url(forResource: "glyph_\(config.glyph.id)", withExtension: "m4a")
               ?? Bundle.main.url(forResource: "glyph_\(config.glyph.id)", withExtension: "m4a", subdirectory: "Audio"))
            : nil

        let videoOnlyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("boneandink-\(config.glyph.id)-\(UUID().uuidString)-raw.mp4")

        try await Task.detached(priority: .userInitiated) {
            try Self.renderVideoTrack(
                to: videoOnlyURL,
                config: config,
                artwork: artworkCG,
                progress: progress
            )
        }.value

        guard let audioURL else {
            return videoOnlyURL
        }

        let finalURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("boneandink-\(config.glyph.id)-\(UUID().uuidString).mp4")
        do {
            try await Self.muxAudio(videoURL: videoOnlyURL, audioURL: audioURL, outputURL: finalURL)
            try? FileManager.default.removeItem(at: videoOnlyURL)
            return finalURL
        } catch {
            // 音频轨异常时静默退化为纯视频，保证用户始终拿到有效 MP4。
            return videoOnlyURL
        }
    }

    // MARK: - 后台纯 CoreGraphics 120 帧渲染

    nonisolated private static func renderVideoTrack(
        to outputURL: URL,
        config: Configuration,
        artwork: CGImage?,
        progress: @Sendable (Double) -> Void
    ) throws {
        try? FileManager.default.removeItem(at: outputURL)
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: ReelSpec.width,
            AVVideoHeightKey: ReelSpec.height,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false

        let pixelAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: ReelSpec.width,
            kCVPixelBufferHeightKey as String: ReelSpec.height,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: pixelAttrs
        )
        guard writer.canAdd(input) else { throw ExportError.writerSetupFailed }
        writer.add(input)
        guard writer.startWriting() else { throw ExportError.writerSetupFailed }
        writer.startSession(atSourceTime: .zero)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        for frameIndex in 0..<ReelSpec.totalFrames {
            if Task.isCancelled {
                writer.cancelWriting()
                throw ExportError.cancelled
            }
            while !input.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.005)
            }
            guard let pool = adaptor.pixelBufferPool else { throw ExportError.frameCreationFailed }
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer) == kCVReturnSuccess,
                  let pixelBuffer = buffer else {
                throw ExportError.frameCreationFailed
            }

            CVPixelBufferLockBaseAddress(pixelBuffer, [])
            if let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(pixelBuffer),
                width: ReelSpec.width,
                height: ReelSpec.height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                let t = Double(frameIndex) / Double(ReelSpec.fps) // 0.0 ... 4.0s
                drawFrame(in: ctx, at: t, config: config, artwork: artwork)
            }
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

            let pts = CMTime(value: CMTimeValue(frameIndex), timescale: ReelSpec.fps)
            adaptor.append(pixelBuffer, withPresentationTime: pts)
            progress(Double(frameIndex + 1) / Double(ReelSpec.totalFrames) * 0.92)
        }

        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        guard writer.status == .completed else { throw ExportError.writerSetupFailed }
        progress(1.0)
    }

    /// 确定性 4 秒分镜帧绘制：
    /// 0–1s 宣纸展开 + 水墨画渐显；1–2s 甲骨文 (~1200 BCE) 叠透；
    /// 2–3s 小篆 (~220 BCE) + 拆字公式；3–4s 楷书 (Today) + 字源洞察 + 朱砂印章。
    nonisolated private static func drawFrame(in ctx: CGContext, at t: Double, config: Configuration, artwork: CGImage?) {
        let w = CGFloat(ReelSpec.width)
        let h = CGFloat(ReelSpec.height)
        let bg = config.isDark
            ? CGColor(red: 0.067, green: 0.071, blue: 0.063, alpha: 1) // #111210
            : CGColor(red: 0.969, green: 0.953, blue: 0.918, alpha: 1) // #F7F3EA
        let ink = config.isDark
            ? CGColor(red: 0.949, green: 0.937, blue: 0.914, alpha: 1) // #F2EFE9
            : CGColor(red: 0.110, green: 0.106, blue: 0.094, alpha: 1) // #1C1B18
        let secondary = config.isDark
            ? CGColor(red: 0.72, green: 0.70, blue: 0.66, alpha: 1)
            : CGColor(red: 0.42, green: 0.40, blue: 0.36, alpha: 1)
        let cinnabar = CGColor(red: 0.698, green: 0.227, blue: 0.165, alpha: 1) // #B23A2A

        ctx.setFillColor(bg)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // 0–1s: 水墨意象底图渐显并在后半段柔和退为纸纹背景
        if let artwork {
            let artAlpha: CGFloat
            if t < 1.0 {
                artAlpha = CGFloat(smoothstep(t / 0.8)) * 0.78
            } else if t < 2.2 {
                artAlpha = 0.78 - CGFloat(smoothstep((t - 1.0) / 1.2)) * 0.56
            } else {
                artAlpha = 0.22
            }
            ctx.saveGState()
            ctx.setAlpha(artAlpha)
            let artRect = CGRect(x: 90, y: 420, width: w - 180, height: 1080)
            ctx.addPath(CGPath(roundedRect: artRect, cornerWidth: 36, cornerHeight: 36, transform: nil))
            ctx.clip()
            ctx.draw(artwork, in: artRect)
            ctx.restoreGState()
        }

        // 顶部标题：拼音与英文义
        drawCenteredText(
            "\(config.glyph.pinyin.uppercased())  ·  \(config.glyph.meaning.uppercased())",
            fontName: "Helvetica-Bold",
            size: 32,
            color: cinnabar,
            y: h - 220,
            width: w,
            in: ctx
        )

        // 中央主舞台：甲骨 → 小篆 → 楷书 顺滑叠化
        let glyph = config.glyph
        let stageCenterY = h * 0.52
        if t >= 0.8 && t < 2.2 {
            let alpha = CGFloat(fadeBell(t, start: 0.8, peakIn: 1.15, peakOut: 1.85, end: 2.2))
            drawGlyphStage(
                text: glyph.fontText(for: .oracle),
                fontName: "Oracular",
                fallbackFont: "PingFangSC-Light",
                eraLabel: "ORACLE BONE · ~1200 BCE",
                color: cinnabar,
                labelColor: secondary,
                alpha: alpha,
                centerY: stageCenterY,
                width: w,
                in: ctx
            )
        }
        if t >= 1.85 && t < 3.15 {
            let alpha = CGFloat(fadeBell(t, start: 1.85, peakIn: 2.15, peakOut: 2.85, end: 3.15))
            let formulaStr = glyph.formula.map { "\($0.hanzi) (\($0.meaning))" }.joined(separator: "  +  ")
            drawGlyphStage(
                text: glyph.fontText(for: .seal),
                fontName: "ShuowenSeal-Regular",
                fallbackFont: "PingFangSC-Light",
                eraLabel: "SMALL SEAL · 121 CE   ·   \(formulaStr)",
                color: ink,
                labelColor: secondary,
                alpha: alpha,
                centerY: stageCenterY,
                width: w,
                in: ctx
            )
        }
        if t >= 2.85 {
            let alpha = CGFloat(smoothstep((t - 2.85) / 0.35))
            drawGlyphStage(
                text: glyph.fontText(for: .modern),
                fontName: "BnInkKai",
                fallbackFont: "PingFangSC-Regular",
                eraLabel: "MODERN · TODAY",
                color: ink,
                labelColor: secondary,
                alpha: alpha,
                centerY: stageCenterY,
                width: w,
                in: ctx
            )
            // 底部字源洞察 + 朱砂方印
            ctx.saveGState()
            ctx.setAlpha(alpha)
            drawWrappedText(
                glyph.insight,
                fontName: "Georgia",
                size: 32,
                color: secondary,
                rect: CGRect(x: 108, y: 210, width: w - 216, height: 180),
                in: ctx
            )
            let sealRect = CGRect(x: w - 180, y: 155, width: 72, height: 72)
            ctx.setFillColor(cinnabar)
            ctx.fill(sealRect)
            drawCenteredText(
                glyph.hanzi,
                fontName: "ShuowenSeal-Regular",
                size: 46,
                color: CGColor(gray: 1, alpha: 1),
                y: 170,
                width: 72,
                xOffset: w - 180,
                in: ctx
            )
            ctx.restoreGState()
        }

        if config.watermark {
            drawCenteredText(
                "BONE & INK  ·  3,000 YEARS OF LIVING HANZI",
                fontName: "Helvetica-Bold",
                size: 22,
                color: secondary,
                y: 96,
                width: w,
                in: ctx
            )
        }
    }

    nonisolated private static func drawGlyphStage(
        text: String,
        fontName: String,
        fallbackFont: String,
        eraLabel: String,
        color: CGColor,
        labelColor: CGColor,
        alpha: CGFloat,
        centerY: CGFloat,
        width: CGFloat,
        in ctx: CGContext
    ) {
        ctx.saveGState()
        ctx.setAlpha(max(0, min(1, alpha)))
        let font = CTFontCreateWithName(fontName as CFString, 420, nil)
        let resolvedFont: CTFont = {
            let units = Array(text.utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            if !units.isEmpty, CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count), !glyphs.contains(0) {
                return font
            }
            return CTFontCreateWithName(fallbackFont as CFString, 420, nil)
        }()
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): resolvedFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        let attr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attr)
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let x = (width - bounds.width) / 2 - bounds.origin.x
        let y = centerY - bounds.height / 2 - bounds.origin.y
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, ctx)

        drawCenteredText(
            eraLabel,
            fontName: "Helvetica-Bold",
            size: 26,
            color: labelColor,
            y: centerY - 320,
            width: width,
            in: ctx
        )
        ctx.restoreGState()
    }

    nonisolated private static func drawCenteredText(
        _ text: String,
        fontName: String,
        size: CGFloat,
        color: CGColor,
        y: CGFloat,
        width: CGFloat,
        xOffset: CGFloat = 0,
        in ctx: CGContext
    ) {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        ctx.textPosition = CGPoint(x: xOffset + (width - bounds.width) / 2, y: y)
        CTLineDraw(line, ctx)
    }

    nonisolated private static func drawWrappedText(
        _ text: String,
        fontName: String,
        size: CGFloat,
        color: CGColor,
        rect: CGRect,
        in ctx: CGContext
    ) {
        let font = CTFontCreateWithName(fontName as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        let attr = NSAttributedString(string: text, attributes: attrs)
        let framesetter = CTFramesetterCreateWithAttributedString(attr)
        let path = CGPath(rect: rect, transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: attr.length), path, nil)
        CTFrameDraw(frame, ctx)
    }

    nonisolated private static func smoothstep(_ x: Double) -> Double {
        let c = max(0, min(1, x))
        return c * c * (3 - 2 * c)
    }

    nonisolated private static func fadeBell(_ t: Double, start: Double, peakIn: Double, peakOut: Double, end: Double) -> Double {
        if t < start || t > end { return 0 }
        if t < peakIn { return smoothstep((t - start) / max(0.001, peakIn - start)) }
        if t > peakOut { return 1.0 - smoothstep((t - peakOut) / max(0.001, end - peakOut)) }
        return 1.0
    }

    private static func muxAudio(videoURL: URL, audioURL: URL, outputURL: URL) async throws {
        try? FileManager.default.removeItem(at: outputURL)
        let comp = AVMutableComposition()
        let videoAsset = AVURLAsset(url: videoURL)
        let audioAsset = AVURLAsset(url: audioURL)

        let videoDuration = try await videoAsset.load(.duration)
        guard let srcVideo = try await videoAsset.loadTracks(withMediaType: .video).first,
              let compVideo = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw ExportError.muxFailed
        }
        try compVideo.insertTimeRange(CMTimeRange(start: .zero, duration: videoDuration), of: srcVideo, at: .zero)

        if let srcAudio = try await audioAsset.loadTracks(withMediaType: .audio).first,
           let compAudio = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            let audioDuration = try await audioAsset.load(.duration)
            let insertAt = CMTime(seconds: 1.0, preferredTimescale: 600)
            let maxAvail = CMTimeSubtract(videoDuration, insertAt)
            let clipped = CMTimeMinimum(audioDuration, maxAvail)
            if clipped.seconds > 0.1 {
                try compAudio.insertTimeRange(CMTimeRange(start: .zero, duration: clipped), of: srcAudio, at: insertAt)
            }
        }

        guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.muxFailed
        }
        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        await exporter.export()
        guard exporter.status == .completed else { throw ExportError.muxFailed }
    }
}
