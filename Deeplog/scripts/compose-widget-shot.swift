// 把组件渲染图合成一张 App Store 用的展示图（1320×2868，6.9"）。
//
// 为什么这么做：1.2 主打桌面组件，但 App 内截图截不到桌面。真机没到位，
// 这里用 WidgetLayoutRenderTests 通过 ImageRenderer 真实渲出的 PNG 拼一张
// 「组件尺寸一览」，而不是伪造整个桌面（壁纸、Dock、其他 App 图标都是假的，
// 既容易造假也不符合这个产品克制的调性）。
//
// 组件内容是真的：与线上代码同一份 WidgetEntryView、同一套渲染路径。
// 假的只有背景渐变和标题文案——那部分本来就是营销版式。
//
// 用法：
//   swift scripts/compose-widget-shot.swift \
//     docs/widget-renders/round2 docs/asc/screenshots/12-widgets.png

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let canvasWidth: CGFloat = 1320
let canvasHeight: CGFloat = 2868

guard CommandLine.arguments.count >= 3 else {
    print("用法: swift compose-widget-shot.swift <组件图目录> <输出路径>")
    exit(2)
}
let sourceDir = CommandLine.arguments[1]
let outputPath = CommandLine.arguments[2]

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: Int(canvasWidth),
    height: Int(canvasHeight),
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    print("建 CGContext 失败")
    exit(1)
}

// 背景：midnight 主题的色系，顶部略亮，往下压深，和组件本身的底色连成一片
let topColor = CGColor(red: 0.086, green: 0.102, blue: 0.129, alpha: 1)
let bottomColor = CGColor(red: 0.027, green: 0.031, blue: 0.043, alpha: 1)
if let gradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [topColor, bottomColor] as CFArray,
    locations: [0, 1]
) {
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: canvasHeight),
        end: CGPoint(x: 0, y: 0),
        options: []
    )
}

/// 以「设计稿顶部距离」定位画文字，内部换算成 CoreGraphics 的左下原点。
func drawCenteredText(_ string: String, fontName: String, size: CGFloat, color: CGColor, top: CGFloat) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attributes = [
        kCTFontAttributeName: font,
        kCTForegroundColorAttributeName: color,
    ] as CFDictionary
    guard let attributed = CFAttributedStringCreate(nil, string as CFString, attributes) else { return }
    let line = CTLineCreateWithAttributedString(attributed)
    let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    let x = (canvasWidth - bounds.width) / 2 - bounds.origin.x
    let baselineFromTop = top + CTFontGetAscent(font)
    ctx.textPosition = CGPoint(x: x, y: canvasHeight - baselineFromTop)
    CTLineDraw(line, ctx)
}

/// 画一张圆角图：先用一个带阴影的圆角底板投出光影，再裁切贴图。
/// 顺序不能反——先 clip 再设阴影，阴影会被裁掉。
func drawRoundedPNG(_ path: String, top: CGFloat, radius: CGFloat) {
    guard
        let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else {
        print("读不到 \(path)")
        return
    }
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    let rect = CGRect(
        x: (canvasWidth - width) / 2,
        y: canvasHeight - top - height,
        width: width,
        height: height
    )
    let rounded = CGPath(
        roundedRect: rect,
        cornerWidth: radius,
        cornerHeight: radius,
        transform: nil
    )

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -18),
        blur: 48,
        color: CGColor(gray: 0, alpha: 0.55)
    )
    ctx.addPath(rounded)
    ctx.setFillColor(CGColor(red: 0.055, green: 0.067, blue: 0.086, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(rounded)
    ctx.clip()
    ctx.draw(image, in: rect)
    ctx.restoreGState()
}

drawCenteredText(
    "Now on your Home Screen",
    fontName: "HelveticaNeue-Bold",
    size: 84,
    color: CGColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1),
    top: 190
)
drawCenteredText(
    "Start a session without opening the app.",
    fontName: "HelveticaNeue",
    size: 44,
    color: CGColor(red: 0.541, green: 0.569, blue: 0.612, alpha: 1),
    top: 308
)

// 从上到下：中 → 大 → 小，宽到窄，视觉重心稳，也能一屏看完三种尺寸
drawRoundedPNG("\(sourceDir)/widget-medium.png", top: 470, radius: 66)
drawRoundedPNG("\(sourceDir)/widget-large.png", top: 1050, radius: 66)
drawRoundedPNG("\(sourceDir)/widget-small.png", top: 2266, radius: 66)

guard let output = ctx.makeImage() else {
    print("出图失败")
    exit(1)
}

let url = URL(fileURLWithPath: outputPath)
try? FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
guard let destination = CGImageDestinationCreateWithURL(
    url as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    print("无法写入 \(outputPath)")
    exit(1)
}
CGImageDestinationAddImage(destination, output, nil)
guard CGImageDestinationFinalize(destination) else {
    print("PNG 编码失败")
    exit(1)
}
print("已写入 \(outputPath)  \(Int(canvasWidth))×\(Int(canvasHeight))")
