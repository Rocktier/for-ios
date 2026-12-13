import SwiftUI

/// Lightweight card shown when a map pin is tapped. The full detail screen is
/// one tap away; keeping the first step a sheet makes it cheap to scan several
/// pins without leaving the map.
struct PlacePreviewSheet: View {
    let place: Place

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name)
                                .font(DesignSystem.Typeface.title3)
                                .foregroundStyle(DesignSystem.textPrimary)
                            if let nameZh = place.nameZh, !nameZh.isEmpty {
                                Text(nameZh)
                                    .font(DesignSystem.Typeface.subheadline)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                        }
                        Spacer(minLength: DesignSystem.Space.sm)
                        Text(PlaceCategory.displayName(place.category))
                            .font(DesignSystem.Typeface.caption2.weight(.semibold))
                            .foregroundStyle(DesignSystem.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(DesignSystem.surfaceMuted))
                    }

                    Label(place.address, systemImage: "mappin.circle.fill")
                        .font(DesignSystem.Typeface.callout)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .lineLimit(2)

                    if let hours = place.hours, !hours.isEmpty {
                        Label(hours, systemImage: "clock")
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textTertiary)
                            .lineLimit(2)
                    }

                    NavigationLink {
                        PlaceDetailView(place: place)
                    } label: {
                        Text("Open details")
                            .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous)
                                    .fill(DesignSystem.accent)
                            )
                            .foregroundStyle(DesignSystem.textOnAccent)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, DesignSystem.Space.xs)
                }
                .padding(DesignSystem.Space.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .modernListBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
