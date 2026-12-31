import DeeplogCore
import SwiftUI
import DeeplogUI

/// 全屏沉浸计时页：环 + 时钟 + Pause/End + focus 行 + Deep Mode 入口。
/// 离开页面（‹）不结束会话（R1Q2）；跳字不加动画（monospacedDigit）。
///
/// Card 4 起它不是 `fullScreenCover`，而是 `ContentView` 根层 ZStack 里的一层覆盖：
/// 所以「返回」不再走 `@Environment(\.dismiss)`（覆盖层没有呈现事务，dismiss 是空操作），
/// 而是回调 `onClose`，由 ContentView 把 `isTimerPresented` 置回 false。
struct TimerView: View {
    /// 与 Home 的大环共用的命名空间；nil = ReduceMotion，只做淡入淡出。
    let ringNamespace: Namespace.ID?
    /// 收起覆盖层。会话结束/丢弃后的自动退出也走它。
    let onClose: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var focusText = ""
    @State private var showEndSheet = false
    @State private var showDeepModeSheet = false
    @State private var showSoundMixer = false
    /// End sheet 保存成功后的海报数据（非 nil 时弹分享）
    @State private var posterData: EndedPosterData?
    /// 机械快门触感：Pause / Resume / End 各 +1。
    @State private var feedbackTick = 0
    @FocusState private var focusFieldFocused: Bool

    /// 时钟数字随 Dynamic Type 放大，封顶 64pt（环直径也有上限，再大就装不下）。
    @ScaledMetric(relativeTo: .largeTitle) private var clockSize: CGFloat = 48

    init(ringNamespace: Namespace.ID? = nil, onClose: @escaping () -> Void = {}) {
        self.ringNamespace = ringNamespace
        self.onClose = onClose
    }

