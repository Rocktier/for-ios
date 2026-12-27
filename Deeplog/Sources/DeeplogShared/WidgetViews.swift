import AppIntents
import WidgetKit
import SwiftUI
import DeeplogData
import DeeplogUI

/// 桌面组件的三尺寸视图从扩展 target 挪到这里，是为了让 App target 也编译它们，
/// 从而能在单元测试里用 ImageRenderer 直接渲染小/中/大三个尺寸出图。
/// 没有真机时，这是「组件在三种尺寸下长什么样、有没有溢出」唯一的证据来源。
/// 扩展 target 同样编译 Sources/DeeplogShared，所以两边的视图是同一份代码。

// MARK: - 时间线条目

/// 组件渲染的输入。放在共享目录，App target 也能构造它来渲染出图。
struct SimpleEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

// MARK: - 入口视图

struct WidgetEntryView: View {
    @Environment(\.widgetFamily) private var environmentFamily
    @Environment(\.colorScheme) private var environmentScheme
    @Environment(\.showsWidgetContainerBackground) private var environmentShowsBackground
    @Environment(\.widgetRenderingMode) private var environmentRenderingMode

    let entry: SimpleEntry

    /// 只有渲染测试会传这几个值。`EnvironmentValues` 里的 widgetFamily / colorScheme
    /// 都是只读的（`get` only），没法用 `.environment(\.widgetFamily, ...)` 覆盖，
    /// 所以尺寸、配色、宿主行为必须能从外面显式给。生产路径留 nil，走环境。
    var familyOverride: WidgetFamily?
    var schemeOverride: ColorScheme?
    /// StandBy 床头模式：系统会把容器背景剥掉（`showsWidgetContainerBackground == false`）
    var showsContainerBackgroundOverride: Bool?
    var renderingModeOverride: WidgetRenderingMode?

    init(
        entry: SimpleEntry,
        familyOverride: WidgetFamily? = nil,
        schemeOverride: ColorScheme? = nil,
        showsContainerBackgroundOverride: Bool? = nil,
        renderingModeOverride: WidgetRenderingMode? = nil
    ) {
        self.entry = entry
        self.familyOverride = familyOverride
        self.schemeOverride = schemeOverride
        self.showsContainerBackgroundOverride = showsContainerBackgroundOverride
        self.renderingModeOverride = renderingModeOverride
    }

    private var family: WidgetFamily { familyOverride ?? environmentFamily }
    private var scheme: ColorScheme { schemeOverride ?? environmentScheme }
    private var showsContainerBackground: Bool {
        showsContainerBackgroundOverride ?? environmentShowsBackground
    }
    private var renderingMode: WidgetRenderingMode {
        renderingModeOverride ?? environmentRenderingMode
    }

    private var theme: Theme { WidgetTheme.resolved(for: scheme) }

    private var isAccessoryFamily: Bool {
        family == .accessoryCircular || family == .accessoryRectangular
    }

    var body: some View {
        if isAccessoryFamily {
            // 锁屏 accessory 组件没有容器背景，由系统负责材质；点击深链到 Insights 年轮。
            content.widgetURL(Self.annualDeepLink)
        } else if showsContainerBackground {
            content.containerBackground(for: .widget) {
                theme.background
            }
        } else {
            // StandBy / 锁屏类宿主不给容器背景：自己画底色就是一块突兀的方砖，
            // 所以这里改用「高对比、居中、数字最大」的床头排布。
            content
        }
    }

    /// 现有 `deeplog://` scheme 的 annual 深链（App 侧在 DeeplogApp.handleDeepLink 消费）。
    static let annualDeepLink = URL(string: "deeplog://annual")

