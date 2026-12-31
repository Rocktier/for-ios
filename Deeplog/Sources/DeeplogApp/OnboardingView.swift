import SwiftUI
import DeeplogUI

/// Onboarding 四步轻量流程（R1Q12）：价值 → 选色 → 创建第一个项目 → 引导第一次计时。
/// 全程可跳过；完成后写 onboardingDone。
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @Environment(ThemeController.self) private var themeController
    @Environment(StoreManager.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var pickedTheme: Theme = .midnight
    @State private var title = ""
    @State private var goal = ""
    @State private var accentKey = "sage"
    @State private var showDayZeroPaywall = false

    private var totalSteps = 4

    /// CI 走查/点击测试永远跳过 Day-0 付费墙，避免引导页盖住断言目标。
    private let uiTestSkipOnboarding = ProcessInfo.processInfo.arguments.contains("-uiTestSkipOnboarding")

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") {
                    finish()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            ProgressView(value: Double(step + 1), total: Double(totalSteps))
                .tint(theme.accent)
                .padding(.horizontal, 24)
                .padding(.top, 4)

            Group {
                switch step {
                case 0: valueStep
                case 1: themeStep
                case 2: createStep
                default: firstTimerStep
                }
            }
            .id(step)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(theme.background)
        .interactiveDismissDisabled()
        .fullScreenCover(isPresented: $showDayZeroPaywall) {
            PaywallView(context: .dayZero)
                .applyTheme(theme, followSystem: themeController.followSystem)
                .environment(app)
                .environment(store)
                .environment(themeController)
        }
        .onChange(of: showDayZeroPaywall) { _, showing in
            if !showing { finish() }
        }
    }

    // MARK: Step 1 · 价值页

    private var valueStep: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle().stroke(theme.accent.opacity(0.25), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: 0.68)
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 120, height: 120)
            Text("See your practice compound.")
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Track the hours behind what you're becoming —\ndeliberate practice, made visible.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button {
                if reduceMotion { step = 1 } else { withAnimation(.spring(response: 0.40, dampingFraction: 0.86)) { step = 1 } }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(theme.buttonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            .padding(.horizontal, 28)
            .padding(.bottom, 32)
        }
    }

    // MARK: Step 2 · 选色（Make it yours）

    private var themeStep: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Make it yours")
                .font(.title2.weight(.semibold))
            Text("Pick a theme that matches your iPhone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ThemePickerGrid(current: pickedTheme) { selected in
                pickedTheme = selected
                themeController.select(selected)
            }
            .padding(.horizontal, 24)
            Spacer()
            Button {
                if reduceMotion { step = 2 } else { withAnimation(.spring(response: 0.40, dampingFraction: 0.86)) { step = 2 } }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(theme.buttonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            .padding(.horizontal, 28)
            .padding(.bottom, 32)
        }
    }

    // MARK: Step 3 · 创建第一个项目

    private var createStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Create your first project")
                    .font(.title2.weight(.semibold))
                TextField("e.g. Piano", text: $title)
                    .textFieldStyle(.plain)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(theme.foreground.opacity(0.06))
                    )
                TextField("I want to play Chopin's Nocturnes", text: $goal, axis: .vertical)
                    .lineLimit(2...3)
                    .textFieldStyle(.plain)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(theme.foreground.opacity(0.06))
                    )
                HStack(spacing: 14) {
                    ForEach(ProjectAccent.allCases, id: \.self) { accent in
                        Button {
                            accentKey = accent.rawValue
                        } label: {
                            Circle()
                                .fill(accent.color)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle().stroke(
                                        accentKey == accent.rawValue
                                            ? Color.accentColor : .clear,
                                        lineWidth: 2.5
                                    )
                                )
                                // HIG 最小点击目标 44×44：视觉 32，命中区铺满
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button {
                    Task {
                        let created = await app.createProject(
                            title: title.trimmingCharacters(in: .whitespaces),
                            goal: goal,
                            targetHours: nil,
                            accentKey: accentKey
                        )
                        if created {
                            if reduceMotion { step = 3 } else { withAnimation(.spring(response: 0.40, dampingFraction: 0.86)) { step = 3 } }
                        }
                    }
                } label: {
                    Text("Create project")
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(28)
        }
    }

    // MARK: Step 4 · 引导第一次计时

    private var firstTimerStep: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Ready when you are.")
                .font(.title2.weight(.semibold))
            Text("Start your first session?\nOne tap — focus on the work, we keep the time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button {
                Task {
                    if let project = app.currentProject {
                        await app.startTimer(for: project)
                    }
                    presentDayZeroOrFinish()
                }
            } label: {
                Text("Start first session")
                    .font(.headline)
                    .foregroundStyle(theme.buttonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            .padding(.horizontal, 28)

            Button("I'll do it later") {
                presentDayZeroOrFinish()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .padding(.bottom, 24)
        }
    }

    private func presentDayZeroOrFinish() {
        if uiTestSkipOnboarding || app.isUnlocked {
            finish()
        } else {
            showDayZeroPaywall = true
        }
    }

    private func finish() {
        dismiss()
    }
}
