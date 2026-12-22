import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Editorial travel palette for RealWuhan.
///
/// Every token resolves per `userInterfaceStyle`, so light and dark each get a
/// deliberately designed set of surfaces instead of one hardcoded scheme being
/// painted under the other. The accent is a Chuhan brick red drawn from the
/// hero photography; the river teal is reserved for "verified / open" states.
///
/// Contrast (WCAG 2.1, normal text):
/// - primary on canvas: 15.6:1 light / 17.1:1 dark
/// - secondary on canvas: 6.7:1 light / 9.3:1 dark
/// - tertiary on card: 5.6:1 light / 5.7:1 dark
/// - accent on canvas: 5.8:1 light / 6.3:1 dark
/// - text on accent fill: 6.4:1 light / 6.3:1 dark
public struct DesignSystem {

    /// A colour pair: one value per appearance. Declared once so SwiftUI and
    /// UIKit chrome can never drift apart.
    public struct Tone {
        public let light: String
        public let dark: String
        public init(light: String, dark: String) {
            self.light = light
            self.dark = dark
        }
        func hex(for style: UIUserInterfaceStyleCompat) -> String {
            style == .dark ? dark : light
        }
    }

    public enum Palette {
        // Brand
        static let brand        = Tone(light: "A83A28", dark: "E6755C")
        static let brandWash    = Tone(light: "F3E3DE", dark: "3A241E")
        static let onBrand      = Tone(light: "FFFFFF", dark: "1B0F0B")
        static let river        = Tone(light: "0C6B63", dark: "5FC8BD")
        static let riverWash    = Tone(light: "DFEDEA", dark: "16302E")

        // Status
        static let success      = Tone(light: "1B7F4B", dark: "4CD08A")
        // Status hues stay under ~75% HSL saturation so warnings read as warm
        // paper ink instead of neon on the dark canvas.
        static let danger       = Tone(light: "B3261E", dark: "E08278")
        static let warning      = Tone(light: "8A641F", dark: "D9A45C")
        // Solid red fill for the Survival SOS entry and救命卡 header. Kept dark
        // in both appearances so white text clears 4.5:1 on either scheme.
        static let emergency    = Tone(light: "C62828", dark: "D32F2F")
        static let onEmergency  = Tone(light: "FFFFFF", dark: "FFFFFF")

        // Surfaces
        static let canvas       = Tone(light: "F7F4EE", dark: "0F1216")
        static let surface      = Tone(light: "FFFFFF", dark: "1A1F25")
        static let surfaceMuted = Tone(light: "EFEAE1", dark: "232A31")
        static let surfaceRaised = Tone(light: "FFFFFF", dark: "20262D")
        static let hairline     = Tone(light: "E4DED3", dark: "2C343D")

        // Text — warm neutral inks shared with the light paper canvas's hue.
        static let ink          = Tone(light: "1E1B18", dark: "F3F4F6")
        static let inkSecondary = Tone(light: "5C554E", dark: "AFB7C1")
        static let inkTertiary  = Tone(light: "6F675E", dark: "8E98A3")
    }

    // MARK: - Brand

    /// Chuhan brick red: primary action, selection, links.
    public static let accent = color(Palette.brand)
    /// Soft accent wash for icon discs and selected chips.
    public static let accentLight = color(Palette.brandWash)
    /// Text/icon placed on top of an accent fill.
    public static let textOnAccent = color(Palette.onBrand)
    /// Yangtze teal: verified badges, opening-state hints.
    public static let river = color(Palette.river)
    public static let riverSoft = color(Palette.riverWash)

    // MARK: - Semantic status

    public static let warmGreen = color(Palette.success)
    public static let warmRed = color(Palette.danger)
    public static let warmAmber = color(Palette.warning)
    /// Seasonal accent used by the weather guide and packing presets instead
    /// of the system's raw green/orange/brown/cyan hues.
    public static func seasonColor(_ id: String) -> Color {
        switch id.lowercased() {
        case "spring": return warmGreen
        case "summer": return warmAmber
        case "autumn": return accent
        case "winter": return river
        default: return accent
        }
    }
    /// Solid SOS red reserved for the救命卡 entry points.
    public static let emergencyRed = color(Palette.emergency)
    public static let textOnEmergency = color(Palette.onEmergency)

    // MARK: - Surfaces
    // Warm paper canvas + crisp white cards in light mode; layered charcoal in
    // dark mode. Cards use a hairline instead of a translucent white wash so
    // the border never disappears when the material underneath changes.

