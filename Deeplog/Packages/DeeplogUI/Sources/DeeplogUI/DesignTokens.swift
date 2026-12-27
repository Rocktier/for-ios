import SwiftUI

// MARK: - Theme（iPhone 配色主题目录）

/// 应用主题。2020–2024 iPhone 配色同源：每款 = 底色外观（light/dark）+ 低饱和强调色。
/// 约束（HIG Color）：
/// - 强调色全部低饱和；大底色仅带 2–4% 的色相倾向，避免高饱和铺满屏幕
/// - 所有 accent 亮度均适配深色按钮文字（buttonText 统一近黑，对比 ≥4.5:1）
/// - 次级文字用 foreground + opacity（0.6 / 0.4），不引入额外灰色
public struct Theme: Identifiable, Sendable, Equatable {
    public enum Appearance: String, Sendable {
        case light
        case dark
    }

    public let id: String
    /// 用户可见名（诗意命名）；与 Apple 配色营销名的对照见各行注释。
    public let name: String
    public let appearance: Appearance
    public let background: Color
    public let accent: Color
    public let foreground: Color
    /// 强调色底按钮上的文字颜色（当前目录全部近黑）。
    public var buttonText: Color { Color(red: 0.08, green: 0.08, blue: 0.08) }
    /// 作为文字/图标前景的强调色：浅色主题用压深版保证相对 background ≥ 5.8:1，深色主题沿用 accent。
    public var accentText: Color {
        switch id {
        case "starlight":   return Color(red: 0.44, green: 0.35, blue: 0.19)
        case "pink":        return Color(red: 0.55, green: 0.29, blue: 0.25)
        case "green":       return Color(red: 0.26, green: 0.40, blue: 0.26)
        case "sierraBlue":  return Color(red: 0.18, green: 0.34, blue: 0.48)
        default:            return accent
        }
    }

    public init(
        id: String,
        name: String,
        appearance: Appearance,
        background: Color,
        accent: Color,
        foreground: Color
    ) {
        self.id = id
        self.name = name
        self.appearance = appearance
        self.background = background
        self.accent = accent
        self.foreground = foreground
    }

    // MARK: 主题目录（浅色 4 + 深色 4）

    /// iPhone 13/14 Starlight：暖米白底 + 低饱和暖金
    public static let starlight = Theme(
        id: "starlight", name: "Lamplight", appearance: .light,
        background: Color(red: 0.965, green: 0.957, blue: 0.937),
        accent: Color(red: 0.659, green: 0.561, blue: 0.361),
        foreground: Color(red: 0.11, green: 0.10, blue: 0.09)
    )

    /// iPhone 15 Pink：暖粉白底 + 低饱和玫瑰
    public static let pink = Theme(
        id: "pink", name: "First Blush", appearance: .light,
        background: Color(red: 0.973, green: 0.945, blue: 0.937),
        accent: Color(red: 0.847, green: 0.604, blue: 0.557),
        foreground: Color(red: 0.12, green: 0.10, blue: 0.10)
    )

    /// iPhone 13 Green：米白底 + 鼠尾草绿（原 sage 档，视觉连续）
    public static let green = Theme(
        id: "green", name: "Sage", appearance: .light,
        background: Color(red: 0.96, green: 0.95, blue: 0.92),
        accent: Color(red: 0.55, green: 0.68, blue: 0.55),
        foreground: Color(red: 0.15, green: 0.15, blue: 0.15)
    )

    /// iPhone 13 Pro Sierra Blue：冷白底 + 低饱和蓝
    public static let sierraBlue = Theme(
        id: "sierraBlue", name: "Dawn", appearance: .light,
        background: Color(red: 0.941, green: 0.957, blue: 0.969),
        accent: Color(red: 0.498, green: 0.651, blue: 0.788),
        foreground: Color(red: 0.10, green: 0.12, blue: 0.13)
    )

    /// iPhone 13/14 Midnight：蓝调炭黑底 + 冰蓝（原 glacier 档，视觉连续）
    public static let midnight = Theme(
        id: "midnight", name: "Blue Hour", appearance: .dark,
        background: Color(red: 0.055, green: 0.067, blue: 0.086),
        accent: Color(red: 0.62, green: 0.83, blue: 0.95),
        foreground: Color(red: 0.96, green: 0.96, blue: 0.96)
    )

