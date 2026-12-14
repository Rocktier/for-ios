import DeeplogCore
import Foundation
import SwiftUI
import DeeplogUI

// MARK: - 沉浸环（倒计时 / 自由计时共用）

/// 60 段机械刻度路径。独立函数：整段塞进 Canvas 闭包会拖垮类型检查。
private func ticksPath(in size: CGSize, lineWidth: CGFloat) -> Path {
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

/// 计时页的大环。
///
/// 直径跟 Dynamic Type 缩放，但**封顶**：字号放大到 AX 档时，环继续等比放大
/// 只会把下面的按钮顶出屏幕——那不是无障碍，那是另一个问题。
/// 环里的数字交给调用方，各自用 `@ScaledMetric` 控制并配 `minimumScaleFactor`。
struct ImmersiveRing<Content: View>: View {
    let accent: Color
    let trackOpacity: Double
    /// nil = 只画轨道（自由计时没有固定比例）；有值则画进度弧。
    let progress: Double?
    /// 自由计时轨道的低频呼吸（Card 4）：只有「无目标 + 正在跑」时才开。
    let breathes: Bool
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scaledSize: CGFloat = 280
    @State private var breathing = false

    init(
        accent: Color,
        trackOpacity: Double = 0.18,
        progress: Double? = nil,
        breathes: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.accent = accent
        self.trackOpacity = trackOpacity
        self.progress = progress
        self.breathes = breathes
        self.content = content()
    }

    private var diameter: CGFloat { min(scaledSize, 340) }
    private var lineWidth: CGFloat { 12 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(trackOpacity), lineWidth: lineWidth)
                // 呼吸只动轨道：半径 ±1.4%、不透明度 0.82…1。数字和文案一动不动——
                // 该让人觉得「时间在走」，不是「界面在抖」。
                .scaleEffect(breathing ? 1 : 0.986)
                .opacity(breathing ? 1 : 0.82)
                .onAppear { syncBreathing() }
                .onChange(of: breathes) { syncBreathing() }
                .onChange(of: reduceMotion) { syncBreathing() }
            if let progress {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut, value: progress)
            }
            content
        }
        .frame(width: diameter, height: diameter)
        // 60 枚机械刻度：极淡、静态，给大环一点「表盘」的走时质感。
        .overlay {
            Canvas { context, size in
                context.stroke(
                    ticksPath(in: size, lineWidth: lineWidth),
                    with: .color(accent.opacity(0.10)),
                    lineWidth: 1
                )
            }
            .allowsHitTesting(false)
        }
        // 进度末端微光：10% 强调色径向衰减，随弧长移动。
        .overlay {
            if let progress, progress > 0 {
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
        .accessibilityElement(children: .contain)
    }

    /// 呼吸的启停。
    ///
    /// 关掉时必须让 `breathing` 回到 false 并**用动画收回去**：直接停在半路的话，
    /// 此刻的截图就是一只略微偏心、偏淡的环，看起来像画歪了而不是像安静。
    @MainActor
    private func syncBreathing() {
        guard breathes, !reduceMotion, !AmbientMotion.isUITesting else {
            if breathing {
                withAnimation(.easeOut(duration: 0.2)) { breathing = false }
            }
            return
        }
        // 先落回基准，再起循环：重复进出计时页时不会叠出第二层动画
        breathing = false
        withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) {
            breathing = true
        }
    }
}

// MARK: - 转场与动效（Card 4）

/// UI 走查 / 测试期间关掉「持续动画」。
///
/// `repeatForever` 的动画会让 XCUITest 的「等 App 空闲」一直等下去：走查流程里
/// 每一次 tap 都得先等动画静止，30 分钟预算被吃掉，偶发超时也多半来自这里。
/// 只认本项目 UI 测试固定传的 `-uiTest*` 启动参数，真实用户路径不受影响。
enum AmbientMotion {
    static var isUITesting: Bool {
        isUITesting(arguments: ProcessInfo.processInfo.arguments)
    }

    /// 判定拆成纯函数：真实路径读进程参数，测试直接喂数组。
    ///
    /// 规则是「`-uiTest` 前缀 + 紧跟大写字母或到底」：本项目的测试参数全是
    /// `-uiTestSeed` / `-uiTestDynamicType` 这种驼峰。只看前缀的话，
    /// `-uiTestingDisable` 这类也会被算进来，把真实用户的动画一起关掉。
    static func isUITesting(arguments: [String]) -> Bool {
        let marker = "-uiTest"
        return arguments.contains { argument in
            guard argument.hasPrefix(marker) else { return false }
            let rest = argument.dropFirst(marker.count)
            return rest.isEmpty || rest.first!.isUppercase
        }
    }
}

