import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Editorial place card for social sharing. Rendered at 3x by ImageRenderer.
struct PlaceShareCard: View {
    let place: Place

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("REALWUHAN")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2.4)
                    .foregroundStyle(DesignSystem.accent)
                Spacer()
                Text("武汉")
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(DesignSystem.textTertiary)
            }

            Spacer(minLength: 24)

            Text(place.nameZh ?? place.name)
                .font(.system(size: 58, weight: .semibold, design: .serif))
                .foregroundStyle(DesignSystem.textPrimary)
                .minimumScaleFactor(0.55)
                .lineLimit(2)

            if let nameZh = place.nameZh, !nameZh.isEmpty {
                Text(place.name)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DesignSystem.textSecondary)
                    .padding(.top, 6)
            }

            Rectangle()
                .fill(DesignSystem.hairline)
                .frame(height: 1)
                .padding(.vertical, 18)

            Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DesignSystem.accent)

            Text(place.address)
                .font(.system(size: 15))
                .foregroundStyle(DesignSystem.textSecondary)
                .lineLimit(3)
                .padding(.top, 6)

            Spacer(minLength: 16)

            HStack {
                Text("realwuhan.com")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DesignSystem.textTertiary)
                Spacer()
                Text("Offline city guide")
                    .font(.system(size: 11))
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
        .padding(28)
        .frame(width: 360, height: 480)
        .background(DesignSystem.canvas)
    }
}

#if canImport(UIKit)
/// Native share sheet; avoids a bare ShareLink with no close affordance.
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
