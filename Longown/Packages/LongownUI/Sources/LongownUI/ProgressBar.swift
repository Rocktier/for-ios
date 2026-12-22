import SwiftUI

/// Linear milestone progress. Fills from leading edge so RTL mirrors correctly.
public struct ProgressBar: View {
    @Environment(\.theme) private var theme

    let progress: Double
    let label: String?
    var height: CGFloat

    public init(progress: Double, label: String? = nil, height: CGFloat = 8) {
        self.progress = progress
        self.label = label
        self.height = height
    }

    private var clamped: Double { min(max(progress, 0), 1) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { _ in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.accent.opacity(0.18))
                    Capsule()
                        .fill(theme.accent)
                        .scaleEffect(x: CGFloat(clamped), y: 1, anchor: .leading)
                }
            }
            .frame(height: height)
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label ?? String(localized: "Progress"))
        .accessibilityValue("\(Int(clamped * 100))%")
    }
}
