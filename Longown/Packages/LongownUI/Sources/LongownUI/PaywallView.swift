import SwiftUI
import StoreKit
import LongownCore

/// Blurred "what you just entered" card shown above the paywall when a free
/// user hits the active-item limit while saving a new item.
public struct PaywallPreview: Sendable, Equatable {
    public let name: String
    public let estimatedDailyCost: Double
    public let currencyCode: String

    public init(name: String, estimatedDailyCost: Double, currencyCode: String) {
        self.name = name
        self.estimatedDailyCost = estimatedDailyCost
        self.currencyCode = currencyCode
    }
}

/// Restrained one-time purchase. No subscription, no timer, no anxiety copy.
public struct PaywallView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var markSize: CGFloat = 46
    @ScaledMetric(relativeTo: .title) private var dailySize: CGFloat = 30

    /// 活体日均的持有天数，默认停在一年里最不起眼的那一档。
    @State private var amortDays = 100.0

    private let product: Product?
    private let isUnlocked: Bool
    private let preview: PaywallPreview?
    private let onPurchase: () -> Void
    private let onRestore: () -> Void
    /// 显式关闭回调。嵌套 sheet 里 `dismiss()` 可能不生效，由宿主清绑定。
    private let onClose: (() -> Void)?

    public init(
        product: Product?,
        isUnlocked: Bool,
        preview: PaywallPreview? = nil,
        onPurchase: @escaping () -> Void,
        onRestore: @escaping () -> Void,
        onError: @escaping (String) -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.product = product
        self.isUnlocked = isUnlocked
        self.preview = preview
        self.onPurchase = onPurchase
        self.onRestore = onRestore
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                content
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(String(localized: "Longown Pro"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Button {
                    if let onClose { onClose() } else { dismiss() }
                } label: {
                    Text(String(localized: "Close"))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("paywall.close")
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "infinity")
                .font(.system(size: markSize))
                .foregroundStyle(theme.accentText)

            Text(String(localized: "Keep the things you love. Watch them cost less every day."))
                .font(.title2.weight(.semibold))

            Text(String(localized: "Avoid one impulse buy — pays for itself 10×"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.accentText)
                .fixedSize(horizontal: false, vertical: true)

            if !isUnlocked, let preview {
                limitPreviewCard(preview)
                amortizationFootnote
            } else {
                amortizationCard
            }

            featureList
            actionArea

            Text(String(localized: "No subscription. No ads. No tracking."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    /// 活体日均：把一次性买断按「你打算用它多少天」摊开，拖滑块看数字自己往下掉。
    ///
    /// 数字只用商品价做除法，不掺任何行情假设；格式化走 StoreKit 自带的
    /// `priceFormatStyle`，这样日元/KRW 天然是 0 位小数，也不会把 App Store 的
    /// 结算币种和用户自选的展示币种混进同一句话。
    @ViewBuilder
    private var amortizationCard: some View {
        if !isUnlocked, let product {
            let daily = product.price / Decimal(amortDays)
            CardSurface {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(String(localized: "Estimated Cost Per Day"))
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(product.priceFormatStyle.format(daily))
                            .font(.system(size: dailySize, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : .snappy, value: daily)
                        Text("/ \(String(localized: "day"))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Slider(value: $amortDays, in: 30...365, step: 5) {
                        Text(String(localized: "Days held"))
                    } minimumValueLabel: {
                        Text("30")
                    } maximumValueLabel: {
                        Text("365")
                    }
                    .tint(theme.accentText)
                    .accessibilityIdentifier("paywall.amortDays")
                    Text(String(format: String(localized: "%lld days of ownership"), Int(amortDays)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if isTinyDaily(daily, product: product) {
                        Text(String(localized: "Approximate — rounded for display."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("paywall.amortization")
        }
    }

    /// When the paywall is opened by the 4th-item limit, keep attention on the
    /// blurred item card and collapse Pro's own amortization into one footnote.
    @ViewBuilder
    private var amortizationFootnote: some View {
        if !isUnlocked, let product {
            let yearlyDaily = product.price / Decimal(365)
            Text(String(
                format: String(localized: "Pro itself: %@ / day over a year"),
                product.priceFormatStyle.format(yearlyDaily)
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("paywall.amortizationFootnote")
        }
    }

    private func isTinyDaily(_ daily: Decimal, product: Product) -> Bool {
        let zeroDecimal = CurrencyFormat.usesZeroDecimals(product.priceFormatStyle.currencyCode)
        let threshold = zeroDecimal ? Decimal(string: "0.5") ?? 1 : Decimal(string: "0.01") ?? 0
        return daily < threshold
    }

    /// Entered item name + blurred Cost/day estimate; never saves the item.
    private func limitPreviewCard(_ preview: PaywallPreview) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(preview.name)
                .font(.headline)
                .lineLimit(1)
            ZStack {
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(String(localized: "Starting Rate"))
                    CostRateText(
                        rate: preview.estimatedDailyCost,
                        currencyCode: preview.currencyCode,
                        size: 30
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .blur(radius: 7)
                .accessibilityHidden(true)
                Image(systemName: "lock.fill")
                    .font(.title3)
                    .foregroundStyle(theme.accentText)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.accent.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.accent.opacity(0.28), lineWidth: 1)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(String(localized: "Starting Rate") + ": " + CurrencyFormat.string(preview.estimatedDailyCost, code: preview.currencyCode)))
            Text(String(localized: "Unlock Pro to save this item"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("paywall.limitPreview")
    }

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 12) {
            feature(String(localized: "Unlimited active items"))
            feature(String(localized: "All 8 themes"))
            feature(String(localized: "All 5 poster templates"))
            feature(String(localized: "CSV, JSON and PDF export"))
            feature(String(localized: "Vector PDF dossiers for warranty and resale"))
            feature(String(localized: "Unlimited receipt OCR and Clean Cutout"))
            feature(String(localized: "All collection share cards"))
            feature(String(localized: "One-time purchase, no subscription"))
        }
    }

    private func feature(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark")
                .foregroundStyle(theme.accentText)
            Text(text)
                .font(.subheadline)
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        if isUnlocked {
            Label(String(localized: "Pro is already unlocked"), systemImage: "checkmark.circle.fill")
                .foregroundStyle(theme.accentText)
        } else {
            VStack(spacing: 10) {
                if let product {
                    Text(String(format: String(localized: "%@ once · No subscription"), product.displayPrice))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("paywall.priceAnchor")
                }
                Button { onPurchase() } label: {
                    Text(buttonTitle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .foregroundStyle(theme.buttonText)
                .accessibilityIdentifier("paywall.buy")

                Button(String(localized: "Restore Purchase")) { onRestore() }
                    .font(.footnote)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    private var buttonTitle: String {
        guard let product else { return String(localized: "Buy Once") }
        return product.displayPrice + " — " + String(localized: "Buy Once")
    }
}
