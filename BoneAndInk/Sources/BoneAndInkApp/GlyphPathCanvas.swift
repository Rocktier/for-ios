import SwiftUI
import UIKit
import CoreText
import BoneAndInkCore
import BoneAndInkUI

/// 把标准化 SVG path 画到米字格方舞台。结构不一致的形变由上层给 pathOverride。
struct GlyphPathCanvas: View {
    let stage: GlyphStage?
    var pathOverride: String? = nil
    var fallback: String = ""
    var lineWidth: CGFloat = 1.6
    /// 甲骨/篆书阶段优先用打包的 Oracular / Shuowen Seal 字体，缺字时回退系统楷体或矢量 path。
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
                if preferFont, let fontName, let glyphText = fontText ?? Optional(fallback), !glyphText.isEmpty, Self.fontSupports(fontName, glyphText) {
                    Text(glyphText)
                        .font(.custom(fontName, size: min(geo.size.width, geo.size.height) * 0.74))
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(.primary)
                } else if let pathString = pathOverride ?? stage?.svgPath {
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
        guard let font = UIFont(name: name, size: 16) ?? UIFont(name: name + "-Regular", size: 16) else { return false }
        return text.utf16.withContiguousStorageIfAvailable { buffer in
            guard let base = buffer.baseAddress else { return false }
            var glyphs = [CGGlyph](repeating: 0, count: buffer.count)
            let ok = CTFontGetGlyphsForCharacters(font as CTFont, base, &glyphs, buffer.count)
            return ok && !glyphs.contains(0)
        } ?? false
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
