import DeeplogCore
import SwiftUI
import DeeplogUI

/// Deep Mode 全屏：承诺时长倒计时环 + focus 行 + End early。
/// 无暂停（R1Q5）；到点由 AppModel 自动收尾（裁到承诺时刻），
/// 界面随即切到 DeepModeCompletionView——完成态不再由本视图自己推断。
/// 中断 = 离开 App（handleBackground 盖 leftAppAt 戳），如实标注不惩罚。
struct DeepModeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let session: PracticeSession
    /// 提前结束选「Save & Share」时，交给 TimerView 弹海报——会话结束后本视图会被移出层级，
    /// 自己持有的 sheet 来不及呈现。
    var onShare: ((EndedPosterData) -> Void)? = nil

    @State private var showEndSheet = false
    /// 入场柔化：0.22s 淡入 = 「关门专注」的心理切换。
    @State private var appeared = false
    @State private var feedbackTick = 0

    /// 倒计时数字随 Dynamic Type 放大，但封顶：再大就装不进环里了。
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 56

    private var plannedSeconds: Double {
        Double(session.plannedMinutes ?? 45) * 60
    }

    private var elapsed: TimeInterval {
        TimerEngine.totalSeconds(of: session, at: app.now)
    }

    private var remaining: TimeInterval {
        max(0, plannedSeconds - elapsed)
    }

    private var progress: Double {
        min(1, elapsed / plannedSeconds)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Text("DEEP MODE")
                        .font(.caption.weight(.medium))
                        .tracking(3)
                        .foregroundStyle(theme.accent)
                        .padding(.top, 24)

                    Spacer(minLength: 30)

                    countdownView

                    // 紧凑音景控制条：Deep Mode 里也能开关/切轨，不再只能回普通页关声。
                    AmbientSoundControl(ambient: AmbientSoundEngine.shared, theme: theme, compact: true)
                        .frame(maxWidth: 420)
                        .padding(.horizontal, 24)
                        .padding(.top, 24)

                    Spacer(minLength: 30)

                    VStack(spacing: 0) {
                        Button {
                            feedbackTick += 1
                            showEndSheet = true
                        } label: {
                            Text("End early")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(theme.accent)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                        .padding(.bottom, 12)

                        Text("Leaving the app marks this session interrupted")
                            .font(.caption2)
                            .foregroundStyle(.secondary.opacity(0.7))
                            .padding(.bottom, 28)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .background(deepModeBackdrop)
            .environment(\.colorScheme, .dark)
            .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.96))
            .opacity(appeared ? 1 : 0)
            .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)
            .onAppear {
                AmbientSoundEngine.shared.setReduceMotion(reduceMotion)
                AmbientSoundEngine.shared.setProUnlocked(app.isUnlocked)
                if reduceMotion || AmbientMotion.isUITesting {
                    appeared = true
                } else {
                    withAnimation(.easeOut(duration: 0.22)) { appeared = true }
                }
            }
            .onChange(of: app.isUnlocked) { _, unlocked in
                AmbientSoundEngine.shared.setProUnlocked(unlocked)
            }
            .sheet(isPresented: $showEndSheet) {
                EndSheetView { data in
                    onShare?(data)
                }
                .applyTheme(theme)
            }
        }
    }

    /// 倒计时态：进度环（elapsed/planned）+ 剩余时间 + focus 行。
    private var countdownView: some View {
        let projectDialAccent = app.projects
            .first { $0.id == session.projectId }
            .map { ProjectAccent.resolved($0.accentKey).color }
        return VStack(spacing: 0) {
            ImmersiveRing(
                accent: theme.accent,
                indicatorAccent: projectDialAccent,
                progress: progress,
                thermalProgress: progress
            ) {
                VStack(spacing: 8) {
                    Text(Format.countdown(remaining))
                        .font(.system(size: min(countdownSize, 72), weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(reduceMotion || AmbientMotion.isUITesting ? nil : .easeOut(duration: 0.2), value: remaining)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(projectTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(28)
            }
            .padding(.top, 20)

            if let focus = session.focus {
                Text("Focus · \(focus)")
                    .font(.subheadline.weight(.medium))
                    // Deep Mode 背板固定为深色：这里不能用跟随主题的 theme.foreground，
                    // 否则浅色主题下会变成近黑字压在近黑背景上。
                    .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.96).opacity(0.85))
                    .lineLimit(1)
                    .padding(.top, 40)
            }

            Text("\(session.plannedMinutes ?? 45) min session · started \(session.startedAt.formatted(date: .omitted, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
    }

    private var projectTitle: String {
        app.projects.first { $0.id == session.projectId }?.title ?? ""
    }

    /// 时长色温背板：随专注进度从 Golden Hour 暖金平滑过渡到 Blue Hour 深蓝。
    /// 只用既有主题 token（无紫/霓虹）；Reduce Motion 下不挂过渡动画，静态跟随进度。
    private var deepModeBackdrop: some View {
        let progress = min(1, max(0, progress))
        return ZStack {
            Theme.midnight.background
            Theme.desertTitanium.background.opacity(1 - progress)
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: progress)
    }
}

/// Deep Mode 完成态（到点自动收尾后由 TimerView 呈现）。
/// ✓ + 投入陈述 + 中断如实标注 + Done。静音庆祝：无 confetti、无音效，只有一次轻触觉。
struct DeepModeCompletionView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let session: PracticeSession

    /// 关闭整个计时覆盖面。Card 4 之后计时页不再是 `fullScreenCover`，
    /// `@Environment(\.dismiss)` 在覆盖层里是空操作——必须由上层给回调，
    /// 否则「Done」按下去数据已经收尾、界面却停在原地。
    var onDone: () -> Void = {}

    @State private var ringDrawn = false
    @State private var posterData: EndedPosterData?
    /// 练满承诺时长才有「PROMISE KEPT」印章：提前结束不盖。
    @State private var stampDropped = false

    private var project: Project? {
        app.projects.first { $0.id == session.projectId }
    }

    /// 记录下来的时长（到点收尾后等于承诺时长，提前结束则如实更短）。
    private var minutes: Int {
        max(1, Int((session.accumulatedSeconds / 60).rounded()))
    }

    private var interrupted: Bool {
        TimerEngine.isInterrupted(session)
    }

    /// 承诺兑现：没有中途离开，且实打实坐满了承诺分钟数。
    private var keptPromise: Bool {
        !interrupted && minutes >= (session.plannedMinutes ?? 45)
    }

    /// 印章落下后再浮出分享入口；未盖印（提前结束）时直接可见。
    private var shareRevealed: Bool {
        stampDropped || !keptPromise
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
            HStack {
                Button {
                    finish()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Back"))
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)

            Spacer(minLength: 20)

            ZStack {
                Circle()
                    .stroke(theme.accent.opacity(0.16), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: ringDrawn ? 1 : 0)
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.6), value: ringDrawn)
                CheckmarkShape()
                    .stroke(
                        theme.accent,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round)
                    )
                    .opacity(ringDrawn ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeIn(duration: 0.22).delay(0.42), value: ringDrawn)
            }
            .frame(width: 160, height: 160)
            // 线框印章：轻落定格在环的右下方，像盖章而不是弹窗。
            .overlay(alignment: .bottomTrailing) {
                if keptPromise {
                    Text("PROMISE KEPT")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(2.4)
                        .foregroundStyle(theme.accentText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        // 印章压在 12pt 环 stroke 上时同色同区，字读不出来。
                        // 先用页面底色把环「掏空」，再描边——才像盖在环上面。
                        .background(theme.background, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(theme.accentText.opacity(0.55), lineWidth: 1.2)
                        )
                        .rotationEffect(.degrees(-6))
                        .scaleEffect(stampDropped ? 1 : 1.45)
                        .opacity(stampDropped ? 1 : 0)
                        .offset(x: 10, y: 10)
                        .animation(
                            reduceMotion || AmbientMotion.isUITesting
                                ? nil
                                : .spring(duration: 0.42, bounce: 0.16).delay(0.62),
                            value: stampDropped
                        )
                }
            }

            // 原来这五行是同权重小灰字竖排，读不出主次。分三层：
            // 时长（主角）→ 这一场（项目 / focus / 是否中断）→ 累计背景。
            VStack(spacing: 4) {
                Text("\(minutes) min invested")
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()

                if let project {
                    Text(project.title)
                        .font(.subheadline.weight(.medium))
                        .padding(.top, 2)
                }

                Group {
                    if let focus = session.focus {
                        Text("Focus · \(focus)")
                    }
                    if interrupted {
                        Text("Interrupted · you left the app")
                    }
                    if let project {
                        Text("Total \(Format.naturalDuration(hours: app.totalHours(of: project))) in this project")
                            .padding(.top, 8)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 28)

            if let milestone = app.justReachedMilestone {
                Text(milestone.line)
                    .font(.footnote)
                    .foregroundStyle(theme.foreground.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.top, 16)
                    .accessibilityIdentifier("milestone-line")
            }

            Spacer()

            // 练完那一刻分享欲最强：入口放在这里，而不是只留在详情页工具栏。
            // 安静的次要按钮——Done 仍然是唯一的主行动。
            Button {
                posterData = EndedPosterData(
                    projectTitle: project?.title ?? "",
                    hours: Double(minutes) / 60,
                    focusLine: session.focus,
                    milestoneLine: app.justReachedMilestone?.line,
                    totalHours: project.map { app.totalHours(of: $0) }
                )
            } label: {
                Label("Share this session", systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(theme.accentText)
            .controlSize(.large)
            .padding(.horizontal, 36)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .accessibilityIdentifier("completion-share")
            .opacity(shareRevealed ? 1 : 0)
            .offset(y: shareRevealed ? 0 : 6)
            .animation(
                reduceMotion || AmbientMotion.isUITesting
                    ? nil
                    : .easeOut(duration: 0.28).delay(0.78),
                value: shareRevealed
            )

            Button {
                finish()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(theme.buttonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            .padding(.horizontal, 36)

            Text("Saved to your record")
                .font(.caption2)
                .foregroundStyle(.secondary.opacity(0.6))
                .padding(.top, 12)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background)
        // 完成的那一下只给一次轻成功触感：无彩带、无声效（产品红线）。
        .sensoryFeedback(.success, trigger: ringDrawn)
        .onAppear {
            ringDrawn = true
            // 动画的 delay 负责节奏；ReduceMotion/UI 测试下 animation 为 nil，直接定格。
            stampDropped = true
        }
        .sheet(item: $posterData, onDismiss: { posterData = nil }) { data in
            SharePosterSheet(
                theme: theme,
                title: data.projectTitle,
                hours: data.hours,
                targetHours: nil,
                focusLine: data.focusLine,
                dateText: Format.posterStamp(Date()),
                milestoneLine: data.milestoneLine,
                totalHours: data.totalHours
            )
            .applyTheme(theme)
        }
        }
    }

    private func finish() {
        app.dismissCompletedDeepMode()
        onDone()
    }
}

/// Deep Mode 配置 sheet（R2Q6）：时长四档分段 + focus 输入 + Start + 中断说明。
/// 自定义时长用独立的 `isCustom` 状态与文本，不再用 `-1` 哨兵值塞进数字绑定，
/// 避免输入被写回时清空、也无法提交。
struct DeepModeSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var minutes = 45
    @State private var isCustom = false
    @State private var customMinutesText = ""
    @State private var focus = ""
    @FocusState private var customMinutesFocused: Bool
    @FocusState private var focusFieldFocused: Bool

    private let presets = [25, 45, 60]

    /// 自定义输入实时解析：只接受 1...480 的整数分钟。
    private var customMinutes: Int? {
        guard let value = Int(customMinutesText), (1...480).contains(value) else { return nil }
        return value
    }

    private var selectedMinutes: Int? {
        isCustom ? customMinutes : minutes
    }

    var body: some View {
        // 包一层 NavigationStack（隐藏导航栏）：.numberPad 没有回车键，
        // .toolbar(placement: .keyboard) 的 Done 按钮只有挂在导航容器里才稳定渲染。
        NavigationStack {
            sheetContent
        }
        .presentationDetents([.large])
    }

    private var sheetContent: some View {
        ScrollView {
            VStack(spacing: 0) {
                Capsule()
                    .fill(.secondary.opacity(0.4))
                    .frame(width: 36, height: 5)
                    .padding(.top, 10)

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Deep Mode")
                            .font(.headline.weight(.semibold))
                        Text("One commitment. No pause.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                // 60 刻度物理表圈旋钮（15–180m，5m 棘轮微震动）
                if !isCustom {
                    RotaryBezelDial(
                        minutes: $minutes,
                        accent: theme.accent,
                        foreground: theme.foreground
                    )
                    .frame(width: 184, height: 184)
                    .padding(.top, 16)
                    .accessibilityIdentifier("deepmode-rotary-bezel")
                }

                // 快捷档位与数字输入兜底（25 / 45 / 60 / 自定义）
                HStack(spacing: 10) {
                    ForEach(presets, id: \.self) { m in
                        tierButton("\(m)m", minutes: m)
                    }
                    customTierButton
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)

                if isCustom {
                    HStack {
                        TextField("Minutes", text: $customMinutesText)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.center)
                            .focused($customMinutesFocused)
                            .onChange(of: customMinutesText) { _, newValue in
                                let sanitized = Self.sanitizedMinutesText(newValue)
                                if sanitized != newValue {
                                    customMinutesText = sanitized
                                }
                            }
                            .onSubmit {
                                customMinutesFocused = false
                            }
                            .accessibilityIdentifier("deepmode-custom-minutes")
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(minHeight: 44)
                    }
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(theme.foreground.opacity(0.06))
                    )
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                }

                // focus（承诺仪式的一部分）
                TextField("What's today's focus? (optional)", text: $focus)
                    .font(.subheadline)
                    .textFieldStyle(.plain)
                    .focused($focusFieldFocused)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(theme.foreground.opacity(0.06))
                    )
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                if let project = app.currentProject {
                    let suggestions = app.recentFocusSuggestions(for: project, limit: 3)
                    if !suggestions.isEmpty {
                        FocusSuggestionsStrip(
                            suggestions: suggestions,
                            focusText: $focus,
                            theme: theme
                        )
                        .padding(.horizontal, 24)
                        .padding(.top, 10)
                    }
                }

                Spacer(minLength: 20)

                Button {
                    guard let chosen = selectedMinutes else { return }
                    Task {
                        if let project = app.currentProject {
                            await app.startDeepMode(
                                project: project,
                                minutes: chosen,
                                focus: focus
                            )
                        }
                        dismiss()
                    }
                } label: {
                    Text("Start Deep Mode")
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                .padding(.horizontal, 24)
                .disabled(selectedMinutes == nil)
                .opacity(selectedMinutes == nil ? 0.5 : 1)

                Text("Leaving the app marks this session interrupted")
                    .font(.caption2)
                    .foregroundStyle(.secondary.opacity(0.7))
                    .padding(.vertical, 16)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    customMinutesFocused = false
                    focusFieldFocused = false
                }
            }
        }
        // 通知权限就在这个语境里问：用户此刻正准备一段承诺时长的专注，
        // 「到点提醒」这句话才讲得通。权限被拒不影响计时。
        .task {
            await app.prepareDeepModeNotifications()
        }
    }

    /// 只保留数字；超过上限立即钳到 480，前导零交给 Int 归一。
    private static func sanitizedMinutesText(_ raw: String) -> String {
        let digits = raw.filter { $0.isNumber }
        guard !digits.isEmpty else { return "" }
        if let value = Int(digits) {
            return value > 480 ? "480" : String(value)
        }
        return String(digits.prefix(3))
    }

    // 标签收 LocalizedStringKey：Text(String) 不查表，"Custom" 会一直是英文。
    private func tierButton(_ label: LocalizedStringKey, minutes m: Int) -> some View {
        Button {
            isCustom = false
            minutes = m
            customMinutesFocused = false
            focusFieldFocused = false
        } label: {
            tierLabel(label, selected: !isCustom && minutes == m)
        }
        .buttonStyle(.plain)
    }

    private var customTierButton: some View {
        Button {
            isCustom = true
            if customMinutesText.isEmpty {
                customMinutesText = String(minutes)
            }
            focusFieldFocused = false
            customMinutesFocused = true
        } label: {
            tierLabel("Custom", selected: isCustom)
        }
        .buttonStyle(.plain)
    }

    private func tierLabel(_ label: LocalizedStringKey, selected: Bool) -> some View {
        Text(label)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(selected ? theme.accent : theme.foreground.opacity(0.06))
            )
            .foregroundStyle(selected ? theme.buttonText : theme.foreground)
    }
}

/// 完成态的对勾。与设计稿 1:1（160×160 画布上，笔画 12、圆头端点）。
///
/// 为什么不用 SF Symbol：`checkmark` 的笔画宽度是固定的，字号放大到与环匹配时
/// 笔画仍只有环的一半粗，看着发飘。用 Path 画，笔画宽度才能和环一样是 12，
/// 整个完成态才像一个符号而不是两个图层。
struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 160
        let sy = rect.height / 160
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }
        var path = Path()
        path.move(to: pt(48, 82))
        path.addLine(to: pt(69, 103))
        path.addLine(to: pt(114, 53))
        return path
    }
}
