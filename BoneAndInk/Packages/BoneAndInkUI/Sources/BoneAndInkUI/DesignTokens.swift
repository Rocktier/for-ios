import SwiftUI
import BoneAndInkCore

/// 品牌主 slogan：读古人所写，见古人所见。走 LocalizedStringKey，随界面语种本地化。
@MainActor public let bnInkSlogan: LocalizedStringKey = "Read the ancients. See what they saw."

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

    /// 朱砂实心按钮上的前景：宣纸昼用白字（5.95:1）；松烟夜 #E06B58 对白仅 3.27:1，
    /// 改用底色深字（5.67:1），`#E06B58` 只用于文字/图标。
    public var cinnabarButtonForeground: Color {
        appearance == .dark ? background : .white
    }
}

public extension BnInkTheme {

    /// 宣纸昼（默认）：温润古籍绢白卡片压在暖宣纸上，避免刺眼冷白。
    static let xuanPaper = BnInkTheme(
        id: "xuanPaper", name: "Xuan Paper", appearance: .light,
        background: Color(hex: 0xF7F3EA),
        card: Color(hex: 0xFCF9F2),
        hairline: Color(hex: 0xE2DACB),
        ink: Color(hex: 0x1C1B18),
        inkSecondary: Color(hex: 0x5B574F),
        cinnabar: Color(hex: 0xB23A2A),
        celadon: Color(hex: 0x2E6B62)
    )

    /// 松烟夜：橄榄绿灰的底色收暖到与月白文字同色相（H≈35°），避免冷暖对冲。
    static let midnightInk = BnInkTheme(
        id: "midnightInk", name: "Midnight Ink", appearance: .dark,
        background: Color(hex: 0x15130F),
        card: Color(hex: 0x211D18),
        hairline: Color(hex: 0x302A22),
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

/// `@AppStorage` 桥：存的是 `id`，读出未知值时回落宣纸昼而不是崩成 nil——
/// `resolved` 已经兜住，所以这里永不失败。
extension BnInkTheme: RawRepresentable {
    public init?(rawValue: String) {
        self = .resolved(rawValue)
    }

    public var rawValue: String { id }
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

// MARK: - 统一物理动效曲线（临界阻尼弹簧，告别生硬线性切换）

public enum BnInkMotion {
    /// 交互响应：迅捷、无多余弹跳。
    public static var snappy: Animation { .spring(response: 0.34, dampingFraction: 0.86) }
    /// 仪式感入场（换幕/归位）：带极轻微物理阻尼重量。
    public static var ritual: Animation { .spring(response: 0.46, dampingFraction: 0.78) }
}

// MARK: - 统一圆角三档（chip / card / hero）

public enum BnInkRadius {
    public static let chip: CGFloat = 10
    public static let card: CGFloat = 14
    public static let hero: CGFloat = 20
}

// MARK: - 宣纸微肌理与卡片实体光影

/// 程序化极淡宣纸纤维肌理（2% 透明度，静态确定性网格，零外部资源与帧率开销）。
public struct BnInkPaperGrain: View {
    @Environment(\.bnInkTheme) private var theme

    public init() {}

    public var body: some View {
        Canvas(opaque: false, rendersAsynchronously: true) { context, size in
            let step: CGFloat = 18
            let cols = Int(size.width / step) + 1
            let rows = Int(size.height / step) + 1
            let dotOpacity: Double = theme.appearance == .dark ? 0.025 : 0.022
            for r in 0..<rows {
                for c in 0..<cols {
                    let h = (r * 73856093) ^ (c * 19349663)
                    let dx = CGFloat(abs(h % 13))
                    let dy = CGFloat(abs((h / 13) % 13))
                    let w: CGFloat = (h & 3) == 0 ? 1.5 : 0.8
                    let rect = CGRect(x: CGFloat(c) * step + dx, y: CGFloat(r) * step + dy, width: w, height: 0.8)
                    context.fill(Path(rect), with: .color(theme.ink.opacity(dotOpacity)))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension View {
    /// 实体卡片表面：浅色带极淡暖弥散影，深色带顶部 0.5pt 微高光描边。
    func bnInkCardSurface(_ theme: BnInkTheme, cornerRadius: CGFloat = BnInkRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(theme.card, in: shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: theme.appearance == .dark
                            ? [Color.white.opacity(0.11), theme.hairline]
                            : [Color.white.opacity(0.75), theme.hairline],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
            )
            .shadow(
                color: theme.appearance == .dark ? .clear : theme.ink.opacity(0.045),
                radius: 10,
                x: 0,
                y: 4
            )
    }

    /// 无原生导航栏页面的顶部渐隐雾化遮罩，防止滚过状态栏时间下方产生穿模。
    func bnInkTopScrollFade(_ theme: BnInkTheme) -> some View {
        self.overlay(alignment: .top) {
            LinearGradient(
                colors: [theme.background, theme.background.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 22)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - 全库统一按压回弹（§2.3 铁律：PressScale(0.97) 弹簧）

public struct PressScaleButtonStyle: ButtonStyle {
    public var scale: CGFloat = 0.97

    public init(scale: CGFloat = 0.97) { self.scale = scale }

    public func makeBody(configuration: Configuration) -> some View {
        PressScaleBody(configuration: configuration, scale: scale)
    }

    /// ButtonStyle 本身不是 View、读不到环境；内嵌一层 View 才能响应 reduceMotion。
    private struct PressScaleBody: View {
        let configuration: ButtonStyleConfiguration
        let scale: CGFloat
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? scale : 1))
                .animation(
                    reduceMotion ? nil : BnInkMotion.snappy,
                    value: configuration.isPressed
                )
        }
    }
}

// MARK: - 米字格衬底（Glyph Stage / Hero 淡影用，0.08 透明度虚线）

public struct MiGridOverlay: View {
    @Environment(\.bnInkTheme) private var theme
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
            .stroke(theme.ink.opacity(opacity), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 空态构图提示（米字格 + 淡墨字 + 说明）

public struct BnInkEmptyHint: View {
    public let glyph: String
    public let message: LocalizedStringKey
    @Environment(\.bnInkTheme) private var theme

    public init(glyph: String, message: LocalizedStringKey) {
        self.glyph = glyph
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 14) {
            ZStack {
                MiGridOverlay(opacity: 0.12)
                Text(glyph)
                    .font(.system(size: 52, weight: .light, design: .serif))
                    .foregroundStyle(theme.ink.opacity(0.26))
            }
            .frame(width: 92, height: 92)
            .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
            .overlay(
                RoundedRectangle(cornerRadius: BnInkRadius.card)
                    .stroke(theme.hairline, lineWidth: 0.5)
            )
            .accessibilityHidden(true)
            Text(message)
                .font(.footnote)
                .foregroundStyle(theme.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}
