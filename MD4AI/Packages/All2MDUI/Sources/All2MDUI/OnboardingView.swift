import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Three-card first-launch walkthrough. Skippable in one tap and replayable from Settings.
public struct MDOnboardingView: View {
    @Environment(\.mdTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    private let onFinish: (_ completedAll: Bool) -> Void

    public init(onFinish: @escaping (_ completedAll: Bool) -> Void) {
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
                symbol: "doc.text.magnifyingglass",
                artwork: "md-onboard-convert",
                title: L10n.t("Turn any file into clean Markdown."),
                body: L10n.t("PDF, Office, CSV, text and images convert on device.")
            ),
            Card(
                symbol: "checklist",
                artwork: "md-onboard-audit",
                title: L10n.t("Seven checks before you paste."),
                body: L10n.t("A1–A7 flag broken tables, mixed headings and stray noise.")
            ),
            Card(
                symbol: "lock.shield",
                artwork: "md-onboard-privacy",
                title: L10n.t("Nothing leaves this device."),
                body: L10n.t("No account, no upload, no tracking. One-time purchase.")
            ),
        ]
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button {
                        finish(completedAll: false)
                    } label: {
                        Text(L10n.t("Skip"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.secondary)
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
                            .fill(index == page ? theme.accent : theme.hairline)
                            .frame(width: index == page ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 20)

                Button {
                    if page < cards.count - 1 {
                        withAnimation(.easeOut(duration: 0.2)) { page += 1 }
                    } else {
                        finish(completedAll: true)
                    }
                } label: {
                    Text(page < cards.count - 1
                        ? L10n.t("Next")
                        : L10n.t("Open the workbench"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.accent))
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                .accessibilityIdentifier(page < cards.count - 1 ? "onboarding.next" : "onboarding.done")
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
            }
        }
    }

    private func cardView(_ card: Card, index: Int) -> some View {
        VStack(spacing: 22) {
            Spacer(minLength: 8)
            if let art = Self.artImage(card.artwork) {
                art
                    .resizable()
                    .scaledToFill()
                    .frame(width: 220, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 36, style: .continuous)
                            .stroke(theme.hairline, lineWidth: 1)
                    )
            } else {
                Image(systemName: card.symbol)
                    .font(.system(size: 64, weight: .regular))
                    .foregroundStyle(theme.accent)
                    .frame(width: 168, height: 168)
                    .background(RoundedRectangle(cornerRadius: 42, style: .continuous).fill(theme.sunken))
            }
            Text(card.title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(card.body)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 28)
        .accessibilityIdentifier("onboarding.card.\(index)")
    }

    private func finish(completedAll: Bool) {
        onFinish(completedAll)
        dismiss()
    }

    static func artImage(_ name: String) -> Image? {
        #if canImport(UIKit)
        guard UIImage(named: name) != nil else { return nil }
        #endif
        return Image(name)
    }
}

extension MDOnboardingView {
    /// True when the walkthrough should be skipped: a UI test launch argument or a stored completion flag.
    /// `launchArguments = ["-uiTestSkipOnboarding"]` is a lone token: UserDefaults only parses paired
    /// `-key YES` forms, so check the raw argv too.
    public static func shouldPresent(defaults: UserDefaults = .standard) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-uiTestSkipOnboarding") { return false }
        if defaults.bool(forKey: "uiTestSkipOnboarding") { return false }
        return !defaults.bool(forKey: completionKey)
    }

    public static let completionKey = "md4ai.onboarding.done"

    public static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completionKey)
    }
}
