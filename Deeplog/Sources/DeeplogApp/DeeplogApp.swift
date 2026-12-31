import SwiftUI
import SwiftData

@main
struct DeeplogApp: App {
    @State private var container = Persistence.makeContainer()
    @State private var store = StoreManager()
    @State private var themeController = ThemeController()
    @State private var appModel: AppModel?
    @AppStorage("onboardingDone") private var onboardingDone = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemScheme

    /// CI 截图走查用启动参数
    private let uiTestSeed = ProcessInfo.processInfo.arguments.contains("-uiTestSeed")
    private let uiTestSkipOnboarding = ProcessInfo.processInfo.arguments.contains("-uiTestSkipOnboarding")
    /// CI 付费墙点击测试用：开屏直达付费墙（见 .task 里的说明）
    private let uiTestPaywall = ProcessInfo.processInfo.arguments.contains("-uiTestPaywall")
    /// CI 完成态走查用：造一次已到点的 Deep Mode，让真实的收尾路径产出完成态。
    /// 完成态里的里程碑一行字与分享入口是 1.2 新增的界面，没有真机就只能靠它看。
    private let uiTestCompletion = ProcessInfo.processInfo.arguments.contains("-uiTestCompletion")
    /// 单元测试宿主检测：DeeplogTests 以 DeeplogApp 作为 TEST_HOST 启动时带有该环境变量，
    /// 跳过宿主自动加载与 StoreKit 预热，避免与测试用例争抢 storekitd 与 SwiftData store。
    /// （DeeplogUITests 在独立 runner 进程启动，被测 App 无此环境变量。）
    private let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    /// 没有真机时，`currentEntitlements` 的结果在界面上看不到任何差异
    /// （付费墙关掉就什么都没了），有了这个探针才能断言「到底解锁没解锁」。
    private let uiTestEntitlementProbe = ProcessInfo.processInfo.arguments.contains("-uiTestEntitlementProbe")

