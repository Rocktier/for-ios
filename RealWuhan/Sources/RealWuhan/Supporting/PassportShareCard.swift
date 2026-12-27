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
        let mapBand: CGFloat = 136
        let regionBlocks = groups.reduce(CGFloat(0)) { $0 + 38 + CGFloat($1.places.count) * 44 }
        let footer: CGFloat = 64
        return padding + header + mapBand + regionBlocks + footer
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

            threeTownsFootprintCanvas
                .frame(height: 120)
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

    /// 极简两江三镇几何底纹 + 已盖章地标真实经纬度朱砂足迹连线（100% 离线确定性矢量渲染）。
    private var threeTownsFootprintCanvas: some View {
        let stampedCoords: [(place: Place, lat: Double, lon: Double)] = visitedPlaces
            .compactMap { place -> (Place, Double, Double)? in
                guard let c = place.coordinate else { return nil }
                return (place, c.latitude, c.longitude)
            }
            .sorted { (stampDates[$0.place.id] ?? .distantPast) < (stampDates[$1.place.id] ?? .distantPast) }

        return Canvas { ctx, size in
            // 纸感底框
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 12), with: .color(DesignSystem.surfaceMuted))

            // 抽象长江（西南→东北）与汉江（西→中交汇）几何丝带
            var yangtze = Path()
            yangtze.move(to: CGPoint(x: size.width * 0.04, y: size.height * 0.90))
            yangtze.addCurve(
                to: CGPoint(x: size.width * 0.96, y: size.height * 0.14),
                control1: CGPoint(x: size.width * 0.42, y: size.height * 0.72),
                control2: CGPoint(x: size.width * 0.58, y: size.height * 0.34)
            )
            ctx.stroke(yangtze, with: .color(DesignSystem.river.opacity(0.24)), style: StrokeStyle(lineWidth: 9, lineCap: .round))

            var han = Path()
            han.move(to: CGPoint(x: size.width * 0.02, y: size.height * 0.44))
            han.addQuadCurve(
                to: CGPoint(x: size.width * 0.48, y: size.height * 0.56),
                control: CGPoint(x: size.width * 0.28, y: size.height * 0.48)
            )
            ctx.stroke(han, with: .color(DesignSystem.river.opacity(0.20)), style: StrokeStyle(lineWidth: 5, lineCap: .round))

            // 投影真实盖章坐标到画布（武汉核心经纬框：lat 30.48...30.65, lon 114.20...114.44）
            func project(lat: Double, lon: Double) -> CGPoint {
                let nx = min(max((lon - 114.20) / 0.24, 0.08), 0.92)
                let ny = 1.0 - min(max((lat - 30.48) / 0.17, 0.12), 0.88)
                return CGPoint(x: size.width * nx, y: size.height * ny)
            }

            let pts = stampedCoords.map { project(lat: $0.lat, lon: $0.lon) }
            if pts.count > 1 {
                var trail = Path()
                trail.move(to: pts[0])
                for pt in pts.dropFirst() { trail.addLine(to: pt) }
                ctx.stroke(
                    trail,
                    with: .color(DesignSystem.accent.opacity(0.65)),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 3])
                )
            }
            for pt in pts {
                let dot = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
                ctx.fill(Path(ellipseIn: dot), with: .color(DesignSystem.accent))
                ctx.stroke(Path(ellipseIn: dot), with: .color(.white), lineWidth: 1.2)
            }
        }
        .overlay(alignment: .bottomLeading) {
            Text("HANKOU · WUCHANG · HANYANG")
                .font(.system(size: 8.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(DesignSystem.textTertiary)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
        }
    }
}
