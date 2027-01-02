import XCTest

/// CI 截图走查（用户拍板：截图由 GitHub CI 模拟器生成）。
/// 种子数据经 -uiTestSeed 注入；产物写入 SCREENSHOTS_DIR（CI 里上传 artifact）。
///
/// 走查规则（2026-11-29 第三版，历史踩坑见各行注释）：
/// 1. tap 后一律 waitForExistence 目标屏锚点，禁裸 sleep；
/// 2. 进计时页必须经 Start（ring 打开的 TimerView 无会话会自 dismiss，run1-2 实锤）；
/// 3. iOS 键盘首启「滑词教学」浮层每次键盘唤起都可能弹，先点 Continue（run3/6 实锤）；
/// 4. 破坏性操作（Discard/保存）后必须等状态锚点（如 Home 出现 Start）再 terminate——
///    异步删除未落盘就杀进程，会话会复活（run6/7 的 0 min 残留实锤）；
/// 5. sheet + fullScreenCover 双层 dismiss 链不稳，关键节点后 restart 兜底（run4 实锤）。
final class DeeplogScreenshotUITests: XCTestCase {
    private var shotsDir: URL {
        let base = ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"] ?? "/tmp/deeplog-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    @discardableResult
    private func snap(_ name: String) -> Data {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: shotsDir.appendingPathComponent("\(name).png"))
        return png
    }

    /// 等锚点元素出现且可点击（转场完成的信号）。
    private func waitAnchor(_ element: XCUIElement, timeout: TimeInterval = 8) -> Bool {
        element.waitForExistence(timeout: timeout) && element.isHittable
    }

