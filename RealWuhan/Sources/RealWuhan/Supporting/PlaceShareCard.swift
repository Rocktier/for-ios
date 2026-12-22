import SwiftUI
import Foundation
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

/// Postcard-mode share card. Offline cover thumbnail (bundled image or a
/// region-tinted placeholder), place coordinates, a short Wuhan fact and a
/// postage stamp — plus the traveller's own passport seal when stamped.
/// Rendered at 3x by ImageRenderer and shared through `ActivityShareSheet`.
struct PlacePostcardCard: View {
    let place: Place
    let coverPath: String?
    let isVisited: Bool
    let stampDate: Date?

    private var chineseName: String {
        place.nameZh?.isEmpty == false ? place.nameZh! : place.name
    }

    private var region: WuhanRegion { place.wuhanRegion }

    private var coordinateText: String? {
        guard let coord = place.coordinate else { return nil }
        let ns = coord.latitude >= 0 ? "N" : "S"
        let ew = coord.longitude >= 0 ? "E" : "W"
        let lat = String(format: "%.4f", abs(coord.latitude))
        let lon = String(format: "%.4f", abs(coord.longitude))
        return "\(lat)° \(ns), \(lon)° \(ew)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            coverWithStamp

            HStack {
                Text("POSTCARD · 明信片")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.8)
                    .foregroundStyle(region.color)
                Spacer()
                Text("\(region.title) · \(region.zhName)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DesignSystem.textTertiary)
            }
            .padding(.top, 14)

            Text(chineseName)
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(DesignSystem.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.55)
                .padding(.top, 8)

            if chineseName != place.name {
                Text(place.name)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(DesignSystem.textSecondary)
                    .lineLimit(1)
                    .padding(.top, 3)
            }

            HStack(spacing: 6) {
                Image(systemName: "location.fill")
                    .font(.system(size: 9, weight: .semibold))
                Text(coordinateText ?? "\(place.district), Wuhan, Hubei")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
            }
            .foregroundStyle(DesignSystem.textTertiary)
            .padding(.top, 8)

            Rectangle()
                .fill(DesignSystem.hairline)
                .frame(height: 1)
                .padding(.vertical, 12)

            HStack {
                Text("WUHAN FACT")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(DesignSystem.river)
                Spacer()
                Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(DesignSystem.textTertiary)
            }

            Text(WuhanFacts.fact(for: place))
                .font(.system(size: 13.5))
                .foregroundStyle(DesignSystem.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            Spacer(minLength: 10)

            HStack(spacing: 5) {
                Image(systemName: isVisited ? "checkmark.seal.fill" : "seal")
                    .foregroundStyle(isVisited ? region.color : DesignSystem.textTertiary)
                Text(statusText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text("realwuhan.com")
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(DesignSystem.textTertiary)
        }
        .padding(24)
        .frame(width: 360, height: 560, alignment: .topLeading)
        .background(DesignSystem.canvas)
    }

    private var statusText: String {
        guard isVisited else { return "Stamp this place in your Wuhan Passport" }
        if let stampDate {
            return "Stamped · \(stampDate.formatted(date: .abbreviated, time: .omitted))"
        }
        return "Stamped"
    }

    // MARK: - Cover + postage stamp

    private var coverWithStamp: some View {
        ZStack(alignment: .topTrailing) {
            cover
                .frame(width: 312, height: 172)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            postageStamp
                .padding(10)
        }
        .frame(width: 312, height: 172)
    }

    @ViewBuilder
    private var cover: some View {
        if let image = BundledImageStore.image(for: coverPath) {
            #if canImport(UIKit)
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
            #else
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
            #endif
        } else {
            ZStack {
                LinearGradient(
                    colors: [region.color.opacity(0.92), region.color.opacity(0.6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                VStack(spacing: 4) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 22, weight: .semibold))
                    Text(chineseName)
                        .font(.system(size: 26, weight: .bold, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, 20)
                }
                .foregroundStyle(.white)
            }
        }
    }

    /// Perforated postage stamp in the region's ink colour.
    private var postageStamp: some View {
        VStack(spacing: 1) {
            Text("WUHAN")
                .font(.system(size: 9, weight: .heavy))
                .tracking(0.8)
            Text(region.zhName)
                .font(.system(size: 16, weight: .bold, design: .serif))
            Text("武汉")
                .font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(region.color)
        .frame(width: 54, height: 64)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(DesignSystem.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(region.color.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
        )
        .rotationEffect(.degrees(4))
        .shadow(color: Color(hex: "3A2E24").opacity(0.18), radius: 4, x: 0, y: 2)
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