    /// iPhone 14 Pro Deep Purple：紫调深黑底 + 低饱和紫
    public static let deepPurple = Theme(
        id: "deepPurple", name: "Nocturne", appearance: .dark,
        background: Color(red: 0.078, green: 0.063, blue: 0.102),
        accent: Color(red: 0.651, green: 0.576, blue: 0.784),
        foreground: Color(red: 0.96, green: 0.95, blue: 0.97)
    )

    /// iPhone 15 Pro Black Titanium：中性深黑底 + 钛银
    public static let spaceBlack = Theme(
        id: "spaceBlack", name: "Eclipse", appearance: .dark,
        background: Color(red: 0.071, green: 0.071, blue: 0.071),
        accent: Color(red: 0.659, green: 0.698, blue: 0.737),
        foreground: Color(red: 0.95, green: 0.95, blue: 0.95)
    )

    /// iPhone 16 Pro Desert Titanium：暖沙深黑底 + 低饱和暖金
    public static let desertTitanium = Theme(
        id: "desertTitanium", name: "Golden Hour", appearance: .dark,
        background: Color(red: 0.090, green: 0.071, blue: 0.047),
        accent: Color(red: 0.753, green: 0.647, blue: 0.471),
        foreground: Color(red: 0.96, green: 0.94, blue: 0.91)
    )

    public static let all: [Theme] = [
        .midnight, .deepPurple, .spaceBlack, .desertTitanium,
        .green, .sierraBlue, .starlight, .pink,
    ]

    /// 容错解析：未知 key 回落默认主题；兼容旧存储值（glacier→midnight、sage→green）。
    public static func resolved(_ key: String) -> Theme {
        switch key {
        case "glacier": return .midnight
        case "sage": return .green
        default:
            return all.first { $0.id == key } ?? .midnight
        }
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .midnight
}

extension EnvironmentValues {
    public var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

public extension View {
    /// 统一注入主题、强调色与明暗外观，防止 sheet / fullScreenCover 等呈现边界丢失自定义 ThemeKey 或 colorScheme。
    func applyTheme(_ theme: Theme, followSystem: Bool = false) -> some View {
        let scheme: ColorScheme = theme.appearance == .dark ? .dark : .light
        return self
            .tint(theme.accentText)
            .environment(\.theme, theme)
            .environment(\.colorScheme, scheme)
            .preferredColorScheme(followSystem ? nil : scheme)
    }
}

// MARK: - Project accent（Project.accentKey 的取值集合）

/// 每个项目的强调色，与主题无关、全部低饱和。
public enum ProjectAccent: String, CaseIterable, Sendable {
    case sage
    case glacier
    case clay
    case lavender
    case slate

    public var color: Color {
        switch self {
        case .sage:     return Color(red: 0.55, green: 0.68, blue: 0.55)
        case .glacier:  return Color(red: 0.62, green: 0.83, blue: 0.95)
        case .clay:     return Color(red: 0.80, green: 0.62, blue: 0.55)
        case .lavender: return Color(red: 0.65, green: 0.62, blue: 0.82)
        case .slate:    return Color(red: 0.58, green: 0.65, blue: 0.72)
        }
    }

    /// 适配当前明暗主题的表盘指针/刻度端点色（浅色底压深保证对比度 ≥ 4.5:1，深色底保持清亮低饱和）。
    public func dialColor(for theme: Theme) -> Color {
        guard theme.appearance == .light else { return color }
        switch self {
        case .sage:     return Color(red: 0.24, green: 0.42, blue: 0.24)
        case .glacier:  return Color(red: 0.14, green: 0.36, blue: 0.52)
        case .clay:     return Color(red: 0.56, green: 0.27, blue: 0.20)
        case .lavender: return Color(red: 0.34, green: 0.28, blue: 0.56)
        case .slate:    return Color(red: 0.24, green: 0.34, blue: 0.44)
        }
    }

    /// 容错解析：未知 key 回落到默认鼠尾草绿。
    public static func resolved(_ key: String) -> ProjectAccent {
        ProjectAccent(rawValue: key) ?? .sage
    }
}