    public static let background = color(Palette.canvas)
    public static let canvas = background
    public static let card = color(Palette.surface)
    public static let surface = card
    public static let surfaceMuted = color(Palette.surfaceMuted)
    public static let cardElevated = color(Palette.surfaceRaised)
    public static let divider = color(Palette.hairline)
    public static let hairline = divider

    public static let textPrimary = color(Palette.ink)
    public static let textSecondary = color(Palette.inkSecondary)
    public static let textTertiary = color(Palette.inkTertiary)

    /// Soft card lift tinted with the warm paper ink. Invisible on dark
    /// surfaces by design.
    public static let cardShadow = Color(uiColorCompat: { style in
        style == .dark
            ? UIColorCompat.clear
            : UIColorCompat(hex: "3A2E24").withAlphaComponent(0.08)
    })

    // MARK: - UIKit chrome

    #if canImport(UIKit)
    public static let uiTextPrimary = uiColor(Palette.ink)
    public static let uiTextTertiary = uiColor(Palette.inkTertiary)
    public static let uiSurface = uiColor(Palette.surface)
    public static let uiHairline = uiColor(Palette.hairline)
    public static let uiAccent = uiColor(Palette.brand)
    #endif

    // MARK: - Typography
    // Semantic styles scale with Dynamic Type; fixed sizes are only used by
    // decorative chrome (tracking labels), never for body copy.

    public enum Typeface {
        public static let largeTitle  = Font.largeTitle.weight(.bold)
        public static let title       = Font.title.weight(.bold)
        public static let title2      = Font.title2.weight(.bold)
        public static let title3      = Font.title3.weight(.semibold)
        public static let headline    = Font.headline
        public static let body        = Font.body
        public static let callout     = Font.callout
        public static let subheadline = Font.subheadline
        public static let footnote    = Font.footnote
        public static let caption     = Font.caption.weight(.medium)
        public static let caption2    = Font.caption2.weight(.medium)
        public static let overline    = Font.caption2.weight(.semibold)
        public static let mono        = Font.system(.footnote, design: .monospaced)
    }

    // MARK: - Spacing

    public enum Space {
        public static let xs  = CGFloat(6)
        public static let sm  = CGFloat(10)
        public static let md  = CGFloat(18)
        public static let lg  = CGFloat(24)
        public static let xl  = CGFloat(32)
        public static let xxl = CGFloat(44)
    }

    // MARK: - Radius

    public enum Radius {
        public static let sm   = CGFloat(10)
        public static let md   = CGFloat(16)
        public static let lg   = CGFloat(22)
        public static let xl   = CGFloat(26)
        public static let pill = CGFloat(999)
    }

    // MARK: - Section primitives

    public static func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(Typeface.caption.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(textSecondary)
            .padding(.top, Space.md)
            .padding(.bottom, Space.xs)
    }

    /// A band of generated pack art, drawn only when the asset actually ships.
    @ViewBuilder
    public static func packBand(_ name: String, ratio: CGFloat = 16.0 / 9.0) -> some View {
        if hasPackArt(name) {
            Image(name)
                .resizable()
                .aspectRatio(ratio, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .accessibilityHidden(true)
        }
    }

    /// Pack art stretched to fill its container, for silhouette overlays.
    @ViewBuilder
    public static func packFill(_ name: String, opacity: Double = 0.55) -> some View {
        if hasPackArt(name) {
            Image(name)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .opacity(opacity)
                .blendMode(.multiply)
                .accessibilityHidden(true)
        }
    }

    /// Whether a bundled artwork name resolves. Public so views outside the
    /// design system (the passport grid) can fall back when a place has no photo.
    public static func hasPackArt(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(named: name) != nil
        #elseif canImport(AppKit)
        return Bundle.main.image(forResource: NSImage.Name(name)) != nil
        #else
        return false
        #endif
    }

    // MARK: - Adaptive color plumbing

    static func color(_ tone: Tone) -> Color {
        Color(uiColorCompat: { style in
            UIColorCompat(hex: tone.hex(for: style))
        })
    }

    #if canImport(UIKit)
    static func uiColor(_ tone: Tone) -> UIColor {
        UIColor { traits in
            UIColor(hex: tone.hex(for: traits.userInterfaceStyle == .dark ? .dark : .light))
        }
    }
    #endif
}

// MARK: - View Modifiers

extension View {
    public func modernListBackground() -> some View {
        modifier(ModernListBackground())
    }

    public func cardListCell() -> some View {
        modifier(CardSurface(cornerRadius: DesignSystem.Radius.lg, padding: DesignSystem.Space.md))
    }

