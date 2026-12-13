// Deeplog 正式 App Icon 生成（Ring Refine 定稿版）
// 运行：swift scripts/make_icon_final.swift <输出目录>
// 产出：AppIcon.png（默认/dark）+ AppIcon-tinted.png（iOS 18 tinted 变体）

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "."
let size = 1024

func makeContext() -> CGContext {
    CGContext(
        data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

// 渐变背景：上 深炭黑 → 下 蓝调深黑（Blue Hour）
func drawBackground(_ ctx: CGContext) {
    let colors = [
        CGColor(red: 0.078, green: 0.078, blue: 0.086, alpha: 1),
        CGColor(red: 0.05, green: 0.07, blue: 0.115, alpha: 1),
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

/// 进度环：轨道 + 渐变描边（12 点钟起，顺时针，圆帽）
func drawRing(
    _ ctx: CGContext,
    cx: CGFloat, cy: CGFloat, radius: CGFloat,
    lineWidth: CGFloat,
    ratio: Double,
    trackAlpha: CGFloat,
    gradFrom: CGColor, gradTo: CGColor,
    ringAlpha: CGFloat = 1
) {
    // 轨道
    ctx.saveGState()
    ctx.setLineWidth(lineWidth)
    ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: trackAlpha * ringAlpha))
    let trackPath = CGMutablePath()
    trackPath.addArc(
        center: CGPoint(x: cx, y: cy), radius: radius,
        startAngle: 0, endAngle: .pi * 2, clockwise: false
    )
    ctx.addPath(trackPath)
    ctx.strokePath()
    ctx.restoreGState()

    // 渐变描边：描边路径 → 裁剪 → 渐变填充
    ctx.saveGState()
    ctx.setLineWidth(lineWidth)
    let arc = CGMutablePath()
    arc.addArc(
        center: CGPoint(x: cx, y: cy), radius: radius,
        startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * CGFloat(ratio),
        clockwise: true
    )
    ctx.addPath(arc)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let grad = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [gradFrom, gradTo] as CFArray,
        locations: [0, 1]
    )!
    ctx.setAlpha(ringAlpha)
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

let cx = CGFloat(size) / 2
// 精修后的渐变：更大跨度（亮冰 → 深钢蓝）
let gradFrom = CGColor(red: 0.72, green: 0.88, blue: 1.0, alpha: 1)
let gradTo = CGColor(red: 0.24, green: 0.47, blue: 0.69, alpha: 1)

// ── 默认图标（深色底，亦作 light appearance 的呈现）──
do {
    let ctx = makeContext()
    drawBackground(ctx)
    // 中心径向微光（加强）
    let glow = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [
            CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.13),
            CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0),
        ] as CFArray, locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: cx, y: cx), startRadius: 0,
        endCenter: CGPoint(x: cx, y: cx), endRadius: 400,
        options: []
    )
    // 外圈深度刻线（半径 +92，6% 冰蓝细线）
    ctx.setLineWidth(4)
    ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.06))
    let rim = CGMutablePath()
    rim.addArc(center: CGPoint(x: cx, y: cx), radius: 398, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.addPath(rim)
    ctx.strokePath()
    // 主环
    drawRing(
        ctx, cx: cx, cy: cx, radius: 300, lineWidth: 96, ratio: 0.72,
        trackAlpha: 0.2, gradFrom: gradFrom, gradTo: gradTo
    )
    writePNG(ctx, "\(outDir)/AppIcon.png")
}

// ── iOS 18 tinted 变体：单色环（去渐变去微光，纯冰蓝层次）──
do {
    let ctx = makeContext()
    drawBackground(ctx)
    let mono = CGColor(red: 0.72, green: 0.88, blue: 1.0, alpha: 1)
    drawRing(
        ctx, cx: cx, cy: cx, radius: 300, lineWidth: 96, ratio: 0.72,
        trackAlpha: 0.25, gradFrom: mono, gradTo: mono
    )
    writePNG(ctx, "\(outDir)/AppIcon-tinted.png")
}

print("ICON_FINAL_OK \(outDir)")
