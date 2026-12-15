/// 品牌主 slogan：读古人所写，见古人所见。
public let bnInkSlogan = "Read the ancients. See what they saw."

import SwiftUI
import BoneAndInkCore

// MARK: - 宣纸昼 / 松烟夜（§2.1 Token，色值即合同）

/// 宣纸昼 Warm Xuan Paper Light：暖宣纸底 + 徽墨主字 + 朱砂印泥 + 远山青瓷。
public struct BnInkTheme: Identifiable, Sendable, Equatable, Hashable {
    public enum Appearance: String, Sendable { case light, dark }

    public let id: String
    public let name: String
    public let appearance: Appearance
    public let background: Color      // 宣纸底 / 松烟黑底
    public let card: Color            // 淡绢卡面 / 乌木卡面
    public let hairline: Color        // 0.5pt 细描边
    public let ink: Color             // 主字（徽墨 / 月白）
    public let inkSecondary: Color    // 次级文字
    public let cinnabar: Color        // 朱砂印泥 / 淡朱砂（唯一强调色）
    public let celadon: Color         // 远山青瓷 / 青瓷辅助

    public init(
        id: String, name: String, appearance: Appearance,
        background: Color, card: Color, hairline: Color,
        ink: Color, inkSecondary: Color, cinnabar: Color, celadon: Color
    ) {
        self.id = id
        self.name = name
        self.appearance = appearance
        self.background = background
        self.card = card
        self.hairline = hairline
        self.ink = ink
        self.inkSecondary = inkSecondary
        self.cinnabar = cinnabar
        self.celadon = celadon
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(appearance.rawValue)
    }
}

public extension BnInkTheme {

    /// 宣纸昼（默认）。
    static let xuanPaper = BnInkTheme(
        id: "xuanPaper", name: "Xuan Paper", appearance: .light,
        background: Color(hex: 0xF7F3EA),
        card: Color(hex: 0xFFFFFF),
        hairline: Color(hex: 0xE2DACB),
        ink: Color(hex: 0x1C1B18),
        inkSecondary: Color(hex: 0x5B574F),
        cinnabar: Color(hex: 0xB23A2A),
        celadon: Color(hex: 0x2E6B62)
    )

    /// 松烟夜。
    static let midnightInk = BnInkTheme(
        id: "midnightInk", name: "Midnight Ink", appearance: .dark,
        background: Color(hex: 0x111210),
        card: Color(hex: 0x1B1C19),
        hairline: Color(hex: 0x2A2B26),
        ink: Color(hex: 0xF2EFE9),
        inkSecondary: Color(hex: 0xA7A298),
        cinnabar: Color(hex: 0xE06B58),
        celadon: Color(hex: 0x5FC8BD)
    )

    static let all: [BnInkTheme] = [.xuanPaper, .midnightInk]

    /// 容错解析（存储值未知回落宣纸昼）。
    static func resolved(_ key: String) -> BnInkTheme {
        all.first { $0.id == key } ?? .xuanPaper
    }
}

public extension Color {
    /// 0xRRGGBB 构造。
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - 主题环境

private struct BnInkThemeKey: EnvironmentKey {
    static let defaultValue: BnInkTheme = .xuanPaper
}

public extension EnvironmentValues {
    var bnInkTheme: BnInkTheme {
        get { self[BnInkThemeKey.self] }
        set { self[BnInkThemeKey.self] = newValue }
    }
}

// MARK: - 全呈现边界统一注入（继承 Rocktier iOS 矩阵铁律：防 Sheet 深底黑字）

public extension View {
    /// 每个 sheet / fullScreenCover 根都必须显式套用，禁止逐页硬编码颜色。
    /// `followSystem = true` 时不覆盖系统深浅模式，仅注入主题环境。
    @ViewBuilder
    func applyTheme(_ theme: BnInkTheme, followSystem: Bool = false) -> some View {
        if followSystem {
            self.environment(\.bnInkTheme, theme)
                .background(theme.background.ignoresSafeArea())
        } else {
            self.environment(\.bnInkTheme, theme)
                .environment(\.colorScheme, theme.appearance == .dark ? .dark : .light)
                .background(theme.background.ignoresSafeArea())
        }
    }
}

// MARK: - 全库统一按压回弹（§2.3 铁律：PressScale(0.97) 弹簧）

public struct PressScaleButtonStyle: ButtonStyle {
    public var scale: CGFloat = 0.97

    public init(scale: CGFloat = 0.97) { self.scale = scale }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - 米字格衬底（Glyph Stage / Hero 淡影用，0.08 透明度虚线）

public struct MiGridOverlay: View {
    public var opacity: Double = 0.08

    public init(opacity: Double = 0.08) { self.opacity = opacity }

    public var body: some View {
        GeometryReader { geo in
            let s = geo.size
            Path { p in
                p.move(to: CGPoint(x: s.width / 2, y: 0))
                p.addLine(to: CGPoint(x: s.width / 2, y: s.height))
                p.move(to: CGPoint(x: 0, y: s.height / 2))
                p.addLine(to: CGPoint(x: s.width, y: s.height / 2))
                p.move(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: s.width, y: s.height))
                p.move(to: CGPoint(x: s.width, y: 0))
                p.addLine(to: CGPoint(x: 0, y: s.height))
            }
            .stroke(Color.primary.opacity(opacity), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .allowsHitTesting(false)
    }
}
