import StoreKit
import SwiftUI
import DeeplogCore
import DeeplogData
import DeeplogUI

/// 三 Tab 主导航（Home / Projects / Insights），设置从齿轮进入（R1 定稿）。
///
/// 计时页是这里的**根层覆盖**，不再是 Home 内部的 `fullScreenCover`（Card 4）。
/// 只有画在 TabView 之上的兄弟视图能同时满足两件事：压住 tab bar，
/// 以及和 Home 的大环共用同一个 `@Namespace` 做 `matchedGeometryEffect`——
/// 同一 `@Namespace` 的两端必须在同一棵视图树里，隔着呈现边界是配不上的。
struct ContentView: View {
    @Environment(AppModel.self) private var app
    @Environment(ThemeController.self) private var themeController
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.requestReview) private var requestReview

    /// Home 的大环与计时页的大环共用它：一个源、一个目标。
    @Namespace private var timerNamespace

    /// ReduceMotion 下不给命名空间：两端都退化成纯淡入淡出，不位移、不缩放。
    private var ringNamespace: Namespace.ID? {
        reduceMotion ? nil : timerNamespace
    }

    var body: some View {
        @Bindable var app = app
        let theme = themeController.resolve(for: scheme)
        ZStack {
            TabView(selection: $app.selectedTab) {
                NavigationStack { HomeView(ringNamespace: ringNamespace) }
                    .tabItem { Label("Home", systemImage: "circle.dashed") }
                    .tag(AppModel.AppTab.home)
                NavigationStack { ProjectsView() }
                    .tabItem { Label("Projects", systemImage: "square.stack.3d.up") }
                    .tag(AppModel.AppTab.projects)
                NavigationStack { InsightsView() }
                    .tabItem { Label("Insights", systemImage: "chart.xyaxis.line") }
                    .tag(AppModel.AppTab.insights)
            }
            // 覆盖层展开时，把底下这层从无障碍树里摘掉。
            // `fullScreenCover` 原本白送这个语义；换成 ZStack 后必须自己声明——
            // 否则 Home 与计时页各有一颗 "Pause"，XCUITest 撞到两个同名元素，
            // 真机上 VoiceOver 也会读到被盖住的那一层。
            .accessibilityHidden(app.isTimerPresented)

            if app.isTimerPresented {
                timerOverlay(theme: theme)
                    // ReduceMotion：整层淡入淡出，不位移不缩放。
                    // 其余情况用 `.identity`——底色必须**瞬时**铺满：
                    // 让它跟着淡入的话，动画前半程底下的 Home 还看得见，
                    // 于是同一时刻屏幕上有两只环（一只原地、一只在长大的路上）。
                    .transition(reduceMotion ? .opacity : .identity)
                    .zIndex(1)
            }
        }
        .applyTheme(theme, followSystem: themeController.followSystem)
        // 免费/Pro 边界同步给声音引擎：根视图常驻，不依赖计时页是否已打开。
        .onAppear { AmbientSoundEngine.shared.setProUnlocked(app.isUnlocked) }
        .onChange(of: app.isUnlocked) { _, unlocked in
            AmbientSoundEngine.shared.setProUnlocked(unlocked)
        }
        .onChange(of: app.reviewRequestTick) { _, tick in
            if tick > 0 {
                requestReview()
            }
        }
        .sheet(item: $app.paywallContext) { context in
            PaywallView(context: context)
                .applyTheme(theme, followSystem: themeController.followSystem)
        }
        .alert("Something went wrong", isPresented: .init(
            get: { app.lastError != nil },
            set: { if !$0 { app.clearError() } }
        )) {
            Button("OK", role: .cancel) { app.clearError() }
        } message: {
            Text(app.lastError ?? "")
        }
    }

    /// 计时页覆盖层：不透明底色 + 计时页本体。
    ///
    /// 底色单独一层并 `ignoresSafeArea`：tab bar 与底部 home 指示条都要盖住，
    /// 否则会从计时页底下透出一条彩色边。
    private func timerOverlay(theme: Theme) -> some View {
        ZStack {
            theme.background.ignoresSafeArea()
            TimerView(
                ringNamespace: ringNamespace,
                onClose: { closeTimer() }
            )
            // 大字号覆盖跟着走：覆盖层现在在 ContentView 子树里，根上那份也能穿下来，
            // 但这里保留一份，保证与 fullScreenCover 时代的字高逐像素一致。
            .modifier(DynamicTypeOverride())
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityAddTraits(.isModal)
    }

    /// 收起的动画时长与曲线在这里统一：Home 的按钮、返回箭头、会话结束后的自动收起
    /// 三条路径必须同一种手感，否则同一个覆盖层会看起来像三套实现。
    @MainActor
    private func closeTimer() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : .easeInOut(duration: 0.26)) {
            app.isTimerPresented = false
        }
    }
}
