// Deeplog Logo 概念稿生成：4 个方向 × 1024px
// 运行：swift scripts/make_logo_concepts.swift <输出目录>
// 渲染的 PNG 即最终上架位图，所见即所得。

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "docs/design/logo"
let size = 1024

func makeContext() -> CGContext {
    CGContext(
        data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

// 渐变背景：上 深炭黑 → 下 蓝调深黑（Blue Hour 主题底色）
func drawBackground(_ ctx: CGContext) {
    let colors = [
        CGColor(red: 0.078, green: 0.078, blue: 0.086, alpha: 1),
        CGColor(red: 0.055, green: 0.075, blue: 0.11, alpha: 1),
    ] as CFArray
    let grad = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: colors, locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: 0, y: CGFloat(size)),
        end: CGPoint(x: 0, y: 0),
        options: []
    )
}

// 进度环（12 点钟起，72%，圆帽）。gradient: true 时描边用渐变填充。
func drawRing(
    _ ctx: CGContext,
    cx: CGFloat, cy: CGFloat, radius: CGFloat,
    lineWidth: CGFloat,
    ratio: Double,
    from: CGColor, to: CGColor,
    alpha: CGFloat = 1
) {
    let arc = CGMutablePath()
    arc.addArc(
        center: CGPoint(x: cx, y: cy), radius: radius,
        startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * CGFloat(ratio),
        clockwise: true
    )
    // 轨道
    ctx.saveGState()
    ctx.setLineWidth(lineWidth)
    ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.16 * alpha))
    let trackPath = CGMutablePath()
    trackPath.addArc(center: CGPoint(x: cx, y: cy), radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.addPath(trackPath)
    ctx.strokePath()
    ctx.restoreGState()

    // 渐变描边：描边路径 → 裁剪 → 渐变填充
    ctx.saveGState()
    ctx.setLineWidth(lineWidth)
    ctx.addPath(arc)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let grad = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [from, to] as CFArray,
        locations: [0, 1]
    )!
    ctx.setAlpha(alpha)
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: cx - radius, y: cy + radius),
        end: CGPoint(x: cx + radius, y: cy - radius),
        options: []
    )
    ctx.restoreGState()
}

func writePNG(_ ctx: CGContext, _ path: String) {
    let image = ctx.makeImage()!
    let url = URL(fileURLWithPath: path) as CFURL
    let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let ice = CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 1)
let deep = CGColor(red: 0.29, green: 0.53, blue: 0.72, alpha: 1)

let cx = CGFloat(size) / 2

// ─────────────────────────────────────────────
// 概念 1 · Ring Refine：现行稿精修 — 渐变环 + 中心微光
// ─────────────────────────────────────────────
do {
    let ctx = makeContext()
    drawBackground(ctx)
    // 中心径向微光
    let glow = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [
            CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.10),
            CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.0),
        ] as CFArray, locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: cx, y: cx), startRadius: 0,
        endCenter: CGPoint(x: cx, y: cx), endRadius: 360,
        options: []
    )
    drawRing(ctx, cx: cx, cy: cx, radius: 300, lineWidth: 96, ratio: 0.72,
             from: ice, to: deep)
    writePNG(ctx, "\(outDir)/concept-1-ring.png")
}

// ─────────────────────────────────────────────
// 概念 2 · Comet：彗尾环 — 弧尾渐细渐隐，头点明亮
// ─────────────────────────────────────────────
do {
    let ctx = makeContext()
    drawBackground(ctx)
    let radius: CGFloat = 300
    let center = CGPoint(x: cx, y: cx)
    let total = CGFloat.pi * 2 * 0.72
    // 彗尾：沿弧从头部往回 8 段，宽度与透明度递减
    let segments = 9
    let segLen = total / CGFloat(segments)
    for i in 0..<segments {
        let t = CGFloat(i) / CGFloat(segments)
        let width: CGFloat = 96 - CGFloat(i) * 9
        let a = 1.0 - t * 0.86
        ctx.saveGState()
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: a))
        ctx.addArc(
            center: center, radius: radius,
            startAngle: .pi / 2 - total + segLen * CGFloat(i),
            endAngle: .pi / 2 - total + segLen * CGFloat(i + 1),
            clockwise: false
        )
        ctx.strokePath()
        ctx.restoreGState()
    }
    // 头部亮点
    ctx.setFillColor(CGColor(red: 0.85, green: 0.94, blue: 1, alpha: 1))
    let headAngle: CGFloat = .pi / 2
    ctx.fillEllipse(in: CGRect(
        x: center.x + radius * cos(headAngle) - 52,
        y: center.y + radius * sin(headAngle) - 52,
        width: 104, height: 104
    ))
    writePNG(ctx, "\(outDir)/concept-2-comet.png")
}

// ─────────────────────────────────────────────
// 概念 3 · Strata：时间地层 — 主环 + 两层下沉的回声环（复利叙事）
// ─────────────────────────────────────────────
do {
    let ctx = makeContext()
    drawBackground(ctx)
    // 回声层（下沉 + 渐淡）
    drawRing(ctx, cx: cx, cy: cx - 130, radius: 258, lineWidth: 34, ratio: 0.72,
             from: ice, to: deep, alpha: 0.28)
    drawRing(ctx, cx: cx, cy: cx - 235, radius: 215, lineWidth: 20, ratio: 0.72,
             from: ice, to: deep, alpha: 0.14)
    // 主环
    drawRing(ctx, cx: cx, cy: cx + 20, radius: 285, lineWidth: 88, ratio: 0.72,
             from: ice, to: deep)
    writePNG(ctx, "\(outDir)/concept-3-strata.png")
}

// ─────────────────────────────────────────────
// 概念 4 · Orbit：轨道 + 行星 — 细环全圆 + 亮点位于 72% 处 + 拖尾
// ─────────────────────────────────────────────
do {
    let ctx = makeContext()
    drawBackground(ctx)
    let center = CGPoint(x: cx, y: cx)
    let radius: CGFloat = 296
    // 全圆细轨道
    ctx.setLineWidth(18)
    ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.22))
    let orbitPath = CGMutablePath()
    orbitPath.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.addPath(orbitPath)
    ctx.strokePath()
    // 拖尾（72% 弧，渐变）
    drawRing(ctx, cx: cx, cy: cx, radius: radius, lineWidth: 18, ratio: 0.72,
             from: CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.85),
             to: CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.2))
    // 行星（位于 72% 进度处，12 点钟起顺时针）
    let planetAngle = .pi / 2 - .pi * 2 * 0.72
    let px = center.x + radius * cos(planetAngle)
    let py = center.y + radius * sin(planetAngle)
    ctx.setFillColor(CGColor(red: 0.85, green: 0.94, blue: 1, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: px - 62, y: py - 62, width: 124, height: 124))
    // 行星外晕
    let halo = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [
            CGColor(red: 0.85, green: 0.94, blue: 1, alpha: 0.35),
            CGColor(red: 0.85, green: 0.94, blue: 1, alpha: 0),
        ] as CFArray, locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        halo,
        startCenter: CGPoint(x: px, y: py), startRadius: 40,
        endCenter: CGPoint(x: px, y: py), endRadius: 150,
        options: []
    )
    writePNG(ctx, "\(outDir)/concept-4-orbit.png")
}

print("CONCEPTS_OK \(outDir)")
