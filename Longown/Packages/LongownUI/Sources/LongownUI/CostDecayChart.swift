import SwiftUI
import LongownCore

/// Day 1 peak falling toward today's low rate. Pure SwiftUI Path so it renders
/// inside ImageRenderer for ASO / widget snapshots without Charts overhead.
public struct CostDecayChart: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let item: OwnedItem
    private let currencyCode: String
    @State private var trim: CGFloat = 0
    @State private var scrubFraction: CGFloat?

    public init(item: OwnedItem, currencyCode: String) {
        self.item = item
        self.currencyCode = currencyCode
    }

    private var netCost: Double { OwnershipEngine.netCost(of: item) }
    private var todayRate: Double { OwnershipEngine.effectiveCost(of: item) }
    private var dayOneRate: Double { max(netCost, 1e-9) }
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

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let scrubFraction {
                let day = 1 + (Double(scrubFraction) * Double(scrubFraction)) * Double(max(1, totalDays - 1))
                Text("\(String(localized: "Day")) \(Int(day.rounded())) · \(CurrencyFormat.string(rate(atDay: day), code: currencyCode))/\(String(localized: "day"))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(theme.accent)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .topLeading) {
                    linearGradientFill(size: size)
                    thresholdLine(size: size)
                    curvePath(size: size)
                        .trim(from: 0, to: trim)
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    if let scrubFraction {
                        Path { path in
                            let x = scrubFraction * size.width
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        .stroke(theme.foreground.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            scrubFraction = min(1, max(0, value.location.x / max(1, size.width)))
                        }
                        .onEnded { _ in scrubFraction = nil }
                )
                .onAppear(perform: startTrim)
            }
            .frame(height: 110)

            HStack {
                Text(String(localized: "Day 1 → Today"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: NSLocalizedString("%@ down from Day 1", comment: ""), dropText))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .monospacedDigit()
            }
        }
        .accessibilityIdentifier("detail.costDecay")
    }

    private func rate(atDay day: Double) -> Double {
        netCost / max(1, day)
    }

    private func y(for rate: Double, height: CGFloat) -> CGFloat {
        let top = dayOneRate
        let bottom = max(0, min(todayRate, top))
        guard top > bottom else { return height }
        let fraction = (top - min(max(rate, bottom), top)) / (top - bottom)
        return CGFloat(fraction) * height
    }

    private func curvePath(size: CGSize) -> Path {
        var path = Path()
        let samples = 48
        let days = max(2, totalDays)
        for index in 0...samples {
            let t = Double(index) / Double(samples)
            // 平方根时间轴：把 Day 1–30 的剧烈下跌拉开，400+ 天不再压成 L 形。
            let day = 1 + (t * t) * Double(days - 1)
            let x = CGFloat(t) * size.width
            let point = CGPoint(x: x, y: y(for: rate(atDay: day), height: size.height))
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private func linearGradientFill(size: CGSize) -> some View {
        curvePath(size: size)
            .trim(from: 0, to: trim)
            .stroke(theme.accent.opacity(0.18), lineWidth: 10)
            .blur(radius: 6)
    }

    @ViewBuilder
    private func thresholdLine(size: CGSize) -> some View {
        if let nextThreshold, nextThreshold < dayOneRate, nextThreshold > todayRate {
            let lineY = y(for: nextThreshold, height: size.height)
            Path { path in
                path.move(to: CGPoint(x: 0, y: lineY))
                path.addLine(to: CGPoint(x: size.width, y: lineY))
            }
            .stroke(theme.foreground.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .overlay(alignment: .topTrailing) {
                Text(CurrencyFormat.string(nextThreshold, code: currencyCode))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .offset(y: lineY - 14)
            }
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