    private var content: some View {
        Group {
            if family == .accessoryCircular {
                AccessoryCircularAnnualView(snapshot: entry.snapshot, theme: theme)
            } else if family == .accessoryRectangular {
                AccessoryRectangularAnnualView(snapshot: entry.snapshot, theme: theme)
            } else if !showsContainerBackground {
                StandByView(
                    snapshot: entry.snapshot,
                    accent: theme.accent,
                    accentOnly: renderingMode == .accented
                )
            } else if let snap = entry.snapshot {
                switch family {
                case .systemMedium:
                    MediumView(snapshot: snap, theme: theme)
                case .systemLarge:
                    LargeView(snapshot: snap, theme: theme)
                default:
                    SmallView(snapshot: snap, theme: theme)
                }
            } else {
                EmptyWidgetView(theme: theme)
            }
        }
    }
}

// MARK: - StandBy / 床头模式

/// 床头横放时的天文台计时表盘。系统在这里会剥掉容器背景、整体走 vibrancy，
/// 所以：不画底色、零刺眼纯白（暖象牙白适配夜间红/暖白主题）、字放大、大字距、严格水平居中。
/// `accentOnly`（`.accented` 渲染模式）下，系统重映射并压缩透明度差，
/// 所以把次级文字的不透明度提到 0.82，主次由字号与字重撑住。
struct StandByView: View {
    let snapshot: WidgetSnapshot?
    let accent: Color
    var accentOnly = false

    /// 零刺眼纯白：暖白床头夜视色温，在夜间红/琥珀 StandBy 下尤为温和。
    private var primaryInk: Color {
        Color(red: 0.965, green: 0.945, blue: 0.905)
    }

    private var secondary: Color {
        accentOnly ? primaryInk.opacity(0.82) : primaryInk.opacity(0.62)
    }

