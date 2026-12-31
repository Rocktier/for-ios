import SwiftUI

/// Three-card first-launch walkthrough. Skippable in one tap and replayable from Settings.
public struct LongownOnboardingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    private let onFinish: () -> Void

    public init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    private struct Card {
        let symbol: String
        let artwork: String
        let title: String
        let body: String
    }

    private var cards: [Card] {
        [
            Card(
                symbol: "chart.line.downtrend.xyaxis",
                artwork: "lo-onboard-decay",
                title: String(localized: "Cost per day falls every morning."),
                body: String(localized: "Add a price and date — watch the daily cost decay. The widget updates at midnight.")
            ),
            Card(
                symbol: "slider.horizontal.3",
                artwork: "lo-onboard-calibrator",
                title: String(localized: "Calm before you buy."),
                body: String(localized: "Slide expected years and resale value. Park impulse buys on a 7-day watchlist.")
            ),
            Card(
                symbol: "doc.richtext",
                artwork: "lo-onboard-dossier",
                title: String(localized: "A lifetime record, offline."),
                body: String(localized: "Log repairs, warranties and receipts. Export a vector PDF dossier. No account, no tracking, one-time purchase.")
            ),
        ]
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        HStack {
                    Spacer()
                    Button {
                        finish()
                    } label: {
                        Text(String(localized: "Skip"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.accentText)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("onboarding.skip")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ZStack {
                    ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                        if index == page {
                            cardView(card, index: index)
                                .transition(.opacity)
                        }
                    }
                }
                .animation(.easeOut(duration: 0.18), value: page)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack(spacing: 8) {
                    ForEach(0..<cards.count, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? theme.accent : theme.foreground.opacity(0.18))
                            .frame(width: index == page ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 20)

                Button {
                    if page < cards.count - 1 {
                        withAnimation(.easeOut(duration: 0.2)) { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(page < cards.count - 1
                        ? String(localized: "Next")
                        : String(localized: "Start my ledger"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.accent))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(page < cards.count - 1 ? "onboarding.next" : "onboarding.done")
                        .padding(.horizontal, 20)
                        .padding(.bottom, 18)
                        .frame(maxWidth: 560)
                    }
                    .frame(minHeight: proxy.size.height)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func cardView(_ card: Card, index: Int) -> some View {
        VStack(spacing: 22) {
            Spacer(minLength: 8)
            Group {
                if let art = LongownArt.image(card.artwork) {
                    art
                        .resizable()
                        .scaledToFill()
                        .frame(width: 240, height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                } else {
                    Image(systemName: card.symbol)
                        .font(.system(size: 64, weight: .regular))
                        .foregroundStyle(theme.accentText)
                        .frame(width: 168, height: 168)
                        .background(RoundedRectangle(cornerRadius: 42, style: .continuous).fill(theme.accent.opacity(0.16)))
                }
            }
            Text(card.title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.foreground)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(card.body)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(theme.foreground.opacity(0.68))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: 560)
        .accessibilityIdentifier("onboarding.card.\(index)")
    }

    private func finish() {
        onFinish()
        dismiss()
    }
}

extension LongownOnboardingView {
    /// `launchArguments = ["-uiTestSkipOnboarding"]` is a lone token: UserDefaults only parses paired
    /// `-key YES` forms, so check the raw argv too.
    public static func shouldPresent(defaults: UserDefaults = .standard) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-uiTestSkipOnboarding") { return false }
        if defaults.bool(forKey: "uiTestSkipOnboarding") { return false }
        return !defaults.bool(forKey: completionKey)
    }

    public static let completionKey = "longown.onboarding.done"

    public static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completionKey)
    }

    public static func reset(defaults: UserDefaults = .standard) {
        defaults.set(false, forKey: completionKey)
    }
}
