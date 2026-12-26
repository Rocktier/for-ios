import SwiftUI

/// "Swiss Editorial Proofreader" palette for md4ai.
/// No pure black anywhere; amber is reserved for audit problems and diff highlights.
public struct MDTheme: Equatable, Sendable {
    public enum Appearance: String, Sendable {
        case light
        case dark
    }

    public let appearance: Appearance
    public let background: Color
    public let elevated: Color
    public let sunken: Color
    public let ink: Color
    public let secondary: Color
    public let tertiary: Color
    public let accent: Color
    public let accentText: Color
    public let amber: Color
    public let amberSoft: Color
    public let success: Color
    public let successSoft: Color
    public let sourceBackground: Color
    public let sourceText: Color
    public let shadow: Color

    public var hairline: Color { ink.opacity(appearance == .light ? 0.10 : 0.14) }
    public var codeBackground: Color { sunken }
    public var codeText: Color { sourceText }
    public var isDark: Bool { appearance == .dark }

    public static let light = MDTheme(
        appearance: .light,
        background: MDColor.hex(0xF1F3F5),
        elevated: MDColor.hex(0xFFFFFF),
        sunken: MDColor.hex(0xE3E8EE),
        ink: MDColor.hex(0x16202B),
        secondary: MDColor.hex(0x3A4757),
        tertiary: MDColor.hex(0x5C6878),
        accent: MDColor.hex(0x2B5B9E),
        accentText: MDColor.hex(0xFFFFFF),
        amber: MDColor.hex(0x8F5D14),
        amberSoft: MDColor.hex(0xF6EBDD),
        success: MDColor.hex(0x2E6B4F),
        successSoft: MDColor.hex(0xE2EFE7),
        sourceBackground: MDColor.hex(0xE3E8EE),
        sourceText: MDColor.hex(0x22303F),
        shadow: MDColor.hex(0x16202B).opacity(0.08)
    )

    public static let dark = MDTheme(
        appearance: .dark,
        background: MDColor.hex(0x101318),
        elevated: MDColor.hex(0x1D232D),
        sunken: MDColor.hex(0x090C11),
        ink: MDColor.hex(0xEDF1F7),
        secondary: MDColor.hex(0xB4BFCE),
        tertiary: MDColor.hex(0x98A4B4),
        accent: MDColor.hex(0x6B9AD8),
        accentText: MDColor.hex(0x101318),
        amber: MDColor.hex(0xE0A854),
        amberSoft: MDColor.hex(0x342A1B),
        success: MDColor.hex(0x7BC49A),
        successSoft: MDColor.hex(0x1C3328),
        sourceBackground: MDColor.hex(0x090C11),
        sourceText: MDColor.hex(0xEDF1F7),
        shadow: MDColor.hex(0x05070A).opacity(0.35)
    )

    public static func resolved(_ scheme: ColorScheme) -> MDTheme {
        scheme == .dark ? .dark : .light
    }
}

enum MDColor {
    static func hex(_ value: UInt32) -> Color {
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

private struct MDThemeKey: EnvironmentKey {
    static let defaultValue: MDTheme = .light
}

extension EnvironmentValues {
    public var mdTheme: MDTheme {
        get { self[MDThemeKey.self] }
        set { self[MDThemeKey.self] = newValue }
    }
}

public extension View {
    /// Injects the palette and matching color scheme across sheet / split boundaries.
    func applyTheme(_ theme: MDTheme) -> some View {
        let scheme: ColorScheme = theme.appearance == .dark ? .dark : .light
        return self
            .tint(theme.accent)
            .environment(\.mdTheme, theme)
            .environment(\.colorScheme, scheme)
    }
}
