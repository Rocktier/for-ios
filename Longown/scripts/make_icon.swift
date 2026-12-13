// Longown 第一性原理 App Icon（Cost ÷ Time 衰减曲线 → 字母 L 变体）
// 运行：swift scripts/make_icon.swift <输出目录>
// 产出：AppIcon-1024.png

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let size = 1024

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let ctx = CGContext(
    data: nil, width: size, height: size,
    bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

// 设计坐标以左上为原点，转成 CoreGraphics 左下原点
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x, y: CGFloat(size) - y)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
var gradient: CGGradient

// 背景：Blue Hour 深海夜蓝，左上 → 右下
gradient = CGGradient(
    colorsSpace: space,
    colors: [color(0x0E1116), color(0x161E29)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(
    gradient,
    start: p(0, 0),
    end: p(CGFloat(size), CGFloat(size)),
    options: []
)

// 水平基准线：14% 冰蓝
ctx.setStrokeColor(color(0x9ED4F2, alpha: 0.14))
ctx.setLineWidth(6)
ctx.setLineCap(.round)
ctx.move(to: p(180, 780))
ctx.addLine(to: p(844, 780))
ctx.strokePath()

// 衰减曲线：Day 1 高点 → 渐近贴平地平线
let curve = CGMutablePath()
curve.move(to: p(270, 250))
curve.addCurve(
    to: p(760, 740),
    control1: p(300, 560),
    control2: p(540, 740)
)

// 沿曲线方向的冰蓝 → 冰白渐变
ctx.saveGState()
ctx.addPath(curve)
ctx.setLineWidth(52)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.replacePathWithStrokedPath()
ctx.clip()
gradient = CGGradient(
    colorsSpace: space,
    colors: [color(0x9ED4F2), color(0xD8EFFC)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(
    gradient,
    start: p(270, 250),
    end: p(760, 740),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)
ctx.restoreGState()

// 末端高光圆点：22px 白点 + 柔和径向光晕
let tip = p(760, 740)
gradient = CGGradient(
    colorsSpace: space,
    colors: [color(0xFFFFFF, alpha: 0.55), color(0xFFFFFF, alpha: 0)] as CFArray,
    locations: [0, 1]
)!
ctx.drawRadialGradient(
    gradient,
    startCenter: tip, startRadius: 0,
    endCenter: tip, endRadius: 64,
    options: []
)
ctx.setFillColor(color(0xFFFFFF))
ctx.fillEllipse(in: CGRect(x: tip.x - 11, y: tip.y - 11, width: 22, height: 22))

let image = ctx.makeImage()!
let url = URL(fileURLWithPath: outDir).appendingPathComponent("AppIcon-1024.png")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(url.path)")