    var body: some View {
        VStack(spacing: 6) {
            if let snapshot {
                HStack(spacing: 6) {
                    Image(systemName: snapshot.isRunning ? "circle.inset.filled" : "dial.medium")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(accent)
                    Text(snapshot.projectTitle.uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(2.2)
                        .foregroundStyle(secondary)
                        .lineLimit(1)
                }

                // 精密数字独占一行、严格水平居中：三步之外只认这个数字。
                Text(WidgetFormat.hourValue(snapshot.todayHours))
                    .font(.system(size: 56, weight: .light, design: .rounded))
                    .tracking(1.5)
                    .monospacedDigit()
                    .foregroundStyle(primaryInk)

                HStack(spacing: 6) {
                    Text("h today")
                        .font(.footnote.weight(.medium))
                        .tracking(0.6)
                        .foregroundStyle(secondary)
                    if snapshot.isRunning {
                        Text("·")
                            .font(.footnote)
                            .foregroundStyle(secondary.opacity(0.6))
                        Text("running")
                            .font(.footnote.weight(.semibold))
                            .tracking(0.6)
                            .foregroundStyle(accent)
                    } else if let target = snapshot.targetHours, target > 0 {
                        Text("·")
                            .font(.footnote)
                            .foregroundStyle(secondary.opacity(0.6))
                        Text(verbatim: "\(WidgetFormat.hourValue(snapshot.projectHours))/\(WidgetFormat.whole(target)) h")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(secondary)
                    }
                }
            } else {
                Image(systemName: "dial.medium")
                    .font(.title3)
                    .foregroundStyle(accent)
                Text("Open Deeplog to start")
                    .font(.caption2)
                    .tracking(0.8)
                    .foregroundStyle(secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

// MARK: - 锁屏 accessory：年度年轮迷你进度

/// 迷你年轮：外圈 = 年度小时进度（100h 里程碑），内圈放射线 = 当年逐日投入。
/// 只用 Canvas 画，不带资源文件；锁屏上系统会走 vibrancy，`.widgetAccentable()` 让
/// 进度环与放射线跟随系统强调色，而不是一组被压灰的彩色像素。
struct AnnualRingGlyph: View {
    let dayHours: [Double]
    let progress: Double
    let accent: Color
    var lineWidth: CGFloat = 3

    private var peak: Double {
        max(dayHours.max() ?? 0, 0.5)
    }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2 - lineWidth / 2
            let inner = outer * 0.46

            if !dayHours.isEmpty {
                let step = 2 * Double.pi / Double(dayHours.count)
                let span = max(0, outer - inner - max(2, lineWidth))
                let rayWidth = max(0.7, lineWidth * 0.3)
                for (index, hours) in dayHours.enumerated() where hours > 0 {
                    let angle = -Double.pi / 2 + step * Double(index)
                    let ratio = min(1, max(0, hours / peak))
                    let startR = inner + 1.5
                    let endR = startR + max(1.5, span * ratio)
                    var path = Path()
                    path.move(to: CGPoint(x: center.x + cos(angle) * startR, y: center.y + sin(angle) * startR))
                    path.addLine(to: CGPoint(x: center.x + cos(angle) * endR, y: center.y + sin(angle) * endR))
                    context.stroke(
                        path,
                        with: .color(accent.opacity(0.9)),
                        style: StrokeStyle(lineWidth: rayWidth, lineCap: .round)
                    )
                }
            }

            let ringRadius = max(1, outer - lineWidth / 2)
            let rect = CGRect(
                x: center.x - ringRadius, y: center.y - ringRadius,
                width: ringRadius * 2, height: ringRadius * 2
            )
            context.stroke(Path(ellipseIn: rect), with: .color(accent.opacity(0.28)), lineWidth: lineWidth)

            let clamped = min(1, max(0, progress))
            guard clamped > 0 else { return }
            // 用逐点折线拟合圆弧，和 AnnualRingCanvas 同一套极坐标约定（12 点方向起顺时针）。
            let steps = max(2, Int(48 * clamped))
            var arc = Path()
            for i in 0...steps {
                let angle = -Double.pi / 2 + 2 * Double.pi * clamped * Double(i) / Double(steps)
                let point = CGPoint(x: center.x + cos(angle) * ringRadius, y: center.y + sin(angle) * ringRadius)
                if i == 0 { arc.move(to: point) } else { arc.addLine(to: point) }
            }
            context.stroke(arc, with: .color(accent), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// `.accessoryCircular`：迷你年轮 + 年度小时数。没有快照时退回占位图标。
struct AccessoryCircularAnnualView: View {
    let snapshot: WidgetSnapshot?
    let theme: Theme

    private var hours: Double {
        snapshot?.annualHours ?? snapshot?.totalHours ?? 0
    }

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if snapshot != nil {
                AnnualRingGlyph(
                    dayHours: snapshot?.annualDayHours ?? [],
                    progress: min(1, max(0, hours / 100)),
                    accent: theme.accent
                )
                .padding(3)
                VStack(spacing: 0) {
                    Text(verbatim: WidgetFormat.hourValue(hours))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text("h")
                        .font(.system(size: 7, weight: .medium))
                }
                .padding(.horizontal, 5)
            } else {
                Image(systemName: "circle.dashed")
                    .font(.title3)
            }
        }
        .widgetAccentable()
    }
}

/// `.accessoryRectangular`：迷你年轮 + 年度摘要 + 距 100h 的差值。
struct AccessoryRectangularAnnualView: View {
    let snapshot: WidgetSnapshot?
    let theme: Theme

    var body: some View {
        if let snapshot {
            let hours = snapshot.annualHours ?? snapshot.totalHours ?? 0
            let activeDays = snapshot.annualActiveDays ?? 0
            let remaining = max(0, 100 - hours)
            HStack(alignment: .center, spacing: 9) {
                AnnualRingGlyph(
                    dayHours: snapshot.annualDayHours ?? [],
                    progress: min(1, max(0, hours / 100)),
                    accent: theme.accent
                )
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Annual focus rings")
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(verbatim: WidgetFormat.hourValue(hours))
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("hours")
                            .font(.caption2)
                        Text(verbatim: "· \(activeDays)")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("active days")
                            .font(.caption2)
                            .lineLimit(1)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("To 100 h")
                            .font(.system(size: 9))
                        if hours >= 100 {
                            Text("Reached")
                                .font(.system(size: 9, weight: .semibold))
                        } else {
                            Text(verbatim: "\(WidgetFormat.hourValue(remaining)) h")
                                .font(.system(size: 9, weight: .semibold))
                                .monospacedDigit()
                        }
                    }
                    .lineLimit(1)
                    .opacity(0.75)
                }
                Spacer(minLength: 0)
            }
            .widgetAccentable()
        } else {
            HStack(spacing: 8) {
                Image(systemName: "circle.dashed")
                    .font(.title3)
                    .foregroundStyle(theme.accent)
                Text("Open Deeplog to start")
                    .font(.caption2)
                    .lineLimit(2)
            }
        }
    }
}

// MARK: - 组件上的原地动作胶囊

/// Start / Pause 共用的一颗胶囊。
///
/// 抽出来是因为中号与大号都要它，而且按钮外观必须一模一样——「同样的动作在不同尺寸里
/// 长得不一样」是组件最容易犯的错。
struct ActionChip: View {
    let icon: String
    let title: LocalizedStringKey
    let theme: Theme
    /// 大号组件的行高更高，胶囊跟着缩一点，免得把那一行撑歪
    var compact = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: compact ? 8 : 9, weight: .bold))
            Text(title)
                .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 5 : 7)
        .background(Capsule().fill(theme.accent))
        .foregroundStyle(theme.buttonText)
    }
}

