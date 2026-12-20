import SwiftUI

/// Lightweight card shown when a map pin is tapped. The full detail screen is
/// one tap away; keeping the first step a sheet makes it cheap to scan several
/// pins without leaving the map.
struct PlacePreviewSheet: View {
    let place: Place
    @StateObject private var coverResolver = PlaceCoverResolver.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    // 详情页早就有这张封面，预览 sheet 却一直是纯文字：
                    // 点地图针脚时正是「这张图好不好看」的决策时刻，
                    // 一张照片比两行字更能决定要不要进去。
                    if let cover = coverResolver.coverPath(for: place) {
                        BundledArticleImage(path: cover)
                            .frame(height: 150)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                    } else {
                        PlaceCoverFallback(district: place.district, category: place.category)
                            .frame(height: 150)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                    }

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
            // 索引在 PlacesView 里加载，但 sheet 可能先于那次 task 出现；
            // loadIfNeeded 自身幂等，这里再点一次名保证封面不是空框。
            .task { await coverResolver.loadIfNeeded() }
        }
    }
}
