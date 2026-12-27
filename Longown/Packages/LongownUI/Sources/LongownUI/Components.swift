import SwiftUI
import ImageIO
#if canImport(UIKit)
import UIKit
#endif

/// Generated pack art from the app target's catalog. `nil` when the asset is
/// absent, so every caller keeps its original vector fallback.
public enum LongownArt {
    public static func image(_ name: String) -> Image? {
        #if canImport(UIKit)
        guard UIImage(named: name) != nil else { return nil }
        #endif
        return Image(name)
    }
}


/// Shared low-saturation card surface. Dark: 6% white; light: warm white
/// translucent above the canvas so cards read as elevated, never darker.
/// Bento 卡片统一加 0.5pt 发丝高光描边（顶部微光渐隐），无重阴影、无布局位移。
public struct CardSurface<Content: View>: View {
    @Environment(\.theme) private var theme
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var isDark: Bool { theme.appearance == .dark }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .padding(14)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: isDark
                            ? [theme.foreground.opacity(0.068), theme.foreground.opacity(0.048)]
                            : [Color.white.opacity(0.85), Color.white.opacity(0.72)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                shape.strokeBorder(
                    theme.foreground.opacity(isDark ? 0.09 : 0.08),
                    lineWidth: 0.5
                )
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.16 : 0.55),
                            Color.white.opacity(isDark ? 0.04 : 0.12),
                            Color.clear,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
                .allowsHitTesting(false)
            )
            .shadow(
                color: isDark ? .clear : theme.foreground.opacity(0.05),
                radius: 10,
                x: 0,
                y: 4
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

/// 线程安全的缩略图解码缓存：使用 `CGImageSourceCreateThumbnailAtIndex` 降采样，
/// 彻底消灭滚动列表时在主线程反复解码 1200px 原图导致的帧率抖动。
public final class PhotoThumbnailCache: @unchecked Sendable {
    public static let shared = PhotoThumbnailCache()
    private let cache: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>()
        c.countLimit = 120
        return c
    }()

    public func cachedImage(for data: Data, maxPixelSize: Int) -> CGImage? {
        cache.object(forKey: Self.key(for: data, maxPixelSize: maxPixelSize))
    }

    public func decodeThumbnail(data: Data, maxPixelSize: Int) -> CGImage? {
        let cacheKey = Self.key(for: data, maxPixelSize: maxPixelSize)
        if let hit = cache.object(forKey: cacheKey) { return hit }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelSize),
        ]
        guard let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        cache.setObject(thumb, forKey: cacheKey)
        return thumb
    }

    private static func key(for data: Data, maxPixelSize: Int) -> NSString {
        // 用字节数 + 首尾样本做极轻指纹，避免大 Data 整块 hash 卡顿
        let head = data.prefix(16).reduce(0) { ($0 &* 31) &+ Int($1) }
        let tail = data.suffix(16).reduce(0) { ($0 &* 31) &+ Int($1) }
        return "\(data.count)-\(head)-\(tail)-\(maxPixelSize)" as NSString
    }
}

/// Photo thumbnail or initial badge. Decodes asynchronously at 200px thumbnail size
/// for scrolling lists, with optional synchronous decode for `ImageRenderer` posters.
public struct ItemThumb: View {
    private let data: Data?
    private let name: String
    private let accent: Color
    private let artworkName: String?
    private let textColor: Color?
    private let synchronous: Bool
    @State private var decoded: CGImage?

    public init(
        data: Data?,
        name: String,
        accent: Color,
        artworkName: String? = nil,
        textColor: Color? = nil,
        synchronous: Bool = false
    ) {
        self.data = data
        self.name = name
        self.accent = accent
        self.artworkName = artworkName
        self.textColor = textColor
        self.synchronous = synchronous
    }

    private var activeImage: CGImage? {
        guard let data else { return nil }
        if let hit = PhotoThumbnailCache.shared.cachedImage(for: data, maxPixelSize: 200) {
            return hit
        }
        if synchronous {
            return PhotoThumbnailCache.shared.decodeThumbnail(data: data, maxPixelSize: 200)
        }
        return decoded
    }

    public var body: some View {
        Group {
            if let cgImage = activeImage {
                Image(decorative: cgImage, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else if let artworkName, let art = LongownArt.image(artworkName) {
                art.resizable().scaledToFill()
            } else {
                ZStack {
                    accent.opacity(0.22)
                    Text(String(name.prefix(1)).uppercased())
                        .font(.title2.weight(.bold))
                        .foregroundStyle(textColor ?? accent)
                }
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
        .task(id: data?.count ?? 0) {
            guard !synchronous, let data else { return }
            if let hit = PhotoThumbnailCache.shared.cachedImage(for: data, maxPixelSize: 200) {
                decoded = hit
                return
            }
            let result = await Task.detached(priority: .utility) {
                PhotoThumbnailCache.shared.decodeThumbnail(data: data, maxPixelSize: 200)
            }.value
            if !Task.isCancelled {
                decoded = result
            }
        }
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
                .stroke(accent, style: StrokeStyle(lineWidth: underOneDollar ? 3 : 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

/// Read-only coffee-equivalent estimate.
///
/// 杯价跟着用户的币种走：写死 `$4.00` 时，日元用户看到的「4 杯咖啡」其实是
/// 4 杯 × 400 日元的尺度，卡片直接把等价物说错。这里按币种给一杯普通咖啡的
/// 本地近似价——是刻意取整的体感尺度（界面明写 Estimate），不是行情数据。
public enum CoffeeEquivalent {
    /// 一杯普通咖啡在该币种下的近似本地价（以该币种金额计）。
    /// 键与 `SettingsView` 的币种表一致；表外用 USD 兜底。
    public static let cupPriceByCurrency: [String: Double] = [
        "USD": 4.00, "EUR": 3.20, "GBP": 3.00, "JPY": 420, "KRW": 4_500,
        "CNY": 20, "HKD": 30, "TWD": 60, "SGD": 5.50, "AUD": 5.00,
        "CAD": 4.50, "VND": 40_000, "THB": 70, "MYR": 8, "IDR": 18_000,
        "BRL": 10, "MXN": 75, "AED": 15, "SAR": 12, "CHF": 5.00,
        "SEK": 45, "NOK": 50, "DKK": 35, "PLN": 18, "TRY": 120, "ZAR": 70,
    ]

    public static func cupPrice(currencyCode: String) -> Double {
        cupPriceByCurrency[currencyCode.uppercased()] ?? cupPriceByCurrency["USD"]!
    }

    public static func cups(dailyCost: Double, currencyCode: String) -> Double {
        max(0, dailyCost) / cupPrice(currencyCode: currencyCode)
    }

    public static func text(dailyCost: Double, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        let amount = formatter.string(from: NSNumber(value: cups(dailyCost: dailyCost, currencyCode: currencyCode)))
            ?? String(format: "%.1f", cups(dailyCost: dailyCost, currencyCode: currencyCode))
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


/// Scale/opacity press feedback for custom card-row buttons (replaces bare `.plain`).
public struct TactilePressButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        TactilePressBody(configuration: configuration)
    }

    private struct TactilePressBody: View {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        let configuration: Configuration

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .opacity(configuration.isPressed ? 0.9 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }
}
