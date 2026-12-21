import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import LongownCore
import LongownData

public enum ShareTemplate: String, CaseIterable, Sendable, Hashable, Identifiable {
    case singleItem
    case milestoneJourney
    case collectionSnapshot
    case comparison
    case resale

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .singleItem: return String(localized: "Single Item")
        case .milestoneJourney: return String(localized: "Milestone Journey")
        case .collectionSnapshot: return String(localized: "Collection Snapshot")
        case .comparison: return String(localized: "Worth It vs. Dust Collector")
        case .resale: return String(localized: "Net After Resale")
        }
    }
}

/// Acquisition engine. Five templates, price privacy, 3:4 / 9:16,
/// restrained brand mark. No price shaming, no countdown.
public struct ShareStudioView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items: [OwnedItem]
    private let summary: OwnershipSummary
    private let currencyCode: String
    private let photos: [UUID: Data]
    private let onExport: (Data) -> Void
    private let initialItemId: UUID?
    /// Optional current resale-simulator value for the `.resale` poster.
    private let resaleEstimate: Double?
    /// 显式关闭回调。嵌套 sheet 里 `dismiss()` 在 toolbar 点击下可能不生效，由宿主直接清绑定。
    private let onClose: (() -> Void)?

    @State private var template: ShareTemplate
    @State private var hidePrice = false
    @State private var tall = true
    /// 手指拖动位移（clamp ±120）→ ±6° 3D 微倾，松手 spring 回正。
    @State private var tilt: CGSize = .zero

    private let isPro: Bool
    private let onProTemplateLocked: (() -> Void)?

    public init(
        isPro: Bool,
        onProTemplateLocked: (() -> Void)? = nil,
        items: [OwnedItem],
        summary: OwnershipSummary,
        currencyCode: String,
        photos: [UUID: Data] = [:],
        initialTemplate: ShareTemplate = .singleItem,
        initialItemId: UUID? = nil,
        resaleEstimate: Double? = nil,
        onExport: @escaping (Data) -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.isPro = isPro
        self.onProTemplateLocked = onProTemplateLocked
        self.items = items
        self.summary = summary
        self.currencyCode = currencyCode
        self.photos = photos
        self._template = State(initialValue: initialTemplate)
        self.initialItemId = initialItemId
        self.resaleEstimate = resaleEstimate
        self.onExport = onExport
        self.onClose = onClose
    }

    private var featured: OwnedItem? {
        if let initialItemId, let chosen = items.first(where: { $0.id == initialItemId }) {
            return chosen
        }
        return items.filter { $0.status == .active }
            .max { OwnershipEngine.daysHeld(of: $0) < OwnershipEngine.daysHeld(of: $1) }
    }

    public var body: some View {
        GeometryReader { proxy in
            let posterSize = self.posterSize(in: proxy.size)
            ScrollView {
                VStack(spacing: 12) {
                    Picker(String(localized: "Template"), selection: $template) {
                        ForEach(ShareTemplate.allCases) { item in
                            if !isPro && item != .singleItem {
                                Label(item.title, systemImage: "lock.fill").tag(item)
                            } else {
                                Text(item.title).tag(item)
                            }
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("share.template")

                    // 隐私开关与画幅放在预览之前：4.7" 屏幕上无需滚动就能看到。
                    Toggle(String(localized: "Hide purchase price"), isOn: $hidePrice)
                        .font(.subheadline)
                        .accessibilityIdentifier("share.hidePrice")

                    Picker(String(localized: "Format"), selection: $tall) {
                        Text("3:4").tag(false)
                        Text("9:16").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("share.format")

                    poster
                        .frame(width: posterSize.width, height: posterSize.height)
                        .clipped()
                        .overlay {
                            // 8% 斜向相纸高光：随拖动掠过，静止时几乎不可见。
                            if !reduceMotion {
                                LinearGradient(
                                    colors: [.white.opacity(0), .white.opacity(0.08), .white.opacity(0)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .offset(x: tilt.width * 1.4, y: tilt.height * 1.4)
                                .allowsHitTesting(false)
                            }
                        }
                        .clipShape(posterClipShape)
                        .shadow(radius: 8)
                        .rotation3DEffect(
                            .degrees(reduceMotion ? 0 : degrees(tilt.width)),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.5
                        )
                        .rotation3DEffect(
                            .degrees(reduceMotion ? 0 : degrees(-tilt.height)),
                            axis: (x: 1, y: 0, z: 0),
                            perspective: 0.5
                        )
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    guard !reduceMotion else { return }
                                    tilt = CGSize(
                                        width: max(-120, min(120, value.translation.width)),
                                        height: max(-120, min(120, value.translation.height))
                                    )
                                }
                                .onEnded { _ in
                                    withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.72)) {
                                        tilt = .zero
                                    }
                                }
                        )
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom) {
            Button { render() } label: {
                Label(String(localized: "Save Sharing Card"), systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accent)
            .foregroundStyle(theme.buttonText)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .accessibilityIdentifier("share.save")
        }
        .onChange(of: template) { _, newValue in
            enforceProGate(for: newValue)
        }
        .onAppear {
            enforceProGate(for: template)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(String(localized: "Share Card"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(String(localized: "Close")) {
                    if let onClose { onClose() } else { dismiss() }
                }
                .accessibilityIdentifier("share.close")
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    /// 首屏必须完整看到整张卡：按剩余高度反推宽度，必要时缩小而不是让用户滚动。
    private func posterSize(in available: CGSize) -> CGSize {
        let ratio = tall ? 9.0 / 16.0 : 3.0 / 4.0
        let chrome: CGFloat = 160
        let maxWidth = min(max(180, available.width - 32), 340)
        let maxHeight = max(240, available.height - chrome)
        let width = min(maxWidth, maxHeight * ratio)
        return CGSize(width: width, height: width / ratio)
    }

    private var posterClipShape: AnyShape {
        template == .milestoneJourney
            ? AnyShape(ReceiptShape(teeth: 12, toothDepth: 8))
            : AnyShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func degrees(_ translation: CGFloat) -> Double {
        Double(max(-6, min(6, translation / 20)))
    }

    /// Pro-only templates (everything except single item) fall back to singleItem
    /// and notify the host to present the paywall.
    private func enforceProGate(for candidate: ShareTemplate) {
        guard !isPro, candidate != .singleItem else { return }
        if template != .singleItem {
            template = .singleItem
        }
        onProTemplateLocked?()
    }

    @ViewBuilder
    private var poster: some View {
        Group {
            switch template {
            case .singleItem: singlePoster
            case .milestoneJourney: journeyPoster
            case .collectionSnapshot: collectionPoster
            case .comparison: comparisonPoster
            case .resale: resalePoster
            }
        }
        .environment(\.theme, theme)
    }

    private var singlePoster: some View {
        Group {
            if let item = featured,
               let data = photos[item.id],
               let cgImage = Self.decode(data) {
                fullBleedPoster(item: item, cgImage: cgImage)
            } else {
                plainSinglePoster
            }
        }
    }

    private func fullBleedPoster(item: OwnedItem, cgImage: CGImage) -> some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .background {
                    ZStack {
                        Image(decorative: cgImage, scale: 1)
                            .resizable()
                            .scaledToFill()
                            .blur(radius: 24)
                            .opacity(0.65)
                        Color.black.opacity(0.16)
                        // 商品照片完整入画，不裁切主体；留白由模糊底自然补足。
                        Image(decorative: cgImage, scale: 1)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .clipped()
            LinearGradient(
                colors: [.clear, .black.opacity(0.15), .black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 8) {
                Text(item.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                CostRateText(
                    rate: OwnershipEngine.effectiveCost(of: item),
                    currencyCode: item.currencyCode,
                    style: .system(size: 38, weight: .bold),
                    size: 38
                )
                Text(String(format: NSLocalizedString("%lld days held", comment: ""), OwnershipEngine.daysHeld(of: item)))
                    .font(.caption)
                    .opacity(0.8)
                if !hidePrice {
                    Text(CurrencyFormat.string(item.price, code: item.currencyCode))
                        .font(.caption)
                        .opacity(0.7)
                        .monospacedDigit()
                }
                brandMark
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .clipped()
        .background(theme.background)
    }

    private var plainSinglePoster: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(String(localized: "Cost Per Day"))
            Spacer()
            if let item = featured {
                ItemThumb(
                    data: photos[item.id],
                    name: item.name,
                    accent: theme.accent
                )
                .frame(width: 64, height: 64)
                Text(item.name).font(.title3.weight(.semibold))
                CostRateText(
                    rate: OwnershipEngine.effectiveCost(of: item),
                    currencyCode: item.currencyCode,
                    style: .system(size: 38, weight: .bold)
                )
                Text(String(format: NSLocalizedString("%lld days held", comment: ""), OwnershipEngine.daysHeld(of: item)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(String(localized: "No active item yet"))
                    .foregroundStyle(.secondary)
            }
            if !hidePrice, let item = featured {
                Text(CurrencyFormat.string(item.price, code: item.currencyCode))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            brandMark
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(theme.background)
        .foregroundStyle(theme.foreground)
    }

    private var journeyPoster: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(String(localized: "Milestone Journey"))
            Spacer()
            Text(String(localized: "Day 1 → Today"))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let item = featured {
                let unit = CurrencyFormat.milestoneScale(item.currencyCode)
                let first = CurrencyFormat.string(item.price, code: item.currencyCode)
                let now = CurrencyFormat.string(OwnershipEngine.effectiveCost(of: item), code: item.currencyCode)
                if hidePrice {
                    Text(now).font(.largeTitle.weight(.bold)).monospacedDigit()
                } else {
                    HStack(spacing: 8) {
                        Text(first).font(.title2).foregroundStyle(.secondary).monospacedDigit()
                        Image(systemName: "arrow.right")
                        Text(now).font(.title.weight(.bold)).monospacedDigit()
                    }
                }
                Text(String(format: NSLocalizedString("%lld days of ownership", comment: ""), OwnershipEngine.daysHeld(of: item)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(String(
                    format: NSLocalizedString("%@ down from Day 1", comment: ""),
                    Self.percentText(1 - OwnershipEngine.effectiveCost(of: item) / max(item.price, 1e-9))
                ))
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.accent)
                .monospacedDigit()
                if OwnershipEngine.effectiveCost(of: item) < unit {
                    Text(String(
                        format: NSLocalizedString("Under %@ / day", comment: ""),
                        CurrencyFormat.string(unit, code: item.currencyCode)
                    ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            Spacer()
            barcode
            brandMark
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        // 小票底：锯齿轮廓画在自身上下两侧，导出 JPEG 时不依赖裁剪透明度。
        .background {
            ZStack(alignment: .top) {
                theme.background
                ReceiptShape(teeth: 12, toothDepth: 9)
                    .fill(theme.foreground.opacity(0.05))
                Circle()
                    .fill(theme.background)
                    .frame(width: 12, height: 12)
                    .overlay(Circle().stroke(theme.foreground.opacity(0.18), lineWidth: 1))
                    .padding(.top, 7)
            }
        }
        .foregroundStyle(theme.foreground)
    }

    private var collectionPoster: some View {
        let currencyItems = items.filter { $0.currencyCode == currencyCode }
        let bucket = OwnershipEngine.summary(of: currencyItems)
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(String(localized: "My Long Owners"))
            Text(CurrencyFormat.string(bucket.dailyBurn, code: currencyCode))
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
            Text(String(format: NSLocalizedString("per day across %lld items", comment: ""), bucket.activeCount))
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider().opacity(0.3)
            ForEach(currencyItems.filter { $0.status == .active }.prefix(3)) { item in
                HStack {
                    Text(item.name).lineLimit(1)
                    Spacer()
                    Text(CurrencyFormat.string(OwnershipEngine.effectiveCost(of: item), code: item.currencyCode))
                        .monospacedDigit()
                        .foregroundStyle(theme.accent)
                }
                .font(.subheadline)
            }
            Spacer()
            brandMark
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(theme.background)
        .foregroundStyle(theme.foreground)
    }

    /// Side-by-side best (lowest effective cost/day) vs. worst (highest) active item.
    private var comparisonPoster: some View {
        let active = items
            .filter { $0.status == .active && $0.currencyCode == currencyCode }
            .sorted { OwnershipEngine.effectiveCost(of: $0) < OwnershipEngine.effectiveCost(of: $1) }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(String(localized: "Worth It vs. Dust Collector"))
            Spacer(minLength: 0)
            if active.count >= 2, let best = active.first, let worst = active.last {
                HStack(alignment: .top, spacing: 10) {
                    comparisonColumn(
                        item: best,
                        badge: String(localized: "Worth It"),
                        emphasized: true
                    )
                    comparisonColumn(
                        item: worst,
                        badge: String(localized: "Dust Collector"),
                        emphasized: false
                    )
                }
            } else {
                Text(String(localized: "Add two active items to compare"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            brandMark
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(theme.background)
        .foregroundStyle(theme.foreground)
    }

    private func comparisonColumn(item: OwnedItem, badge: String, emphasized: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(badge)
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
                .kerning(0.8)
                .foregroundStyle(emphasized ? theme.accent : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            ItemThumb(data: photos[item.id], name: item.name, accent: theme.accent)
                .frame(width: 44, height: 44)
            Text(item.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            CostRateText(
                rate: OwnershipEngine.effectiveCost(of: item),
                currencyCode: item.currencyCode,
                style: .system(size: 20, weight: .bold),
                size: 20
            )
            Text(String(format: NSLocalizedString("%lld days held", comment: ""), OwnershipEngine.daysHeld(of: item)))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(theme.accent.opacity(emphasized ? 0.16 : 0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    emphasized ? theme.accent.opacity(0.55) : theme.foreground.opacity(0.08),
                    lineWidth: 1
                )
        )
    }

    /// Net cost after the resale simulator's current estimate for the featured item.
    private var resalePoster: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(String(localized: "Net After Resale"))
            Spacer(minLength: 0)
            if let item = featured {
                let estimate = min(max(0, resaleEstimate ?? 0), max(0, item.price))
                let net = max(0, item.price - estimate)
                Text(item.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                Text(CurrencyFormat.string(net, code: item.currencyCode))
                    .font(.system(size: 38, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if estimate > 0 {
                    HStack(spacing: 6) {
                        Text(String(localized: "Resale"))
                        Spacer(minLength: 4)
                        Text(CurrencyFormat.string(estimate, code: item.currencyCode))
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                if !hidePrice {
                    Text(CurrencyFormat.string(item.price, code: item.currencyCode))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Text(String(format: NSLocalizedString("%lld days held", comment: ""), OwnershipEngine.daysHeld(of: item)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(String(localized: "No active item yet"))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            brandMark
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(theme.background)
        .foregroundStyle(theme.foreground)
    }

    private var brandMark: some View {
        Text("Longown · Cost Per Day")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .kerning(0.5)
    }

    /// 小票底部条码装饰：固定宽度序列，不随数据变化，纯装饰。
    private var barcode: some View {
        let widths: [CGFloat] = [1.5, 3, 1, 2, 4, 1, 2.5, 1, 3, 1.5, 2, 1]
        return HStack(spacing: 2) {
            ForEach(widths.indices, id: \.self) { index in
                Rectangle()
                    .fill(theme.foreground.opacity(0.32))
                    .frame(width: widths[index], height: 16)
            }
        }
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func percentText(_ fraction: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 1
        formatter.minimumFractionDigits = 1
        return formatter.string(from: NSNumber(value: max(0, min(1, fraction)))) ?? "0%"
    }

    private func render() {
        let size = CGSize(width: 1080, height: tall ? 1920 : 1440)
        let scheme: ColorScheme = theme.appearance == .dark ? .dark : .light
        let direction: LayoutDirection = Locale.current.language.languageCode?.identifier == "ar"
            ? .rightToLeft : .leftToRight
        let renderer = ImageRenderer(content: poster
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, scheme)
            .environment(\.layoutDirection, direction)
            .environment(\.theme, theme)
        )
        guard let image = renderer.cgImage else { return }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, UTType.jpeg.identifier as CFString, 1, nil
        ) else { return }
        CGImageDestinationAddImage(
            destination, image,
            [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination) else { return }
        onExport(data as Data)
    }
}
