import SwiftUI
import DeeplogCore

/// 专注年轮：把全年逐日时长映射到极坐标。
///
/// 每一天占一个固定角度（1 月 1 日在 12 点方向，顺时针），半径表示当天投入；
/// 外圈是 25% / 50% / 75% / 100% 的参考环。没有练习的日期保留最小刻痕，
/// 让「空白的日子」也可见——年轮记录的是事实，不做美化。
public struct AnnualRingCanvas: View {
    public let days: [AnnualRingDay]
    public let accent: Color
    public let lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(days: [AnnualRingDay], accent: Color, lineWidth: CGFloat = 2.5) {
        self.days = days
        self.accent = accent
        self.lineWidth = lineWidth
    }

    private var maxHours: Double {
        max(days.map(\.hours).max() ?? 0, 0.5)
    }

    public var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2 - 6
            let inner = outer * 0.28
            let span = outer - inner

            // 参考环
            for fraction in [0.25, 0.5, 0.75, 1.0] {
                let radius = inner + span * fraction
                let rect = CGRect(
                    x: center.x - radius, y: center.y - radius,
                    width: radius * 2, height: radius * 2
                )
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(accent.opacity(0.10)),
                    lineWidth: 0.5
                )
            }

            guard !days.isEmpty else { return }
            let step = 2 * Double.pi / Double(days.count)

            for (index, day) in days.enumerated() {
                let angle = -Double.pi / 2 + step * Double(index)
                let ratio = min(1, max(0, day.hours / maxHours))
                let length = max(1, span * ratio)
                let start = CGPoint(
                    x: center.x + cos(angle) * inner,
                    y: center.y + sin(angle) * inner
                )
                let end = CGPoint(
                    x: center.x + cos(angle) * (inner + length),
                    y: center.y + sin(angle) * (inner + length)
                )
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)
                context.stroke(
                    path,
                    with: .color(accent.opacity(day.hours > 0 ? 0.85 : 0.12)),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Annual focus rings"))
        .accessibilityValue(Text("\(days.count) days"))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: days)
    }
}

/// 分享用年轮卡：标题 + 年轮 + 年度摘要。纯视图，由调用方放进 SharePosterSheet 的 ImageRenderer。
public struct AnnualRingPoster: View {
    public let year: Int
    public let days: [AnnualRingDay]
    public let totalHours: Double
    public let activeDays: Int
    public let accent: Color
    public let background: Color

    public init(
        year: Int,
        days: [AnnualRingDay],
        totalHours: Double,
        activeDays: Int,
        accent: Color,
        background: Color
    ) {
        self.year = year
        self.days = days
        self.totalHours = totalHours
        self.activeDays = activeDays
        self.accent = accent
        self.background = background
    }

    public var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text(String(year))
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Text("Your year in focus")
                    .font(.system(size: 30, weight: .semibold, design: .default))
                    .foregroundStyle(.primary)
            }

            AnnualRingCanvas(days: days, accent: accent, lineWidth: 2)
                .frame(width: 460, height: 460)
                .padding(16)

            HStack(spacing: 40) {
                stat(value: formattedHours, label: "hours")
                stat(value: "\(activeDays)", label: "active days")
            }
        }
        .padding(48)
        .frame(width: 640, height: 800)
        .background(background)
    }

    private var formattedHours: String {
        totalHours >= 100
            ? String(format: "%.0f", totalHours)
            : String(format: "%.1f", totalHours)
    }

    /// label 收 LocalizedStringKey：Text(String) 是原文直出、不查表。
    private func stat(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 34, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .tracking(1.5)
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
        }
    }
}
