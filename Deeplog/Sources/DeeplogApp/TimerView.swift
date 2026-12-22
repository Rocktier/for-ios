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
                    DeepModeView(session: session)
                        .transition(.opacity)
                } else {
                    content(session)
                }
            } else if let open = app.openPausedSession {
                if open.deepMode {
                    DeepModeView(session: open, isPaused: true)
                        .transition(.opacity)
                } else {
                    content(open, isPaused: true)
                }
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
        // 环境音只属于计时页：离开页面即停；Reduce Motion 下关闭 60 BPM 脉冲。
        .onAppear { AmbientSoundEngine.shared.setReduceMotion(reduceMotion) }
        .onChange(of: reduceMotion) { _, newValue in
            AmbientSoundEngine.shared.setReduceMotion(newValue)
        }
        .onDisappear { AmbientSoundEngine.shared.stop() }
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
                evidence: app.evidenceCard()
            )
            .applyTheme(theme)
        }
        .sheet(isPresented: $showDeepModeSheet) {
            DeepModeSheet()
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
                // Tall phones: pin the timer ring to the true screen center and
                // anchor controls to the bottom, instead of letting controls lift the ring.
                ZStack {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        ringSection(session: session, project: project, elapsed: elapsed, isPaused: isPaused)
                        Spacer(minLength: 0)
                    }
                    VStack(spacing: 0) {
                        topBar(project: project)
                        Spacer(minLength: 0)
                        controlsSection(session: session, project: project, isPaused: isPaused)
                    }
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
        VStack(spacing: 0) {
            ImmersiveRing(
                accent: theme.accent,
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

            AmbientSoundControl(ambient: AmbientSoundEngine.shared, theme: theme)
                .padding(.horizontal, 36)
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

/// 计时页里的环境音控件：对称细竖线频谱波形（线宽 1.5pt、间距 2pt、左亮右暗）
/// + 中央发光播放/暂停圆钮 + 60 BPM 脉冲开关 + 音量。
/// 只读 `AmbientSoundEngine` 的 @Observable 状态；停止逻辑由引擎与页面生命周期负责。
/// 波形只在播放中且未开 Reduce Motion 时轻呼吸，其余时刻停在静态帧。
struct AmbientSoundControl: View {
    let ambient: AmbientSoundEngine
    let theme: Theme

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 环境音的「场景」：图只用来指认现在在放什么声音，不当背景纹理。
    /// 9:16 原图铺进 ~300×110 横条会被裁成认不出主体的细条，所以走方形缩略图。
    private var ambientScene: (asset: String, label: Text)? {
        if !ambient.isPlaying {
            return ("dl-scene-idle", Text("Desk at dusk"))
        }
        return ambient.pulseEnabled
            ? ("dl-scene-pulse", Text("Watch escapement"))
            : ("dl-scene-rain", Text("Rain on a window"))
    }

    /// 连续动画守卫：暂停 / Reduce Motion / UI 走查时波形一律静止。
    private var animatesSpectrum: Bool {
        ambient.isPlaying && !reduceMotion && !AmbientMotion.isUITesting
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                if let scene = ambientScene, let art = DeeplogArt.image(scene.asset) {
                    VStack(alignment: .leading, spacing: 4) {
                        art
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            // 四张板是暖铜色，Blue Hour 是冰蓝：压一点饱和再描边，
                            // 让缩略图像主题里的元素，而不是贴进来的第三方照片。
                            .saturation(0.78)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(theme.accent.opacity(0.28), lineWidth: 1)
                            )
                            .accessibilityHidden(true)
                        scene.label
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: 68, alignment: .leading)
                    }
                    .frame(width: 68, alignment: .leading)
                }

                ZStack {
                SpectrumWaveform(
                    accent: theme.accent,
                    isPlaying: ambient.isPlaying,
                    animating: animatesSpectrum
                )
                .frame(height: 44)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                Button {
                    ambient.toggle()
                } label: {
                    Image(systemName: ambient.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ambient.isPlaying ? theme.buttonText : theme.accentText)
                        .frame(width: 34, height: 34)
                        .background(
                            Circle().fill(ambient.isPlaying ? theme.accent : theme.background)
                        )
                        .overlay(
                            Circle().stroke(
                                theme.accent.opacity(ambient.isPlaying ? 0 : 0.45),
                                lineWidth: 1
                            )
                        )
                        .shadow(
                            color: theme.accent.opacity(ambient.isPlaying && !reduceMotion ? 0.18 : 0),
                            radius: ambient.isPlaying && !reduceMotion ? 6 : 0
                        )
                        // 视觉直径 34pt，命中区补到 44pt。
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Ambient sound"))
                }
                .frame(height: 46)
                .frame(maxWidth: .infinity)
            }

            HStack(spacing: 8) {
                Button {
                    ambient.togglePulse()
                } label: {
                    Text("Soft pulse")
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(ambient.pulseEnabled ? theme.accentText : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(ambient.pulseEnabled ? theme.accent.opacity(0.14) : theme.foreground.opacity(0.05))
                        )
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel(Text("Soft pulse"))

                Image(systemName: "speaker.wave.1")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { ambient.volume },
                        set: { ambient.setVolume($0) }
                    ),
                    in: 0...1
                )
                .tint(theme.accent)
                .accessibilityLabel(Text("Ambient volume"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            // 0.05 的填充离底色只有 0.6% 亮度差，面板本身就读不出边界；
            // 加一条发丝描边，让控制区像一块实体面板。
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.foreground.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.foreground.opacity(0.09), lineWidth: 1)
                )
        }
    }
}