/// 按压微缩：主按钮按下 0.97，松开回弹。手感是机械快门的那一下，不加颜色/阴影。
struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(PressEffect(isPressed: configuration.isPressed))
    }
}

/// 按压微缩的可达性外壳：ReduceMotion / UI 测试下不做缩放，也不挂动画。
private struct PressEffect: ViewModifier {
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion && !AmbientMotion.isUITesting ? 0.97 : 1)
            .animation(
                reduceMotion || AmbientMotion.isUITesting ? nil : .easeOut(duration: 0.12),
                value: isPressed
            )
    }
}

/// 主按钮：强调色底 + 按下 0.97 微缩（替掉 .borderedProminent 的静态按压）。
struct PressableProminentStyle: ButtonStyle {
    let tint: Color
    let textColor: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(textColor)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.88 : 1))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .modifier(PressEffect(isPressed: configuration.isPressed))
    }
}

/// 次按钮：淡强调底 + 强调色文字 + 同款按压微缩。
struct PressableBorderedStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(tint)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.16 : 0.07))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .modifier(PressEffect(isPressed: configuration.isPressed))
    }
}

/// `matchedGeometryEffect` 的可选版本。
///
/// 调用方在 ReduceMotion 开启时传 `nil`：这里原样返回内容，转场降级成纯淡入淡出，
/// 不做任何位移或缩放——「尊重减弱动态效果」不是把动画调快，是不动。
struct SessionRingMatch: ViewModifier {
    static let id = "session-ring"

    let namespace: Namespace.ID?
    let isSource: Bool

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: Self.id, in: namespace, isSource: isSource)
        } else {
            content
        }
    }
}

// MARK: - 统计行（今日 / 本周 两等分栏，栏内居中 —— R1 定稿）

struct StatsRow: View {
    let leftValue: String
    let leftLabel: String
    let rightValue: String
    let rightLabel: String

