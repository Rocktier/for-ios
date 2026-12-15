import SwiftUI
import LongownCore

/// 阶段式里程碑：100 → 50 → 25 → 10 → 5 → 1 / day。
/// 已到达的节点发光，下一节点脉冲，用光影刺激“再持有一点点”。
public struct MilestoneLadder: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let progress: MilestoneProgress
    private let currencyCode: String
    private let stages: [Double] = [100, 50, 25, 10, 5, 1]
    @State private var pulse = false

    public init(progress: MilestoneProgress, currencyCode: String) {
        self.progress = progress
        self.currencyCode = currencyCode
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let xs = stageXPositions(width: width)
            let knob = knobX(xs: xs, width: width)
            let next = stages.first { $0 < progress.currentRate }

            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.42))
                    path.addLine(to: CGPoint(x: width, y: height * 0.42))
                }
                .stroke(theme.foreground.opacity(0.10), lineWidth: 2)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.42))
                    path.addLine(to: CGPoint(x: knob, y: height * 0.42))
                }
                .stroke(
                    LinearGradient(
                        colors: [theme.accent.opacity(0.35), theme.accent],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )
                .blur(radius: 5)
                .opacity(0.55)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.42))
                    path.addLine(to: CGPoint(x: knob, y: height * 0.42))
                }
                .stroke(
                    LinearGradient(
                        colors: [theme.accent.opacity(0.45), theme.accent],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )

                ForEach(Array(stages.enumerated()), id: \.offset) { index, value in
                    let reached = progress.currentRate <= value
                    let isNext = value == next
                    Circle()
                        .fill(reached ? theme.accent : theme.foreground.opacity(0.16))
                        .frame(width: reached ? 7 : 5, height: reached ? 7 : 5)
                        .overlay(Circle().stroke(theme.background.opacity(0.9), lineWidth: 1.5))
                        .shadow(color: reached ? theme.accent.opacity(0.55) : .clear, radius: 5)
                        .position(x: xs[index], y: height * 0.42)

                    if isNext && !reduceMotion {
                        Circle()
                            .stroke(theme.accent.opacity(pulse ? 0.0 : 0.45), lineWidth: 1.5)
                            .frame(width: 18, height: 18)
                            .scaleEffect(pulse ? 1.5 : 0.8)
                            .position(x: xs[index], y: height * 0.42)
                            .animation(.easeOut(duration: 1.6).repeatForever(autoreverses: false), value: pulse)
                    }

                    Text(compact(value))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(reached ? theme.accent : theme.foreground.opacity(0.45))
                        .position(x: xs[index], y: height - 10)
                }

                Circle()
                    .fill(theme.accent.opacity(0.25))
                    .frame(width: 18, height: 18)
                    .blur(radius: 5)
                    .position(x: knob, y: height * 0.42)
                Circle()
                    .fill(theme.accent)
                    .frame(width: 7, height: 7)
                    .overlay(Circle().stroke(theme.background, lineWidth: 1.5))
                    .position(x: knob, y: height * 0.42)
            }
        }
        .frame(height: 84)
        .onAppear { pulse = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(String(
            format: NSLocalizedString("Milestone ladder: %@ per day now", comment: ""),
            CurrencyFormat.string(progress.currentRate, code: currencyCode)
        )))
    }

    private func stageXPositions(width: CGFloat) -> [CGFloat] {
        guard stages.count > 1 else { return [width / 2] }
        let inset: CGFloat = 18
        let usable = max(0, width - inset * 2)
        return stages.indices.map { inset + usable * CGFloat($0) / CGFloat(stages.count - 1) }
    }

    private func knobX(xs: [CGFloat], width: CGFloat) -> CGFloat {
        let rate = progress.currentRate
        if rate >= stages[0] { return 0 }
        if rate <= (stages.last ?? 0) { return width }
        for index in 0..<(stages.count - 1) {
            let high = stages[index]
            let low = stages[index + 1]
            if rate <= high && rate > low {
                let fraction = (high - rate) / (high - low)
                return xs[index] + CGFloat(fraction) * (xs[index + 1] - xs[index])
            }
        }
        return 0
    }

    private func compact(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "\(Int(value))"
    }
}
