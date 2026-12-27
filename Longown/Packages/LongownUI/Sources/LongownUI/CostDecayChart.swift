import SwiftUI
import LongownCore

/// Day 1 peak falling toward today's low rate. Pure SwiftUI Path so it renders
/// inside ImageRenderer for ASO / widget snapshots without Charts overhead.
///
/// 视觉语言：主线折旧曲线 + 8–10 条 0.5pt 半透明丝线包络（opacity 0.06–0.28 递减）
/// + 拖拽时的发光准星（细竖线 + 锚点 + 既有 tooltip）。装饰层做 6s 完整正弦
/// 微呼吸（无 spring 过冲、无高频闪烁）；Scrubbing、Reduce Motion 或 UI 测试时
/// 冻结为静态终态，交互保持可用。
public struct CostDecayChart: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let item: OwnedItem
    private let currencyCode: String
    @State private var trim: CGFloat = 0
    @State private var scrubFraction: CGFloat?
    @State private var selectedMarker: CostDecayEventMarker?

    /// 6s 完整正弦周期（规范 4s–8s），低频、无过冲。
    private static let breathPeriod: Double = 6.0
    /// 10 条平行丝线：相对主曲线的纵向偏移（占画布高度比例）与透明度，0.28 → 0.06 递减。
    private static let silkLines: [(offset: CGFloat, opacity: Double)] = [
        (-0.27, 0.06), (-0.21, 0.09), (-0.15, 0.13), (-0.09, 0.19), (-0.03, 0.26),
        (0.03, 0.28), (0.09, 0.22), (0.15, 0.15), (0.21, 0.10), (0.27, 0.07),
    ]

    public init(item: OwnedItem, currencyCode: String) {
        self.item = item
        self.currencyCode = currencyCode
    }

    private var netCost: Double { OwnershipEngine.netCost(of: item) }
    private var todayRate: Double { OwnershipEngine.effectiveCost(of: item) }
    private var seriesPoints: [CostDecayPoint] {
        CostDecaySeries.points(for: item, samples: 41, scale: .squareRoot)
    }
    private var markers: [CostDecayEventMarker] {
        CostDecaySeries.eventMarkers(for: item, scale: .squareRoot)
    }
    private var dayOneRate: Double {
        max(seriesPoints.map(\.rate).max() ?? netCost, 1e-9)
    }
    private var totalDays: Int { OwnershipEngine.daysHeld(of: item) }
    private var nextThreshold: Double? { MilestoneEngine.progress(for: item).nextThreshold }

    private var dropFraction: Double {
        guard dayOneRate > 0 else { return 0 }
        return min(1, max(0, 1 - todayRate / dayOneRate))
    }

    private var dropText: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 1
        formatter.minimumFractionDigits = 1
        return formatter.string(from: NSNumber(value: dropFraction)) ?? "0%"
    }

    /// 呼吸/连续动效只在非 Scrubbing、非 Reduce Motion、非 UI 测试时运行。
    private var ambientPaused: Bool {
        reduceMotion || scrubFraction != nil || !AmbientMotion.allowsAmbientLoop
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if scrubFraction != nil {
                Text(scrubSummary)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.accentText)
                    .monospacedDigit()
            } else if let selectedMarker {
                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                    Text(eventBanner(for: selectedMarker))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.accentText)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button {
                        self.selectedMarker = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            GeometryReader { proxy in
                let size = proxy.size
                let curve = curvePath(size: size)
                TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: ambientPaused)) { timeline in
                    let breath = breathValue(at: timeline.date)
                    ZStack(alignment: .topLeading) {
                        // Curves, dots and crosshair mirror in RTL; the threshold
                        // label sits outside the flipped layer so glyphs stay upright.
                        ZStack(alignment: .topLeading) {
                            baseline(size: size)
                            areaFill(curve: curve, size: size)
                            silkEnvelope(curve: curve, size: size)
                            thresholdLine(size: size)
                            mainCurve(curve: curve)
                            eventPins(size: size)
                            todayDot(size: size, breath: breath)
                            if let scrubFraction {
                                crosshair(size: size, fraction: scrubFraction)
                            }
                        }
                        .frame(width: size.width, height: size.height)
                        .flipsForRightToLeftLayoutDirection(true)

                        thresholdLabel(size: size)
                    }
                    .frame(width: size.width, height: size.height)
                }
                .contentShape(Rectangle())
                // 横滑优先接管 scrub，竖滑原样让给外层 ScrollView，绝不卡死页面滚动。
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            guard abs(value.translation.width) >= abs(value.translation.height) * 0.85 else {
                                return
                            }
                            selectedMarker = nil
                            scrubFraction = min(1, max(0, value.location.x / max(1, size.width)))
                        }
                        .onEnded { _ in scrubFraction = nil }
                )
                .onAppear(perform: startTrim)
            }
            .frame(height: 118)

            HStack {
                Text(String(localized: "Day 1 → Today"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: NSLocalizedString("%@ down from Day 1", comment: ""), dropText))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentText)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("detail.costDecay")
        .accessibilityLabel(Text("Depreciation curve"))
        .accessibilityValue(Text(scrubSummary))
        .accessibilityHint(Text("Adjust to explore past days"))
        .accessibilityAdjustableAction { direction in
            let current = scrubFraction ?? 1
            switch direction {
            case .increment: scrubFraction = min(1, current + 0.1)
            case .decrement: scrubFraction = max(0, current - 0.1)
            @unknown default: break
            }
        }
    }

    private func eventBanner(for marker: CostDecayEventMarker) -> String {
        let dateText = marker.event.date.formatted(date: .abbreviated, time: .omitted)
        let costText = marker.event.cost > 0
            ? " · +\(CurrencyFormat.string(marker.event.cost, code: currencyCode))"
            : ""
        return "\(dateText) · \(marker.event.title)\(costText)"
    }

    private func rate(atFraction fraction: CGFloat) -> Double {
        let pts = seriesPoints
        guard pts.count > 1 else { return todayRate }
        let clamped = max(0, min(1, Double(fraction)))
        let pos = clamped * Double(pts.count - 1)
        let lo = Int(floor(pos))
        let hi = min(pts.count - 1, lo + 1)
        let t = pos - Double(lo)
        return pts[lo].rate * (1 - t) + pts[hi].rate * t
    }

    private var scrubSummary: String {
        let fraction = scrubFraction ?? 1
        let day = day(at: fraction)
        let rateText = CurrencyFormat.string(rate(atFraction: fraction), code: currencyCode)
        return "\(String(localized: "Day")) \(Int(day.rounded())) · \(rateText)/\(String(localized: "day"))"
    }

    private func breathValue(at date: Date) -> Double {
        guard !ambientPaused else { return 0.5 }
        let seconds = date.timeIntervalSinceReferenceDate
        return 0.5 + 0.5 * sin(seconds * 2 * .pi / Self.breathPeriod)
    }

    /// 平方根时间轴映射：f ∈ [0,1] → 第 1 天至今天。
    private func day(at fraction: CGFloat) -> Double {
        1 + (Double(fraction) * Double(fraction)) * Double(max(1, totalDays - 1))
    }

    private func y(for rate: Double, height: CGFloat) -> CGFloat {
        let usable = max(1, height - 10)
        let top = dayOneRate
        let floorTarget: Double
        if let nextThreshold, nextThreshold < todayRate {
            floorTarget = max(0, nextThreshold * 0.85)
        } else {
            floorTarget = max(0, min(todayRate, top))
        }
        guard top > floorTarget else { return usable }
        let fraction = (top - min(max(rate, floorTarget), top)) / (top - floorTarget)
        return 4 + CGFloat(fraction) * usable
    }

    private func curvePath(size: CGSize) -> Path {
        let sampled = seriesPoints
        guard sampled.count > 1 else { return Path() }
        let points: [CGPoint] = sampled.enumerated().map { index, point in
            let t = Double(index) / Double(sampled.count - 1)
            let x = CGFloat(t) * size.width
            return CGPoint(x: x, y: y(for: point.rate, height: size.height))
        }

        // Catmull-Rom → 三次贝塞尔：让衰减曲线像墨迹一样顺，而不是折线。
        var path = Path()
        path.move(to: points[0])
        for index in 0..<(points.count - 1) {
            let p0 = points[max(0, index - 1)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(points.count - 1, index + 2)]
            let cp1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let cp2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: cp1, control2: cp2)
        }
        return path
    }

    private func baseline(size: CGSize) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: size.height - 0.5))
            path.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
        }
        .stroke(theme.foreground.opacity(0.10), lineWidth: 1)
    }

    /// 水平裁切遮罩展开填充面积，彻底消除闭合 Path `.trim()` 造成的斜切三角闪影。
    private func areaFill(curve: Path, size: CGSize) -> some View {
        var area = curve
        area.addLine(to: CGPoint(x: size.width, y: size.height))
        area.addLine(to: CGPoint(x: 0, y: size.height))
        area.closeSubpath()
        return area
            .fill(
                LinearGradient(
                    colors: [theme.accent.opacity(0.16), theme.accent.opacity(0.012)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .mask(alignment: .leading) {
                Rectangle()
                    .frame(width: max(0, size.width * trim), height: size.height)
            }
    }

    /// 8–10 条 0.5pt 半透明平行丝线包络，围绕主曲线对称铺开并随主曲线 trim 显影。
    private func silkEnvelope(curve: Path, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(Self.silkLines.enumerated()), id: \.offset) { _, line in
                curve
                    .offsetBy(dx: 0, dy: line.offset * size.height)
                    .trim(from: 0, to: trim)
                    .stroke(theme.accent.opacity(line.opacity), lineWidth: 0.5)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
    }

    private func mainCurve(curve: Path) -> some View {
        curve
            .trim(from: 0, to: trim)
            .stroke(
                LinearGradient(
                    colors: [
                        theme.accent.opacity(0.35),
                        theme.accent.opacity(0.85),
                        theme.accent.opacity(0.85),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )
    }

    /// 曲线上对应维修/升级事件的精密小圆钉，点击可查看该次养护摘要。
    @ViewBuilder
    private func eventPins(size: CGSize) -> some View {
        if trim > 0.95 && !markers.isEmpty {
            ForEach(markers) { marker in
                let x = max(6, min(size.width - 6, CGFloat(marker.fraction) * size.width))
                let pinY = y(for: marker.rate, height: size.height)
                let isSelected = selectedMarker?.id == marker.id
                Button {
                    selectedMarker = isSelected ? nil : marker
                } label: {
                    Circle()
                        .fill(isSelected ? theme.accent : theme.background)
                        .frame(width: isSelected ? 9 : 7, height: isSelected ? 9 : 7)
                        .overlay(Circle().stroke(theme.accent, lineWidth: 1.5))
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .position(x: x, y: pinY)
            }
        }
    }

    @ViewBuilder
    private func todayDot(size: CGSize, breath: Double) -> some View {
        if trim > 0.98 {
            let endY = y(for: max(todayRate, 0), height: size.height)
            Circle()
                .fill(theme.accent.opacity(0.14 + 0.10 * breath))
                .frame(width: 18, height: 18)
                .position(x: size.width - 3, y: endY)
            Circle()
                .fill(theme.accent)
                .frame(width: 6, height: 6)
                .overlay(Circle().stroke(theme.background.opacity(0.9), lineWidth: 1.5))
                .position(x: size.width - 3, y: endY)
        }
    }

    /// 拖拽准星：发光细竖线 + 沿曲线滑行的锚点（3pt 实心核 + 10pt 0.25 光晕圆）。
    @ViewBuilder
    private func crosshair(size: CGSize, fraction: CGFloat) -> some View {
        let x = fraction * size.width
        let anchorY = y(for: rate(atFraction: fraction), height: size.height)
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }
            .stroke(theme.accent.opacity(0.55), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))

            Circle()
                .fill(theme.accent.opacity(0.25))
                .frame(width: 10, height: 10)
                .position(x: x, y: anchorY)
            Circle()
                .fill(theme.accent)
                .frame(width: 3, height: 3)
                .position(x: x, y: anchorY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func thresholdY(in size: CGSize, threshold: Double) -> CGFloat {
        min(size.height - 10, max(16, y(for: threshold, height: size.height)))
    }

    @ViewBuilder
    private func thresholdLine(size: CGSize) -> some View {
        if let nextThreshold, nextThreshold < dayOneRate, nextThreshold < todayRate {
            let lineY = thresholdY(in: size, threshold: nextThreshold)
            Path { path in
                path.move(to: CGPoint(x: 0, y: lineY))
                path.addLine(to: CGPoint(x: size.width, y: lineY))
            }
            .stroke(theme.foreground.opacity(0.26), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
    }

    @ViewBuilder
    private func thresholdLabel(size: CGSize) -> some View {
        if let nextThreshold, nextThreshold < dayOneRate, nextThreshold < todayRate {
            let lineY = thresholdY(in: size, threshold: nextThreshold)
            Text(CurrencyFormat.string(nextThreshold, code: currencyCode))
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: size.width, alignment: .trailing)
                .offset(y: max(0, lineY - 14))
        }
    }

    private func startTrim() {
        guard !reduceMotion, AmbientMotion.allowsAmbientLoop else {
            trim = 1
            return
        }
        trim = 0
        withAnimation(.easeOut(duration: 0.65)) { trim = 1 }
    }
}