    var body: some Scene {
        WindowGroup {
            // 主题色铺到窗口最底层（Card 4：主题切换零闪烁）。
            //
            // `preferredColorScheme` 一变，UIKit 会用**系统**底色重绘一帧，
            // 浅色系统下那一帧是白的——深色主题之间切换时看不出来，
            // 深→浅、浅→深各闪一次白。把主题色垫在根上，闪的那一帧也是主题色。
            let rootTheme = themeController.resolve(for: systemScheme)
            Group {
                if let appModel {
                    ContentView()
                        .environment(appModel)
                        .environment(store)
                        .environment(themeController)
                        .sheet(isPresented: Binding(
                            // `-uiTestSkipOnboarding` 时**从一开始就不弹**。
                            // 只靠 .task 里补写 onboardingDone 不够：sheet 先弹出来、
                            // 退场动画还在跑时再关，UIKit 有时不理，走查/UI 测试就被
                            // 引导页盖住（run 47246663935 的可访问性树实锤：25% 引导页压着付费墙）。
                            get: { !onboardingDone && !uiTestSkipOnboarding },
                            set: { onboardingDone = !$0 }
                        )) {
                            let theme = themeController.resolve(for: systemScheme)
                            OnboardingView()
                                .environment(appModel)
                                .environment(store)
                                .environment(themeController)
                                // 与 ContentView 同款对齐：sheet 不在 ContentView 子树内，必须显式带齐 theme 与 colorScheme
                                .applyTheme(theme, followSystem: themeController.followSystem)
                        }
                        // 仅供 CI 断言 entitlement，视觉上不可见（opacity 0.01）。
                        // 不用 .hidden()：那样会从可访问性树里消失，XCUI 就查不到了。
                        .overlay(alignment: .topLeading) {
                            if uiTestEntitlementProbe {
                                Text(store.state.probeName)
                                    .font(.system(size: 8))
                                    .opacity(0.01)
                                    .accessibilityIdentifier("entitlement-state")
                            }
                        }
                } else {
                    Text("Deeplog")
                }
            }
            .background(rootTheme.background.ignoresSafeArea())
            .applyTheme(rootTheme, followSystem: themeController.followSystem)
            .modifier(DynamicTypeOverride())
            .task {
                guard !isRunningUnitTests else { return }
                #if DEBUG
                print("DEEPLOG-ARGS:", ProcessInfo.processInfo.arguments.joined(separator: " "))
                print("DEEPLOG-SKIP-ONBOARDING:", uiTestSkipOnboarding, "| onboardingDone:", onboardingDone)
                #endif
                if appModel == nil {
                    let repository = SwiftDataRepository(modelContainer: container)
                    let model = AppModel(
                        projectRepository: repository,
                        sessionRepository: repository
                    )
                    model.store = store
                    appModel = model
                    // 先加载完本地库再激活 Watch 桥：否则激活回调立刻推一份空项目快照，把手表端清空。
                    await model.load()
                    WatchSyncBridge.shared.setSessionHandler { [weak model] dto in
                        Task { @MainActor in
                            await model?.applyWatchSession(dto)
                        }
                    }
                    WatchSyncBridge.shared.setActivationHandler { [weak model] in
                        Task { @MainActor in
                            model?.refreshWatchSnapshot()
                        }
                    }
                    WatchSyncBridge.shared.activate()
                    if uiTestSeed {
                        await model.seedDemoDataIfNeeded()
                    }
                    // 只有显式 skipOnboarding 才跳过；种子不再连带跳过
                    // （走查 01 图要拍真 onboarding 价值页，之前拍成 Home 冷启动）
                    if uiTestSkipOnboarding {
                        onboardingDone = true
                    }
                    // 先同步确定本地试用状态并在后台配置 StoreKit：
                    // 不让任何 StoreKit XPC 等待阻塞 -uiTestPaywall 或 -uiTestCompletion 弹窗。
                    store.applyUITestFlags()
                    Task { await store.configure(loadProduct: true) }
                    if uiTestPaywall {
                        try? await Task.sleep(nanoseconds: 600_000_000)
                        model.paywallContext = .export
                    }
                    // 完成态走查（-uiTestCompletion）：造一次已到点的 Deep Mode，
                    // 让「到点收尾 → 判定里程碑 → 完成态拿到数据」整条链真的跑一遍。
                    // 必须在 skipOnboarding 之后：onboarding sheet 还在时全屏计时页会被吞掉。
                    if uiTestCompletion {
                        await model.prepareCompletionDemoForUITest()
                        model.wantsTimerPresented = true
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    // 异步：回前台要重读一次库——桌面组件/控制中心的 intent
                    // 是在扩展进程里写的，内存里的会话不会自己变（Card 3）
                    Task { await appModel?.handleForeground() }
                case .background:
                    // 环境音进后台继续播（锁屏白噪音）；不在这里强停。
                    appModel?.handleBackground()
                default:
                    break
                }
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
    }

    /// deeplog://start —— 桌面小组件的中尺寸「Start」按钮。
    /// 把「解锁→找 App→进项目→点开始」四步压成一步。
    /// deeplog://annual —— 锁屏年轮组件：直接落到 Insights 的年轮区块。
    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "deeplog", let model = appModel else { return }
        switch url.host {
        case "start":
            Task {
                if model.runningSession == nil, let project = model.currentProject {
                    await model.startTimer(for: project)
                }
                model.wantsTimerPresented = true
            }
        case "annual":
            model.isTimerPresented = false
            model.selectedTab = .insights
        default:
            break
        }
    }
}

/// 只在 CI 显式传参时覆盖 Dynamic Type；生产路径一律走用户系统设置。
/// 不能无条件 `.dynamicTypeSize(.large)`——那会把用户调大的字号压回去。
///
/// **必须同时用在被呈现的页面上**（`fullScreenCover` / sheet 里的 TimerView 等）。
/// 实测：加在 WindowGroup 根上，tab 内容（Home / Insights）会跟着放大，
/// 但 `fullScreenCover` 里的计时页拿到的仍是默认字号——量过截图里「00:04」
/// 的字高，普通版与"大字号"版都是 104px（48pt 字形），说明覆盖没穿过呈现边界。
/// 所以这个修饰器自己从启动参数解析，谁需要谁挂一次，不靠环境向下传播。
struct DynamicTypeOverride: ViewModifier {
    private static let requested: DynamicTypeSize? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiTestDynamicType"),
              args.indices.contains(index + 1) else { return nil }
        switch args[index + 1].lowercased() {
        case "xxxl": return .xxxLarge
        case "accessibility1": return .accessibility1
        case "accessibility3": return .accessibility3
        case "accessibility5": return .accessibility5
        default: return nil
        }
    }()

    func body(content: Content) -> some View {
        if let size = Self.requested {
            content.dynamicTypeSize(size)
        } else {
            content
        }
    }
}