// MARK: - 小尺寸：当前项目 + 今日

struct SmallView: View {
    let snapshot: WidgetSnapshot
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                if snapshot.isRunning {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                }
                Text(snapshot.projectTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.foreground.opacity(0.75))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(WidgetFormat.hourValue(snapshot.todayHours))
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(theme.foreground)
            Text("today")
                .font(.caption2)
                .foregroundStyle(theme.foreground.opacity(0.5))

            Spacer(minLength: 4)

            if let target = snapshot.targetHours, target > 0 {
                WidgetProgressBar(
                    value: min(1, snapshot.projectHours / target),
                    accent: theme.accent,
                    track: theme.foreground.opacity(0.12)
                )
                Text("of \(WidgetFormat.whole(target)) h · \(WidgetFormat.hourValue(snapshot.projectHours)) h")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.foreground.opacity(0.5))
                    .lineLimit(1)
                    // 德语作「von 100 Std. · 42.5 Std.」，比英文长约四成；
                    // 小号卡片只有 126pt 宽，缩字能救，换行会被裁掉。
                    .minimumScaleFactor(0.75)
            } else {
                Text("\(WidgetFormat.hourValue(snapshot.projectHours)) h total")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.foreground.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 中尺寸：今日 + 近 7 天 + 一键开练

struct MediumView: View {
    let snapshot: WidgetSnapshot
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    // 三元里混了插值会被推成 String → Text(String) 不查表，拆两支。
                    if snapshot.isRunning {
                        Text("\(snapshot.projectTitle) · running")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.foreground.opacity(0.75))
                            .lineLimit(1)
                    } else {
                        Text(snapshot.projectTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.foreground.opacity(0.75))
                            .lineLimit(1)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(WidgetFormat.hourValue(snapshot.todayHours))
                            .font(.system(size: 26, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(theme.foreground)
                        Text("today")
                            .font(.caption2)
                            .foregroundStyle(theme.foreground.opacity(0.5))
                    }
                }

                Spacer(minLength: 0)

                // 原地开练 / 暂停：iOS 17 起 `Button(intent:)` 在桌面直接执行 intent，
                // 不必先打开 App。旧实现走 `deeplog://start` 深链，等于把「四步」只压成三步；
                // 现在连 App 都不用起（intent 在扩展进程里写同一个 App Group store）。
                if snapshot.isRunning {
                    Button(intent: PauseSessionIntent()) {
                        ActionChip(icon: "pause.fill", title: "Pause", theme: theme)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: StartPracticeIntent()) {
                        ActionChip(icon: "play.fill", title: "Start", theme: theme)
                    }
                    .buttonStyle(.plain)
                }
            }

            WeekBars(values: snapshot.weekHours ?? [], accent: theme.accent, muted: theme.foreground)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// 近 7 天迷你柱（旧 → 新），今天用强调色高亮。
struct WeekBars: View {
    let values: [Double]
    let accent: Color
    let muted: Color

    private var peak: Double {
        max(values.max() ?? 0, 0.25)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(values.indices, id: \.self) { i in
                VStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(i == values.count - 1 ? accent : accent.opacity(0.35))
                        .frame(height: max(3, CGFloat(values[i] / peak) * 30))
                    Text(WidgetFormat.dayInitial(offsetFromToday: values.count - 1 - i))
                        .font(.system(size: 8))
                        .foregroundStyle(muted.opacity(i == values.count - 1 ? 0.65 : 0.35))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 42)
    }
}

// MARK: - 大尺寸：进度环 + 最近三条

struct LargeView: View {
    let snapshot: WidgetSnapshot
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 标题与动作同一行：`alignment: .center` 而不是 `.firstTextBaseline`——
            // 胶囊没有文字基线，用基线对齐会被当成「底边贴齐」，把标题顶高一截。
            HStack(alignment: .center) {
                Text(snapshot.projectTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(1)
                Spacer()
                // 状态即动作：原来那行小字 "running" 只是陈述，现在同一个位置能按下去
                if snapshot.isRunning {
                    Button(intent: PauseSessionIntent()) {
                        ActionChip(icon: "pause.fill", title: "Pause", theme: theme, compact: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: StartPracticeIntent()) {
                        ActionChip(icon: "play.fill", title: "Start", theme: theme, compact: true)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(theme.accent.opacity(0.15), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 1) {
                        Text(WidgetFormat.hourValue(snapshot.projectHours))
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(theme.foreground)
                        Text("h")
                            .font(.system(size: 9))
                            .foregroundStyle(theme.foreground.opacity(0.5))
                    }
                }
                .frame(width: 86, height: 86)

                VStack(alignment: .leading, spacing: 5) {
                    if let target = snapshot.targetHours, target > 0 {
                        Text("of \(WidgetFormat.whole(target)) h target")
                            .font(.caption)
                            .foregroundStyle(theme.foreground.opacity(0.6))
                    }
                    Text("\(WidgetFormat.hourValue(snapshot.todayHours)) h today")
                        .font(.caption)
                        .foregroundStyle(theme.foreground.opacity(0.6))
                    if let total = snapshot.totalHours {
                        Text("\(WidgetFormat.hourValue(total)) h all projects")
                            .font(.caption)
                            .foregroundStyle(theme.foreground.opacity(0.6))
                    }
                }
                Spacer(minLength: 0)
            }

            Rectangle()
                .fill(theme.foreground.opacity(0.1))
                .frame(height: 1)

            Text("RECENT")
                .font(.system(size: 9, weight: .medium))
                .tracking(1.5)
                .foregroundStyle(theme.foreground.opacity(0.4))

            VStack(spacing: 8) {
                ForEach(snapshot.recent ?? []) { item in
                    HStack(spacing: 8) {
                        Text(WidgetFormat.duration(item.seconds))
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.foreground)
                        Text(item.projectTitle)
                            .font(.caption)
                            .foregroundStyle(theme.foreground.opacity(0.55))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(WidgetFormat.relativeDay(item.endedAt))
                            .font(.system(size: 9))
                            .foregroundStyle(theme.foreground.opacity(0.4))
                    }
                }
                if (snapshot.recent ?? []).isEmpty {
                    Text("No sessions yet")
                        .font(.caption)
                        .foregroundStyle(theme.foreground.opacity(0.45))
                }
            }

            Spacer(minLength: 6)

            // 底部补一条 7 天带：大尺寸空间足够，让「最近这段时间」也看得见
            WeekBars(values: snapshot.weekHours ?? [], accent: theme.accent, muted: theme.foreground)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var progress: Double {
        guard let target = snapshot.targetHours, target > 0 else { return 0 }
        return min(1, snapshot.projectHours / target)
    }
}

// MARK: - 兜底

struct WidgetProgressBar: View {
    let value: Double
    let accent: Color
    let track: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(accent)
                    .frame(width: max(3, geo.size.width * value))
            }
        }
        .frame(height: 4)
        .padding(.bottom, 4)
    }
}

