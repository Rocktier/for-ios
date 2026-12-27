// md4ai App Icon — clean paper sheet + proofed table + green pass seal.
// Run: swift MD4AI/scripts/make_icon.swift <output-dir>
// Output: AppIcon-1024.png (opaque, no alpha)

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
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let S = CGFloat(size)

// Top-down design coordinates: (0,0) is top-left on screen
ctx.translateBy(x: 0, y: S)
ctx.scaleBy(x: 1, y: -1)
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func fillRounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ c: CGColor) {
    ctx.setFillColor(c)
    ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil))
    ctx.fillPath()
}

// Background: steel-blue desk, top-left light to bottom-right deep
let bg = CGGradient(
    colorsSpace: space,
    colors: [color(0x3468AB), color(0x1B3557)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(bg, start: p(0, 0), end: p(S, S), options: [])

// Subtle proof-line texture
ctx.saveGState()
ctx.setStrokeColor(color(0xFFFFFF, alpha: 0.055))
ctx.setLineWidth(10)
ctx.setLineCap(.round)
for i in 0..<5 {
    let y = 120 + CGFloat(i) * 190
    ctx.move(to: p(-40, y))
    ctx.addLine(to: p(S + 40, y - 260))
}
ctx.strokePath()
ctx.restoreGState()

// Paper sheet
let left: CGFloat = 244, top: CGFloat = 142, right: CGFloat = 780, bottom: CGFloat = 882
let sheetW = right - left, sheetH = bottom - top, corner: CGFloat = 64, fold: CGFloat = 150

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 30), blur: 70, color: color(0x08121F, alpha: 0.45))
fillRounded(left, top, sheetW, sheetH, corner, color(0xF7F9FB))
ctx.restoreGState()

// Folded top-right corner (dog-ear)
ctx.saveGState()
ctx.move(to: p(right - fold, top))
ctx.addLine(to: p(right, top))
ctx.addLine(to: p(right, top + fold))
ctx.closePath()
ctx.setFillColor(color(0xCDDAE9))
ctx.fillPath()
ctx.restoreGState()

// Heading block on paper
fillRounded(318, 360, 236, 36, 18, color(0x16202B))
fillRounded(318, 420, 320, 18, 9, color(0x9AA8B9))
fillRounded(318, 452, 240, 18, 9, color(0xC3CEDC))

// Clean GFM table: steel-blue header + three tidy rows
let tableX: CGFloat = 318, tableY: CGFloat = 512, tableW: CGFloat = 388
let headerH: CGFloat = 68, rowH: CGFloat = 72
let cols: [CGFloat] = [168, 118, 102]

fillRounded(tableX, tableY, tableW, headerH, 18, color(0x2B5B9E))
fillRounded(tableX + 22, tableY + 26, 84, 16, 8, color(0xFFFFFF, alpha: 0.92))
fillRounded(tableX + cols[0] + 8, tableY + 26, 58, 16, 8, color(0xFFFFFF, alpha: 0.92))
fillRounded(tableX + cols[0] + cols[1] + 8, tableY + 26, 66, 16, 8, color(0xFFFFFF, alpha: 0.92))

for row in 0..<3 {
    let y = tableY + headerH + CGFloat(row) * rowH
    ctx.setFillColor(row % 2 == 0 ? color(0xFFFFFF) : color(0xEDF1F6))
    ctx.fill(CGRect(x: tableX, y: y, width: tableW, height: rowH))
    ctx.setFillColor(color(0xDCE2E9))
    ctx.fill(CGRect(x: tableX, y: y + rowH - 3, width: tableW, height: 3))
    fillRounded(tableX + 22, y + 28, 104 - CGFloat(row % 2) * 12, 15, 7.5, color(0x34455A))
    fillRounded(tableX + cols[0] + 8, y + 28, 62, 15, 7.5, color(0x34455A))
    fillRounded(tableX + cols[0] + cols[1] + 8, y + 28, 56, 15, 7.5, color(0x2E6B4E))
}
ctx.setStrokeColor(color(0xD2DBE6))
ctx.setLineWidth(6)
ctx.addPath(CGPath(roundedRect: CGRect(x: tableX, y: tableY, width: tableW, height: headerH + rowH * 3), cornerWidth: 18, cornerHeight: 18, transform: nil))
ctx.strokePath()

// Green proof seal (A1-A7 pass): circle with white check
let sealCenter = p(736, 800)
let sealR: CGFloat = 104
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 16), blur: 34, color: color(0x08121F, alpha: 0.35))
ctx.setFillColor(color(0x2E6B4E))
ctx.addArc(center: sealCenter, radius: sealR, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
ctx.fillPath()
ctx.restoreGState()
ctx.setStrokeColor(color(0xF7F9FB, alpha: 0.92))
ctx.setLineWidth(16)
ctx.addArc(center: sealCenter, radius: sealR - 27, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
ctx.strokePath()
ctx.setStrokeColor(color(0xFFFFFF))
ctx.setLineWidth(36)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: p(690, 800))
ctx.addLine(to: p(724, 834))
ctx.addLine(to: p(786, 768))
ctx.strokePath()

// Write opaque PNG
let image = ctx.makeImage()!
let url = URL(fileURLWithPath: outDir).appendingPathComponent("AppIcon-1024.png")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("failed to write icon") }
print("wrote \(url.path)")