    var body: some View {
        HStack(spacing: 0) {
            StatBlock(value: leftValue, label: leftLabel)
                .frame(maxWidth: .infinity)
            StatBlock(value: rightValue, label: rightLabel)
                .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 三栏统计（详情页：总 / 本月 / 连续）

struct TripleStatsRow: View {
    let values: [(value: String, label: String)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(values.indices, id: \.self) { i in
                StatBlock(value: values[i].value, label: values[i].label)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - 会话行（详情页时间线）

struct SessionRow: View {
    let session: PracticeSession
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(Format.shortDuration(session.accumulatedSeconds))
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                Spacer()
                if isInterrupted {
                    Text("interrupted")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if session.deepMode {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(theme.accent)
                }
            }
            if let focus = session.focus {
                Text("Focus · \(focus)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let note = session.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    /// Deep Mode 中离开过 App → 如实标注中断（R1Q4：灰色小字，无惩罚视觉）。
    /// 判定以事实字段 leftAppAt 为准（TimerEngine.isInterrupted）。
    private var isInterrupted: Bool {
        TimerEngine.isInterrupted(session)
    }
}

// MARK: - 项目分布条（Insights）

struct DistributionBar: View {
    /// hours 是绝对时长：占比只说「相对」，用户真正想比的是「我在这件事上花了多少」。
    let segments: [(title: String, share: Double, hours: Double, color: Color)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(segments.indices, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(segments[i].color)
                            .frame(width: max(6, geo.size.width * segments[i].share))
                    }
                }
            }
            .frame(height: 12)
            ForEach(segments.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    Circle().fill(segments[i].color).frame(width: 8, height: 8)
                    Text(segments[i].title).font(.caption)
                    Spacer()
                    Text(Format.naturalDuration(hours: segments[i].hours))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("\(Int((segments[i].share * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 34, alignment: .trailing)
                }
            }
        }
    }
}

// MARK: - 周趋势柱（Swift Charts）

import Charts

struct WeekTrendChart: View {
    let daily: [(label: String, hours: Double)]
    let accent: Color
    @State private var selectedLabel: String?

    var body: some View {
        Chart(daily.indices, id: \.self) { i in
            BarMark(
                x: .value("Day", daily[i].label),
                y: .value("Hours", daily[i].hours)
            )
            .foregroundStyle(accent.opacity(0.85))
            .cornerRadius(4)
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(.caption2)
            }
        }
        .frame(height: 120)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let frame = geo[proxy.plotAreaFrame]
                                let x = value.location.x - frame.origin.x
                                guard x >= 0, x <= frame.width,
                                      let label: String = proxy.value(atX: x, as: String.self)
                                else { return }
                                if selectedLabel != label { Haptics.selectionTick() }
                                selectedLabel = label
                            }
                            .onEnded { _ in selectedLabel = nil }
                    )
            }
        }
        .overlay(alignment: .topLeading) {
            if let label = selectedLabel,
               let row = daily.first(where: { $0.label == label }) {
                Text("\(row.label) · \(String(format: "%.1f h", row.hours))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }
        }
    }
}

// MARK: - 月度投入柱（近 12 个月，Phase 2 洞察深化）

struct MonthlyTrendChart: View {
    let monthly: [(label: String, hours: Double)]
    let accent: Color
    /// 进场生长（0.45s spring）。UI 测试/ReduceMotion 时直接落位，不做动画。
    var animated: Bool = false

    @State private var grown = false
    @State private var selectedLabel: String?

    private var top: Double {
        max(1, (monthly.map(\.hours).max() ?? 0) * 1.1)
    }

    var body: some View {
        Chart(monthly.indices, id: \.self) { i in
            BarMark(
                x: .value("Month", monthly[i].label),
                y: .value("Hours", grown ? monthly[i].hours : 0)
            )
            .foregroundStyle(accent.opacity(0.85))
            .cornerRadius(3)
        }
        // 固定 Y 轴：让柱子从 0 长上去，而不是整张图先按 0 重排再跳一次刻度。
        .chartYScale(domain: 0...top)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisGridLine()
                AxisValueLabel()
                    .font(.caption2)
            }
        }
        .frame(height: 130)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let frame = geo[proxy.plotAreaFrame]
                                let x = value.location.x - frame.origin.x
                                guard x >= 0, x <= frame.width,
                                      let label: String = proxy.value(atX: x, as: String.self)
                                else { return }
                                if selectedLabel != label { Haptics.selectionTick() }
                                selectedLabel = label
                            }
                            .onEnded { _ in selectedLabel = nil }
                    )
            }
        }
        .overlay(alignment: .topLeading) {
            if let label = selectedLabel,
               let row = monthly.first(where: { $0.label == label }) {
                Text("\(row.label) · \(String(format: "%.1f h", row.hours))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }
        }
        .onAppear {
            guard !grown else { return }
            if animated {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { grown = true }
            } else {
                grown = true
            }
        }
    }
}

// MARK: - 主题芯片网格（Settings / Onboarding 复用）

struct ThemeChip: View {
    let theme: Theme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .stroke(theme.accent.opacity(0.25), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: 0.65)
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 34, height: 34)
                Text(theme.name)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(theme.foreground.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 14).fill(theme.background))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.3),
                            lineWidth: isSelected ? 2 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                        .offset(x: 6, y: -6)
                }
            }
        }
        .buttonStyle(.plain)
        // 用 Text 重载（LocalizedStringKey）而不是字符串字面量：
        // accessibilityLabel(String) 是不查表的原文直出，读屏会一直读英文。
        .accessibilityLabel(Text("Theme \(theme.name)"))
    }
}

struct ThemePickerGrid: View {
    let current: Theme
    let onSelect: (Theme) -> Void

    private let lightThemes: [Theme] = [.green, .sierraBlue, .starlight, .pink]
    private let darkThemes: [Theme] = [.midnight, .deepPurple, .spaceBlack, .desertTitanium]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LIGHT")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(lightThemes) { theme in
                    ThemeChip(theme: theme, isSelected: current.id == theme.id) {
                        onSelect(theme)
                    }
                }
            }
            Text("DARK")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(darkThemes) { theme in
                    ThemeChip(theme: theme, isSelected: current.id == theme.id) {
                        onSelect(theme)
                    }
                }
            }
        }
    }
}

// MARK: - 空状态（无项目）

struct EmptyStateView: View {
    @Environment(\.theme) private var theme
    let onCreate: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color.accentColor.opacity(0.25), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: 0.2)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 120, height: 120)
            Text("See your practice compound.")
                .font(.title3.weight(.semibold))
            Text("Create a project and start tracking\nthe hours behind what you're becoming.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                onCreate()
            } label: {
                Text("Create your first project")
                    .font(.headline)
                    .foregroundStyle(theme.buttonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }
}
