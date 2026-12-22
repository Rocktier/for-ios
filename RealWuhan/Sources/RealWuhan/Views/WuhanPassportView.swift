import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Wuhan Passport: local stamp collection across Hankou, Wuchang and Hanyang.
/// Visited places are stored on device by `PassportStore`; the recap can be
/// exported as a long image through `ImageRenderer` + `ActivityShareSheet`.
struct WuhanPassportView: View {
    @StateObject private var store = PassportStore.shared
    @State private var places: [Place] = []
    @State private var isLoading = true
    @State private var shareImage: UIImage?
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 44

    private let columns = [
        GridItem(.flexible(), spacing: DesignSystem.Space.sm),
        GridItem(.flexible(), spacing: DesignSystem.Space.sm),
    ]

    /// Stamps are keyed by place id and stay on the device, so a place removed by a
    /// later content package would keep counting in the header while having no cell
    /// left to show. Every tally on this screen goes through the shipped places.
    private var visitedPlaces: [Place] {
        places.filter { store.isVisited($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                passportHeader

                if isLoading && places.isEmpty {
                    LoadingSkeleton(rows: 4)
                        .padding(.top, DesignSystem.Space.sm)
                } else {
                    ForEach(WuhanRegion.allCases) { region in
                        regionSectionIfAny(region)
                    }
                }

                footerNote
            }
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.top, DesignSystem.Space.sm)
            .padding(.bottom, DesignSystem.Space.xxl + 56)
        }
        .modernListBackground()
        .navigationTitle("Wuhan Passport")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    renderPassportCard()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(visitedPlaces.isEmpty)
                .accessibilityLabel(Text("Share passport card"))
                .accessibilityIdentifier("passport.share")
            }
        }
        .sheet(isPresented: Binding(
            get: { shareImage != nil },
            set: { if !$0 { shareImage = nil } }
        )) {
            if let shareImage {
                ActivityShareSheet(items: [shareImage])
            }
        }
        .task {
            guard places.isEmpty else { return }
            places = await ContentClient.shared.offlineFirstPlaces()
            isLoading = false
        }
    }

    // MARK: - Header

    private var passportHeader: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            HStack {
                Text("WUHAN PASSPORT")
                    .font(DesignSystem.Typeface.overline)
                    .tracking(1.8)
                    .foregroundStyle(DesignSystem.accent)
                Spacer()
                Text("武汉护照")
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(DesignSystem.textTertiary)
            }

            HStack(alignment: .firstTextBaseline, spacing: DesignSystem.Space.xs) {
                Text("\(visitedPlaces.count)")
                    .font(.system(size: countSize, weight: .bold, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textPrimary)
                Text("/ \(places.count) places")
                    .font(DesignSystem.Typeface.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textSecondary)
                Spacer()
            }

            progressBar

            Text("Tap “Visited / Stamp” on any place to collect its seal. Stamps stay on this device — no account, no network.")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            if !visitedPlaces.isEmpty {
                Button {
                    renderPassportCard()
                } label: {
                    Label("Share passport card", systemImage: "square.and.arrow.up")
                        .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                                .fill(DesignSystem.accentLight)
                        )
                        .foregroundStyle(DesignSystem.accent)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(DesignSystem.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nothingCard()
    }

    private var progressBar: some View {
        let total = max(places.count, 1)
        let stampedCount = visitedPlaces.count
        let fraction = min(max(Double(stampedCount) / Double(total), 0), 1)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(DesignSystem.surfaceMuted)
                Capsule()
                    .fill(DesignSystem.accent)
                    .frame(width: max(geo.size.width * fraction, stampedCount > 0 ? 8 : 0))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    // MARK: - Regions

    @ViewBuilder
    private func regionSectionIfAny(_ region: WuhanRegion) -> some View {
        let regionPlaces = places.filter { $0.wuhanRegion == region }
        if !regionPlaces.isEmpty {
            regionSection(region, places: regionPlaces)
        }
    }

    private func regionSection(_ region: WuhanRegion, places: [Place]) -> some View {
        let stamped = places.filter { store.isVisited($0.id) }.count
        return VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.packBand("rw-passport-\(region.rawValue)", ratio: 3.0 / 2.0)
            HStack(alignment: .firstTextBaseline, spacing: DesignSystem.Space.xs) {
                Text(region.title)
                    .font(DesignSystem.Typeface.title3)
                    .foregroundStyle(DesignSystem.textPrimary)
                Text(region.zhName)
                    .font(.system(.subheadline, design: .serif).weight(.medium))
                    .foregroundStyle(region.color)
                Spacer()
                Text("\(stamped) / \(places.count)")
                    .font(DesignSystem.Typeface.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(region.color.opacity(0.12)))
            }

            Text(region.blurb)
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textTertiary)

            LazyVGrid(columns: columns, spacing: DesignSystem.Space.sm) {
                ForEach(places) { place in
                    NavigationLink {
                        PlaceDetailView(place: place)
                    } label: {
                        PassportStampCard(
                            place: place,
                            region: region,
                            isVisited: store.isVisited(place.id),
                            stampDate: store.stampDate(for: place.id)
                        )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    private var footerNote: some View {
        Text("\(places.count) places across Hankou, Wuchang and Hanyang. Progress is stored locally on this device.")
            .font(DesignSystem.Typeface.caption2)
            .foregroundStyle(DesignSystem.textTertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }

    // MARK: - Share

    @MainActor
    private func renderPassportCard() {
        let visited = visitedPlaces
        guard !visited.isEmpty else { return }
        let card = PassportShareCard(
            visitedPlaces: visited,
            stampDates: store.stampDates,
            totalPlaces: places.count
        )
        let renderer = ImageRenderer(content: card.environment(\.colorScheme, .light))
        renderer.scale = 3
        shareImage = renderer.uiImage
    }
}

// MARK: - Stamp seal

/// Circular ink seal used on Passport cards, the detail-screen stamp burst
/// and the shared passport image. Not interactive, so it is hidden from
/// accessibility; the surrounding card carries the label.
struct StampSealView: View {
    let text: String
    let region: WuhanRegion
    var diameter: CGFloat = 92
    var rotationDegrees: Double = -8
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    private var scaledDiameter: CGFloat {
        min(diameter * scale, diameter * 1.45)
    }

    var body: some View {
        let d = scaledDiameter
        ZStack {
            Circle()
                .fill(region.color.opacity(0.08))
            Circle()
                .strokeBorder(region.color.opacity(0.9), lineWidth: max(1.5, d * 0.035))
            Circle()
                .strokeBorder(region.color.opacity(0.55), lineWidth: max(0.75, d * 0.012))
                .padding(d * 0.075)
            VStack(spacing: d * 0.02) {
                Text("WUHAN")
                    .font(.system(size: d * 0.1, weight: .heavy))
                    .tracking(d * 0.015)
                    .monospacedDigit()
                Text(text)
                    .font(.system(size: d * 0.17, weight: .heavy, design: .serif))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .padding(.horizontal, d * 0.16)
                Text(region.zhName)
                    .font(.system(size: d * 0.11, weight: .semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(region.color)
            .multilineTextAlignment(.center)
        }
        .frame(width: d, height: d)
        .rotationEffect(.degrees(rotationDegrees))
        .accessibilityHidden(true)
    }
}

// MARK: - Stamp card

private struct PassportStampCard: View {
    let place: Place
    let region: WuhanRegion
    let isVisited: Bool
    let stampDate: Date?

    private var chineseName: String {
        place.nameZh?.isEmpty == false ? place.nameZh! : place.name
    }

    /// 按地点 ID 确定性派生手工盖章微倾角（-11° ... -3°），避免每枚章机械一致。
    private var stampTilt: Double {
        let sum = place.id.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return -11.0 + Double(abs(sum) % 9)
    }

    /// 按地点 ID 派生的实景照片资源名（scripts/fetch_place_photos.py 生成）。
    private var placeArtName: String {
        "rw-place-" + place.id.replacingOccurrences(of: "place-", with: "")
    }

    var body: some View {
        VStack(spacing: 8) {
            if isVisited {
                StampSealView(text: chineseName, region: region, diameter: 92, rotationDegrees: stampTilt)
                    .modifier(StampPressIn())
            } else if DesignSystem.hasPackArt(placeArtName) {
                // 原先每个未去过的格子都是一个 seal 符号，四十格一模一样，
                // 看起来就是占位符。改成实景圆图，虚线环保留「待盖章」的语义。
                Image(placeArtName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 82, height: 82)
                    .clipShape(Circle())
                    .overlay(
                        Circle().strokeBorder(
                            DesignSystem.divider,
                            style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])
                        )
                    )
                    .accessibilityHidden(true)
            } else {
                ZStack {
                    Circle().fill(DesignSystem.surfaceMuted)
                    Circle()
                        .strokeBorder(
                            DesignSystem.divider,
                            style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])
                        )
                    Image(systemName: "seal")
                        .font(.title3)
                        .foregroundStyle(DesignSystem.textTertiary.opacity(0.7))
                }
                .frame(width: 82, height: 82)
            }

            Text(chineseName)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(isVisited ? DesignSystem.textPrimary : DesignSystem.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(place.name)
                .font(DesignSystem.Typeface.caption2)
                .foregroundStyle(DesignSystem.textTertiary)
                .lineLimit(1)

            if isVisited, let stampDate {
                Text(stampDate.formatted(date: .abbreviated, time: .omitted))
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(region.color)
            } else {
                Text("Not stamped")
                    .font(DesignSystem.Typeface.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignSystem.Space.md)
        .padding(.horizontal, DesignSystem.Space.sm)
        .nothingCard(cornerRadius: DesignSystem.Radius.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isVisited ? "\(place.name), stamped" : "\(place.name), not stamped yet")
    }
}

/// Simple "pressed into paper" entrance for a fresh seal: scales down from
/// oversized with a spring so the stamp appears to land on the card.
private struct StampPressIn: ViewModifier {
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1 : (landed ? 1 : 1.55))
            .opacity(reduceMotion ? 1 : (landed ? 1 : 0))
            .onAppear {
                if reduceMotion {
                    landed = true
                } else {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
                        landed = true
                    }
                }
            }
    }
}
