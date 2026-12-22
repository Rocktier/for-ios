import SwiftUI

/// Full tip text. Search results and bookmarks used to render tips as dead
/// rows; this is the destination that makes them tappable.
struct TipDetailView: View {
    let tip: Tip
    @StateObject private var favStore = FavoritesStore.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                HStack(spacing: DesignSystem.Space.xs) {
                    if !tip.category.isEmpty {
                        Text(PlaceCategory.displayName(tip.category))
                            .font(DesignSystem.Typeface.overline)
                            .tracking(1.2)
                            .foregroundStyle(DesignSystem.accent)
                    }
                    Spacer()
                    Button {
                        favStore.toggle(FavoriteItem(
                            id: tip.id,
                            type: .tip,
                            title: tip.title,
                            summary: tip.body,
                            dateSaved: Date()
                        ))
                    } label: {
                        Image(systemName: favStore.isSaved(tip.id) ? "star.fill" : "star")
                            .font(.body)
                            .foregroundStyle(favStore.isSaved(tip.id) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel(favStore.isSaved(tip.id) ? "Remove bookmark" : "Bookmark tip")
                }

                Text(tip.title)
                    .font(DesignSystem.Typeface.title2)
                    .foregroundStyle(DesignSystem.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(tip.body)
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Checked \(FormattingHelpers.shortDateString(from: tip.updatedAt))")
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.textTertiary)
                    .padding(.top, DesignSystem.Space.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DesignSystem.Space.lg)
            .nothingCard()
            .padding(.horizontal, DesignSystem.Space.lg)
            .padding(.top, DesignSystem.Space.sm)
            .padding(.bottom, DesignSystem.Space.xxl)
        }
        .modernListBackground()
        .navigationTitle("Tip")
        .navigationBarTitleDisplayMode(.inline)
    }
}
