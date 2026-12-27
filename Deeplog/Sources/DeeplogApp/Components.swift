import DeeplogCore
import Foundation
import SwiftUI
import DeeplogUI

// MARK: - 沉浸环（倒计时 / 自由计时共用）

/// 放射刻度路径：count 枚刻度从 `inner` 半径画到 `outer` 半径。
/// 独立函数：整段塞进 Canvas 闭包会拖垮类型检查。
private func radialTicksPath(
    in size: CGSize,
    count: Int,
    inner: CGFloat,
    outer: CGFloat,
    phase: Double = 0
) -> Path {
    let center = CGPoint(x: size.width / 2, y: size.height / 2)
    var path = Path()
    guard count > 0, inner > 0, outer > inner else { return path }
    for i in 0..<count {
        let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2 + phase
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
///
/// 2026-12-18 动效规范：双层放射状精密刻度盘（外圈 60 枚 0.5pt 主刻度 +
/// 内圈 120 枚细刻度）+ 发光进度端头亮点；Deep Mode 传 `thermalProgress` 时，
/// 背板径向光晕随专注进度由暖金（Golden Hour）平滑过到静谧深蓝（Blue Hour）。
/// 连续动效全部受 Reduce Motion 守卫；`content`（时钟数字）永不挂动画。
struct ImmersiveRing<Content: View>: View {
    let accent: Color
    /// 项目专属指针/刻度端头色（nil 时沿用 accent）。
    let indicatorAccent: Color?
    let trackOpacity: Double
    /// nil = 只画轨道（自由计时没有固定比例）；有值则画进度弧。
    let progress: Double?
    /// 自由计时轨道的低频呼吸（Card 4）：只有「无目标 + 正在跑」时才开。
    let breathes: Bool
    /// Deep Mode 时长色温：0 = Golden Hour 暖金，1 = Blue Hour 深蓝；nil = 无色温背板。
    let thermalProgress: Double?
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scaledSize: CGFloat = 280
    @State private var breathing = false

    init(
        accent: Color,
        indicatorAccent: Color? = nil,
        trackOpacity: Double = 0.18,
        progress: Double? = nil,
        breathes: Bool = false,
        thermalProgress: Double? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.accent = accent
        self.indicatorAccent = indicatorAccent
        self.trackOpacity = trackOpacity
        self.progress = progress
        self.breathes = breathes
        self.thermalProgress = thermalProgress
        self.content = content()
    }

    private var tipAccent: Color { indicatorAccent ?? accent }

    private var diameter: CGFloat { min(scaledSize, 340) }
    private var lineWidth: CGFloat { 12 }
    /// 环描边向内收 12pt，给外圈 60 枚主刻度让出独立轨道。
    private var ringInset: CGFloat { 12 }
    private var ringDiameter: CGFloat { diameter - ringInset * 2 }

    var body: some View {
        ZStack {
            if let thermalProgress {
                thermalBackdrop(progress: thermalProgress)
            }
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
                        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86), value: progress)
                }
            }
            .frame(width: ringDiameter, height: ringDiameter)
            content
        }
        .frame(width: diameter, height: diameter)
        .overlay {
            dialTicks
        }
        // 瑞士蓝宝石表镜反光细弧：12 点钟方向极细冷白微光，增强表盘物理纵深。
        .overlay {
            Circle()
                .trim(from: 0.04, to: 0.22)
                .stroke(
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.22), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
                )
                .rotationEffect(.degrees(-136))
                .padding(1)
                .allowsHitTesting(false)
        }
        // 发光进度端头：3pt 实心核 + 10pt 0.25 光晕 + 柔和径向扩散。
        .overlay {
            progressEndpoint
        }
        .accessibilityElement(children: .contain)
    }

    /// 双层放射刻度盘：外圈 60 枚 0.5pt 主刻度，内圈 120 枚 0.5pt 细刻度（与主刻度错半格）。
    private var dialTicks: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let major = radialTicksPath(
                in: size,
                count: 60,
                inner: radius - 5.5,
                outer: radius - 0.5
            )
            context.stroke(major, with: .color(accent.opacity(0.30)), lineWidth: 0.5)
            let minor = radialTicksPath(
                in: size,
                count: 120,
                inner: radius - 24,
                outer: radius - 20,
                phase: .pi / 120
            )
            context.stroke(minor, with: .color(accent.opacity(0.12)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var progressEndpoint: some View {
        if let progress, progress > 0 {
            GeometryReader { geo in
                let radius = min(geo.size.width, geo.size.height) / 2 - ringInset
                let angle = progress * 2 * .pi - .pi / 2
                let point = CGPoint(
                    x: geo.size.width / 2 + cos(angle) * radius,
                    y: geo.size.height / 2 + sin(angle) * radius
                )
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [tipAccent.opacity(0.28), tipAccent.opacity(0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: 14
                        ))
                        .frame(width: 28, height: 28)
                    Circle()
                        .fill(tipAccent.opacity(0.30))
                        .frame(width: 10, height: 10)
                    Circle()
                        .fill(tipAccent)
                        .frame(width: 4, height: 4)
                }
                .position(point)
            }
            .allowsHitTesting(false)
        } else if indicatorAccent != nil {
            // 自由计时态：在 12 点钟表圈基准点呈现项目辨识光点
            GeometryReader { geo in
                let radius = min(geo.size.width, geo.size.height) / 2 - ringInset
                Circle()
                    .fill(tipAccent)
                    .frame(width: 5, height: 5)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2 - radius)
            }
            .allowsHitTesting(false)
        }
    }

    /// Deep Mode 时长色温背板：只用既有主题 token（Golden Hour / Blue Hour），
    /// 以两层径向光晕交叉淡入完成温度过渡，不引入紫/霓虹。
    @ViewBuilder
    private func thermalBackdrop(progress: Double) -> some View {
        let clamped = min(1, max(0, progress))
        let warm = Theme.desertTitanium
        let cool = Theme.midnight
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [warm.accent.opacity(0.18), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: diameter * 0.56
                ))
                .opacity(1 - clamped)
            Circle()
                .fill(RadialGradient(
                    colors: [cool.accent.opacity(0.20), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: diameter * 0.56
                ))
                .opacity(clamped)
        }
        .frame(width: diameter, height: diameter)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: clamped)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

