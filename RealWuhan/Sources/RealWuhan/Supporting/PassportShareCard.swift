import SwiftUI

/// Long-image recap of the traveller's Wuhan Passport. Grouped by the three
/// historic towns, one row per stamped place. Rendered at 3x by ImageRenderer
/// and shared through the native `ActivityShareSheet`.
struct PassportShareCard: View {
    let visitedPlaces: [Place]
    let stampDates: [String: Date]
    let totalPlaces: Int

    private struct RegionGroup: Identifiable {
        let region: WuhanRegion
        let places: [Place]
        var id: String { region.id }
    }

    private var groups: [RegionGroup] {
        WuhanRegion.allCases.compactMap { region -> RegionGroup? in
            let items = visitedPlaces.filter { $0.wuhanRegion == region }
            return items.isEmpty ? nil : RegionGroup(region: region, places: items)
        }
    }

    /// Header + region blocks + footer + 24pt padding on both ends. Every
    /// block height is fixed so the long image never clips the last row.
    private var cardHeight: CGFloat {
        let padding: CGFloat = 48
        let header: CGFloat = 112
        let regionBlocks = groups.reduce(CGFloat(0)) { $0 + 38 + CGFloat($1.places.count) * 44 }
        let footer: CGFloat = 64
        return padding + header + regionBlocks + footer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("REALWUHAN")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2.4)
                    .foregroundStyle(DesignSystem.accent)
                Spacer()
                Text("武汉护照")
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(DesignSystem.textTertiary)
            }

            Text("Wuhan Passport")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(DesignSystem.textPrimary)
                .padding(.top, 14)

            Text("\(visitedPlaces.count) of \(totalPlaces) places stamped")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DesignSystem.textSecondary)
                .padding(.top, 6)

            Rectangle()
                .fill(DesignSystem.hairline)
                .frame(height: 1)
                .padding(.top, 16)

            ForEach(groups) { group in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(group.region.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(DesignSystem.textPrimary)
                    Text(group.region.zhName)
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .foregroundStyle(group.region.color)
                    Spacer()
                    Text("\(group.places.count) \(group.places.count == 1 ? "stamp" : "stamps")")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DesignSystem.textTertiary)
                }
                .padding(.top, 16)
                .padding(.bottom, 4)

                ForEach(group.places) { place in
                    stampRow(place, region: group.region)
                        .frame(height: 44)
                }
            }

            Rectangle()
                .fill(DesignSystem.hairline)
                .frame(height: 1)
                .padding(.top, 18)

            HStack {
                Text("Collected offline on this device")
                Spacer()
                Text(Date().formatted(date: .abbreviated, time: .omitted))
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(DesignSystem.textTertiary)
            .padding(.top, 12)

            Text("Hot dry noodles, two rivers, three towns — 武汉")
                .font(.system(size: 11))
                .foregroundStyle(DesignSystem.textTertiary)
                .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 360, height: cardHeight, alignment: .topLeading)
        .background(DesignSystem.canvas)
    }

    private func stampRow(_ place: Place, region: WuhanRegion) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .strokeBorder(region.color.opacity(0.9), lineWidth: 1.5)
                Circle()
                    .strokeBorder(region.color.opacity(0.5), lineWidth: 0.75)
                    .padding(3)
                Text(String(chineseName(for: place).prefix(1)))
                    .font(.system(size: 13, weight: .bold, design: .serif))
                    .foregroundStyle(region.color)
            }
            .frame(width: 30, height: 30)
            .rotationEffect(.degrees(-8))

            VStack(alignment: .leading, spacing: 1) {
                Text(chineseName(for: place))
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundStyle(DesignSystem.textPrimary)
                    .lineLimit(1)
                Text(place.name)
                    .font(.system(size: 11))
                    .foregroundStyle(DesignSystem.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(stampLabel(for: place))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(DesignSystem.textTertiary)
        }
    }

    private func chineseName(for place: Place) -> String {
        if let zh = place.nameZh, !zh.isEmpty { return zh }
        return place.name
    }

    private func stampLabel(for place: Place) -> String {
        guard let date = stampDates[place.id] else { return "Stamped" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
