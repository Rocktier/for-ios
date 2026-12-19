import SwiftUI
import UIKit
import CoreText
import BoneAndInkCore
import BoneAndInkUI

/// 把字形画到米字格方舞台。三档一律优先字库真字形（甲骨 Oracular / 篆 ShuowenSeal /
/// 楷 BnInkKai）；手绘 SVG 只在结构插值时出现——形变动画必须拿矢量才能逐帧插。
struct GlyphPathCanvas: View {
    let stage: GlyphStage?
    var pathOverride: String? = nil
    var fallback: String = ""
    var lineWidth: CGFloat = 1.6
    var fontName: String? = nil
    var fontText: String? = nil
    var preferFont: Bool = false

    var body: some View {
        GeometryReader { geo in
            let box = Self.viewBox(from: stage?.svgViewBox)
            let sx = geo.size.width / box.width
            let sy = geo.size.height / box.height
            ZStack {
                MiGridOverlay()
                if let morphing = pathOverride {
                    GlyphPathRenderer.build(morphing)
                        .stroke(Color.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                        .scaleEffect(x: sx, y: sy, anchor: .topLeading)
                } else if preferFont, let fontName, let glyphText = fontText ?? Optional(fallback), !glyphText.isEmpty, Self.fontSupports(fontName, glyphText) {
                    Text(glyphText)
                        .font(.custom(fontName, size: min(geo.size.width, geo.size.height) * 0.74))
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(.primary)
                } else if let pathString = stage?.svgPath {
                    GlyphPathRenderer.build(pathString)
                        .stroke(Color.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                        .scaleEffect(x: sx, y: sy, anchor: .topLeading)
                } else if !fallback.isEmpty {
                    Text(fallback)
                        .font(.system(size: min(geo.size.width, geo.size.height) * 0.62))
                        .foregroundStyle(.primary)
                }
            }
        }
    }

    private static func fontSupports(_ name: String, _ text: String) -> Bool {
        guard let font = BoneFontRegistrar.makeFont(name, size: 16) else { return false }
        // String 原生存储是 UTF-8，utf16 视图必须转码，withContiguousStorageIfAvailable 恒为 nil
        // （连 "A" 都拿不到指针）——用它判定会让字库分支变成死代码，三档全画成 SVG 线稿。
        let units = Array(text.utf16)
        guard !units.isEmpty else { return false }
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count) else { return false }
        return !glyphs.contains(0)
    }

    private static func viewBox(from raw: String?) -> (width: CGFloat, height: CGFloat) {
        let parts = (raw ?? "0 0 100 100")
            .split(whereSeparator: { $0 == " " || $0 == "," })
            .compactMap { Double($0) }
        guard parts.count >= 4, parts[2] > 0, parts[3] > 0 else { return (100, 100) }
        return (CGFloat(parts[2]), CGFloat(parts[3]))
    }
}

/// 极简 SVG path → SwiftUI Path。支持 M/L/H/V/C/Q/A/Z；弧线以直线近似，
/// 绝不伪造拓扑——字库里带 A 的甲骨文多为主导圆轮廓，近似后仍可辨识。
enum GlyphPathRenderer {
    static func build(_ source: String) -> Path {
        var path = Path()
        var current = CGPoint.zero
        for command in GlyphInterpolation.parse(source) {
            let v = command.values
            switch command.letter {
            case "M":
                guard v.count >= 2 else { continue }
                current = CGPoint(x: v[0], y: v[1]); path.move(to: current)
            case "L":
                guard v.count >= 2 else { continue }
                current = CGPoint(x: v[0], y: v[1]); path.addLine(to: current)
            case "H":
                guard let x = v.first else { continue }
                current = CGPoint(x: x, y: current.y); path.addLine(to: current)
            case "V":
                guard let y = v.first else { continue }
                current = CGPoint(x: current.x, y: y); path.addLine(to: current)
            case "C":
                guard v.count >= 6 else { continue }
                let c1 = CGPoint(x: v[0], y: v[1])
                let c2 = CGPoint(x: v[2], y: v[3])
                current = CGPoint(x: v[4], y: v[5])
                path.addCurve(to: current, control1: c1, control2: c2)
            case "Q":
                guard v.count >= 4 else { continue }
                let control = CGPoint(x: v[0], y: v[1])
                current = CGPoint(x: v[2], y: v[3])
                path.addQuadCurve(to: current, control: control)
            case "A", "S", "T":
                guard v.count >= 2 else { continue }
                current = CGPoint(x: v[v.count - 2], y: v[v.count - 1])
                path.addLine(to: current)
            case "Z", "z":
                path.closeSubpath()
            default:
                break
            }
        }
        return path
    }
}