/// 段落标题右侧的文本动作：胶囊底色 + 命中区补到 44pt。
///
/// 之前这些是裸 caption 文字，跟旁边同样 caption 的静态标题长一个样：既看不出能点，
/// 可点高度也只有 12pt 行高（HIG 要 44）。底色给出「这是个控件」，
/// frame 把空白也算进命中区，视觉行高不变。
struct HeaderActionStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.medium))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.20 : 0.11))
            )
            .frame(height: 44)
            .contentShape(Rectangle())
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
                        .foregroundStyle(theme.accentText)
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
                    .font(.system(size: 11, weight: .medium))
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

#if canImport(UIKit)
import UIKit
#endif

/// Generated pack art from the app target's catalog. `nil` when the asset is
/// absent, so every caller keeps its procedural fallback.
enum DeeplogArt {
    static func image(_ name: String) -> Image? {
        #if canImport(UIKit)
        guard UIImage(named: name) != nil else { return nil }
        #endif
        return Image(name)
    }
}

// MARK: - 空状态（无项目）

/// 空态的场景卡。包里有素材就上位，缺素材时这里什么都不画，
/// 由调用方决定回落成什么（Home 回落到环，Insights 直接只留文字）。
///
/// 9:16 原图裁进 120pt 圆里只剩一团黑，主体（桌沿、冷掉的杯子）全丢，
/// 所以按原比例给一条横幅位；饱和压一点，免得跟内容层抢注意力。
struct EmptyStateSceneCard: View {
    @Environment(\.theme) private var theme
    let name: String

    var body: some View {
        if let art = DeeplogArt.image(name) {
            art
                .resizable()
                .scaledToFill()
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .saturation(0.78)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(theme.accent.opacity(0.22), lineWidth: 1)
                )
                .accessibilityHidden(true)
        }
    }
}

struct EmptyStateView: View {
    @Environment(\.theme) private var theme
    let onCreate: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            if DeeplogArt.image("dl-scene-empty") != nil {
                EmptyStateSceneCard(name: "dl-scene-empty")
            } else {
                ZStack {
                    Circle().stroke(Color.accentColor.opacity(0.25), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: 0.2)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 120, height: 120)
            }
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
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
        }
        .padding(24)
    }
}

// MARK: - 60 刻度天文台表圈旋钮（Deep Mode 时长选择）

/// 物理表圈旋钮：60 枚精密刻度，沿圆周单指拖动计算 `atan2(dy, dx)`，
/// 每步进 5 分钟（15–180 分钟，支持跨圈）触发 `Haptics.play(.selection)` 棘轮微震动。
struct RotaryBezelDial: View {
    @Binding var minutes: Int
    let accent: Color
    let foreground: Color
    var minMinutes: Int = 15
    var maxMinutes: Int = 180
    var stepMinutes: Int = 5

    @State private var lastDragAngle: Double?
    @State private var accumulatedDelta: Double = 0
    @State private var dragStartMinutes: Int?

    /// 单圈映射 60 分钟，180 分钟共 3 圈；表盘主弧展示当前圈进度（满 60m 为一整圈）。
    private var dialFraction: Double {
        let clamped = max(minMinutes, min(maxMinutes, minutes))
        let mod = clamped % 60
        return mod == 0 ? 1.0 : Double(mod) / 60.0
    }

    private var turnCount: Int {
        max(1, (minutes - 1) / 60 + 1)
    }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let outerRadius = size / 2 - 4
            let trackRadius = outerRadius - 14

