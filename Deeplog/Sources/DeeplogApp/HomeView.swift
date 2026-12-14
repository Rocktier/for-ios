import DeeplogCore
import SwiftUI
import DeeplogUI

/// Home：当前项目大环 + 今日/本周 + Start/Pause/Resume + Last 行（本质减法版）。
struct HomeView: View {
    /// 与计时页共用的大环命名空间（Card 4）。nil = ReduceMotion，转场退化为淡入淡出。
    let ringNamespace: Namespace.ID?

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showNewProject = false
    /// 机械快门触感：每次主按钮动作 +1，sensoryFeedback 据此触发。
    @State private var feedbackTick = 0

    init(ringNamespace: Namespace.ID? = nil) {
        self.ringNamespace = ringNamespace
    }

    var body: some View {
        Group {
            if let project = app.currentProject {
                mainContent(for: project)
            } else {
                EmptyStateView { showNewProject = true }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityIdentifier("settings-gear")
            }
        }
        .sheet(isPresented: $showNewProject) {
            NewProjectSheet()
                .applyTheme(theme)
        }
        // 小组件「Start」深链与 -uiTestCompletion 进来：若在 HomeView 首次挂载前即已置 true，
        // 必须加 initial: true，否则会错过初始赋值。
        .onChange(of: app.wantsTimerPresented, initial: true) { _, wants in
            if wants {
                app.wantsTimerPresented = false
                presentTimer()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 展开计时覆盖层。
    ///
    /// 转场由 `ContentView` 那一侧的 `if app.isTimerPresented` + `matchedGeometryEffect`
    /// 负责，这里只负责把状态改掉并给出同一条曲线——覆盖层是兄弟视图，动画必须
    /// 在**改状态的那一侧**发起，否则环会瞬移到位再淡入。
    @MainActor
    private func presentTimer() {
        withAnimation(reduceMotion ? .easeIn(duration: 0.18) : .snappy(duration: 0.36, extraBounce: 0.06)) {
            app.isTimerPresented = true
        }
    }

    private func mainContent(for project: Project) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                // 顶栏：项目名 + goal（空则隐藏副标题）；多活跃项目且未在计时时可原地切换
                VStack(alignment: .leading, spacing: 2) {
                    if app.activeProjects.count > 1, app.activeSession == nil {
                        Menu {
                            ForEach(app.activeProjects) { candidate in
                                Button {
                                    app.preferredProjectId = candidate.id
                                } label: {
                                    if candidate.id == project.id {
                                        Label(candidate.title, systemImage: "checkmark")
                                    } else {
                                        Text(candidate.title)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(project.title)
                                    .font(.headline.weight(.semibold))
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("home-project-switcher")
                    } else {
                        Text(project.title)
                            .font(.headline.weight(.semibold))
                    }
                    if let goal = project.goal {
                        Text(goal)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 8)

                // 大进度环（点按进入计时页）
                Button {
                    presentTimer()
                } label: {
                    ProgressRing(
                        hours: app.totalHours(of: project),
                        targetHours: project.targetHours,
                        accent: theme.accent,
                        shimmers: app.runningSession != nil && !AmbientMotion.isUITesting && !reduceMotion
                    )
                    .frame(width: 240, height: 240)
                    // 转场的「源」：整块环（含环内数字）从这儿长到计时页的尺寸。
                    // 只匹配环这一块，不匹配整页——整页匹配会把 Home 的标题和按钮一起搬过去。
                    .modifier(SessionRingMatch(namespace: ringNamespace, isSource: true))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-ring-button")
                .padding(.top, 36)

                // 今日 / 本周（两等分栏居中）
                // StatsRow / StatBlock 的标签是 String 而不是 LocalizedStringKey，
                // 不走 SwiftUI 的自动查表，这里必须显式取译文。
                StatsRow(
                    leftValue: Format.naturalDuration(hours: app.todayHours()),
                    leftLabel: String(localized: "Today"),
                    rightValue: Format.naturalDuration(hours: app.weekHours()),
                    rightLabel: String(localized: "This week")
                )
                .padding(.top, 28)

                // 主按钮：Start / Pause / Resume 三态（R1Q2：离开页面不结束会话）
                mainButton(for: project)
                    .padding(.horizontal, 24)
                    .padding(.top, 32)
                    .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)

                // Last 行（Ive 减法：一行 caption）
                if let last = app.recentSession {
                    Text("Last: \(Format.dayStamp(last.endedAt ?? last.startedAt, now: app.now)) · \(Format.shortDuration(last.accumulatedSeconds))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 16)
                }
            }
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private func mainButton(for project: Project) -> some View {
        if app.runningSession != nil {
            HStack(spacing: 12) {
                Button {
                    feedbackTick += 1
                    Task { await app.pauseTimer() }
                } label: {
                    Text("Pause")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PressableBorderedStyle(tint: theme.accent))

                Button {
                    presentTimer()
                } label: {
                    Text("Timer")
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            }
        } else if app.openPausedSession != nil {
            Button {
                feedbackTick += 1
                Task { await app.resumeTimer(for: project) }
            } label: {
                    Text("Resume")
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
        } else {
            HoldToStartButton(
                title: "Start",
                tint: theme.accent,
                textColor: theme.buttonText
            ) {
                feedbackTick += 1
                Task {
                    await app.startTimer(for: project)
                    presentTimer()
                }
            }
        }
    }
}


/// 蓄力启动：按住 0.45s 环逐渐填满后启动；快速点按仍然立即启动
/// （UI 测试与老用户习惯都依赖 tap）。
private struct HoldToStartButton: View {
    let title: LocalizedStringKey
    let tint: Color
    let textColor: Color
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var holdStart: Date?
    @State private var progress: CGFloat = 0
    @State private var fired = false

    private let duration: TimeInterval = 0.45

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(tint)
            Text(title)
                .font(.headline)
                .foregroundStyle(textColor)
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .trim(from: 0, to: progress)
                .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .animation(reduceMotion ? nil : .linear(duration: 0.08), value: progress)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if holdStart == nil { holdStart = Date() }
                    guard let start = holdStart, !fired else { return }
                    let p = min(1, Date().timeIntervalSince(start) / duration)
                    progress = CGFloat(p)
                    if p >= 1 {
                        fired = true
                        action()
                    }
                }
                .onEnded { _ in
                    if !fired { action() }
                    holdStart = nil
                    fired = false
                    progress = 0
                }
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier("home-start-button")
    }
}
