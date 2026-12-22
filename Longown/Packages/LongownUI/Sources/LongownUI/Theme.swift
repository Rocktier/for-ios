import SwiftUI

/// Eight low-saturation themes shared with the Deeplog family. Every accent
/// stays legible on near-black button text (contrast >= 4.5:1).
public struct Theme: Identifiable, Sendable, Equatable {
    public enum Appearance: String, Sendable {
        case light
        case dark
    }

    public let id: String
    public let name: String
    public let appearance: Appearance
    /// Pro 专属主题。`ThemePickerSheet` 按这个字段真拦：非 Pro 点了不选中，只弹付费墙。
    /// 默认 `false`，新主题不加参数就是免费的——白嫖面必须由声明方主动打开。
    public let isPro: Bool
    public let background: Color
    public let accent: Color
    public let foreground: Color
    public var buttonText: Color { Color(red: 0.08, green: 0.08, blue: 0.08) }

    /// Darkened accent for foreground text/icons on light themes (>= 6:1 on theme background).
    /// Fills, graphs and decorative strokes keep using `accent`.
    public var accentText: Color {
        switch id {
        case "green":      return Color(red: 0.247, green: 0.380, blue: 0.247) // #3F613F
        case "sierraBlue": return Color(red: 0.208, green: 0.373, blue: 0.518) // #355F84
        case "starlight":  return Color(red: 0.431, green: 0.353, blue: 0.192) // #6E5A31
        case "pink":       return Color(red: 0.557, green: 0.310, blue: 0.267) // #8E4F44
        default:           return accent
        }
    }

    public init(
        id: String,
        name: String,
        appearance: Appearance,
        background: Color,
        accent: Color,
        foreground: Color,
        isPro: Bool = false
    ) {
        self.id = id
        self.name = name
        self.appearance = appearance
        self.background = background
        self.accent = accent
        self.foreground = foreground
        self.isPro = isPro
    }

    // MARK: Catalog — 4 dark + 4 light

    /// Default dark: Blue Hour.
    public static let midnight = Theme(
        id: "midnight", name: "Blue Hour", appearance: .dark,
        background: Color(red: 0.055, green: 0.067, blue: 0.086),
        accent: Color(red: 0.62, green: 0.83, blue: 0.95),
        foreground: Color(red: 0.96, green: 0.96, blue: 0.96)
    )

    public static let deepPurple = Theme(
        id: "deepPurple", name: "Nocturne", appearance: .dark,
        background: Color(red: 0.078, green: 0.063, blue: 0.102),
        accent: Color(red: 0.651, green: 0.576, blue: 0.784),
        foreground: Color(red: 0.96, green: 0.95, blue: 0.97),
        isPro: true
    )

    public static let spaceBlack = Theme(
        id: "spaceBlack", name: "Eclipse", appearance: .dark,
        background: Color(red: 0.071, green: 0.071, blue: 0.071),
        accent: Color(red: 0.659, green: 0.698, blue: 0.737),
        foreground: Color(red: 0.95, green: 0.95, blue: 0.95)
    )

    public static let desertTitanium = Theme(
        id: "desertTitanium", name: "Golden Hour", appearance: .dark,
        background: Color(red: 0.090, green: 0.071, blue: 0.047),
        accent: Color(red: 0.753, green: 0.647, blue: 0.471),
        foreground: Color(red: 0.96, green: 0.94, blue: 0.91),
        isPro: true
    )

    /// Default light: Sage.
    public static let green = Theme(
        id: "green", name: "Sage", appearance: .light,
        background: Color(red: 0.96, green: 0.95, blue: 0.92),
        accent: Color(red: 0.55, green: 0.68, blue: 0.55),
        foreground: Color(red: 0.15, green: 0.15, blue: 0.15)
    )

    public static let sierraBlue = Theme(
        id: "sierraBlue", name: "Dawn", appearance: .light,
        background: Color(red: 0.941, green: 0.957, blue: 0.969),
        accent: Color(red: 0.498, green: 0.651, blue: 0.788),
        foreground: Color(red: 0.10, green: 0.12, blue: 0.13),
        isPro: true
    )

    public static let starlight = Theme(
        id: "starlight", name: "Lamplight", appearance: .light,
        background: Color(red: 0.965, green: 0.957, blue: 0.937),
        accent: Color(red: 0.659, green: 0.561, blue: 0.361),
        foreground: Color(red: 0.11, green: 0.10, blue: 0.09)
    )

    public static let pink = Theme(
        id: "pink", name: "First Blush", appearance: .light,
        background: Color(red: 0.973, green: 0.945, blue: 0.937),
        accent: Color(red: 0.847, green: 0.604, blue: 0.557),
        foreground: Color(red: 0.12, green: 0.10, blue: 0.10),
        isPro: true
    )

    public static let all: [Theme] = [
        .midnight, .deepPurple, .spaceBlack, .desertTitanium,
        .green, .sierraBlue, .starlight, .pink,
    ]

    /// 非 Pro 时把已选主题压回免费集。退款或撤权之后，持久化下来的 Pro 主题必须真的
    /// 失效——否则门控只是少画一个锁标，主题照用。
    public static func clamp(_ id: String, pro: Bool) -> String {
        guard !pro, let theme = all.first(where: { $0.id == id }), theme.isPro else { return id }
        return midnight.id
    }

    public static func resolved(_ key: String) -> Theme {
        switch key {
        case "glacier": return .midnight
        case "sage": return .green
        default: return all.first { $0.id == key } ?? .midnight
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
