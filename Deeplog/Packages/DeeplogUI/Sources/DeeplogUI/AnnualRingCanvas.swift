import SwiftUI
import DeeplogCore

/// 专注年轮：把全年逐日时长映射到极坐标。
///
/// 每一天占一个固定角度（1 月 1 日在 12 点方向，顺时针），半径表示当天投入；
/// 外圈是 25% / 50% / 75% / 100% 的参考环。支持可选去年淡影轮廓（22% 透明）与环带极坐标 Scrub。
public struct AnnualRingCanvas: View {
    public let days: [AnnualRingDay]
    public let accent: Color
    public let lineWidth: CGFloat
    public let comparisonDays: [AnnualRingDay]?
    public let onScrubChange: ((AnnualRingDay?) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrubbedIndex: Int?
    @State private var isScrubbingBand = false

    public init(
        days: [AnnualRingDay],
        accent: Color,
        lineWidth: CGFloat = 2.5,
        comparisonDays: [AnnualRingDay]? = nil,
        onScrubChange: ((AnnualRingDay?) -> Void)? = nil
    ) {
        self.days = days
        self.accent = accent
        self.lineWidth = lineWidth
        self.comparisonDays = comparisonDays
        self.onScrubChange = onScrubChange
    }

    private var maxHours: Double {
        let currentMax = days.map(\.hours).max() ?? 0
        let prevMax = comparisonDays?.map(\.hours).max() ?? 0
        return max(max(currentMax, prevMax), 0.5)
    }

    public var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                drawRings(in: &context, size: size)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        handleScrub(value: value, size: geo.size)
                    }
                    .onEnded { _ in
                        isScrubbingBand = false
                        if scrubbedIndex != nil {
                            scrubbedIndex = nil
                            onScrubChange?(nil)
                        }
                    },
                including: onScrubChange != nil ? .all : .none
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Annual focus rings"))
        .accessibilityValue(Text("\(days.count) days"))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: days)
    }

    private func handleScrub(value: DragGesture.Value, size: CGSize) {
        guard onScrubChange != nil, !days.isEmpty else { return }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2 - 6
        let inner = outer * 0.34
        if !isScrubbingBand {
            let startR = hypot(value.startLocation.x - center.x, value.startLocation.y - center.y)
            guard startR >= max(8, inner - 14), startR <= outer + 18 else { return }
            isScrubbingBand = true
        }
        let dx = Double(value.location.x - center.x)
        let dy = Double(value.location.y - center.y)
        var angle = atan2(dy, dx) + Double.pi / 2.0
        if angle < 0 { angle += 2.0 * Double.pi }
        let ratio = angle / (2.0 * Double.pi)
        let rawIndex = Int(ratio * Double(days.count))
        let index = min(days.count - 1, max(0, rawIndex))
        if scrubbedIndex != index {
            scrubbedIndex = index
            onScrubChange?(days[index])
        }
    }

    private func drawRings(in context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2 - 6
        let inner = outer * 0.34
        let span = max(1, outer - inner)
        let peak = maxHours

        // 参考环
        for fraction in [0.25, 0.5, 0.75, 1.0] as [CGFloat] {
            let radius = inner + span * fraction
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(0.10)), lineWidth: 0.5)
        }

        // 去年同日淡影轮廓（22% 透明）
        if let prev = comparisonDays, !prev.isEmpty {
            let prevStep = 2.0 * Double.pi / Double(prev.count)
            let prevStyle = StrokeStyle(lineWidth: max(1, lineWidth * 0.9), lineCap: .round)
            for (index, day) in prev.enumerated() where day.hours > 0 {
                let angle = -Double.pi / 2.0 + prevStep * Double(index)
                let length = max(1.5, span * CGFloat(min(1, max(0, day.hours / peak))))
                let path = rayPath(center: center, angle: angle, from: inner, to: inner + length)
                context.stroke(path, with: .color(accent.opacity(0.22)), style: prevStyle)
            }
        }

        guard !days.isEmpty else { return }
        let step = 2.0 * Double.pi / Double(days.count)
        let normalStyle = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        let selectedStyle = StrokeStyle(lineWidth: lineWidth * 1.9, lineCap: .round)

        for (index, day) in days.enumerated() {
            let angle = -Double.pi / 2.0 + step * Double(index)
            let length = max(1, span * CGFloat(min(1, max(0, day.hours / peak))))
            let isSelected = scrubbedIndex == index
            let rayOpacity: Double
            if isSelected {
                rayOpacity = 1.0
            } else if scrubbedIndex != nil {
                rayOpacity = day.hours > 0 ? 0.42 : 0.08
            } else {
                rayOpacity = day.hours > 0 ? 0.85 : 0.12
            }
            let path = rayPath(center: center, angle: angle, from: inner, to: inner + length)
            context.stroke(path, with: .color(accent.opacity(rayOpacity)), style: isSelected ? selectedStyle : normalStyle)

            if isSelected {
                let guide = rayPath(center: center, angle: angle, from: inner - 3, to: outer)
                context.stroke(guide, with: .color(accent.opacity(0.45)), lineWidth: 0.75)
                let tipX = center.x + CGFloat(cos(angle)) * outer
                let tipY = center.y + CGFloat(sin(angle)) * outer
                let dotRect = CGRect(x: tipX - 3.5, y: tipY - 3.5, width: 7, height: 7)
                context.fill(Path(ellipseIn: dotRect), with: .color(accent))
            }
        }
    }

    private func rayPath(center: CGPoint, angle: Double, from r0: CGFloat, to r1: CGFloat) -> Path {
        let dx = CGFloat(cos(angle))
        let dy = CGFloat(sin(angle))
        var path = Path()
        path.move(to: CGPoint(x: center.x + dx * r0, y: center.y + dy * r0))
        path.addLine(to: CGPoint(x: center.x + dx * r1, y: center.y + dy * r1))
        return path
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