    /// 关掉系统权限弹窗（相册写入、通知等），否则它会盖住整张截图。
    ///
    /// 2026-12-06 实锤：德语裁切走查的 `de-01-completion` / `de-02-home` 两张图被
    /// 「Deeplog would like to add to your Photos」整块盖住。这条弹窗的文字来自 Info.plist
    /// 的 `NSPhotoLibraryAddUsageDescription`，**不跟着 App 语言走**（德语界面也弹英文），
    /// 而且它是「未作答就一直弹」：上一次 run 里点了分享但没人回答，这次启动又弹出来。
    /// 所以每张走查图之前都必须把它清掉，而不是靠运气。
    ///
    /// TCC 弹窗在 iOS 上有时挂在被测 App 上、有时挂在 SpringBoard 上，两边都查。
    /// 点**最后一个**按钮（Allow / 允许）：选「不允许」会让后续保存静默失败，
    /// 反而把「保存成功」这条路径的截图废掉。
    private func dismissPendingSystemAlert(in app: XCUIApplication, timeout: TimeInterval = 1.5) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for candidate in [app, springboard] {
            let alert = candidate.alerts.firstMatch
            guard alert.waitForExistence(timeout: timeout) else { continue }
            let buttons = alert.buttons
            guard buttons.count > 0 else { continue }
            buttons.element(boundBy: buttons.count - 1).tap()
            return
        }
    }

    /// dismiss 键盘教学浮层 + 收起键盘（若在屏）。
    private func dismissKeyboardClutter() {
        let tutorial = app.buttons["Continue"]
        if tutorial.waitForExistence(timeout: 3), tutorial.isHittable {
            tutorial.tap()
        }
    }

    /// End sheet：Discard（真删）→ 确认对话框 → 等 Home 出现 Start（删除已落盘的信号）。
    private func discardViaEndSheet() {
        let discardBtn = app.buttons["Discard"]
        if waitAnchor(discardBtn, timeout: 5) {
            discardBtn.tap()
            let confirm = app.buttons["Discard session"]
            if waitAnchor(confirm, timeout: 5) {
                confirm.tap()
            }
        }
        _ = waitAnchor(app.buttons["Start"], timeout: 8)
    }

    /// 走查诊断必须进 artifact：CI 那步只 `tail -60`，断言所在的 NSLog 早被截掉。
    private func log(_ line: String) {
        let url = shotsDir.appendingPathComponent("walk.log")
        guard let data = "DL-WALK \(line)\n".data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            try? handle.seekToEnd()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    /// 裸 `element.tap()` 在事件合成超时时抛错，一条断言失败就把整条走查的后半程带走
    /// （run 50507020758 实锤：193 行点 Projects 超时，09/10/11 直接没有）。
    /// 一个屏可能有多种合法外观（有数据 / 全空），任一锚点出现即算落点正确。
    private func anyExists(_ anchors: [XCUIElement], timeout: TimeInterval) -> Bool {
        let each = max(1.5, timeout / Double(max(anchors.count, 1)))
        for anchor in anchors where anchor.waitForExistence(timeout: each) {
            return true
        }
        return false
    }

    /// 改成元素自身 frame 的归一化坐标点击 + 落点锚点校验，失败只留日志和实拍，绝不抛。
    @discardableResult
    private func tapSoft(_ element: XCUIElement, _ label: String,
                         timeout: TimeInterval = 8, landing: XCUIElement? = nil,
                         landingAny: [XCUIElement] = []) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            log("\(label): element missing")
            return false
        }
        log("\(label): frame=\(element.frame) hittable=\(element.isHittable)")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(1)
        let anchors = landing.map { [$0] } ?? landingAny
        guard !anchors.isEmpty else { return true }
        guard anyExists(anchors, timeout: 10) else {
            log("\(label): wrong screen after tap — \(app.debugDescription.prefix(3000))")
            snap("99-stuck-after-\(label.replacingOccurrences(of: " ", with: "-"))")
            return false
        }
        return true
    }

    /// 关键节点后重启回到干净 Home，并顺手清掉系统弹窗。
    private func restartToHome() {
        app.terminate()
        app.launch()
        _ = waitAnchor(app.buttons["home-ring-button"], timeout: 12)
        dismissPendingSystemAlert(in: app)
        sleep(1)
    }

    /// 每个 tab 屏必须独立可达：走查要的是图，不是前后顺序。失败就重启重试一次。
    /// root tab 屏按项目规范不写 navigationTitle，落点锚只能用屏内控件标识。
    private func goto(_ tab: String, landing anchors: [XCUIElement]) -> Bool {
        for attempt in 1...2 {
            if tapSoft(app.tabBars.buttons[tab], "tab \(tab) #\(attempt)", landingAny: anchors) {
                return true
            }
            restartToHome()
        }
        return false
    }

    /// 泄漏的会话（deep 或普通）会让重启后的 Home 一直处于活动态，后续点击全部合成超时。
    /// 走 tab 之前先把它们真删掉。
    private func drainAnyRunningSession() {
        restartToHome()
        for _ in 0..<2 {
            if tapSoft(app.buttons["End early"], "leaked deep session", timeout: 3,
                       landing: app.staticTexts["Great session"]) {
                discardViaEndSheet()
                restartToHome()
                continue
            }
            if tapSoft(app.buttons["Resume"], "paused session", timeout: 3,
                       landing: app.buttons["Timer"]) {
                if tapSoft(app.buttons["Timer"], "Timer", landing: app.buttons["End session"]) {
                    if tapSoft(app.buttons["End session"], "End session", landing: app.buttons["Discard"]) {
                        discardViaEndSheet()
                    }
                }
                restartToHome()
                continue
            }
            return
        }
    }

    func testCaptureAllScreens() throws {
        // 本轮若指定了走查语言，这条英文 18 屏不必再跑一遍：
        // 两者定位方式不同（这条按英文文案，本地化那条按 identifier），
        // 在德语进程里按 "Start" 找按钮会全挂。
        try XCTSkipIf(
            ProcessInfo.processInfo.environment["SCREENSHOT_LANGUAGE"]?.isEmpty == false,
            "本轮是本地化裁切走查（SCREENSHOT_LANGUAGE 已指定），跳过英文 18 屏"
        )
        app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        // 试用过期（新装默认 trialing=isUnlocked，免费限制全 bypass，付费墙永远弹不出）
        app.launchArguments += ["-uiTestTrialExpired"]
        app.launch()
        // 首启先清一次系统弹窗：只要这里点了「允许」，本轮后续启动不会再弹
        dismissPendingSystemAlert(in: app)

        // 01 · Onboarding 价值页（未跳过 onboarding 的首启画面）
        waitAnchor(app.staticTexts["See your practice compound."], timeout: 10)
        sleep(1)
        snap("01-onboarding-value")

        // 重启并跳过 onboarding（种子数据）
        app.terminate()
        app.launchArguments += ["-uiTestSkipOnboarding"]
        app.launch()

        // 02 · Home（Blue Hour 深色 + 渐变环 + 种子数据）
        waitAnchor(app.buttons["home-ring-button"], timeout: 10)
        sleep(1)
        snap("02-home")

        // ---- 03：Start 进计时页，填 focus（键盘浮层见 dismissKeyboardClutter）----
        // 03–06 是一条链，断了也不许带走 tab 走查，所以整段包在 if 里而不是 return。
        if tapSoft(app.buttons["Start"], "Start", timeout: 5, landing: app.buttons["deepmode-entry"]) {
            dismissKeyboardClutter()
            let focusField = app.textFields["Session focus"]
            if tapSoft(focusField, "focus field") {
                if app.keyboards.element.waitForExistence(timeout: 5) {
                    sleep(1)
                    focusField.typeText("Chopin Nocturnes")
                    let done = app.keyboards.buttons["done"]
                    if done.exists, done.isHittable {
                        done.tap()
                    }
                    // 无 "\n" 兜底：键盘焦点可能已被浮层/自动纠正吞掉，typeText 抛异常会杀死
                    // 整个走查（run18 实锤）。文字已在框内，03 图可见；未提交无碍（随会话丢弃）
                }
            }
            sleep(1)
            snap("03-timer")

            // ---- 04-06：Deep Mode 链（软失败，绝不带走后面的 tab 走查）----
            let dmEntry = app.buttons["deepmode-entry"]
            if tapSoft(dmEntry, "deepmode-entry", landing: app.buttons["Start Deep Mode"]) {
                // DeepModeSheet 一出现就请求通知权限，系统弹窗会盖住 04 并吞掉后续点击。
                sleep(1)
                dismissPendingSystemAlert(in: app)
                snap("04-deepmode-sheet")

                // startDeepMode 会暂停普通会话（产品行为）并启动 deep 会话
                dismissPendingSystemAlert(in: app)
                if tapSoft(app.buttons["Start Deep Mode"], "Start Deep Mode",
                    landingAny: [app.buttons["End early"], app.staticTexts["DEEP MODE"]]) {
                    dismissPendingSystemAlert(in: app)
                    sleep(1)
                    snap("05-deepmode")

                    if tapSoft(app.buttons["End early"], "End early", landing: app.staticTexts["Great session"]) {
                        sleep(1)
                        snap("06-endsheet")
                        discardViaEndSheet()
                    }
                }
            }

        }

        // ---- tab 走查前彻底清场：泄漏的活动会话会让 Home 一直不 idle ----
        drainAnyRunningSession()

        // 07 · Projects（独立可达，前面的链断了也不影响）
        if goto("Projects", landing: [app.buttons["new-project"], app.buttons["projects-reorder-toggle"]]) {
            sleep(1)
            snap("07-projects")

            // 08 · 项目详情（种子项目 Piano）
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Piano'")).firstMatch
            if tapSoft(row, "Piano row", landing: app.navigationBars["Piano"]) {
                sleep(1)
                snap("08-project-detail")
                tapSoft(app.navigationBars.buttons.element(boundBy: 0), "back",
                        landing: app.buttons["new-project"])
            }
        }

        // 09 · Insights（热力图：尾列幽灵格补齐当前周）
        if goto("Insights", landing: [app.buttons["insights-share-month"],
                                   app.staticTexts["Nothing recorded yet"]]) {
            sleep(1)
            let topShot = snap("09-insights")

            // 09b · 滚到底：Insights 内容是页内最长的一屏，
            // 分布末行会不会被 iOS 26 的浮动 tab 栏压住，只有滚到底才看得出来。
            // 根 `app.swipeUp()` 命中不到页内 ScrollView，早期版本因此改成对
            // ScrollView 元素自身做归一化拖拽——run 53108897067 实锤 09b 与 09 逐字节相同，
            // 那条拖拽同样没生效，怀疑元素 frame 等于整页内容高度，归一化点落到了屏幕外。
            let insightsScroll = app.scrollViews["insights-scroll"]
            let resolved = insightsScroll.waitForExistence(timeout: 4)
            let verticalScroll = resolved ? insightsScroll : app.scrollViews.firstMatch
            log("insights-scroll resolved=\(resolved) scrollViews=\(app.scrollViews.count) "
                + "frame=\(verticalScroll.exists ? "\(verticalScroll.frame)" : "none")")
            // 这次用窗口归一化坐标：命中点必定在可见内容区里。dy 0.70 → 0.25 在
            // 1320×2868 上避开底部浮动 tab 栏。两个 log 分别是「元素解析到哪」与
            // 「画面到底动没动」，下次跑完就能定位，不用再来一轮猜测。
            let scrollDown = {
                self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
                    .press(forDuration: 0.05, thenDragTo:
                        self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)))
            }
            let scrollUp = {
                self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
                    .press(forDuration: 0.05, thenDragTo:
                        self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70)))
            }
            for _ in 0..<3 {
                scrollDown()
                sleep(1)
            }
            let bottomShot = snap("09b-insights-bottom")
            log("09b vs 09 pixelsChanged=\(!bottomShot.elementsEqual(topShot))")
            for _ in 0..<3 {
                scrollUp()
            }
        }

        // 10 · Settings（Home 齿轮进入，含主题网格）
        if goto("Home", landing: [app.buttons["settings-gear"], app.buttons["home-ring-button"]]),
            tapSoft(app.buttons["settings-gear"], "settings-gear",
                    landing: app.navigationBars["Settings"]) {
            sleep(1)
            snap("10-settings")
        }

        // 11 · 付费墙——IAP 审核截图素材（软失败 + 失败点留证：90-dN 图直接指明断在哪步）。
        // 触发路径：免费名额已被 seed 占满（Piano+Language 两个活跃项目），建第 2 项目必弹
        if goto("Projects", landing: [app.buttons["new-project"], app.buttons["projects-reorder-toggle"]]) {
            let plus = app.buttons["new-project"]
            if tapSoft(plus, "new-project", landing: app.textFields["e.g. Piano"]) {
                let titleField = app.textFields["e.g. Piano"]
                tapSoft(titleField, "project title field")
                titleField.typeText("Second Craft")
                let createBtn = app.buttons["Create"]
                if !waitAnchor(createBtn, timeout: 5) {
                    snap("90-d5-no-create")
                } else if !createBtn.isEnabled {
                    snap("90-d6-create-disabled")
                } else if tapSoft(createBtn, "Create") {
                    // createProject 超限 → paywallContext = .createProject（AppModel）
                    if app.staticTexts["Unlimited projects"].waitForExistence(timeout: 8) {
                        sleep(1)
                        snap("11-paywall")
                        app.swipeDown() // 关付费墙 → 回 NewProjectSheet
                        let cancel = app.buttons["Cancel"]
                        if waitAnchor(cancel, timeout: 5) {
                            cancel.tap() // 弃单，不留残留项目
                        }
                    } else {
                        log("11: no paywall after Create — \(app.debugDescription.prefix(2000))")
                        snap("90-d7-no-paywall")
                    }
                }
            } else {
                snap("90-d3-no-plus")
            }
        } else {
            snap("90-d1-no-projects-tab")
        }

        // continueAfterFailure 会把跳过的屏藏在一行日志里；收尾自检把缺的屏点名报出来。
        // required = 纯导航可达的商店素材，缺一个就是走查坏了。
        let required = ["02-home", "03-timer", "07-projects", "09-insights", "10-settings"]
        let optional = ["01-onboarding-value", "04-deepmode-sheet", "05-deepmode", "06-endsheet",
                        "08-project-detail", "09b-insights-bottom", "11-paywall"]
        let written = Set((try? FileManager.default.contentsOfDirectory(atPath: shotsDir.path)) ?? [])
        let missingRequired = required.filter { !written.contains("\($0).png") }
        let missingOptional = optional.filter { !written.contains("\($0).png") }
        log("done: written=\(written.sorted().filter { $0.hasSuffix(".png") }) "
            + "missingRequired=\(missingRequired) missingOptional=\(missingOptional)")
        XCTAssertTrue(missingRequired.isEmpty,
                      "screenshot walk skipped required screens: \(missingRequired.joined(separator: ", "))")
    }


    /// 多语言裁切走查（Card 2）。
    ///
    /// 与 18 屏英文走查互补，两者的定位方式**必须**不同：
    /// - `testCaptureAllScreens` 按英文文案找元素（`buttons["Start"]`），所以它只能跑英文；
    /// - 这条按索引 + `accessibilityIdentifier` 定位，与界面语言无关。
    ///
    /// 覆盖的是德语长词的四个高危面：Tab 标题、洞察分节标题（HEATMAP → JAHRESHEATMAP）、
    /// 设置页（Einstellungen / Darstellung / Akzentfarbe）、完成态（Done / 分享入口）。
    /// 不造会话、不写数据——留下运行中的会话会污染同一次 job 里的其他走查。
    ///
    /// 触发：CI 传 `SCREENSHOT_LANGUAGE=de`（或 ja / ko）。不传则 skip，对现有流程零影响。
    func testCaptureLocalizedScreens() throws {
        guard let code = ProcessInfo.processInfo.environment["SCREENSHOT_LANGUAGE"],
              !code.isEmpty else {
            throw XCTSkip("未指定 SCREENSHOT_LANGUAGE，跳过本地化走查")
        }
        // 语言参数每次启动都要重给：新实例不继承前一个 app 的 launchArguments
        let languageArguments = [
            "-AppleLanguages", "(\(code))",
            "-AppleLocale", code.replacingOccurrences(of: "-", with: "_"),
        ]

        let app = XCUIApplication()
        // -uiTestCompletion 造一次「已到点的 Deep Mode」：能进计时覆盖面看完成态文案，
        // 又是唯一一种**不会**留下运行中会话的进法。
        app.launchArguments = ["-uiTestSeed", "-uiTestSkipOnboarding", "-uiTestCompletion"] + languageArguments
        app.launch()
        dismissPendingSystemAlert(in: app)

        if waitAnchor(app.buttons["completion-share"], timeout: 25) {
            sleep(1)
            snap("\(code)-01-completion")
        }

        // 干净重开：不带 -uiTestCompletion，回到 Home 看按钮与统计行
        app.terminate()
        app.launchArguments = ["-uiTestSeed", "-uiTestSkipOnboarding"] + languageArguments
        app.launch()
        dismissPendingSystemAlert(in: app)

        guard waitAnchor(app.buttons["home-ring-button"], timeout: 20) else {
            snap("\(code)-90-no-home")
            return
        }
        sleep(1)
        snap("\(code)-02-home")

        // 设置页：德语的 Darstellung / Akzentfarbe / 「Deeplog Pro freischalten」都在这
        if waitAnchor(app.buttons["settings-gear"], timeout: 8) {
            app.buttons["settings-gear"].tap()
            if app.navigationBars.element.waitForExistence(timeout: 10) {
                sleep(1)
                snap("\(code)-03-settings")
            }
        }

        // 换一次干净启动再看两个 tab：从设置页按返回要依赖 locale 文案，不值得
        app.terminate()
        app.launch()
        dismissPendingSystemAlert(in: app)
        guard waitAnchor(app.buttons["home-ring-button"], timeout: 20) else { return }
        sleep(1)

        // Tab 按索引点：德语 "Projekte" / "Einblicke" 的标签宽窄本身就值得一看
        let tabs = app.tabBars.buttons
        if tabs.count >= 3 {
            tabs.element(boundBy: 1).tap()
            if app.navigationBars.element.waitForExistence(timeout: 10) {
                sleep(1)
                snap("\(code)-04-projects")
            }
            tabs.element(boundBy: 2).tap()
            sleep(2)
            // 洞察页的分节标题是这轮的重点：JAHRESHEATMAP / VERTEILUNG / RHYTHMUS
            snap("\(code)-05-insights")
        }
    }

    /// 完成态 + 海报 sheet 走查（1.2 新增界面）。
    ///
    /// 单独一条测试、单独一次启动：它要造的是一次"已到点的 Deep Mode"，
    /// 会和 testCaptureAllScreens 那条干净种子互相污染。
    ///
    /// 断言分两层：
    /// 1. 里程碑那一行真的出现了（证明确实跨过门槛，不是碰巧渲染了一行空文案）；
    /// 2. 点分享后海报 sheet 起来，且 sheet 里也有那行字（证明「分享出去的是这次练习，
    ///    里程碑只是附带说明」这条设计被落实了，而不是画进了图片里）。
    func testCaptureCompletionScreen() throws {
        // 与 testCaptureAllScreens 互斥：这条按英文文案断言（milestone-line 的 "Total " 前缀、
        // "Practice poster preview"），本地化轮里跑它只有两种结果——挂掉，或者把英文界面
        // 混进德语走查的 artifact。2026-12-06 的德语 run 就是后者：它点开分享后留下的
        // 相册权限弹窗，盖住了 `de-01-completion` 与 `de-02-home`。
        try XCTSkipIf(
            ProcessInfo.processInfo.environment["SCREENSHOT_LANGUAGE"]?.isEmpty == false,
            "本轮是本地化裁切走查（SCREENSHOT_LANGUAGE 已指定），跳过英文完成态"
        )
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestSeed", "-uiTestSkipOnboarding", "-uiTestCompletion"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        dismissPendingSystemAlert(in: app)

        // 完成态的锚点：那句 Total。它出现说明收尾已经发生、界面拿到会话。
        let totalLine = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Total '")).firstMatch
        guard totalLine.waitForExistence(timeout: 25) else {
            XCTFail("完成态没出现：到点收尾这条链没跑通（或 -uiTestCompletion 未生效）")
            return
        }
        sleep(1)

        let milestone = app.staticTexts["milestone-line"]
        XCTAssertTrue(
            milestone.waitForExistence(timeout: 8),
            "完成态没有里程碑一行字：25 小时门槛没被跨过（累计补数或判定有问题）"
        )
        snap("15-completion")

        let shareEntry = app.buttons["completion-share"]
        guard waitAnchor(shareEntry, timeout: 8) else {
            XCTFail("完成态的分享入口不可点")
            return
        }
        shareEntry.tap()

        let poster = app.images["Practice poster preview"]
        guard poster.waitForExistence(timeout: 20) else {
            XCTFail("点分享后海报 sheet 没起来（分享入口的接线断了）")
            return
        }
        sleep(1)
        // 里程碑这句话这轮改成了画进导出图片本身，sheet 里不再重复一行脚注。
        // 元素树读不到位图里的字，所以这条链的证据是 16 这张图：肉眼确认
        // 海报里有那句跨线说明，且图下没有回声脚注。
        XCTAssertFalse(
            app.staticTexts["poster-milestone-line"].exists,
            "会话海报已把里程碑画进图片，sheet 里不该再出现重复脚注"
        )
        snap("16-completion-share")

        app.buttons["poster.done"].firstMatch.tap()

        // 空态 Home 不在这里拍：SwiftData 库在同一个模拟器容器里是跨启动持久的，
        // `-uiTestSeed` 只是「这次不播种」，前面已经播下的项目仍在库里，重启后
        // Home 照样是 Piano。空态要走 `HomeEmptyStateUITests`——CI 在那一步之前
        // 先 `simctl uninstall`，容器真的干净。
    }

    private var app: XCUIApplication!
}