    public func dsDisabledOpacity(_ disabled: Bool) -> some View {
        opacity(disabled ? 0.35 : 1)
    }

    /// Standard surface card: solid fill + hairline + soft lift.
    public func nothingCard(cornerRadius: CGFloat = DesignSystem.Radius.lg) -> some View {
        modifier(CardSurface(cornerRadius: cornerRadius, padding: nil))
    }

    /// Small capsule chip (filters, payment methods, metadata).
    func dsChip(selected: Bool = false) -> some View {
        self
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? DesignSystem.accent : DesignSystem.surfaceMuted)
            )
            .foregroundStyle(selected ? DesignSystem.textOnAccent : DesignSystem.textSecondary)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        selected ? Color.clear : DesignSystem.hairline,
                        lineWidth: 0.5
                    )
            )
    }
}

// MARK: - Modifiers

struct ModernListBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(DesignSystem.canvas.ignoresSafeArea())
            .foregroundStyle(DesignSystem.textPrimary)
    }
}

struct CardSurface: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat?

    func body(content: Content) -> some View {
        content
            .padding(padding ?? 0)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(DesignSystem.surface)
                    .shadow(color: DesignSystem.cardShadow, radius: 10, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(DesignSystem.hairline, lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        self.init(uiColorCompat: { _ in UIColorCompat(hex: hex) })
    }

    init(uiColorCompat provider: @escaping (UIUserInterfaceStyleCompat) -> UIColorCompat) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            provider(traits.userInterfaceStyle == .dark ? .dark : .light)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return provider(isDark ? .dark : .light)
        })
        #else
        self.init(red: 0, green: 0, blue: 0)
        #endif
    }
}

public enum UIUserInterfaceStyleCompat {
    case light, dark
}

extension UIColorCompat {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b) = ((value >> 8) * 17, (value >> 4 & 0xF) * 17, (value & 0xF) * 17)
        case 6:
            (r, g, b) = (value >> 16, value >> 8 & 0xFF, value & 0xFF)
        default:
            (r, g, b) = (0, 0, 0)
        }
        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: 1
        )
    }
}

// MARK: - Platform color typealiases

#if canImport(UIKit)
public typealias UIColorCompat = UIColor
#elseif canImport(AppKit)
public typealias UIColorCompat = NSColor
#endif

// MARK: - Shared interaction tokens (1.1)

/// 0.97 press scale used across cards and primary actions.
public struct PressScaleButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        PressScaleBody(configuration: configuration)
    }

    /// ButtonStyle 不是 View，读不到环境；内嵌一层 View 才能响应 reduceMotion。
    private struct PressScaleBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.97 : 1))
                .opacity(configuration.isPressed ? 0.9 : 1)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.76),
                    value: configuration.isPressed
                )
        }
    }
}

/// Redacted loading skeleton used instead of a bare spinner while bundled
/// lists resolve. Placeholder text is hidden from VoiceOver and replaced by a
/// single "Loading" label.
public struct LoadingSkeleton: View {
    public let rows: Int
    public let showsCard: Bool

    public init(rows: Int = 3, showsCard: Bool = true) {
        self.rows = rows
        self.showsCard = showsCard
    }

    private var skeletonRows: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            ForEach(0..<rows, id: \.self) { index in
                HStack(alignment: .center, spacing: DesignSystem.Space.sm) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Loading row title placeholder")
                            .font(DesignSystem.Typeface.subheadline.weight(.medium))
                            .foregroundStyle(DesignSystem.textPrimary)
                            .lineLimit(1)
                        Text(index.isMultiple(of: 2)
                             ? "Loading row summary placeholder text"
                             : "Loading row detail placeholder")
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8)
            }
        }
    }

    public var body: some View {
        Group {
            if showsCard {
                skeletonRows
                    .padding(DesignSystem.Space.lg)
                    .nothingCard()
            } else {
                skeletonRows
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}

/// Shared inline error card with a retry action for section loaders.
public struct ErrorRetryView: View {
    public let message: String
    public let retryTitle: String
    public let onRetry: () -> Void

    public init(
        message: String,
        retryTitle: String = "Retry",
        onRetry: @escaping () -> Void
    ) {
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: DesignSystem.Space.xs) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(DesignSystem.warmRed)
                Text(message)
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.warmRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: onRetry) {
                Label(retryTitle, systemImage: "arrow.clockwise")
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Space.lg)
        .nothingCard()
    }
}

/// Semantic haptics; no-ops on platforms without UIKit.
public enum Haptic {
    public static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: style).impactOccurred()
        #endif
    }

    public static func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    /// Success notification, used when a passport stamp lands.
    public static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
