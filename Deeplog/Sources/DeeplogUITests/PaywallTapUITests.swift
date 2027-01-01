import XCTest

/// 付费墙购买按钮的**点击链路**测试。
///
/// 与 `StoreKitEntitlementTests` 的分工，两者不重叠：
/// - 那边断言 `StoreManager` 的状态机（有交易→解锁 / 无交易+过期→锁定），不碰界面；
/// - 这里断言「用户点得到那个按钮，点完 App 有可观测反馈且不崩」。
///
/// **这条测试不证明「买到了」。** `xcodebuild test` 走的是 scheme 的 TestAction，
/// 而 StoreKit 本地配置挂在 LaunchAction 上，不随 TestAction 传给被测 App
/// （`project.yml` 里 `storeKitConfiguration` 只在 `run:` 段）。所以 App 进程里
/// `Product.products(for:)` 大概率拿不到商品，付费墙会落到 restore 分支。
/// 真正的「付钱→解锁」留给真机沙盒，见 HANDOFF 待验项。
///
/// 正因为商品可能读不到，购买按钮的文案会在
/// "Unlock for $<displayPrice>" 与 "Unlock Deeplog Pro" 之间跳，**不能拿文案定位**，
/// 一律走 `PaywallView` 上挂的 `accessibilityIdentifier("paywall-buy")`。
final class PaywallTapUITests: XCTestCase {

    /// 点击之后实际观察到的反馈类型。三选一都算通过——它们都说明
    /// 「点击 → 进入购买流程 → 拿到结果」这条链路是通的，只是环境不同。
    private enum Outcome: String, Equatable {
        /// 付费墙自己的 "Purchase failed" alert（purchase()/restore() 抛错被 catch）
        case purchaseFailed = "purchase-failed"
        /// 其他 alert（文案未预期，仍然算有反馈，但记下来便于排查）
        case alert = "alert"
        /// StoreKit 购买确认 sheet（本地配置或真机沙盒生效时）
        case storeKitSheet = "storekit-sheet"
        /// 系统登录框（模拟器无 ASC 账号时最可能走这条）
        case systemSignIn = "system-sign-in"
        /// 付费墙自己关了——购买成功会 dismiss（PaywallView.onChange(.purchased)）
        case wallDismissed = "wall-dismissed"
        /// 15 秒内什么都没有：点了没反应，这是真 bug
        case none = "none"
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTapBuyButtonProducesFeedback() throws {
        let app = XCUIApplication()
        // 清理前序 DeeplogTests（TEST_HOST）可能留下的宿主进程状态，确保带参冷启动
        app.terminate()
        // -uiTestPaywall：开屏直达付费墙（真实产品路径要 8 步，由截图走查看护）
        // -uiTestSkipOnboarding：否则 onboarding sheet 会盖在上面
        app.launchArguments = ["-uiTestSkipOnboarding", "-uiTestPaywall"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        print("UITEST-LAUNCH-ARGS:", app.launchArguments)
        app.launch()

        // 兜底：若冷启首次仍弹出引导页（Xcode 偶发未送达 launchArguments），重拉一次带参冷启动
        let skip = app.buttons["Skip"]
        if skip.waitForExistence(timeout: 6) {
            print("UITEST-NOTE: onboarding still visible on launch 1; relaunching with args")
            app.terminate()
            app.launch()
            if skip.waitForExistence(timeout: 4) {
                skip.tap()
            }
        }

        // 1 · 付费墙必须在，按钮必须可点
        let buy = app.buttons["paywall-buy"]
        // 45s 而不是 25s：这条测的是「点得到 + 有反馈」，不是「App 多快启动」。
        // 冷启动 + SwiftData 容器 + StoreKit 首连在 CI 慢机器上会吃掉 20 秒以上，
        // 25s 的窗口只剩几秒余量（run 47156479150 就是这么挂的）。
        let appeared = buy.waitForExistence(timeout: 45)
        if !appeared {
            // 失败时把整棵可访问性树打进日志：UI 测试里看不到界面，
            // 只有这棵树能说清「付费墙没弹」还是「弹了但按钮不在树里」。
            print("=== PAYWALL MISSING · hierarchy begin ===")
            print(app.debugDescription)
            print("=== PAYWALL MISSING · hierarchy end ===")
        }
        XCTAssertTrue(appeared, "付费墙没有弹出，或购买按钮没有 accessibilityIdentifier")
        XCTAssertTrue(buy.isHittable, "购买按钮存在但点不到（被遮挡或尺寸为 0）")
        attach("paywall-before-tap")

        // 2 · 点它。只点一次：购买进行中按钮会 disabled，重复 tap 会变成噪声
        buy.tap()

        // 3 · 等一个可观测的结果
        let outcome = waitForFeedback(app: app, timeout: 15)
        attach("paywall-after-tap-\(outcome.rawValue)")

        XCTAssertEqual(
            app.state, .runningForeground,
            "点购买后 App 不在前台，疑似崩溃"
        )
        XCTAssertNotEqual(
            outcome, .none,
            """
            点击购买后 15 秒内没有任何可观测反馈：既没弹 StoreKit 确认框、\
            没弹失败提示、付费墙也没关。说明按钮的 action 没跑起来，或者 \
            purchasing 状态卡住且没有任何用户可见的提示。
            """
        )

        // 落点记进日志，方便区分「模拟器无账号」与「配置真的生效了」
        print("PAYWALL_TAP_OUTCOME=\(outcome.rawValue)")
    }

    // MARK: - 反馈探测

    /// 轮询而不是死等某一个元素：三个分支在不同环境下都可能出现，
    /// 哪个先出现就认定哪个。
    private func waitForFeedback(app: XCUIApplication, timeout: TimeInterval) -> Outcome {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // 付费墙自身的锚点。不能用 buy 按钮——购买进行中它的 label 变成
        // ProgressView，元素可能短暂查不到，会被误判成「墙关了」。
        let wallAnchor = app.staticTexts["Unlimited projects"]
        let deadline = Date().addingTimeInterval(timeout)
        var wallGoneRounds = 0

        while Date() < deadline {
            // 购买失败提示（App 内 alert）
            let alert = app.alerts.firstMatch
            if alert.exists {
                return alert.label == "Purchase failed" ? .purchaseFailed : .alert
            }

            // StoreKit 确认 sheet：非消耗型 IAP 的确认按钮在 en-US 下是
            // Buy / Purchase，订阅是 Subscribe，模拟器侧键确认是 Double Click
            for label in ["Subscribe", "Buy", "Purchase", "Confirm", "Double Click"] {
                if app.buttons[label].exists { return .storeKitSheet }
            }

            // 无 ASC 账号的模拟器：点购买/恢复会弹系统登录框
            if springboard.alerts.firstMatch.exists { return .systemSignIn }

            // 付费墙关掉了：购买成功时 PaywallView 会 dismiss。
            // 连续两轮都为 false 才算，避开 dismiss 动画中间的查询空窗。
            if wallAnchor.exists {
                wallGoneRounds = 0
            } else {
                wallGoneRounds += 1
                if wallGoneRounds >= 2 { return .wallDismissed }
            }

            Thread.sleep(forTimeInterval: 0.4)
        }
        return .none
    }

    /// 截图附到 xcresult（`.keepAlways`：通过时也留着，用来核对落点）。
    private func attach(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
