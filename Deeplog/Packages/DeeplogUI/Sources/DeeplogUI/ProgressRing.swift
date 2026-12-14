import SwiftUI

/// 进度环：长期投入的核心视觉。targetHours 为 nil（纯累计模式）时画虚线刻度环，
/// 不用满环表示进度——满环会被读成「目标已达成」，而纯累计本来没有目标。
public struct ProgressRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let hours: Double
    let targetHours: Double?
    let accent: Color
    var lineWidth: CGFloat
    var numberFont: Font
    /// 环心数字的字号。小数阶梯排版（小数位缩至 70%）要靠它推算，Font 本身取不出 size。
    var numberSize: CGFloat
    /// 小环（详情页）隐藏副标：双层文字塞进迷你环会失衡，目标由弧长表达
    var showsSubtitle: Bool
    /// 运行中的秒级微光游标；由调用方用 UI 测试/ReduceMotion 守卫。
    var shimmers: Bool

    public init(
        hours: Double,
        targetHours: Double?,
        accent: Color,
        lineWidth: CGFloat = 14,
        numberFont: Font = .system(size: 34, weight: .semibold),
        numberSize: CGFloat = 34,
        showsSubtitle: Bool = true,
        shimmers: Bool = false
    ) {
        self.hours = hours
        self.targetHours = targetHours
        self.accent = accent
        self.lineWidth = lineWidth
        self.numberFont = numberFont
        self.numberSize = numberSize
        self.showsSubtitle = showsSubtitle
        self.shimmers = shimmers
    }

    private var hasTarget: Bool {
        guard let t = targetHours, t > 0 else { return false }
        return true
    }

    private var progress: Double {
        guard let t = targetHours, t > 0 else { return 0 }
        return min(1, hours / t)
    }

    private var hoursLabel: String {
        hours < 100 ? String(format: "%.1f", hours) : String(format: "%.0f", hours)
    }

    /// 「2.4」→（2，.4）：整数大号、小数缩到 70% 且降透明度，主指标有层级而不抢眼。
    private var hoursParts: (whole: String, fraction: String?) {
        let label = hoursLabel
        guard let dot = label.firstIndex(of: ".") else { return (label, nil) }
        return (String(label[..<dot]), String(label[dot...]))
    }

    /// 副标是 String（Text(String) 原文直出），查表必须显式做。
    private var subtitle: String {
        switch targetHours {
        case nil, .some(0): return String(localized: "hours total")
        case .some(let t):  return String(localized: "of \(Int(t)) h")
        }
    }

    public var body: some View {
        ZStack {
            if hasTarget {
                Circle().stroke(accent.opacity(0.2), lineWidth: lineWidth)
                Circle().trim(from: 0, to: progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .easeInOut, value: progress)
            } else {
                // 纯累计模式（无目标）：使用细刻度虚线环表达「持续累积」，不与 100% 达成混淆
                Circle()
                    .stroke(
                        accent.opacity(0.35),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: [3, 10])
                    )
            }
            VStack(spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(hoursParts.whole)
                        .font(numberFont)
                        .monospacedDigit()
                    if let fraction = hoursParts.fraction {
                        Text(fraction)
                            .font(.system(size: numberSize * 0.7, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(accent.opacity(0.55))
                    }
                }
                if showsSubtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(lineWidth)
        }
        // 60 枚机械刻度：贴在轨道内侧，10% 强调色，只给「表盘」质感不报时。
        .overlay {
            RingTicksShape(accent: accent, lineWidth: lineWidth)
                .allowsHitTesting(false)
        }
        .overlay {
            if shimmers && !reduceMotion && hasTarget && progress > 0 {
                GeometryReader { geo in
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let phase = context.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: 4) / 4
                        let angle = phase * 2 * .pi - .pi / 2
                        let radius = min(geo.size.width, geo.size.height) / 2 - lineWidth / 2
                        Circle()
                            .fill(accent)
                            .frame(width: 4, height: 4)
                            .offset(x: cos(angle) * radius, y: sin(angle) * radius)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        // 进度末端微光：10% 强调色的径向衰减，只在有目标且真在推进时出现。
        .overlay {
            if hasTarget && progress > 0 {
                GeometryReader { geo in
                    let radius = min(geo.size.width, geo.size.height) / 2 - lineWidth / 2
                    let angle = progress * 2 * .pi - .pi / 2
                    Circle()
                        .fill(RadialGradient(
                            colors: [accent.opacity(0.10), accent.opacity(0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: lineWidth * 2
                        ))
                        .frame(width: lineWidth * 4, height: lineWidth * 4)
                        .position(
                            x: geo.size.width / 2 + cos(angle) * radius,
                            y: geo.size.height / 2 + sin(angle) * radius
                        )
                }
                .allowsHitTesting(false)
            }
        }
        .padding()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            targetHours == nil
                ? "Accumulated \(hoursLabel) hours"
                : "Accumulated \(hoursLabel) of \(Int(targetHours ?? 0)) hours"
        )
    }
}

/// 60 刻度环（机械腕表走时的刻度盘）。纯装饰，不进无障碍树。
struct RingTicksShape: View {
    let accent: Color
    let lineWidth: CGFloat

    var body: some View {
        Canvas { context, size in
            context.stroke(
                Self.ticksPath(in: size, lineWidth: lineWidth),
                with: .color(accent.opacity(0.10)),
                lineWidth: 1
            )
        }
        .accessibilityHidden(true)
    }

    /// 拆成独立函数：60 段 Path 写进 Canvas 闭包会让类型检查器超时。
    static func ticksPath(in size: CGSize, lineWidth: CGFloat) -> Path {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = min(size.width, size.height) / 2 - lineWidth / 2 - 3
        let inner = outer - 4
        var path = Path()
        guard inner > 0 else { return path }
        for i in 0..<60 {
            let angle = Double(i) / 60 * 2 * .pi - .pi / 2
            let dx = cos(angle)
            let dy = sin(angle)
            path.move(to: CGPoint(x: center.x + dx * inner, y: center.y + dy * inner))
            path.addLine(to: CGPoint(x: center.x + dx * outer, y: center.y + dy * outer))
        }
        return path
    }
}
