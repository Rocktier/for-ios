// Deeplog 动效预览：两个 GIF（逐帧 CoreGraphics + ImageIO GIF 组装）
// 运行：swift scripts/make_motion_previews.swift <输出目录>
//   A · End Sheet 时长数字滚动（Odometer 揭幕）
//   B · Deep Mode 长按启动（压力环 + 触觉刻度）

import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AppKit

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/design/motion"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let W: CGFloat = 520, H: CGFloat = 680

func makeContext() -> CGContext {
    CGContext(
        data: nil, width: Int(W), height: Int(H),
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

func bg(_ ctx: CGContext, top: (CGFloat, CGFloat, CGFloat), bottom: (CGFloat, CGFloat, CGFloat)) {
    let colors = [
        CGColor(red: top.0, green: top.1, blue: top.2, alpha: 1),
        CGColor(red: bottom.0, green: bottom.1, blue: bottom.2, alpha: 1),
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
}

let fontBig: CTFont = CTFontCreateWithName("Menlo-Bold" as CFString, 88, nil)
let ice = CGColor(red: 0.72, green: 0.88, blue: 1, alpha: 1)
let white = CGColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1)
let dim = CGColor(red: 1, green: 1, blue: 1, alpha: 0.45)
let ink = CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1)
let fontLabel: CTFont = CTFontCreateWithName("PingFangSC-Semibold" as CFString, 26, nil)
let fontSmall: CTFont = CTFontCreateWithName("PingFangSC-Regular" as CFString, 18, nil)
let fontBtn: CTFont = CTFontCreateWithName("PingFangSC-Semibold" as CFString, 22, nil)

func drawText(_ ctx: CGContext, _ text: String, font: CTFont, color: CGColor, cx: CGFloat, y: CGFloat) {
    let attrString = NSAttributedString(string: text, attributes: [
        .font: font, .foregroundColor: color,
    ])
    let line = CTLineCreateWithAttributedString(attrString)
    let width = CTLineGetBoundsWithOptions(line, .useOpticalBounds).width
    ctx.textPosition = CGPoint(x: cx - width / 2, y: y)
    CTLineDraw(line, ctx)
}

func roundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: CGColor) {
    ctx.setFillColor(color)
    let path = CGMutablePath()
    path.addRoundedRect(in: rect, cornerWidth: radius, cornerHeight: radius)
    ctx.addPath(path)
    ctx.fillPath()
}

func writeGIF(_ ctxs: [CGContext], _ path: String, fps: Double) {
    let url = URL(fileURLWithPath: path) as CFURL
    let dest = CGImageDestinationCreateWithURL(url, UTType.gif.identifier as CFString, ctxs.count, nil)!
    let delay = (1.0 / fps) as NSNumber
    let props: CFDictionary = [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFDelayTime: delay,
        ] as CFDictionary,
    ] as CFDictionary
    for ctx in ctxs {
        let img = ctx.makeImage()!
        CGImageDestinationAddImage(dest, img, props)
    }
    CGImageDestinationFinalize(dest)
}

func easeOutCubic(_ t: CGFloat) -> CGFloat { 1 - pow(1 - t, 3) }
func easeOutBack(_ t: CGFloat) -> CGFloat {
    let c = 1.4
    let u = t - 1
    return 1 + (c + 1) * u * u * u + c * u * u
}

// ─────────────────────────────────────────────
// 动效 A · End Sheet 时长数字滚动（Odometer）
// 目标态 "45:12"，每位数字错峰滚入，easeOutBack 落定
// ─────────────────────────────────────────────
do {
    let fps: Double = 15
    let holdFrames = 6, rollFrames = 22, settleFrames = 8, tailFrames = 8
    let frames = holdFrames + rollFrames + settleFrames + tailFrames
    var ctxs: [CGContext] = []

    let target = "45:12"

    for f in 0..<frames {
        let ctx = makeContext()
        bg(ctx, top: (0.078, 0.078, 0.086), bottom: (0.05, 0.07, 0.115))

        // 顶部标签
        drawText(ctx, "Great session", font: fontLabel, color: white, cx: W / 2, y: H - 120)
        drawText(ctx, "Piano", font: fontSmall, color: dim, cx: W / 2, y: H - 155)

        // 数字滚动区（每列独立裁剪；冒号静态）
        let chars = Array(target)
        let baseY: CGFloat = H / 2 + 30
        let digitH: CGFloat = 88
        let colSpacing: CGFloat = 58
        let rollDuration = CGFloat(rollFrames)
        let centerX = W / 2 - colSpacing * CGFloat(chars.count - 1) / 2
        for (i, ch) in chars.enumerated() {
            let colX = centerX + colSpacing * CGFloat(i)
            if ch == ":" {
                drawText(ctx, ":", font: fontBig, color: ice, cx: colX, y: baseY)
                continue
            }
            let delay = CGFloat(i) * 0.10
            let localP = min(1, max(0, (CGFloat(min(f, holdFrames + rollFrames)) - CGFloat(holdFrames)) / rollDuration))
            let p = min(1, max(0, (localP - delay) / max(0.001, 1 - delay * 0.8)))
            let eased = easeOutBack(p)
            let targetDigit = Int(String(ch)) ?? 0
            // 数字带：从 (target+5) 滚到 target（模拟滚轮）
            let stripTop = CGFloat(targetDigit + 5)
            let offset = (1 - eased) * 5 // 剩余滚动量（以"位"计）
            let currentFloat = stripTop - offset
            let currentIdx = Int(currentFloat.rounded(.down))
            let frac = currentFloat - CGFloat(currentIdx)
            let digitA = (currentIdx + 10) % 10
            let digitB = (digitA + 1) % 10
            let yTop = baseY - frac * digitH
            // 列裁剪：滚动数字只在格子内可见
            let clipRect = CGRect(
                x: colX - colSpacing / 2 + 2, y: baseY - digitH * 0.45,
                width: colSpacing - 4, height: digitH * 1.25
            )
            ctx.saveGState()
            ctx.clip(to: clipRect)
            drawText(ctx, "\(digitA)", font: fontBig, color: ice, cx: colX, y: yTop)
            drawText(ctx, "\(digitB)", font: fontBig, color: ice, cx: colX, y: yTop - digitH)
            ctx.restoreGState()
        }
        // 底部按钮
        roundedRect(ctx, CGRect(x: W / 2 - 150, y: 90, width: 300, height: 56), radius: 28,
                    color: CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.9))
        drawText(ctx, "Save session", font: fontBtn, color: CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1), cx: W / 2, y: 106)
        ctxs.append(ctx)
    }
    writeGIF(ctxs, "\(outDir)/motion-a-odometer.gif", fps: fps)
}

