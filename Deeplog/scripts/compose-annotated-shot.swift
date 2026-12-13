// 带注释说明的 App Store 宣传图（1320×2868，6.9"）。
//
// 与 compose-widget-shot.swift 的区别：那张是「组件尺寸一览」，这张在真实渲染图上
// 加引线与文字标注，把特性直接写出来——App Store 里效率类应用常见的做法。
//
// 合规边界（Apple App Review Guidelines 2.3.7）：
//   界面本身必须是真实渲染（这里用 ImageRenderer 渲出的同一份 WidgetEntryView），
//   注释、标题、高亮、引线属于营销包装，允许。
//   不做的事：不画 App 里不存在的界面，不用注释暗示不存在的功能。
//
// 用法：
//   swift scripts/compose-annotated-shot.swift <round2 图目录> <输出路径>

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let canvasWidth: CGFloat = 1320
let canvasHeight: CGFloat = 2868

guard CommandLine.arguments.count >= 3 else {
    print("用法: swift compose-annotated-shot.swift <图目录> <输出路径>")
    exit(2)
}
let sourceDir = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: Int(canvasWidth), height: Int(canvasHeight),
    bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { print("建 CGContext 失败"); exit(1) }

func cgY(_ top: CGFloat) -> CGFloat { canvasHeight - top }

// 背景渐变（midnight 色系）
let topColor = CGColor(red: 0.086, green: 0.102, blue: 0.129, alpha: 1)
let bottomColor = CGColor(red: 0.027, green: 0.031, blue: 0.043, alpha: 1)
if let g = CGGradient(colorsSpace: colorSpace, colors: [topColor, bottomColor] as CFArray, locations: [0, 1]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: canvasHeight), end: CGPoint(x: 0, y: 0), options: [])
}

let ink      = CGColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1)
let subink   = CGColor(red: 0.60,  green: 0.63,  blue: 0.68,  alpha: 1)
let accent   = CGColor(red: 0.31,  green: 0.65,  blue: 0.98,  alpha: 1)
let lineGray = CGColor(red: 0.42,  green: 0.46,  blue: 0.53,  alpha: 1)

func textWidth(_ string: String, fontName: String, size: CGFloat) -> CGFloat {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs = [kCTFontAttributeName: font] as CFDictionary
    guard let s = CFAttributedStringCreate(nil, string as CFString, attrs) else { return 0 }
    let line = CTLineCreateWithAttributedString(s)
    return CTLineGetBoundsWithOptions(line, .useOpticalBounds).width
}

/// left 定位文字。alignRight = true 时 left  interpretations 为右边界。
func drawText(_ string: String, fontName: String, size: CGFloat, color: CGColor,
              left: CGFloat, top: CGFloat, alignRight: Bool = false) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color] as CFDictionary
    guard let s = CFAttributedStringCreate(nil, string as CFString, attrs) else { return }
    let line = CTLineCreateWithAttributedString(s)
    let b = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    let x = (alignRight ? left - b.width : left) - b.origin.x
    ctx.textPosition = CGPoint(x: x, y: cgY(top) - CTFontGetAscent(font))
    CTLineDraw(line, ctx)
}

func drawCentered(_ string: String, fontName: String, size: CGFloat, color: CGColor, top: CGFloat) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color] as CFDictionary
    guard let s = CFAttributedStringCreate(nil, string as CFString, attrs) else { return }
    let line = CTLineCreateWithAttributedString(s)
    let b = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    ctx.textPosition = CGPoint(x: (canvasWidth - b.width) / 2 - b.origin.x,
                               y: cgY(top) - CTFontGetAscent(font))
    CTLineDraw(line, ctx)
}