            ZStack {
                // 60 枚表圈刻度（每 5 格加长加亮，对应 5 分钟棘轮）
                Canvas { context, canvasSize in
                    let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let r = min(canvasSize.width, canvasSize.height) / 2 - 4
                    for i in 0..<60 {
                        let isMajor = i % 5 == 0
                        let angle = Double(i) / 60.0 * 2 * .pi - .pi / 2
                        let inner = r - (isMajor ? 9 : 5)
                        let outer = r
                        var tick = Path()
                        tick.move(to: CGPoint(x: c.x + cos(angle) * inner, y: c.y + sin(angle) * inner))
                        tick.addLine(to: CGPoint(x: c.x + cos(angle) * outer, y: c.y + sin(angle) * outer))
                        context.stroke(
                            tick,
                            with: .color(isMajor ? foreground.opacity(0.45) : foreground.opacity(0.18)),
                            lineWidth: isMajor ? 1.2 : 0.7
                        )
                    }
                }
                .allowsHitTesting(false)

                // 轨道底圈
                Circle()
                    .stroke(accent.opacity(0.14), lineWidth: 8)
                    .frame(width: trackRadius * 2, height: trackRadius * 2)

                // 活跃弧线
                Circle()
                    .trim(from: 0, to: dialFraction)
                    .stroke(accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: trackRadius * 2, height: trackRadius * 2)

                // 表圈端头旋钮点
                let knobAngle = dialFraction * 2 * .pi - .pi / 2
                Circle()
                    .fill(accent)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(foreground.opacity(0.18), lineWidth: 1))
                    .position(
                        x: center.x + cos(knobAngle) * trackRadius,
                        y: center.y + sin(knobAngle) * trackRadius
                    )

                // 环心等宽时间读数
                VStack(spacing: 2) {
                    Text("\(minutes)")
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(foreground)
                    Text("Minutes")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    if turnCount > 1 {
                        Text(verbatim: Format.shortDuration(Double(minutes * 60)))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(accent)
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - center.x
                        let dy = value.location.y - center.y
                        guard hypot(dx, dy) > 16 else { return }
                        let angle = atan2(dy, dx)
                        if let prev = lastDragAngle, let base = dragStartMinutes {
                            var diff = angle - prev
                            if diff > .pi { diff -= 2 * .pi }
                            if diff < -.pi { diff += 2 * .pi }
                            accumulatedDelta += diff
                            let deltaMinutes = (accumulatedDelta / (2 * .pi)) * 60.0
                            let steps = ((Double(base) + deltaMinutes) / Double(stepMinutes)).rounded()
                            let snapped = Int(steps) * stepMinutes
                            let clamped = max(minMinutes, min(maxMinutes, snapped))
                            if clamped != minutes {
                                minutes = clamped
                                Haptics.play(.selection)
                            }
                        } else {
                            dragStartMinutes = minutes
                            accumulatedDelta = 0
                        }
                        lastDragAngle = angle
                    }
                    .onEnded { _ in
                        lastDragAngle = nil
                        dragStartMinutes = nil
                        accumulatedDelta = 0
                    }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Duration dial"))
        .accessibilityValue(Text("\(minutes) min"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                minutes = min(maxMinutes, minutes + stepMinutes)
                Haptics.play(.selection)
            case .decrement:
                minutes = max(minMinutes, minutes - stepMinutes)
                Haptics.play(.selection)
            @unknown default:
                break
            }
        }
    }
}

// MARK: - 零摩擦续练 Focus 建议条（计时页与 Deep Mode Sheet 共用）

/// 最近活跃 Focus 胶囊（最多 3 枚，含累计小时），点选即填入并静默浮现上次自己留下的 1 行反思。
struct FocusSuggestionsStrip: View {
    let suggestions: [AppModel.FocusSuggestion]
    @Binding var focusText: String
    let theme: Theme
    var onSelect: ((AppModel.FocusSuggestion) -> Void)? = nil

    private var matchedReflection: String? {
        let trimmed = focusText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return suggestions.first {
            $0.title.caseInsensitiveCompare(trimmed) == .orderedSame
        }?.lastReflection
    }

    var body: some View {
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions) { item in
                            let selected = focusText.trimmingCharacters(in: .whitespacesAndNewlines)
                                .caseInsensitiveCompare(item.title) == .orderedSame
                            Button {
                                focusText = item.title
                                Haptics.play(.selection)
                                onSelect?(item)
                            } label: {
                                HStack(spacing: 5) {
                                    Text(item.title)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                    Text(Format.naturalDuration(hours: item.totalSeconds / 3600))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(selected ? theme.buttonText.opacity(0.8) : .secondary)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(selected ? theme.buttonText : theme.foreground.opacity(0.84))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .frame(minHeight: 34)
                                .background(
                                    Capsule().fill(selected ? theme.accent : theme.foreground.opacity(0.06))
                                )
                                .overlay(
                                    Capsule().stroke(
                                        selected ? Color.clear : theme.foreground.opacity(0.08),
                                        lineWidth: 1
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("focus-chip-\(item.title)")
                        }
                    }
                    .padding(.vertical, 2)
                }

                if let reflection = matchedReflection {
                    Text("Last note · “\(reflection)”")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("focus-last-reflection")
                }
            }
        }
    }
}
