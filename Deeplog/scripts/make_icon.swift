// Deeplog App Icon 生成脚本：深炭底 + 冰蓝进度环（72%，12 点钟起点，圆帽）
// 运行：swift scripts/make_icon.swift <输出png路径>
// CLT 环境即可运行（CoreGraphics + ImageIO），无需完整 Xcode。

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppIcon.png"

guard let ctx = CGContext(
    data: nil,
    width: size, height: size,
    bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Failed to create CGContext")
}

// 深炭黑底
ctx.setFillColor(CGColor(red: 0.078, green: 0.078, blue: 0.078, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

let center = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
let radius: CGFloat = 300
let lineWidth: CGFloat = 92

// 轨道（低透明冰蓝）
ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 0.22))
ctx.setLineWidth(lineWidth)
ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()

// 进度弧（72%，从 12 点钟顺时针，圆帽）
ctx.setStrokeColor(CGColor(red: 0.62, green: 0.83, blue: 0.95, alpha: 1))
ctx.setLineCap(.round)
ctx.addArc(
    center: center, radius: radius,
    startAngle: .pi / 2,
    endAngle: .pi / 2 - .pi * 2 * 0.72,
    clockwise: true
)
ctx.strokePath()

guard let image = ctx.makeImage() else {
    fatalError("Failed to make image")
}

let url = URL(fileURLWithPath: outputPath) as CFURL
guard let dest = CGImageDestinationCreateWithURL(
    url, UTType.png.identifier as CFString, 1, nil
) else {
    fatalError("Failed to create destination")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else {
    fatalError("Failed to write PNG")
}
print("ICON_OK \(outputPath)")
