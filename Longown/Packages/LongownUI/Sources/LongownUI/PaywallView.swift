import SwiftUI
import StoreKit

/// Restrained one-time purchase. No subscription, no timer, no anxiety copy.
public struct PaywallView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    private let product: Product?
    private let isUnlocked: Bool
    private let onPurchase: () -> Void
    private let onRestore: () -> Void
    /// 显式关闭回调。嵌套 sheet 里 `dismiss()` 可能不生效，由宿主清绑定。
    private let onClose: (() -> Void)?

    public init(
        product: Product?,
        isUnlocked: Bool,
        onPurchase: @escaping () -> Void,
        onRestore: @escaping () -> Void,
        onError: @escaping (String) -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.product = product
        self.isUnlocked = isUnlocked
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
                Button(String(localized: "Close")) {
                    if let onClose { onClose() } else { dismiss() }
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "infinity")
                .font(.system(size: 46))
                .foregroundStyle(theme.accent)

            Text(String(localized: "Keep the things you love. Watch them cost less every day."))
                .font(.title2.weight(.semibold))

            featureList
            actionArea

            Text(String(localized: "No subscription. No ads. No tracking."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 12) {
            feature(String(localized: "Unlimited active items"))
            feature(String(localized: "CSV and JSON export"))
            feature(String(localized: "One-time purchase, no subscription"))
        }
    }

    private func feature(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark")
                .foregroundStyle(theme.accent)
            Text(text)
                .font(.subheadline)
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        if isUnlocked {
            Label(String(localized: "Pro is already unlocked"), systemImage: "checkmark.circle.fill")
                .foregroundStyle(theme.accent)
        } else {
            VStack(spacing: 10) {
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
            }
        }
    }

    private var buttonTitle: String {
        guard let product else { return String(localized: "Buy Once") }
        return product.displayPrice + " — " + String(localized: "Buy Once")
    }
}