    var body: some View {
        Group {
            if let session = app.runningSession {
                // Deep Mode 会话 → 倒计时环视图（R1Q5：无暂停）
                if session.deepMode {
                    DeepModeView(session: session, onShare: { posterData = $0 })
                        .transition(.opacity)
                } else {
                    content(session)
                }
            } else if let open = app.openPausedSession {
                content(open, isPaused: true)
            } else if let completed = app.justCompletedDeepMode {
                // Deep Mode 到点已自动收尾（数据已按承诺时刻落盘）：
                // 停留展示完成态，等用户 Done，而不是把人踢回 Home
                DeepModeCompletionView(session: completed, onDone: onClose)
                    .transition(.opacity)
            } else if posterData != nil {
                // 会话已保存：停留展示海报分享（不立刻踢回 Home）
                Color.clear
            } else {
                // 无运行会话：直接收起覆盖层（回 Home）
                Color.clear.onAppear { onClose() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background)
        // 进入/离开 Deep Mode 的 0.22s 交叉淡入：关门专注，不是硬切。
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: app.runningSession?.deepMode)
        // 环境音跟随会话生命周期（暂停/结束/手动关声才停），切后台不再强停；
        // Reduce Motion 下静音 Soft Pulse。Pro 状态同步给引擎做免费/Pro 轨限制。
        .onAppear {
            AmbientSoundEngine.shared.setReduceMotion(reduceMotion)
            AmbientSoundEngine.shared.setProUnlocked(app.isUnlocked)
        }
        .onChange(of: reduceMotion) { _, newValue in
            AmbientSoundEngine.shared.setReduceMotion(newValue)
        }
        .onChange(of: app.isUnlocked) { _, unlocked in
            AmbientSoundEngine.shared.setProUnlocked(unlocked)
        }
        .sheet(isPresented: $showEndSheet) {
            EndSheetView { data in
                posterData = data
            }
            .applyTheme(theme)
        }
        .sheet(item: $posterData, onDismiss: { posterData = nil }) { data in
            SharePosterSheet(
                theme: theme,
                title: data.projectTitle,
                hours: data.hours,
                // 会话海报不传项目目标：拿「这一次 25 分钟」去比「项目 100 小时目标」，
                // 进度条永远是 0.4% 那么一小截，看的人只会以为你在原地踏步。
                // 目标是项目级概念，只有项目详情页那张海报拿总时长比才有意义。
                targetHours: nil,
                focusLine: data.focusLine,
                dateText: Format.posterStamp(Date()),
                milestoneLine: data.milestoneLine,
                totalHours: data.totalHours,
                evidence: app.insightsEvidenceCard(),
                evidenceWindowDays: app.insightsWindowDays
            )
            .applyTheme(theme)
        }
        .sheet(isPresented: $showDeepModeSheet) {
            DeepModeSheet()
                .applyTheme(theme)
        }
        .sheet(isPresented: $showSoundMixer) {
            SoundscapeMixerSheet(ambient: AmbientSoundEngine.shared, theme: theme)
                .applyTheme(theme)
        }
        // 注意：大字号覆盖不能挂在这里。修饰器加在 body 上只会作用于 body 的内容，
        // 读不到 TimerView 自己的 @Environment / @ScaledMetric（实测字高没变）。
        // 挂在承载它的那一侧：见 ContentView 根层 ZStack 里的 `.modifier(DynamicTypeOverride())`。
    }

    @ViewBuilder
    private func content(_ session: PracticeSession, isPaused: Bool = false) -> some View {
        let project = app.projects.first { $0.id == session.projectId }
        let elapsed = TimerEngine.totalSeconds(of: session, at: app.now)

        GeometryReader { proxy in
            if dynamicTypeSize.isAccessibilitySize {
                // AX 字号下控件栈比半屏还高：底部锚定必然顶进环区（实测 Today/Total 压在
                // focus 输入框上）。改成流式 + 滚动，环与控件永不重叠。
                VStack(spacing: 0) {
                    topBar(project: project)
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 24) {
                            ringSection(session: session, project: project, elapsed: elapsed, isPaused: isPaused)
                            controlsSection(session: session, project: project, isPaused: isPaused)
                        }
                        .frame(maxWidth: .infinity, minHeight: max(0, proxy.size.height - 72))
                        .padding(.bottom, 24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            } else if proxy.size.height >= 760 {
                // Tall phones: ring sits in the free space above the controls, centered
                // within it. The old ZStack pinned the ring to true screen center while
                // anchoring controls to the bottom — fine with short controls, but the
                // 1.9 soundscape panel made controls tall enough to cover "Today · Total".
                VStack(spacing: 0) {
                    topBar(project: project)
                    ringSection(session: session, project: project, elapsed: elapsed, isPaused: isPaused)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    controlsSection(session: session, project: project, isPaused: isPaused)
                }
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        topBar(project: project)
                        Spacer(minLength: 24)
                        ringSection(session: session, project: project, elapsed: elapsed, isPaused: isPaused)
                        Spacer(minLength: 16)
                        controlsSection(session: session, project: project, isPaused: isPaused)
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)
        .onAppear {
            focusText = session.focus ?? ""
        }
        .onDisappear {
            if !focusText.isEmpty {
                Task { await app.updateFocus(focusText) }
            }
        }
    }

    private func topBar(project: Project?) -> some View {
        HStack {
            Button {
                onClose()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Back"))
            Spacer()
            Text(project?.title ?? "")
                .font(.headline.weight(.semibold))
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    private func ringSection(session: PracticeSession, project: Project?, elapsed: TimeInterval, isPaused: Bool) -> some View {
        let projectDialAccent = project.map { ProjectAccent.resolved($0.accentKey).dialColor(for: theme) }
        return VStack(spacing: 0) {
            ImmersiveRing(
                accent: theme.accent,
                indicatorAccent: projectDialAccent,
                trackOpacity: isPaused ? 0.12 : 0.18,
                breathes: !isPaused
            ) {
                VStack(spacing: 6) {
                    Text(Format.clock(elapsed))
                        .font(.system(size: min(clockSize, 64), weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: false))
                        .animation(reduceMotion || AmbientMotion.isUITesting ? nil : .easeOut(duration: 0.2), value: elapsed)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityIdentifier("timer-clock")
                    Text(isPaused
                         ? LocalizedStringKey("paused")
                         : LocalizedStringKey("running · since \(session.startedAt.formatted(date: .omitted, time: .shortened))"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(28)
            }
            .modifier(SessionRingMatch(namespace: ringNamespace, isSource: false))

            Text("Today \(Format.naturalDuration(hours: app.todayHours(of: project))) · Total \(Format.naturalDuration(hours: project.map { app.totalHours(of: $0) } ?? 0))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 28)
        }
    }

    private func controlsSection(session: PracticeSession, project: Project?, isPaused: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    feedbackTick += 1
                    if isPaused {
                        if let project {
                            Task { await app.resumeTimer(for: project) }
                        }
                    } else {
                        Task { await app.pauseTimer() }
                    }
                } label: {
                    Text(isPaused ? "Resume" : "Pause")
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PressableBorderedStyle(tint: theme.accentText))

                Button {
                    feedbackTick += 1
                    showEndSheet = true
                } label: {
                    Text("End session")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.buttonText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            }
            .padding(.horizontal, 36)

            TextField("What's today's focus?", text: $focusText)
                .font(.subheadline)
                .textFieldStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(theme.foreground.opacity(0.05))
                )
                .padding(.horizontal, 36)
                .padding(.top, 16)
                .focused($focusFieldFocused)
                .submitLabel(.done)
                .onSubmit {
                    Task { await app.updateFocus(focusText) }
                    focusFieldFocused = false
                }
                .onChange(of: focusFieldFocused) { _, focused in
                    if !focused, !focusText.isEmpty {
                        Task { await app.updateFocus(focusText) }
                    }
                }
                .accessibilityLabel(Text("Session focus"))

            if let project {
                let suggestions = app.recentFocusSuggestions(for: project, limit: 3)
                if !suggestions.isEmpty {
                    FocusSuggestionsStrip(
                        suggestions: suggestions,
                        focusText: $focusText,
                        theme: theme
                    ) { selected in
                        Task { await app.updateFocus(selected.title) }
                    }
                    .padding(.horizontal, 36)
                    .padding(.top, 8)
                }
            }

            CompactSoundscapeBar(ambient: AmbientSoundEngine.shared, theme: theme) {
                if app.isUnlocked {
                    showSoundMixer = true
                } else {
                    AmbientSoundEngine.shared.startPreview()
                    app.paywallContext = .soundscape
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            Button {
                showDeepModeSheet = true
            } label: {
                Text("Deep Mode ›")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("deepmode-entry")
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
    }
}

/// End sheet 保存后给海报分享的数据包（TimerView 弹 SharePosterSheet）。
struct EndedPosterData: Identifiable {
    let id = UUID()
    let projectTitle: String
    let hours: Double
    let focusLine: String?
    /// 本次恰好跨过里程碑时的一句话（否则 nil）。
    var milestoneLine: String? = nil
    /// 该项目的累计小时（画进海报，让单场几十分钟有上下文）。
    var totalHours: Double? = nil
}

/// End 确认 sheet（R1Q1）：时长回顾 + 反思备注 + Save / Discard（二次确认，R2Q2）。
struct EndSheetView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 保存成功回调（TimerView 据此弹海报分享）。
    var onSaved: ((EndedPosterData) -> Void)? = nil

    @State private var reflection = ""
    @State private var confirmDiscard = false
    /// 时长数字入场滚动（odometer）：0 → 实际值一次落定，给记录以重量感
    @State private var revealDuration = false
    @State private var feedbackTick = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Capsule()
                    .fill(.secondary.opacity(0.4))
                    .frame(width: 36, height: 5)
                    .padding(.top, 10)

                HStack {
                    Text("Great session")
                        .font(.headline.weight(.semibold))
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                if let session = app.activeSession {
                    let project = app.projects.first { $0.id == session.projectId }
                    let currentTotal = TimerEngine.totalSeconds(of: session, at: app.now)
                    VStack(spacing: 6) {
                        Text("\(Format.clock(revealDuration ? currentTotal : 0)) · \(project?.title ?? "")")
                            .font(.system(.title, design: .default, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text("Started \(session.startedAt.formatted(date: .omitted, time: .shortened)) · ended \(app.now.formatted(date: .omitted, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 20)
                    .onAppear {
                        if reduceMotion {
                            revealDuration = true
                        } else {
                            withAnimation(.easeOut(duration: 0.7).delay(0.15)) {
                                revealDuration = true
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("REFLECTION (OPTIONAL)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        TextField("Where did you improve today?", text: $reflection, axis: .vertical)
                            .lineLimit(3...5)
                            .textFieldStyle(.plain)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(theme.foreground.opacity(0.06))
                            )
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    Spacer(minLength: 16)

                    Button {
                        submit(share: false)
                    } label: {
                        Text("Save")
                            .font(.headline)
                            .foregroundStyle(theme.buttonText)
                            .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                    .padding(.horizontal, 24)

                    Button {
                        submit(share: true)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                            Text("Save & Share")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableBorderedStyle(tint: theme.accentText))
                    .padding(.horizontal, 24)
                    .padding(.top, 10)

                    // 销毁走 role: .destructive：之前是强调色，跟上面「保存」同一个颜色，
                    // 看着像同族动作。满宽 + 44 高把这条文字链撑成能按的东西。
                    Button("Discard", role: .destructive) {
                        confirmDiscard = true
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .padding(.top, 4)

                    Text("Discard removes this session entirely")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                        .padding(.bottom, 20)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)
        .presentationDetents([.large])
        .confirmationDialog(
            "This time won't be saved",
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button("Discard session", role: .destructive) {
                Task {
                    await app.discardRunningSession()
                    dismiss()
                }
            }
            Button("Keep timing", role: .cancel) {}
        } message: {
            Text("Discarding removes this session entirely. This cannot be undone.")
        }
    }

    private func submit(share: Bool) {
        feedbackTick += 1
        Task {
            guard let session = app.activeSession else { return }
            let project = app.projects.first { $0.id == session.projectId }
            await app.endTimer(note: reflection)
            // 从模型取结束后的最终时长（endTimer 已折算运行段）
            let finalHours = (app.sessions.first { $0.id == session.id }?
                .accumulatedSeconds ?? session.accumulatedSeconds) / 3600
            let focusLine = [session.focus, reflection.isEmpty ? nil : reflection]
                .compactMap { $0 }
                .first
            if share {
                onSaved?(EndedPosterData(
                    projectTitle: project?.title ?? "",
                    hours: finalHours,
                    focusLine: focusLine,
                    milestoneLine: app.justReachedMilestone?.line,
                    totalHours: project.map { app.totalHours(of: $0) }
                ))
            }
            dismiss()
        }
    }
}
