import SwiftUI

public enum MDTokenFormat {
    public static func grouped(_ value: Int) -> String {
        value.formatted(.number.grouping(.automatic))
    }

    public static func compact(_ value: Int) -> String {
        "~\(grouped(value)) tok"
    }

    public static func exact(_ value: Int) -> String {
        L10n.t("~%lld approx tokens", value)
    }
}

public enum MDFormat {
    public static let badgeOrder = ["PDF", "DOCX", "XLSX", "PPTX", "CSV", "TXT", "MD"]

    public static func tag(for formatTag: String) -> String {
        switch formatTag.lowercased() {
        case "pdf": return "PDF"
        case "docx": return "DOCX"
        case "xlsx": return "XLSX"
        case "pptx": return "PPTX"
        case "csv": return "CSV"
        case "txt": return "TXT"
        case "md", "markdown": return "MD"
        case "ocr": return "OCR"
        default:
            let upper = formatTag.uppercased()
            return upper.isEmpty ? "DOC" : String(upper.prefix(4))
        }
    }

    public static func label(for formatTag: String) -> String {
        switch formatTag.lowercased() {
        case "pdf": return L10n.t("PDF document")
        case "docx": return L10n.t("Word document")
        case "xlsx": return L10n.t("Excel workbook")
        case "pptx": return L10n.t("PowerPoint deck")
        case "csv": return L10n.t("CSV table")
        case "txt": return L10n.t("Plain text")
        case "md", "markdown": return L10n.t("Markdown")
        case "ocr": return L10n.t("Scanned pages")
        default: return formatTag.uppercased()
        }
    }
}

public struct PressScaleButtonStyle: ButtonStyle {
    public var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(scale: CGFloat = 0.97) {
        self.scale = scale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    @ViewBuilder
    func mdID(_ identifier: String?) -> some View {
        if let identifier {
            self.accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}

struct MDCard<Content: View>: View {
    let padding: CGFloat
    let content: () -> Content
    @Environment(\.mdTheme) private var theme

    init(padding: CGFloat = 16, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(theme.elevated)
                    .shadow(color: theme.shadow, radius: 12, x: 0, y: 5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
    }
}

struct MDProBadge: View {
    var onAccent: Bool = false
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text("PRO")
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundStyle(onAccent ? theme.accentText : theme.accentText)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(onAccent ? theme.accentText.opacity(0.24) : theme.accent)
            )
            .accessibilityLabel(L10n.t("Pro feature"))
    }
}

struct MDPrimaryButton: View {
    let title: String
    var systemImage: String?
    var isEnabled: Bool = true
    var showsProBadge: Bool = false
    var identifier: String?
    let action: () -> Void
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .multilineTextAlignment(.center)
                if showsProBadge {
                    MDProBadge(onAccent: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 16)
            .foregroundStyle(theme.accentText)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isEnabled ? theme.accent : theme.accent.opacity(0.4))
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier ?? "primary.\(title)")
    }
}

struct MDSecondaryButton: View {
    let title: String
    var systemImage: String?
    var subtitle: String?
    var isEnabled: Bool = true
    var identifier: String?
    let action: () -> Void
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isEnabled ? theme.ink : theme.tertiary)
                        .frame(width: 24)
                }
                if let subtitle {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isEnabled ? theme.ink : theme.tertiary)
                        Text(subtitle)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(theme.tertiary)
                    }
                    Spacer(minLength: 0)
                } else {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(isEnabled ? theme.ink : theme.tertiary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 14)
            .padding(.vertical, subtitle == nil ? 0 : 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.elevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(subtitle == nil ? title : "\(title), \(subtitle ?? "")")
        .accessibilityIdentifier(identifier ?? "secondary.\(title)")
    }
}

struct AuditStatusBadge: View {
    var passedChecks: Int?
    var totalChecks: Int?
    var issueCount: Int?
    @Environment(\.mdTheme) private var theme

    var body: some View {
        if let issueCount, issueCount > 0 {
            Text(L10n.t("%lld to fix", issueCount))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.amber)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule(style: .continuous).fill(theme.amberSoft))
                .fixedSize()
        } else if let passedChecks, let totalChecks, totalChecks > 0 {
            Text("\(passedChecks)/\(totalChecks)")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(passedChecks == totalChecks ? theme.success : theme.amber)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(passedChecks == totalChecks ? theme.successSoft : theme.amberSoft)
                )
                .fixedSize()
        }
    }
}

struct MDIconButton: View {
    let systemImage: String
    let label: String
    var identifier: String?
    let action: () -> Void
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.ink)
                .frame(width: 44, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.sunken)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
        .mdID(identifier)
    }
}

struct MDSegmentedOption<Value: Hashable> {
    let value: Value
    let title: String
}

struct MDSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [MDSegmentedOption<Value>]
    var identifier: String?
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? theme.ink : theme.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(theme.elevated)
                                    .shadow(color: theme.shadow, radius: 3, x: 0, y: 1)
                            }
                        }
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.98))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("\(identifier ?? "seg").\(option.value)")
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.sunken)
        )
    }
}

struct FormatBadge: View {
    let formatTag: String
    var size: CGFloat = 44
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text(MDFormat.tag(for: formatTag))
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(formatTag.lowercased() == "ocr" ? theme.accentText : theme.secondary)
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(formatTag.lowercased() == "ocr" ? theme.accent : theme.sunken)
            )
            .accessibilityLabel(MDFormat.label(for: formatTag))
    }
}

struct FormatChip: View {
    let text: String
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(theme.secondary)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background(
                Capsule(style: .continuous)
                    .fill(theme.sunken)
            )
    }
}

struct MDOfflineBadge: View {
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .semibold))
            Text(L10n.t("100% offline"))
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(theme.secondary)
        .padding(.horizontal, 10)
        .frame(minHeight: 28)
        .background(
            Capsule(style: .continuous)
                .fill(theme.sunken)
        )
        .accessibilityElement(children: .combine)
    }
}

struct MDToast: View {
    let message: String
    @Environment(\.mdTheme) private var theme

    var body: some View {
        Text(message)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(theme.elevated)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.ink)
            )
            .shadow(color: theme.shadow, radius: 10, y: 4)
            .accessibilityIdentifier("toast")
    }
}

struct MDEmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(theme.tertiary)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(theme.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}