struct EmptyWidgetView: View {
    let theme: Theme

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "circle.dashed")
                .font(.title3)
                .foregroundStyle(theme.accent)
            Text("Open Deeplog to start")
                .font(.caption2)
                .foregroundStyle(theme.foreground.opacity(0.6))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 扩展内格式化（不依赖 App target 的 Format）

private enum WidgetFormat {
    /// < 10 h 保留一位小数，否则整数小时。
    static func hourValue(_ h: Double) -> String {
        if h < 10 { return String(format: "%.1f", h) }
        return String(format: "%.0f", h)
    }

    static func whole(_ value: Double) -> String {
        String(format: "%.0f", value)
    }

    /// 组件里是 String（不是 Text），单位必须整句查表；扩展 bundle 有自己的目录。
    static func duration(_ seconds: TimeInterval) -> String {
        let mins = Int(max(0, seconds) / 60)
        if mins < 60 { return String(localized: "\(mins) min") }
        return String(localized: "\(mins / 60) h \(String(format: "%02d", mins % 60))")
    }

    static func relativeDay(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return String(localized: "Today") }
        if cal.isDateInYesterday(date) { return String(localized: "Yest.") }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }

    /// 近 7 天柱状图的单字母星期（offsetFromToday 0 = 今天）。
    static func dayInitial(offsetFromToday: Int) -> String {
        let cal = Calendar.current
        guard let day = cal.date(byAdding: .day, value: -offsetFromToday, to: Date()) else { return "" }
        let idx = cal.component(.weekday, from: day) - 1
        // 用系统的 veryShort 星期符号而不是写死 ["S","M","T","W","T","F","S"]：
        // 英文输出逐字相同，中文自动变成「日 一 二 三 四 五 六」，
        // 也避开了 "S"/"T" 在 key 里重复、无法一一对应译文的问题。
        let symbols = cal.veryShortWeekdaySymbols
        guard symbols.indices.contains(idx) else { return "" }
        return symbols[idx]
    }
}

