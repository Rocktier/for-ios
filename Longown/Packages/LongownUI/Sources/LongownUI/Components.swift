import SwiftUI
import ImageIO

/// Shared low-saturation card surface. Dark: 6% white; light: 4% black.
public struct CardSurface<Content: View>: View {
    @Environment(\.theme) private var theme
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.appearance == .dark
                          ? Color.white.opacity(0.06)
                          : Color.black.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.foreground.opacity(0.08), lineWidth: 1)
            )
    }
}

public struct SectionTitle: View {
    private let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .kerning(1.2)
    }
}

/// Photo thumbnail or initial badge. Never decodes an uncompressed original.
public struct ItemThumb: View {
    private let data: Data?
    private let name: String
    private let accent: Color

    public init(data: Data?, name: String, accent: Color) {
        self.data = data
        self.name = name
        self.accent = accent
    }

    private var cgImage: CGImage? {
        guard let data else { return nil }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    public var body: some View {
        Group {
            if let cgImage {
                Image(decorative: cgImage, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    accent.opacity(0.22)
                    Text(String(name.prefix(1)).uppercased())
                        .font(.title2.weight(.bold))
                        .foregroundStyle(accent)
                }
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// 首页卡片右侧 18pt 养成刻度环：向下一里程碑推进；跌破 $1/day 时整环点亮微光。
public struct MilestoneMiniRing: View {
    let progress: Double
    let underOneDollar: Bool
    let accent: Color

    public init(progress: Double, underOneDollar: Bool, accent: Color) {
        self.progress = progress
        self.underOneDollar = underOneDollar
        self.accent = accent
    }

    private var clamped: Double { min(max(progress, 0), 1) }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.18), lineWidth: 2)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 18, height: 18)
        .shadow(
            color: underOneDollar ? Color(red: 0.62, green: 0.83, blue: 0.95).opacity(0.7) : .clear,
            radius: 4
        )
        .accessibilityHidden(true)
    }
}

/// Read-only coffee equivalent estimate. Fixed reference price: $4.00 per cup.
public enum CoffeeEquivalent {
    public static let referencePrice: Double = 4.0

    public static func cups(dailyCost: Double) -> Double {
        max(0, dailyCost) / referencePrice
    }

    public static func text(dailyCost: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        let amount = formatter.string(from: NSNumber(value: cups(dailyCost: dailyCost)))
            ?? String(format: "%.1f", cups(dailyCost: dailyCost))
        return String(format: String(localized: "≈ %@ cups of coffee / day"), amount)
    }
}

/// 锯齿小票轮廓：底部三角齿，顶部平口（吊牌打孔由调用方叠）。
public struct ReceiptShape: Shape {
    var teeth: Int = 10
    var toothDepth: CGFloat = 7

    public init(teeth: Int = 10, toothDepth: CGFloat = 7) {
        self.teeth = teeth
        self.toothDepth = toothDepth
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let baseline = rect.maxY - toothDepth
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: baseline))
        let step = rect.width / CGFloat(max(1, teeth))
        var x = rect.maxX
        var up = false
        for _ in 0..<teeth {
            x -= step
            path.addLine(to: CGPoint(x: x, y: up ? rect.maxY : baseline))
            up.toggle()
        }
        path.addLine(to: CGPoint(x: rect.minX, y: baseline))
        path.closeSubpath()
        return path
    }
}