/// 贴真实渲染 PNG，居中圆角 + 投影。返回贴图矩形（design 顶坐标）。
func drawPNG(_ name: String, top: CGFloat, radius: CGFloat, scale: CGFloat) -> CGRect? {
    guard
        let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(sourceDir)/\(name)") as CFURL, nil),
        let img = CGImageSourceCreateImageAtIndex(src, 0, nil)
    else { print("读不到 \(name)"); return nil }
    let w = CGFloat(img.width) * scale
    let h = CGFloat(img.height) * scale
    let rect = CGRect(x: (canvasWidth - w) / 2, y: cgY(top) - h, width: w, height: h)
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 44, color: CGColor(gray: 0, alpha: 0.5))
    ctx.addPath(path)
    ctx.setFillColor(CGColor(red: 0.055, green: 0.067, blue: 0.086, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    ctx.draw(img, in: rect)
    ctx.restoreGState()
    return rect
}

/// 引线：从组件边缘锚点出发，横向去到文字一侧；末端圆点落在锚点上。
func leader(from anchor: CGPoint, to endX: CGFloat) {
    ctx.saveGState()
    ctx.setStrokeColor(lineGray)
    ctx.setLineWidth(3)
    ctx.move(to: anchor)
    ctx.addLine(to: CGPoint(x: endX, y: anchor.y))
    ctx.strokePath()
    ctx.setFillColor(accent)
    ctx.fillEllipse(in: CGRect(x: anchor.x - 7, y: anchor.y - 7, width: 14, height: 14))
    ctx.restoreGState()
}

// ===== 标题区 =====
drawCentered("Your practice, at a glance", fontName: "HelveticaNeue-Bold", size: 78,
             color: ink, top: 165)
drawCentered("The same data. Right on your Home Screen.", fontName: "HelveticaNeue",
             size: 40, color: subink, top: 268)

// ===== 中号组件：scale 0.58 → 约 633×296，居中 x=343..977 =====
let mediumTop: CGFloat = 440
let medium = drawPNG("widget-medium.png", top: mediumTop, radius: 46, scale: 0.58)

if let m = medium {
    // 左侧注释（活在 x=48..300，与组件左缘 343 留 43pt 间隔）
    drawText("Today's hours", fontName: "HelveticaNeue-Bold", size: 30, color: ink,
             left: 48, top: mediumTop + 40)
    drawText("at a glance", fontName: "HelveticaNeue", size: 24, color: subink,
             left: 48, top: mediumTop + 78)
    leader(from: CGPoint(x: m.minX + 4, y: cgY(mediumTop + 120)), to: 300)

    // 右侧注释（右边界 1272，组件右缘 977 起留空间）
    drawText("Start a session", fontName: "HelveticaNeue-Bold", size: 30, color: ink,
             left: 1272, top: mediumTop + 40, alignRight: true)
    drawText("one tap away", fontName: "HelveticaNeue", size: 24, color: subink,
             left: 1272, top: mediumTop + 78, alignRight: true)
    leader(from: CGPoint(x: m.maxX - 4, y: cgY(mediumTop + 120)), to: 1020)
}

// ===== 小标题 =====
drawCentered("Small, medium, large", fontName: "HelveticaNeue-Bold", size: 50,
             color: ink, top: 880)

// ===== 大号组件：scale 0.50 → 约 546×573，居中 x=387..933 =====
let largeTop: CGFloat = 985
let large = drawPNG("widget-large.png", top: largeTop, radius: 50, scale: 0.50)

if let l = large {
    // 左侧：进度环
    drawText("Progress ring", fontName: "HelveticaNeue-Bold", size: 30, color: ink,
             left: 48, top: largeTop + 130)
    drawText("52 h of a 100 h goal", fontName: "HelveticaNeue", size: 24, color: subink,
             left: 48, top: largeTop + 168)
    leader(from: CGPoint(x: l.minX + 4, y: cgY(largeTop + 210)), to: 300)

    // 右侧：RECENT
    drawText("Recent sessions", fontName: "HelveticaNeue-Bold", size: 30, color: ink,
             left: 1272, top: largeTop + 430, alignRight: true)
    drawText("where the time went", fontName: "HelveticaNeue", size: 24, color: subink,
             left: 1272, top: largeTop + 468, alignRight: true)
    leader(from: CGPoint(x: l.maxX - 4, y: cgY(largeTop + 500)), to: 1020)
}

// ===== 底部：小号 scale 0.60 → 306×306，居中 x=507..813 =====
let smallTop: CGFloat = 2270
let small = drawPNG("widget-small.png", top: smallTop, radius: 44, scale: 0.60)
if small != nil {
    drawCentered("Fits anywhere. Reads the same data.", fontName: "HelveticaNeue",
                 size: 32, color: subink, top: smallTop + 340)
}

guard let output = ctx.makeImage() else { print("出图失败"); exit(1) }
let url = URL(fileURLWithPath: outputPath)
try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    print("无法写入 \(outputPath)"); exit(1)
}
CGImageDestinationAddImage(dest, output, nil)
guard CGImageDestinationFinalize(dest) else { print("PNG 编码失败"); exit(1) }
print("已写入 \(outputPath)  \(Int(canvasWidth))×\(Int(canvasHeight))")