// MARK: - 预览数据

extension WidgetSnapshot {
    static let preview: WidgetSnapshot = {
        // 造一份像样的年度节律：约一半日子有练习，时长 0.3–1.8h。
        let dayHours: [Double] = (0..<365).map { index in
            if index % 7 == 2 || index % 11 == 0 { return 0 }
            return 0.3 + Double((index * 7) % 16) / 10.0
        }
        return WidgetSnapshot(
            projectTitle: "Piano",
            projectHours: 52.4,
            targetHours: 100,
            todayHours: 1.5,
            isRunning: true,
            weekHours: [0.5, 0, 1.2, 0.8, 0, 1.4, 1.5],
            recent: [
                WidgetRecentSession(projectTitle: "Piano", seconds: 2700, endedAt: Date()),
                WidgetRecentSession(projectTitle: "Language", seconds: 1800, endedAt: Date().addingTimeInterval(-86400)),
                WidgetRecentSession(projectTitle: "Piano", seconds: 3600, endedAt: Date().addingTimeInterval(-172800))
            ],
            totalHours: 74.2,
            annualYear: Calendar.current.component(.year, from: Date()),
            annualHours: dayHours.reduce(0, +),
            annualActiveDays: dayHours.filter { $0 > 0 }.count,
            annualDayHours: dayHours
        )
    }()
}