/// 对称密集细竖线频谱：1.5pt 线宽、2pt 间距，以中线镜像对称，左亮右暗。
/// 播放时以 6s 低频正弦轻呼吸（禁 spring 过冲）；暂停 / Reduce Motion 停在静态帧。
private struct SpectrumWaveform: View {
    let accent: Color
    let isPlaying: Bool
    let animating: Bool

    private static let lineWidth: CGFloat = 1.5
    private static let spacing: CGFloat = 2
    private static let breathPeriod: Double = 6.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animating)) { timeline in
            Canvas { context, size in
                let time = animating ? timeline.date.timeIntervalSinceReferenceDate : 0
                drawSpectrum(in: &context, size: size, time: time)
            }
        }
    }

    private func drawSpectrum(in context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let pitch = Self.lineWidth + Self.spacing
        let count = max(1, Int((size.width + Self.spacing) / pitch))
        let totalWidth = CGFloat(count) * Self.lineWidth + CGFloat(count - 1) * Self.spacing
        let startX = (size.width - totalWidth) / 2 + Self.lineWidth / 2
        let midY = size.height / 2
        let maxHalf = max(2, size.height / 2 - 2)
        // 播放态舒展律动，暂停态优雅收束为平静水面基线（而非僵在半高）。
        let intensity: CGFloat = isPlaying ? 1 : 0.16
        let phase = time * (2 * Double.pi / Self.breathPeriod)
        let playingFactor: Double = isPlaying ? 1 : 0

        for i in 0..<count {
            let u = count > 1 ? Double(i) / Double(count - 1) : 0.5
            // 以中线镜像：distance 0 = 中央、1 = 两端，振幅左右对称。
            let distance = abs(u - 0.5) * 2
            let envelope = 0.32 + 0.68 * sin(distance * .pi)
            let ripple = 0.55 + 0.45 * sin(distance * 9.5 + phase * playingFactor)
            let amplitude = min(1, max(0.12, envelope * ripple))
            let halfHeight = max(1.5, maxHalf * CGFloat(amplitude) * intensity)
            let x = startX + CGFloat(i) * pitch
            // 左亮右暗：0.90 → 0.12；暂停时整体压暗。
            let brightness = 1 - u
            let opacity = (0.12 + 0.78 * brightness) * (isPlaying ? 1 : 0.45)
            var line = Path()
            line.move(to: CGPoint(x: x, y: midY - halfHeight))
            line.addLine(to: CGPoint(x: x, y: midY + halfHeight))
            context.stroke(
                line,
                with: .color(accent.opacity(opacity)),
                style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
            )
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

                Spacer()

                Button {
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
                        onSaved?(EndedPosterData(
                            projectTitle: project?.title ?? "",
                            hours: finalHours,
                            focusLine: focusLine,
                            milestoneLine: app.justReachedMilestone?.line,
                            totalHours: project.map { app.totalHours(of: $0) }
                        ))
                        dismiss()
                    }
                } label: {
                    Text("Save session")
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)
                .padding(.horizontal, 24)

                // 销毁走 role: .destructive：之前是强调色，跟上面「保存」同一个颜色，
                // 看着像同族动作。满宽 + 44 高把这条文字链撑成能按的东西。
                Button("Discard", role: .destructive) {
                    confirmDiscard = true
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .contentShape(Rectangle())

                Text("Discard removes this session entirely")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 20)
            }
        }
        .presentationDetents([.medium, .large])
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
}
