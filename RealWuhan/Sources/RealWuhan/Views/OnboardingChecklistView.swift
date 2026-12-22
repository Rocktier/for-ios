import SwiftUI

/// Shown once on first launch. The three things that actually block a foreign
/// traveller in the first hour: a payment app that accepts a foreign card, a
/// data plan that works, and knowing the guide itself needs no network.
struct OnboardingChecklistView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasSeenArrivalChecklist") private var hasSeenChecklist = false

    /// Optional jump to a Survival anchor. When set, tapping the first two
    /// cards closes the sheet and hands the anchor back to the caller.
    var onSelectShortcut: ((String) -> Void)?

    private struct Item: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let detail: String
        let anchor: String?
    }

    private let items: [Item] = [
        Item(
            icon: "creditcard",
            title: "Link a foreign card",
            detail: "Alipay and WeChat Pay accept Visa and Mastercard. Set this up before you fly.",
            anchor: "internet"
        ),
        Item(
            icon: "antenna.radiowaves.left.and.right",
            title: "Sort out data",
            detail: "A travel eSIM or a local SIM at the airport. Google services need a VPN here.",
            anchor: "internet"
        ),
        Item(
            icon: "arrow.down.circle",
            title: "Nothing to download",
            detail: "Every story, place and the offline map ship inside this app. Test it in airplane mode.",
            anchor: nil
        ),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                    Text("Before you land")
                        .font(DesignSystem.Typeface.title)
                        .foregroundStyle(DesignSystem.textPrimary)
                    Text("Three minutes now saves an hour at the airport.")
                        .font(DesignSystem.Typeface.body)
                        .foregroundStyle(DesignSystem.textSecondary)

                    ForEach(items) { item in
                        if let anchor = item.anchor {
                            Button {
                                hasSeenChecklist = true
                                onSelectShortcut?(anchor)
                                dismiss()
                            } label: {
                                checkRow(item, tappable: true)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        } else {
                            checkRow(item, tappable: false)
                        }
                    }

                    Button {
                        hasSeenChecklist = true
                        dismiss()
                    } label: {
                        Text("Start exploring")
                            .font(DesignSystem.Typeface.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                                    .fill(DesignSystem.accent)
                            )
                            .foregroundStyle(DesignSystem.textOnAccent)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .padding(.top, DesignSystem.Space.sm)
                }
                .padding(DesignSystem.Space.lg)
            }
            .modernListBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Skip") {
                        hasSeenChecklist = true
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func checkRow(_ item: Item, tappable: Bool) -> some View {
        HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
            Image(systemName: item.icon)
                .font(.body.weight(.medium))
                .foregroundStyle(DesignSystem.accent)
                .frame(width: 38, height: 38)
                .background(Circle().fill(DesignSystem.accentLight))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                    .foregroundStyle(DesignSystem.textPrimary)
                Text(item.detail)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if tappable {
                Spacer(minLength: DesignSystem.Space.xs)
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(DesignSystem.textTertiary)
            }
        }
        .padding(DesignSystem.Space.md)
        .nothingCard(cornerRadius: DesignSystem.Radius.md)
        .accessibilityAddTraits(tappable ? .isButton : [])
    }
}