// ─────────────────────────────────────────────
// 动效 B · Deep Mode 长按启动（压力环 + 触觉刻度）
// 进度 0→1：环顺时针填充、按钮微缩、25/50/75 刻度闪、100% 进入倒计时
// ─────────────────────────────────────────────
do {
    let fps: Double = 15
    let holdFrames = 24, doneFrames = 8, tailFrames = 10
    let frames = holdFrames + doneFrames + tailFrames
    var ctxs: [CGContext] = []


    for f in 0..<frames {
        let ctx = makeContext()
        bg(ctx, top: (0.078, 0.078, 0.086), bottom: (0.05, 0.07, 0.115))

        drawText(ctx, "DEEP MODE", font: fontLabel, color: ice, cx: W / 2, y: H - 110)

        let holdP = min(1, CGFloat(min(f, holdFrames)) / CGFloat(holdFrames))
        let done = f >= holdFrames
        let center = CGPoint(x: W / 2, y: H / 2 + 40)
        let radius: CGFloat = 130

        // 按钮盘：随压力微缩
        let scale = 1 - 0.06 * easeOutCubic(holdP)
        let discR: CGFloat = 105 * scale
        let discAlpha = done ? 0.95 : 0.25 + 0.45 * holdP
        let discColor = done
            ? CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: discAlpha)
            : CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: discAlpha)
        ctx.setFillColor(discColor)
        ctx.fillEllipse(in: CGRect(x: center.x - discR, y: center.y - discR, width: discR * 2, height: discR * 2))

        // 盘上文字
        let innerText = done ? "45:00" : "Hold"
        let innerColor = done ? CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1) : white
        drawText(ctx, innerText, font: done ? fontBig : fontBtn, color: innerColor, cx: center.x, y: center.y - (done ? 30 : 12))

        // 压力环（顺时针填充）
        ctx.saveGState()
        ctx.setLineWidth(14)
        ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.18))
        let track = CGMutablePath()
        track.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.addPath(track)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setLineWidth(14)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(ice)
        let arc = CGMutablePath()
        arc.addArc(center: center, radius: radius, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * holdP, clockwise: true)
        ctx.addPath(arc)
        ctx.strokePath()
        ctx.restoreGState()

        // 触觉刻度：25/50/75 处短线闪光
        for m in [0.25, 0.5, 0.75] {
            let passed = holdP >= m
            let flashAlpha: CGFloat = passed ? (f % 2 == 0 ? 0.9 : 0.5) : 0.15
            let angle = .pi / 2 - .pi * 2 * m
            let p1 = CGPoint(x: center.x + (radius - 20) * cos(angle), y: center.y + (radius - 20) * sin(angle))
            let p2 = CGPoint(x: center.x + (radius + 20) * cos(angle), y: center.y + (radius + 20) * sin(angle))
            ctx.setStrokeColor(CGColor(red: 0.85, green: 0.94, blue: 1, alpha: flashAlpha))
            ctx.setLineWidth(6)
            ctx.move(to: p1)
            ctx.addLine(to: p2)
            ctx.strokePath()
        }

        // 底部说明
        drawText(ctx, done ? "承诺已生效 · 屏幕常亮" : "按住 1.5 秒 · 松手取消",
                 font: fontSmall, color: dim, cx: W / 2, y: 110)
        ctxs.append(ctx)
    }
    writeGIF(ctxs, "\(outDir)/motion-b-holdstart.gif", fps: fps)
}

print("MOTION_OK \(outDir)")
